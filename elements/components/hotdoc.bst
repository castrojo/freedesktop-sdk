# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-cmake.bst
- public-stacks/buildsystem-python-setuptools.bst
- components/flex.bst
- components/make.bst
- components/pkg-config.bst

depends:
- components/glib.bst
- components/json-glib.bst
- components/libxml2.bst
- components/llvm.bst
- components/python3-setuptools.bst
- components/python3.bst

runtime-depends:
- components/python3-appdirs.bst
- components/python3-backports-entrypoints-selectable.bst
- components/python3-dbus-deviation.bst
- components/python3-faust-cchardet.bst
- components/python3-lxml.bst
- components/python3-networkx.bst
- components/python3-pkgconfig.bst
- components/python3-pyyaml.bst
- components/python3-schema.bst
- components/python3-toposort.bst
- components/python3-wheezy-template.bst

environment:
  HOTDOC_BUILD_C_EXTENSION: enabled

public:
  bst:
    integration-commands:
    - |
      hotdoc --version

sources:
# Building with source from github requires npm
- kind: pypi
  name: hotdoc
  ref:
    sha256sum: 5c752cc34f88838038a20efda781ea30b1d6ee80ef0cabab8b1e666ed519f784
    suffix: 36/73/36ee7626dc5c10cf644660203d08f03a35d2c4c103e461b142abf4fd5781/hotdoc-0.18.4.tar.gz
- kind: patch
  path: patches/hotdoc/cmark-min-cmake.patch
- kind: patch
  path: patches/hotdoc/c_comment_scanner-fix-function-prototypes.patch
