# SPDX-FileCopyrightText: 2026 Neill Whillans <neill.whillans@codethink.co.uk>
# SPDX-License-Identifier: LGPL-2.1-or-later

"""
npm - Automatically stage packages for use with npm
===================================================
A convenience Source element for obtaining packages for use with npm.

Placing this source in the source list, after a source which stages a
package lock file, will allow this source to read the lock file and
download the individual package dependencies (.tgz files) from
https://registry.npmjs.org/ and stage them.

The packages are extracted and placed directly into a './node_modules' directory
in the parent directory of the previous source, from where they can be used by
npm.

**Usage:**

.. code:: yaml

   # Specify the source kind
   kind: npm

   # URL alias to https//registry.npmjs.org
   url: npmjs:/

   # Specify the name of the lock file to use (defaults to package-lock.json)
   package-lockfile: package-lock.json

   # To filter architecture specific packages,  optional 'os' and 'cpu'
   # configuration values can be specified. The possible values for these
   # can be found in the following:
   # os: https://nodejs.org/api/process.html#processplatform
   # cpu: https://nodejs.org/api/process.html#processarch
   os: linux
   cpu: x64

See `built-in functionality doumentation
<https://docs.buildstream.build/master/buildstream.source.html#core-source-builtins>`_ for
details on common configuration options for sources.

"""

import json
import os

from buildstream import Source, SourceError, utils

from ._npm_utils import NpmPackageFetcher
from ._utils import translate_url


class AbstractNpmSource(Source):
    BST_MIN_VERSION = "2.0"

    # We need the package lock file to construct our ref at track time
    BST_REQUIRES_PREVIOUS_SOURCES_TRACK = True

    def configure(self, node):
        config_keys = [
            "url",
            "ref",
            "os",
            "cpu",
        ]
        config_keys.extend(self.get_extra_config_keys())
        config_keys.extend(Source.COMMON_CONFIG_KEYS)
        node.validate_keys(config_keys)

        self.url = node.get_str("url")

        # Get architecture specifics from environment variables
        self.os = node.get_str("os", None)
        self.cpu = node.get_str("cpu", None)

        # If filtering packages on architecture set both os and cpu
        if not (self.os is None) == (self.cpu is None):
            raise SourceError(
                "Configuration error: Both os and cpu should be specified"
            )

        self.provenance = {}

        self.extra_configure(node)

        # Needs to be marked here so that `track` can translate it later.
        self.mark_download_url(self.url)

        # Source tracking will strip out any provenance associated with
        # the package.Create backup that can be added back in when setting ref.
        ref = node.get_sequence("ref", None)
        if ref is not None:
            for package in ref:
                if "provenance" in package:
                    package_name = package.get_str("name")
                    provenance = package.get_mapping("provenance")
                    package_version = package.get_str("version")
                    self.provenance[(package_name, package_version)] = (
                        provenance.strip_node_info()
                    )

        self.load_ref(node)

    def extra_configure(self, node):
        pass

    def get_extra_config_keys(self):
        return []

    def preflight(self):
        return

    def get_unique_key(self):
        key = [
            self.url,
            self.ref,
            # Use next letter if cache invalidation is needed.
            # This can be necessary if plugin behavior for the same key has changed.
            "a",
        ]

        key.extend(self.get_extra_unique_key())
        return key

    def get_extra_unique_key(self):
        return []

    def is_resolved(self):
        return (self.ref is not None) and all(
            package.is_resolved() for package in self.packages
        )

    def is_cached(self):
        return all(package.is_cached() for package in self.packages)

    def load_ref(self, node):
        ref = node.get_sequence("ref", None)
        self.recompute_packages(ref)

    def get_ref(self):
        return self.ref

    def set_ref(self, ref, node):
        # Add provenance back in
        for package in ref:
            if (package["name"], package["version"]) in self.provenance:
                package["provenance"] = self.provenance[
                    (package["name"], package["version"])
                ]

        node["ref"] = ref
        self.recompute_packages(node.get_sequence("ref"))

    def recompute_packages(self, refs):
        """
        Recompute packages based on the passed ref from node
        """
        # Return an empty list for no ref
        if refs is None:
            self.ref = []
            self.packages = []
            return

        packages = []

        for package in refs:
            provenance = package.get_mapping("provenance", None)

            if provenance is not None and utils.get_bst_version() < (2, 7):
                raise SourceError(
                    f"{self._get_provenance()}: Source provenance for npm is only supported with buildstream 2.7 or later"
                )

            packages.append(
                NpmPackageFetcher(
                    self,
                    package.get_str("name"),
                    package.get_str("version"),
                    package.get_str("integrity"),
                    sha256sum=package.get_str("sha"),
                )
            )

        self.packages = packages
        self.ref = [package.ref_node() for package in self.packages]

    def download_packages(self, new_refs):
        """
        Download packages and determine SHA values
        """
        # Make sure the order we set it at track time is deterministic
        new_refs = sorted(
            new_refs,
            key=lambda c: (
                c["name"],
                c["version"],
                c["integrity"],
            ),
        )

        # Download the packages and get their sha256 values
        for package_obj in new_refs:
            package_fetcher = NpmPackageFetcher(
                self,
                package_obj["name"],
                package_obj["version"],
                package_obj["integrity"],
            )
            package_obj["sha"] = package_fetcher.fetch()

            if not package_fetcher.check_integrity():
                url = translate_url(
                    self, package_fetcher.url, package_fetcher.suffix
                )
                raise SourceError(
                    f"{self}: Integrity: {package_fetcher.integrity}, of file is incorrect: {url}",
                    temporary=True,
                )

        return new_refs

    def generate_package_refs(self, loaded_lockfile, get_package_values):
        """
        Create package source reference values from lockfile
        """
        new_refs = []
        packages_added = {}
        locked = loaded_lockfile.get("packages")

        if not locked:
            raise SourceError("No package dependencies in lockfile")

        for package in locked:
            ref = {}

            # Skip the root project package
            if package == "":
                continue
            (
                package_name,
                package_version,
                integrity,
            ) = get_package_values(locked, package)

            # Ignore packages that do not match any specified OS/CPU requirements
            if (
                self.cpu
                and locked[package].get("cpu")
                and locked[package].get("os")
            ):
                if self.cpu not in locked[package].get(
                    "cpu"
                ) or self.os not in locked[package].get("os"):
                    continue

            ref["name"] = package_name
            ref["version"] = str(package_version)
            ref["integrity"] = integrity

            # Only add package ref if it hasn't already been added
            if (ref["name"], ref["version"]) not in packages_added:
                packages_added[(ref["name"], ref["version"])] = True
                new_refs.append(ref)

        return new_refs


