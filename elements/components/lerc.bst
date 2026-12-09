# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: cmake

build-depends:
- public-stacks/buildsystem-cmake.bst

depends:
- public-stacks/runtime-minimal.bst

public:
  bst:
    split-rules:
      devel:
        (>):
        - '%{libdir}/libLerc.so'

sources:
- kind: git_repo
  url: github:Esri/lerc.git
  track: v*
  ref: v4.3.1-0-g41fcb1e42c45a57316f532b9dd775454966d5e6f
