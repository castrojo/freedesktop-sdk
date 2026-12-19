# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-setuptools.bst

depends:
- components/python3-sphinxcontrib-jquery.bst

sources:
- kind: git_repo
  url: github:readthedocs/sphinx_rtd_theme.git
  track: '*.*.*'
  exclude:
  - '*rc*'
  ref: 3.1.1-0-g28badb7a946c2f6b8f8c64ec3df9810a91c48883