class NpmSource(AbstractNpmSource):
    def get_extra_config_keys(self):
        return [
            "package-lockfile",
        ]

    def extra_configure(self, node):

        # Package lockfile location
        self.package_lockfile = node.get_str(
            "package-lockfile", "package-lock.json"
        )

    def get_extra_unique_key(self):
        key = []
        key.append("package-lockfile")
        return key

    def get_source_fetchers(self):
        return self.packages

    def stage(self, directory):
        for package in self.packages:
            package.stage_npm_node_modules(directory)

    def track(self, *, previous_sources_dir):
        new_refs = []

        lockfile = os.path.join(previous_sources_dir, self.package_lockfile)
        loaded_lockfile = self._load_lockfile(lockfile)
        new_refs = self.generate_package_refs(
            loaded_lockfile, self._get_npm_package_values
        )

        return self.download_packages(new_refs)

    def _load_lockfile(self, lockfile):
        """
        Load npm lockfile
        """
        loaded_lockfile = None

        try:
            with open(lockfile, "rb") as f:
                try:
                    loaded_lockfile = json.load(f)

                    if loaded_lockfile["lockfileVersion"] == 1:
                        loaded_lockfile["packages"] = loaded_lockfile.get(
                            "dependencies"
                        )
                except json.JSONDecodeError as e:
                    raise SourceError(
                        f"Malformed package lockfile at: {self.package_lockfile}",
                        detail=f"{e}",
                    ) from e
        except FileNotFoundError as e:
            raise SourceError(
                f"Failed to find the package lockfile at: {self.package_lockfile}",
                detail="The npm plugin expects to find a package lockfile in\n"
                + "the sources staged before it in the source list, but none was found.",
            ) from e

        return loaded_lockfile

    def _get_npm_package_values(self, locked, package):
        """
        Gets package values for package-lock.json format lockfile
        """
        # Remove any relative path, i.e. node_modules/ from a
        # package key value to obtain the package name.
        package_name = package.rsplit("node_modules/", 1)[-1]

        return (
            package_name,
            locked[package]["version"],
            locked[package]["integrity"],
        )


def setup():
    return NpmSource
