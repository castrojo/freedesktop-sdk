# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: autotools

build-depends:
- public-stacks/buildsystem-autotools.bst
- components/_private/git-minimal.bst
- components/gperf.bst
- components/python3.bst

depends:
- public-stacks/runtime-minimal.bst
- components/json-c.bst
- components/libcap.bst
- components/libseccomp.bst
- components/systemd-libs.bst

variables:
  (?):
  - target_arch == "riscv64":
      # incredibly racy on riscv64
      notparallel: True

sources:
- kind: git_repo
  url: github:containers/crun.git
  track: '*.*'
  ref: 1.32-0-gc5854df6fcc308c181a2381db570f953935132c3
- kind: git_module
  path: libocispec
  url: github:containers/libocispec.git
  ref: 2bc7dbb12353ee7b052e47b35c70d5049ee6e60c
- kind: git_module
  path: runtime-spec
  url: github:opencontainers/runtime-spec.git
  directory: libocispec
  ref: f6cd17e3a5f563c2d29f6a0daef013ce5c4d9c46
- kind: git_module
  path: image-spec
  url: github:opencontainers/image-spec.git
  directory: libocispec
  ref: 4feed4a6674e59d301b9294f187ac46acb2de99f
