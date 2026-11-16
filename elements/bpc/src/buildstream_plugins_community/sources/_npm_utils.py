# SPDX-FileCopyrightText: 2026 Neill Whillans <neill.whillans@codethink.co.uk>
# SPDX-License-Identifier: LGPL-2.1-or-later

import base64
import hashlib
import os
import shutil
from pathlib import Path

from buildstream import SourceError, utils

from ._utils import HTTPFetcher, TarStager


class NpmPackageFetcher(HTTPFetcher):
    def __init__(
        self,
        source,
        name,
        version,
        integrity,
        sha256sum=None,
        guesser=None,
    ):
        mirror_directory = os.path.join(
            source.get_mirror_directory(),
            utils.url_directory_name(source.url),
            name,
            version,
        )

        super().__init__(
            source,
            mirror_directory,
            source.url,
            suffix=self.get_suffix(name, str(version)),
            sha256sum=sha256sum,
            guesser=guesser,
            ecosystem="npm",
        )

        self.name = name
        self.version = str(version)
        self.integrity = integrity

    def ref_node(self):
        return {
            "name": self.name,
            "version": self.version,
            "integrity": self.integrity,
            "sha": self.sha256sum,
        }

    def stage_pnpm_packages(
        self,
        source_directory,
        vendored_dir,
    ):
        """
        Will stage package .tgz files in to the specified vendored
        directory.

        Scoped packages will be staged in sub-directories for their scope.

        Args:
            source_directory (str): The path of the source directory
            vendored_dir (str): Directory to stage package .tgz files to
        """
        try:
            if self.name.startswith("@"):
                pkg_parts = self.name.split("/")
                pkg_filename = f"{pkg_parts[1]}-{self.version}.tgz"
                package_directory = f"{vendored_dir}/{pkg_parts[0]}"
            else:
                pkg_filename = f"{self.name}-{self.version}.tgz"
                package_directory = f"{vendored_dir}"

            vendored_pkg_dir = Path(source_directory, package_directory)
            vendored_pkg_dir.mkdir(parents=True, exist_ok=True)

            pkg_location = Path(vendored_pkg_dir, pkg_filename)
            shutil.copyfile(self.mirror_file, pkg_location)

        except Exception as e:
            raise SourceError(f"{self}: Error staging source: {e}") from e

    def stage_npm_node_modules(
        self,
        source_directory,
    ):
        """
        Will stage extracted packages directly in to the './node_modules'
        directory.

        Args:
            source_directory (str): The path of the source directory
        """
        try:
            node_modules_path = Path(
                source_directory, "./node_modules", self.name
            )
            node_modules_path.mkdir(parents=True, exist_ok=True)

            package_stager = TarStager(self.mirror_file)
            package_stager.stage(node_modules_path)

        except Exception as e:
            raise SourceError(f"{self}: Error staging source: {e}") from e

    def get_suffix(self, name, version):
        """
        Gets suffix for package URL

        Determines suffix based on package name and version.

        Args:
            name (str): Name of package
            version (str): Version of package

        Returns:
            (str): The suffix for the package URL
        """
        if name.startswith("@"):
            pkg_parts = name.split("/")
            suffix = f"{name}/-/{pkg_parts[1]}-{version}.tgz"
        else:
            suffix = f"{name}/-/{name}-{version}.tgz"
        return suffix

    def check_integrity(self):
        """
        Checks if integrity value for a package tarball file is as expected.

        Returns:
            (bool): Whether integrity value of file is correct or not

        Raises:
            SourceError: In the case there was an issue opening
            or reading `filename`
        """
        try:
            if self.integrity.startswith("sha512-"):
                sha = hashlib.sha512()
                integrity_prefix = "sha512-"
            else:
                sha = hashlib.sha1()
                integrity_prefix = "sha1-"

            with open(self.mirror_file, "rb") as f:
                for chunk in iter(lambda: f.read(65536), b""):
                    sha.update(chunk)

            encoded_sha = f"{integrity_prefix}{base64.b64encode(sha.digest()).decode('ascii')}"
        except OSError as e:
            raise SourceError(
                f"Failed to calculate integrity of file '{self.mirror_file}': {e}"
            ) from e

        if self.integrity == encoded_sha:
            return True

        return False
