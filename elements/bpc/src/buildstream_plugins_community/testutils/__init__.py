from buildstream._testing import register_repo_kind

from .repo import Anitya, GitRepo, GitTag, OSTree, Zip

# TODO: can we get this from somewhere? pkg_resources?
package_name = "buildstream_plugins_community"


def register_sources():
    register_repo_kind("anitya", Anitya, package_name)
    register_repo_kind("ostree", OSTree, package_name)
    register_repo_kind("git_repo", GitRepo, package_name)
    register_repo_kind("git_tag", GitTag, package_name)
    register_repo_kind("zip", Zip, package_name)
