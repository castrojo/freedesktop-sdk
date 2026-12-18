# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-hatchling.bst
- components/python3-hatch-fancy-pypi-readme.bst

depends:
- components/python3-installer.bst
- components/python3-packageurl.bst
- components/python3-zipremove.bst
- components/python3.bst

variables:
  strip-binaries: ''

sources:
- kind: git_repo
  url: github:tox-dev/python-sbom
  track: '*.*.*'
  ref: 0.7.0-0-gada45619b2ee5cdcbc49cd3804e6b8a98935aa32
