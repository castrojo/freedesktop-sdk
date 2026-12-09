# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: stack

(?):
- target_arch == "riscv64":
    depends:
    - vm/minimal-gnu/qemu-firmware-riscv64.bst
- target_arch in ["x86_64", "aarch64"]:
    depends:
    - vm/minimal-gnu/qemu-firmware-u-boot.bst
