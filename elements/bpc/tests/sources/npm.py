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


def generate_project_with_npm(project, registry_server=None, config={}):
    config["min-version"] = "2.0"
    config["element-path"] = "elements"
    config["plugins"] = [
        {
            "origin": "pip",
            "package-name": "buildstream-plugins-community",
            "sources": ["npm"],
        }
    ]
    config["aliases"] = {
        "npmjs": "https://registry.npmjs.org",
        "pypi": "https://files.pythonhosted.org/packages/",
        "mock_registry": registry_server,
    }
    generate_project(project, config=config)


@pytest.mark.datafiles(DATA_DIR)
def test_missing_packages_npm_lockfile(cli, datafiles):
    """
    Test of missing dependencies dictionary in npm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_npm(project, config={})
    result = cli.run(
        project=project,
        args=["source", "track", "bad_npm_previous_source.bst"],
    )
    assert "No package dependencies in lockfile" in result.stderr


@pytest.mark.datafiles(DATA_DIR)
def test_npm_track(cli, datafiles, registry_server):
    """
    Test of source tracking using good npm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_npm(project, registry_server, config={})
    result = cli.run(
        project=project,
        args=["source", "track", "good_npm_previous_source.bst"],
    )
    result.assert_success()

    element_path = project / "elements/good_npm_previous_source.bst"
    element_text = element_path.read_text()
    assert "sha:" in element_text


@pytest.mark.datafiles(DATA_DIR)
def test_npm_fetch(cli, datafiles, registry_server):
    """
    Test of source fetching using good npm style lockfile.
    """
    project = Path(datafiles)
    generate_project_with_npm(project, registry_server, config={})
    result = cli.run(
        project=project,
        args=["source", "fetch", "good_npm_previous_source.bst"],
    )
    result.assert_success()


@pytest.mark.datafiles(DATA_DIR)
def test_npm_stage(cli, datafiles, registry_server):
    """
    Test of element source staging and build for npm lockfile
    """
    project = Path(datafiles)
    generate_project_with_npm(project, registry_server, config={})

    result = cli.run(
        project=project,
        args=["source", "track", "build_npm.bst"],
    )
    result.assert_success()

    result = cli.run(
        project=project,
        args=["build", "build_npm.bst"],
    )
    result.assert_success()

    checkout = Path(cli.directory) / "checkout"
    result = cli.run(
        project=project,
        args=[
            "artifact",
            "checkout",
            "build_npm.bst",
            "--directory",
            str(checkout),
        ],
    )
    result.assert_success()

    assert (checkout / "node_modules/@actions").exists()
