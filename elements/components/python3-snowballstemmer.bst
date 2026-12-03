# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-setuptools.bst

depends:
- components/python3.bst

sources:
- kind: pypi
  name: snowballstemmer
  ref:
    sha256sum: 9fb598dd17dafe7b3679605b40aa54452dc5fad2fb67c860fffef05f67867fe7
    suffix: d3/f5/04e7d0d3e5a8c4cb340e79379b84660ef9e68d080d786e56bbfe8a4a9eac/snowballstemmer-3.2.1.tar.gz
