# SPDX-FileCopyrightText: 2026 Neill Whillans <neill.whillans@codethink.co.uk>
# SPDX-License-Identifier: LGPL-2.1-or-later

# Pylint doesn't play well with fixtures and dependency injection from pytest
# pylint: disable=redefined-outer-name

from pathlib import Path
import os
import pytest

from buildstream._testing import generate_project
from buildstream._testing import cli  # pylint: disable=unused-import
from tests.testutils.http_server import SimpleHttpServer

# Use data files from npm source tests
DATA_DIR = os.path.join(
    os.path.dirname(os.path.realpath(__file__)),
    "npm",
)


@pytest.fixture
def registry_server(datafiles):
    registry_dir = Path(datafiles) / "registry_files"
    server = SimpleHttpServer()
    server.allow_anonymous(str(registry_dir))
    server.start()
    try:
        yield server.base_url().rstrip("/") + "/"
    finally:
        server.stop()


def generate_project_with_pnpm(project, registry_server=None, config={}):
    config["min-version"] = "2.0"
    config["element-path"] = "elements"
    config["plugins"] = [
        {
            "origin": "pip",
            "package-name": "buildstream-plugins-community",
            "sources": ["pnpm"],
        }
    ]
    config["aliases"] = {
        "npmjs": "https://registry.npmjs.org",
        "pypi": "https://files.pythonhosted.org/packages/",
        "mock_registry": registry_server,
    }
    generate_project(project, config=config)


@pytest.mark.datafiles(DATA_DIR)
def test_missing_previous_source(cli, datafiles, registry_server):
    """
    Test of missing previous source, required by plugin.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, registry_server, config={})
    result = cli.run(
        project=project, args=["source", "track", "no_previous_source.bst"]
    )
    assert "requires access to previous sources" in result.exception.args[0]


@pytest.mark.datafiles(DATA_DIR)
def test_missing_lockfile_previous_source(cli, datafiles, registry_server):
    """
    Test of missing package lockfile in previous source.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, registry_server, config={})
    result = cli.run(
        project=project, args=["source", "track", "wrong_previous_source.bst"]
    )
    assert (
        "FAILURE Failed to find the package lockfile at: pnpm-lock.yaml"
        in result.stderr
    )


@pytest.mark.datafiles(DATA_DIR)
def test_missing_packages_pnpm_lockfile(cli, datafiles):
    """
    Test of missing packages dictionary in pnpm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, config={})
    result = cli.run(
        project=project,
        args=["source", "track", "bad_pnpm_previous_source.bst"],
    )
    assert "No package dependencies in lockfile" in result.stderr


@pytest.mark.datafiles(DATA_DIR)
def test_pnpm_track(cli, datafiles, registry_server):
    """
    Test of source tracking using good pnpm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, registry_server, config={})
    result = cli.run(
        project=project,
        args=["source", "track", "good_pnpm_previous_source.bst"],
    )
    result.assert_success()

    element_path = project / "elements/good_pnpm_previous_source.bst"
    element_text = element_path.read_text()
    assert "sha:" in element_text


@pytest.mark.datafiles(DATA_DIR)
def test_pnpm_fetch(cli, datafiles):
    """
    Test of source fetching using good pnpm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, config={})
    result = cli.run(
        project=project,
        args=["source", "fetch", "good_pnpm_previous_source.bst"],
    )
    result.assert_success()


@pytest.mark.datafiles(DATA_DIR)
def test_bad_integrity(cli, datafiles, registry_server):
    """
    Test of handling incorrect integrity value in package lockfile.
    """
    project = Path(datafiles)

    generate_project_with_pnpm(project, registry_server, config={})
    result = cli.run(
        project=project,
        args=["source", "track", "bad_integrity.bst"],
    )
    assert ", of file is incorrect" in result.stderr


@pytest.mark.datafiles(DATA_DIR)
def test_pnpm_stage(cli, datafiles, registry_server):
    """
    Test of element source staging and build for pnpm lockfile.
    """
    project = Path(datafiles)
    generate_project_with_pnpm(project, registry_server, config={})

    result = cli.run(
        project=project,
        args=["source", "track", "build_pnpm.bst"],
    )
    result.assert_success()

    result = cli.run(
        project=project,
        args=["build", "build_pnpm.bst"],
    )
    result.assert_success()

    checkout = Path(cli.directory) / "checkout"
    result = cli.run(
        project=project,
        args=[
            "artifact",
            "checkout",
            "build_pnpm.bst",
            "--directory",
            str(checkout),
        ],
    )
    result.assert_success()

    assert (checkout / "vendored_packages/@actions/core-1.11.1.tgz").exists()
