kind: kbuild
description: |
  BusyBox.

sources:
- kind: git_repo
  url: github:vda-linux/busybox_mirror.git
  track: refs/tags/1_*
  ref: 1_38_0-0-gfc71374dfccd46448c62947269a35f1420d7ee28

build-depends:
- public-stacks/buildsystem-make.bst
- components/perl-pod-parser.bst

depends:
- public-stacks/runtime-minimal.bst
