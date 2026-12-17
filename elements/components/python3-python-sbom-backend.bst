# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-hatchling.bst
- components/python3-uv-build.bst

depends:
- components/python3.bst

variables:
  strip-binaries: ''
  command-subdir: "python-sbom-backend"

sources:
- kind: git_repo
  url: github:tox-dev/python-sbom
  track: 'python-sbom-backend/*.*.*'
  ref: python-sbom-backend/0.1.1-0-g0d37516bd032987815751f7bab53646cdafd5873
