# SPDX-FileCopyrightText: 2026 Neill Whillans <neill.whillans@codethink.co.uk>
# SPDX-License-Identifier: LGPL-2.1-or-later

"""
pnpm - Automatically stage packages for use with pnpm
=====================================================
A convenience Source element for obtaining packages for use with pnpm.

Placing this source in the source list, after a source which stages a
package lock file, will allow this source to read the lock file and
download the individual package dependencies (.tgz files) from
https://registry.npmjs.org/ and stage them.

The packages are placed in a specified directory in the parent directory of
the previous source, with scoped packages contained in sub-directories
reflecting the name of that scope. From there, the packages can be used by
pnpm to populate a store, and thereafter installed.

**Usage:**

.. code:: yaml

   # Specify the source kind
   kind: pnpm

   # URL alias to https//registry.npmjs.org
   url: npmjs:/

   # Specify the name of the lock file to use (defaults to pnpm-lock.yaml)
   package-lockfile: pnpm-lock.yaml

   # Sepcify the directory into which the packages are staged (defaults to
   # 'vendored_packages').
   vendored-dir: vendored_packages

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

import os
import ruamel.yaml

from buildstream import SourceError
from .npm import AbstractNpmSource


class PnpmSource(AbstractNpmSource):
    def get_extra_config_keys(self):
        return [
            "package-lockfile",
            "vendored-dir",
        ]

    def extra_configure(self, node):

        # Package lockfile location
        self.package_lockfile = node.get_str(
            "package-lockfile", "pnpm-lock.yaml"
        )
        self.vendored_dir = node.get_str("vendored-dir", "vendored_packages")

    def get_extra_unique_key(self):
        key = []
        key.append("package-lockfile")
        key.append("vendored-dir")
        return key

    def get_source_fetchers(self):
        return self.packages

    def stage(self, directory):
        for package in self.packages:
            package.stage_pnpm_packages(directory, self.vendored_dir)

    def track(self, *, previous_sources_dir):
        new_refs = []

        lockfile = os.path.join(previous_sources_dir, self.package_lockfile)
        loaded_lockfile = self._load_lockfile(lockfile)
        new_refs = self.generate_package_refs(
            loaded_lockfile, self._get_pnpm_package_values
        )

        return self.download_packages(new_refs)

    def _load_lockfile(self, lockfile):
        """
        Load pnpm type lockfile

        Args:
            lockfile (str): Path to package lockfile

        Returns:
            A loaded package lockfile
        """
        loaded_lockfile = None

        try:
            with open(lockfile, "rb") as f:
                try:
                    yaml = ruamel.yaml.YAML(typ="safe", pure=True)
                    documents = list(yaml.load_all(f))
                    if len(documents) > 1:
                        loaded_lockfile = documents[1]
                    else:
                        loaded_lockfile = documents[0]
                except ruamel.yaml.YAMLError as e:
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

    def _get_pnpm_package_values(self, locked, package):
        """
        Gets package values for pnpm-lock format lockfile

        Args:
            locked (dict): Dictionary of packages from lockfile
            package (str): Package to obtain values for

        Returns:
            Tuple of package name, version, and integrity value
        """
        pkg_parts = package.rsplit("@", maxsplit=1)
        package_name = pkg_parts[0]
        package_version = pkg_parts[1]

        return (
            package_name,
            package_version,
            locked[package]["resolution"]["integrity"],
        )


def setup():
    return PnpmSource
