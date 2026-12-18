# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: kbuild
description: |
  BusyBox, a minimal UNIX shell and utilities.

  This element provides an alternative userland to the default GNU userland,
  for use in size-optimized systems.

  See `public-stacks/runtime-busybox.bst` for more information.

sources:
- kind: git_repo
  url: github:vda-linux/busybox_mirror.git
  track: refs/tags/1_*
  ref: 1_38_0-0-gfc71374dfccd46448c62947269a35f1420d7ee28
- kind: local
  path: files/busybox/config/merge_config.sh
- kind: kconfig_fragments
  path: files/busybox/config
  fragments:
    - disable-tc.config
    - usr-merge.config

variables:
  kconfig-merge-config: ./merge_config.sh

build-depends:
- public-stacks/buildsystem-make.bst
- components/perl-pod-parser.bst

depends:
- public-stacks/runtime-minimal.bst

config:
  install-commands:
    (>):
      # In Freedesktop SDK systems, `sbin` is a symlink to `bin`.
      - |
        mv %{install-root}%{prefix}/sbin/* %{install-root}%{prefix}/bin
        rmdir %{install-root}%{prefix}/sbin
      - false
