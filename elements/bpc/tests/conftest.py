import inspect

import pytest
from buildstream._testing import sourcetests_collection_hook

from buildstream_plugins_community.testutils import register_sources


#################################################
#            Implement pytest option            #
#################################################
def pytest_addoption(parser):
    parser.addoption(
        "--integration",
        action="store_true",
        default=False,
        help="Run integration tests",
    )


def pytest_collection_modifyitems(session, config, items):
    for item in items:
        # Without --integration: skip tests not marked with 'integration'
        if not config.getvalue("integration") and item.get_closest_marker(
            "integration"
        ):
            item.add_marker(pytest.mark.skip("skipping integration test"))

        callspec = getattr(item, "callspec", None)
        # TODO: Remove once BuildStream tests don't assume refs are strings (it's not the case for anitya)
        if (
            callspec
            and callspec.params.get("kind") == "anitya"
            and 'get_str("ref")' in inspect.getsource(item.obj)
        ):
            item.add_marker(
                pytest.mark.skip(
                    "This version of bst assumes refs are strings"
                )
            )

        # TODO: Remove once BuildStream's test_cross_junction test doesn't assume tracking also fetches
        if (
            callspec
            and callspec.params.get("kind") == "git_repo"
            and callspec.params.get("ref_storage") == "project.refs"
            and item.originalname == "test_cross_junction"
            and '"fetch"' not in inspect.getsource(item.obj)
        ):
            item.add_marker(
                pytest.mark.skip(
                    "This version of bst assumes tracking also fetches"
                )
            )


register_sources()


# This hook enables pytest to collect the templated source tests from
# buildstream._testing
def pytest_sessionstart(session):
    sourcetests_collection_hook(session)
