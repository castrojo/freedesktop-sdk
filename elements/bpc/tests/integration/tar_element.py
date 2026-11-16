import os
import tarfile

import pytest
from buildstream._testing.integration import (
    assert_contains,
    integration_cache,  # noqa: F401
)
from buildstream._testing.runcli import cli_integration as cli  # noqa: F401

# ruff: noqa: F811 (Ruff struggles with pytest fixtures)

pytestmark = pytest.mark.integration

DATA_DIR = os.path.join(os.path.dirname(os.path.realpath(__file__)), "project")


@pytest.mark.datafiles(DATA_DIR)
def test_tar_build(cli, datafiles):
    project = str(datafiles)
    checkout_dir = os.path.join(cli.directory, "tar_checkout")
    tarpath = os.path.join(checkout_dir, "hello.tar.gz")

    result = cli.run(project=project, args=["build", "tar-test.bst"])
    result.assert_success()

    result = cli.run(
        project=project,
        args=[
            "artifact",
            "checkout",
            "--directory",
            checkout_dir,
            "tar-test.bst",
        ],
    )
    result.assert_success()

    assert_contains(checkout_dir, ["/hello.tar.gz"])

    with tarfile.open(tarpath) as tar_hello:
        contents = tar_hello.getnames()
        assert contents == ["hello.c"]
