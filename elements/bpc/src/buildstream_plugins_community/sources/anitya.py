# SPDX-FileCopyrightText: 2026 Aleix Pol Gonzalez <aleixpol@kde.org>
# SPDX-License-Identifier: LGPL-2.1-or-later

"""
anitya - Track and stage release archives listed by release-monitoring.org
==========================================================================

**Usage:**

.. code:: yaml

    kind: anitya

    # Specify the project id according to release-monitoring.org
    # Remove the project id to prevent tracking new releases
    project-id: 1234

    # Specify the url we want to use to the tar file. This is a template and accepts between brackets ``{version}``, ``{major}``, ``{minor}``, ``{patch}``, ``{prerelease}``, ``{metadata}``, additionally the url template supports the standard `source alias prefix syntax <https://docs.buildstream.build/master/format_project.html#source-aliases>`.
    url: 'awesomecorp:my/project/releases/download/{version}/myproject-{version}.tar.xz'

    # Archive members may be omitted with ``exclude`` globs. It allows workarounding broken links in tarballs.
    exclude:
    - to/file/something.toml

    # Specify which version we are exactly targetting. This will normally be filled in upon `bst source track`
    ref:
        version: 1.2.3
        sha256sum: superlongsha

    # Override the anitya API end-point.
    # This is primarily useful for alternative Anitya instances and testing.
    api-url: "https://release-monitoring.org/api/v2/"

The anitya source plugin will allow us to ensure we track the last stable version of sources.

The best way to figure out the project-id is to go to https://release-monitoring.org/projects/ and find the project you are looking for. You can get the id from its URL.

This component is designed to be a drop-in replacement of the tar source component. At the moment, it only supports tar files which are most prevalent for source code releases.
"""

import os
import re

import requests
from buildstream import Source, SourceError, utils

from ._utils import HTTPFetcher, TarStager

_VERSION_PARTS_PATTERN = re.compile(
    r"(?P<prefix>.*?)"
    r"(?P<major>\d+)"
    r"(?:(?=\.\d)|(?!.*\d+\.\d))"
    r"(?:\.(?P<minor>\d+))?"
    r"(?:\.(?P<patch>\d+))?"
    r"(?:\.\d+)*"
    r"[-_.~]*(?P<prerelease>[^+]*)"
    r"(?:\+(?P<metadata>.*))?"
)


class AnityaSource(Source):
    BST_MIN_VERSION = "2.0"

    KEYS = [
        "project-id",
        "url",
        "ref",
        "exclude",
        "api-url",
    ] + Source.COMMON_CONFIG_KEYS

    def configure(self, node):
        node.validate_keys(self.KEYS)

        self.api_url = node.get_str(
            "api-url", "https://release-monitoring.org/api/v2/"
        )
        self.project_id = node.get_int("project-id", None)
        self.url_template = node.get_str("url")
        self.url_prefix = self.url_template.partition("{")[0]
        self.exclude = node.get_str_list("exclude", [])

        self.version = None
        self.sha256sum = None
        self.fetcher = None

        self.mirror_directory = os.path.join(
            self.get_mirror_directory(),
            utils.url_directory_name(self.url_template),
        )
        self.mark_download_url(self.url_prefix)

        self.load_ref(node)

    def preflight(self):
        pass

    def get_unique_key(self):
        return [
            self.url_template,
            self.version,
            self.sha256sum,
            self.exclude,
        ]

    def load_ref(self, node):
        ref = node.get_mapping("ref", None)
        if ref is None:
            return

        ref.validate_keys(["version", "sha256sum"])
        self.version = ref.get_str("version")
        self.sha256sum = ref.get_str("sha256sum")
        self.fetcher = self._create_fetcher(self.version, self.sha256sum)

    def get_ref(self):
        if self.version is None or self.sha256sum is None:
            return None
        return {"version": self.version, "sha256sum": self.sha256sum}

    def set_ref(self, ref, node):
        node["ref"] = ref
        self.load_ref(node)

    def track(self):
        if self.project_id is None:
            return {"version": self.version, "sha256sum": self.sha256sum}

        versions = self._get_versions()
        if not versions:
            raise SourceError(
                f"Anitya project {self.project_id} has no versions"
            )
        version = versions[0]

        fetcher = self._create_fetcher(version, None)
        sha256sum = fetcher.fetch()

        return {"version": version, "sha256sum": sha256sum}

    def is_cached(self):
        return self.fetcher is not None and self.fetcher.is_cached()

    def get_source_fetchers(self):
        return [self.fetcher]

    def collect_source_info(self):
        source_info = self.fetcher.get_source_info()
        source_info.version_guess = self.version
        return [source_info]

    def stage(self, directory):
        TarStager(
            self.fetcher.mirror_file,
            exclude=self.exclude,
        ).stage(directory)

    @staticmethod
    def _render_url(url, version):
        if version is None:
            return url

        values = AnityaSource._version_parts(version)
        try:
            return url.format(**values)
        except KeyError as error:
            missing = error.args[0]
            raise SourceError(
                f"Version {version!r} does not provide {{{missing}}} for the "
                "URL template"
            ) from error

    @staticmethod
    def _version_parts(version):
        values = {
            "version": version,
            "prefix": "",
            "prerelease": "",
            "metadata": "",
        }

        parts = _VERSION_PARTS_PATTERN.fullmatch(version)
        if parts is None:
            return values

        values.update(parts.groupdict(default=""))

        return values

    def _create_fetcher(self, version, sha256sum):
        archive_url = AnityaSource._render_url(self.url_template, version)
        suffix = archive_url.removeprefix(self.url_prefix)
        return HTTPFetcher(
            self,
            self.mirror_directory,
            self.url_prefix,
            suffix=suffix,
            sha256sum=sha256sum,
        )

    def _get_versions(self):
        assert isinstance(self.project_id, int), (
            "`project_id` must be set to track sources"
        )
        try:
            response = requests.get(
                self.api_url + "versions/",
                params={"project_id": self.project_id},
                timeout=60,
            )
            response.raise_for_status()
            return response.json().get("stable_versions", [])
        except requests.RequestException as error:
            raise SourceError(str(error), temporary=True) from error


def setup():
    return AnityaSource
