# SPDX-FileCopyrightText: 2026 Codethink Ltd.
# SPDX-License-Identifier: Apache-2.0

"""
go_mod_vendor - Automatically stage vendored go modules
=======================================================
A Source element for vendoring go project dependencies.

Placing this source in the source list, after a source which stages a go
module, will allow this source to stage the dependencies needed in a way
similar to what the ``go mod vendor`` command would produce.

**Usage:**

.. code:: yaml

   # Specify the go_mod_vendor source kind
   kind: go_mod_vendor

   # URL of the go proxy to download from (default: https://proxy.golang.org)
   # You should use a URL with an alias to allow for mirroring
   url: "go_proxy:"

   # Internal source reference, this is a list of dictionaries
   # which store the module names and versions.
   #
   # This will be automatically updated with `bst track`
   # ref:
   # ...

See `built-in functionality doumentation
<https://docs.buildstream.build/master/buildstream.source.html#core-source-builtins>`_ for
details on common configuration options for sources.
"""

import os

from buildstream import Source, utils

from ._go_utils import append_modules_txt, parse_go_mod
from ._utils import HTTPFetcher, VersionGuesser, ZipStager


# the $module and $version elements are case-encoded by replacing every
# uppercase letter with an exclamation mark followed by the corresponding
# lower-case letter.
def go_proxy_escape(s):
    return "".join("!" + ch.lower() if ch.isupper() else ch for ch in s)


class GoModuleFetcher(HTTPFetcher):
    def __init__(self, source, module, version, sha256sum=None, guesser=None):
        mirror_directory = os.path.join(
            source.get_mirror_directory(), utils.url_directory_name(module)
        )

        escaped_module = go_proxy_escape(module)
        escaped_version = go_proxy_escape(version)
        url_path = os.path.join(escaped_module, "@v", escaped_version + ".zip")

        super().__init__(
            source,
            mirror_directory,
            source.proxy_url,
            suffix=url_path,
            sha256sum=sha256sum,
            guesser=guesser,
            ecosystem="Go",
        )


class GoModVendorSource(Source):
    BST_MIN_VERSION = "2.0"

    BST_REQUIRES_PREVIOUS_SOURCES_TRACK = True
    BST_REQUIRES_PREVIOUS_SOURCES_STAGE = True

    def configure(self, node):
        CONFIG_KEYS = ["ref", "proxy-url"]
        node.validate_keys(Source.COMMON_CONFIG_KEYS + CONFIG_KEYS)

        self.proxy_url = node.get_str("proxy-url", "https://proxy.golang.org")
        self.mark_download_url(self.proxy_url)

        self.ref = None
        self.load_ref(node)

        # Because of how we are tracking references, it seems to be pointless
        # to expose ``version-guess-pattern`` or ``version`` parameters, so
        # we just use a default VersionGuesser which reports appropriate
        # versions for the git-describe type versions.
        self.guesser = VersionGuesser()

    def preflight(self):
        pass

    def get_unique_key(self):
        return {
            "ref": self.ref,
        }

    # loading and saving refs
    def load_ref(self, node):
        if "ref" not in node:
            return

        self.ref = []
        for module in node.get_sequence("ref"):
            module.validate_keys(["module", "version", "sha256sum"])

            self.ref.append(
                {
                    "module": module.get_str("module"),
                    "version": module.get_str("version"),
                    "sha256sum": module.get_str("sha256sum"),
                }
            )

    def get_ref(self):
        return self.ref

    def set_ref(self, ref, node):
        node["ref"] = ref

        self.load_ref(node)

    def is_cached(self):
        return all(
            fetcher.is_cached() for fetcher in self.get_source_fetchers()
        )

    def track(self, previous_sources_dir):
        go_sum = os.path.join(previous_sources_dir, "go.sum")
        ref = []
        explicit_modules, replacements = parse_go_mod(previous_sources_dir)

        with open(go_sum, encoding="utf-8") as f:
            for line in f:
                module, version, _ = line.split()

                if version.endswith("/go.sum") or version.endswith("/go.mod"):
                    # We ignore these for now
                    continue

                orig_module, orig_version = replacements.get(
                    (module, version), (module, version)
                )
                # go.sum can retain versions no longer required by go.mod.
                if (
                    orig_module in explicit_modules
                    and explicit_modules[orig_module] != orig_version
                ):
                    continue

                # We need to download the file to store its sha256sum
                fetcher = GoModuleFetcher(
                    self, module, version, guesser=self.guesser
                )

                sha256sum = fetcher.fetch()

                ref.append(
                    {
                        "module": module,
                        "version": version,
                        "sha256sum": sha256sum,
                    }
                )

        return ref

    def get_source_fetchers(self):
        for module in self.ref:
            yield GoModuleFetcher(
                self,
                module["module"],
                module["version"],
                sha256sum=module["sha256sum"],
            )

    def stage(self, directory):
        explicit_modules, replacements = parse_go_mod(directory)
        for module in self.ref:
            module_path = module["module"]
            module_version = module["version"]
            module_sha256sum = module["sha256sum"]

            fetcher = GoModuleFetcher(
                self, module_path, module_version, sha256sum=module_sha256sum
            )
            stager = ZipStager(fetcher.mirror_file)

            orig_module, orig_version = replacements.get(
                (module_path, module_version), (module_path, module_version)
            )

            # The zip has everything in a directory called module_path@version,
            # we want module_path instead. In addition, we should use the original
            # module name in case of replacement
            vendor_directory = os.path.join(directory, "vendor", orig_module)
            os.makedirs(vendor_directory, exist_ok=True)
            stager.stage(
                vendor_directory, base_dir=f"{module_path}@{module_version}"
            )

            append_modules_txt(
                directory,
                module_path,
                module_version,
                explicit_modules,
                replacements,
            )


def setup():
    return GoModVendorSource
