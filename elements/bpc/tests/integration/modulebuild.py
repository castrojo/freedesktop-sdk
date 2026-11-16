import os

import pytest
from buildstream._testing._utils.site import HAVE_SANDBOX
from buildstream._testing.integration import (
    assert_contains,
    integration_cache,  # noqa: F401
)
from buildstream._testing.runcli import cli_integration as cli  # noqa: F401

# ruff: noqa: F811 (Ruff struggles with pytest fixtures)

pytestmark = pytest.mark.integration


DATA_DIR = os.path.join(os.path.dirname(os.path.realpath(__file__)), "project")


@pytest.mark.datafiles(DATA_DIR)
@pytest.mark.skipif(
    not HAVE_SANDBOX, reason="Only available with a functioning sandbox"
)
def test_modulebuild_build(cli, datafiles):
    project = str(datafiles)
    checkout = os.path.join(cli.directory, "checkout")
    element_name = "modulebuild/modulebuildhello.bst"

    result = cli.run(project=project, args=["build", element_name])
    assert result.exit_code == 0

    result = cli.run(
        project=project,
        args=["artifact", "checkout", element_name, "--directory", checkout],
    )
    assert result.exit_code == 0

    assert_contains(checkout, ["/usr", "/usr/bin", "/usr/bin/hello"])


@pytest.mark.datafiles(DATA_DIR)
@pytest.mark.skipif(
    not HAVE_SANDBOX, reason="Only available with a functioning sandbox"
)
def test_modulebuild_run(cli, datafiles):
    project = str(datafiles)
    element_name = "modulebuild/modulebuildhello.bst"

    result = cli.run(project=project, args=["build", element_name])
    assert result.exit_code == 0

    result = cli.run(
        project=project, args=["shell", element_name, "/usr/bin/hello"]
    )
    assert result.exit_code == 0

    assert result.output == """Hello World!"""
