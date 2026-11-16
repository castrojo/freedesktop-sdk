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
@pytest.mark.xfail(
    HAVE_SANDBOX == "buildbox", reason="Not working with BuildBox"
)
# Not stricked xfail as only fails in CI
def test_collect_integration(cli, datafiles):
    project = str(datafiles)
    checkout = os.path.join(project, "checkout")
    element_name = "collect_integration/collect.bst"

    result = cli.run(project=project, args=["build", element_name])
    result.assert_success()

    result = cli.run(
        project=project,
        args=["artifact", "checkout", "--directory", checkout, element_name],
    )
    result.assert_success()

    assert_contains(checkout, ["/script.sh"])

    with open(os.path.join(checkout, "script.sh"), "r", encoding="utf-8") as f:
        artifact = f.readlines()
    expected = [
        "#!/bin/sh\n",
        "set -e\n",
        "\n",
        "# integration commands from collect_integration/dep1.bst\n",
        "foo 1\n",
        "\n",
        "bar\n",
        "\n",
        "# integration commands from collect_integration/dep2.bst\n",
        "baz\n",
        "\n",
        "quuz\n",
        "\n",
    ]
    assert artifact == expected
