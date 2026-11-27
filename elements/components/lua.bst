# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: make

build-depends:
- public-stacks/buildsystem-autotools.bst

depends:
- public-stacks/runtime-minimal.bst

variables:
  local_flags: -fPIC
  make-args: >-
    MYCFLAGS="${CFLAGS}"
    INSTALL_TOP='%{install-root}%{prefix}'
    INSTALL_LIB='%{install-root}%{libdir}'

config:
  build-commands:
    (>):
    - make %{make-args} pc > lua.pc
    - cat lua.pc.in >> lua.pc

  install-commands:
    (>):
    - install -Dm644 -t '%{install-root}%{libdir}/pkgconfig' lua.pc

sources:
- kind: anitya
  project-id: 1847
  url: tar_https:www.lua.org/ftp/lua-{version}.tar.gz
  ref:
    version: 5.5.1
    sha256sum: 1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce
  provenance:
    source-repo: https://github.com/lua/lua.git
- kind: local
  path: files/lua/lua.pc.in
