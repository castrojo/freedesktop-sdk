# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-hatchling.bst
- components/python3-setuptools-scm.bst

depends:
- components/python3.bst

variables:
  strip-binaries: ''

sources:
- kind: git_repo
  url: github:urllib3/urllib3.git
  track: '*.*.*'
  exclude:
  - '*a*'
  - '*b*'
  - '*rc*'
  ref: 2.8.1-0-g2cb4be9effbdb919d95b20b7142d71826f5d103b
- kind: patch
  path: patches/python3-urllib3/version.patch
- kind: patch
  path: patches/python3-urllib3/setuptools_scm_version.patch
