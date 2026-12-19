# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: autotools

build-depends:
- public-stacks/buildsystem-autotools.bst
- public-stacks/buildsystem-python-setuptools.bst

depends:
- public-stacks/runtime-minimal.bst
- components/cracklib.bst
- components/linux-pam-base.bst

variables:
  # Python package built as part of project does not support
  # build-dir
  build-dir: ''
  conf-local: >-
    --with-python-binary=python3
    --with-securedir=%{libdir}/security

sources:
- kind: git_repo
  url: github:libpwquality/libpwquality.git
  track: libpwquality-*
  ref: libpwquality-1.5.0-0-gf4ba75ed64b48aac90828eaf0fa605e1eb38e026
- kind: patch
  path: patches/pwquality/setuptools80.patch
