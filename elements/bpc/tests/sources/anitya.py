# SPDX-FileCopyrightText: 2026 Aleix Pol Gonzalez <aleixpol@kde.org>
# SPDX-License-Identifier: LGPL-2.1-or-later

# pylint: disable=redefined-outer-name

import json
import os

import pytest
from buildstream import _yaml
from buildstream._testing import cli  # pylint: disable=unused-import

from buildstream_plugins_community.sources.anitya import AnityaSource
from buildstream_plugins_community.testutils.repo import Anitya


def test_track_new_version_with_aliased_url(cli, tmp_path):
    project = tmp_path / "project"
    elements = project / "elements"
    source = tmp_path / "source"
    checkout = tmp_path / "checkout"

    elements.mkdir(parents=True)
    source.mkdir()
    (source / "README").write_text("new release", encoding="utf-8")
    (source / "bad-link").symlink_to("../../outside")

    repo = Anitya(str(tmp_path), "upstream")
    expected_ref = repo.create(source)
    source_config = repo.source_config(
        ref={"version": "1.0.0", "sha256sum": "0" * 64}
    )
    upstream_url, archive_name = os.path.split(source_config["url"])
    source_config["url"] = "upstream:" + archive_name
    source_config["exclude"] = ["bad-link"]

    _yaml.roundtrip_dump(
        {
            "name": "anitya-test",
            "min-version": "2.0",
            "element-path": "elements",
            "aliases": {"upstream": upstream_url + "/"},
            "plugins": [
                {
                    "origin": "pip",
                    "package-name": "buildstream-plugins-community",
                    "sources": ["anitya"],
                }
            ],
        },
        str(project / "project.conf"),
    )
    _yaml.roundtrip_dump(
        {
            "kind": "import",
            "sources": [source_config],
        },
        str(elements / "example.bst"),
    )

    result = cli.run(
        project=str(project), args=["source", "track", "example.bst"]
    )
    result.assert_success()

    result = cli.run(
        project=str(project),
        args=[
            "source",
            "checkout",
            "--directory",
            str(checkout),
            "example.bst",
        ],
    )
    result.assert_success()

    element = _yaml.roundtrip_load(str(elements / "example.bst"))
    assert element["sources"][0]["ref"] == expected_ref
    assert (checkout / "example" / "README").read_text(
        encoding="utf-8"
    ) == "new release"
    assert not (checkout / "example" / "bad-link").exists()


@pytest.mark.parametrize(
    "version,url,expected",
    [
        pytest.param(
            "1.2.3",
            "https://example.test/{major}/{minor}/file-{version}.tar.xz",
            "https://example.test/1/2/file-1.2.3.tar.xz",
            id="semantic-components",
        ),
        pytest.param(
            "2026.08",
            "https://example.test/{version}/file-{version}.tar.xz",
            "https://example.test/2026.08/file-2026.08.tar.xz",
            id="calendar-version",
        ),
        pytest.param(
            "v2.0.0",
            "https://example.test/{version}/file-{version}.tar.xz",
            "https://example.test/v2.0.0/file-v2.0.0.tar.xz",
            id="version-prefix",
        ),
        pytest.param(
            "qt6-6.8.2",
            "https://example.test/{prefix}/{major}/file-{version}.tar.xz",
            "https://example.test/qt6-/6/file-qt6-6.8.2.tar.xz",
            id="prefix-containing-digit",
        ),
        pytest.param(
            "1.2beta",
            "https://example.test/{major}/{minor}/{prerelease}/file-{version}.tar.xz",
            "https://example.test/1/2/beta/file-1.2beta.tar.xz",
            id="prerelease",
        ),
        pytest.param(
            "1.2.3-rc1+linux",
            "https://example.test/{prerelease}/{metadata}/file-{version}.tar.xz",
            "https://example.test/rc1/linux/file-1.2.3-rc1+linux.tar.xz",
            id="semantic-prerelease-metadata",
        ),
    ],
)
def test_render_url(version, url, expected):
    assert AnityaSource._render_url(url, version) == expected


# Real version strings returned by release-monitoring.org. These deliberately
# cover more than the semantic version scheme supported by Anitya.
ANITYA_VERSION_SAMPLES = [
    "Demo01",
    "r11863",
    "b2.10",
    "0.0.25b",
    "2.6-rc4",
    "3.0.0.dev3",
    "0.6-beta1",
    "0.15.0.1",
    "1",
    "1.0a2",
    "0.2.0.post1",
    "0.1.0.dev",
    "2025.1.1",
]


def test_render_versions_returned_by_anitya():
    for version in ANITYA_VERSION_SAMPLES:
        assert (
            AnityaSource._render_url(
                "https://example.test/{version}/archive.tar.xz", version
            )
            == f"https://example.test/{version}/archive.tar.xz"
        )


@pytest.mark.parametrize(
    "version,expected",
    [
        ("r11863", {"prefix": "r", "major": "11863"}),
        ("b2.10", {"prefix": "b", "major": "2", "minor": "10"}),
        ("0.0.25b", {"patch": "25", "prerelease": "b"}),
        ("2.6-rc4", {"minor": "6", "prerelease": "rc4"}),
        ("3.0.0.dev3", {"patch": "0", "prerelease": "dev3"}),
    ],
)
def test_parse_versions_returned_by_anitya(version, expected):
    parts = AnityaSource._version_parts(version)
    assert parts.items() >= expected.items()


def test_unset_project_id_builds_without_tracking(cli, tmp_path):
    project = tmp_path / "project"
    elements = project / "elements"
    source = tmp_path / "source"
    checkout = tmp_path / "checkout"

    elements.mkdir(parents=True)
    source.mkdir()
    (source / "README").write_text("pinned release", encoding="utf-8")

    repo = Anitya(str(tmp_path), "upstream")
    pinned_ref = repo.create(source)

    # Advertise a newer stable release upstream. If tracking consulted
    # Anitya it would move the ref to this version (whose archive does not
    # exist, so tracking would also fail).
    versions_index = os.path.join(
        repo.repo, "api", "v2", "versions", "index.html"
    )
    with open(versions_index, "w", encoding="utf-8") as versions_file:
        json.dump({"stable_versions": ["3.0.0"]}, versions_file)

    source_config = repo.source_config(ref=pinned_ref)
    del source_config["project-id"]

    _yaml.roundtrip_dump(
        {
            "name": "anitya-test",
            "min-version": "2.0",
            "element-path": "elements",
            "plugins": [
                {
                    "origin": "pip",
                    "package-name": "buildstream-plugins-community",
                    "sources": ["anitya"],
                }
            ],
        },
        str(project / "project.conf"),
    )
    _yaml.roundtrip_dump(
        {
            "kind": "import",
            "sources": [source_config],
        },
        str(elements / "example.bst"),
    )

    result = cli.run(
        project=str(project), args=["source", "track", "example.bst"]
    )
    result.assert_success()

    element = _yaml.roundtrip_load(str(elements / "example.bst"))
    assert element["sources"][0]["ref"] == pinned_ref

    result = cli.run(project=str(project), args=["build", "example.bst"])
    result.assert_success()

    result = cli.run(
        project=str(project),
        args=[
            "artifact",
            "checkout",
            "--directory",
            str(checkout),
            "example.bst",
        ],
    )
    result.assert_success()

    assert (checkout / "README").read_text(
        encoding="utf-8"
    ) == "pinned release"
