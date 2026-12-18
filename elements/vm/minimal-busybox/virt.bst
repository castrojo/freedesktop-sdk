# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: script
description: |
  Minimal rootfs based on `public-stacks/runtime-busybox.bst`.

  This is a root filesystem configured for loading into QEMU as a
  virtual filesystem device. (This means there is no bootloader in
  the image, QEMU loads and boots a kernel binary directly).

build-depends:
- components/fakecap.bst
- filename: vm/minimal-busybox/filesystem.bst
  config:
    location: '/sysroot'

- vm/minimal-busybox/initial-scripts.bst
- vm/prepare-image.bst

environment:
  LD_PRELOAD: /usr/libexec/fakecap/fakecap.so
  FAKECAP_DB: /fakecap

variables:
  uuidnamespace: df2427db-01ec-4c99-96b1-be3edb3cd9f6
  install-root: /sysroot

config:

  commands:
  - |
    mkdir -p /fakecap
    mkdir -p /tmp
    prepare-image.sh --rootpasswd root --seed "%{uuidnamespace}" \
                     --sysroot /sysroot \
                     --noboot \
                     --rootfstype 9p \
                     --rootsource virtfs \
                     >/tmp/vars
