# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: autotools

build-depends:
- public-stacks/buildsystem-autotools.bst

depends:
- components/cups.bst
- components/expat.bst
- components/freetype.bst
- components/jpeg.bst
- components/lcms.bst
- components/libpaper.bst
- components/libpng.bst
- components/libtiff.bst
- components/openjpeg.bst
- components/xorg-lib-xt.bst

variables:
  # Note thate zlib-ng does not seem to be compatible with ghostpdl.
  # Allocation does not use multiples of the size of CPU registers
  # used by zlib-ng optimizations.
  conf-local: >-
    --with-drivers=ALL
    --with-system-libtiff=yes
    --with-local-zlib=yes

config:
  configure-commands:
    (<):
    - rm -r expat jpeg libpng openjpeg

sources:
- kind: git_repo
  url: github:ArtifexSoftware/ghostpdl.git
  track: ghostpdl-*
  exclude:
  - '*rc*'
  - '*test*'
  ref: ghostpdl-10.08.1-0-gac1cf68d3272ab9355959f054668920ec89a3418
