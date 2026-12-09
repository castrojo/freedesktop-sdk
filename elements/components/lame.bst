# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: autotools

build-depends:
- public-stacks/buildsystem-autotools.bst

depends:
- public-stacks/runtime-minimal.bst
- components/mpg123.bst

variables:
  conf-local: |
    --enable-dynamic-frontends

config:
  configure-commands:
    (<):
    - |
      autoreconf -ivf -I %{datadir}/gettext/m4

public:
  bst:
    split-rules:
      devel:
        (>):
        - '%{libdir}/libmp3lame.so'

sources:
- kind: anitya
  project-id: 12523
  url: sourceforge:projects/lame/files/lame/{version}/lame-{version}.tar.gz
  ref:
    version: 4.1
    sha256sum: 9e429838b6f7d222c1c8b13aba22adf51a3dbb5e85ef835a1a9dc3d17967bb11
- kind: patch
  path: patches/lame/lame-4.0-pkgconfig-to-get-correct-libs.patch
- kind: patch
  path: patches/lame/svn-r6562.patch
- kind: patch
  path: patches/lame/svn-r6564.patch
