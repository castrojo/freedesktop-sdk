# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

description: "Build backend for CMake based projects"

build-depends:
- public-stacks/buildsystem-python-hatchling.bst
- components/python3-hatch-vcs.bst

runtime-depends:
- components/python3-packaging.bst
- components/python3-pathspec.bst

variables:
  strip-binaries: ''

sources:
- kind: git_repo
  url: github:scikit-build/scikit-build-core
  track: v*
  ref: v1.2.0-0-gdb8f7ace1b57c16a678af8552a59f7a451dfe9f5
  provenance:
    homepage: https://scikit-build-core.readthedocs.io/en/latest/
    issue-tracker: https://github.com/scikit-build/scikit-build-core/issues
