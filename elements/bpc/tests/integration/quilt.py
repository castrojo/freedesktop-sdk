import os
import shutil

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

HAVE_QUILT = shutil.which("quilt")


@pytest.mark.datafiles(DATA_DIR)
@pytest.mark.skipif(
    not HAVE_SANDBOX, reason="Only available with a functioning sandbox"
)
@pytest.mark.skipif(
    not HAVE_QUILT, reason="Only available if `quilt` is installed"
)
def test_quilt_build(cli, datafiles):
    project = str(datafiles)
    checkout = os.path.join(cli.directory, "quilt_checkout")

    result = cli.run(project=project, args=["build", "quilt-build-test.bst"])
    result.assert_success()

    result = cli.run(
        project=project,
        args=[
            "artifact",
            "checkout",
            "--directory",
            checkout,
            "quilt-build-test.bst",
        ],
    )
    result.assert_success()

    assert_contains(
        checkout, ["/patches/series", "/patches/test", "/src/hello.c"]
    )
