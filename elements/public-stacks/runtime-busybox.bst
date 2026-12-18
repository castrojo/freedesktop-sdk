# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: stack
description: |
  Runtime environment using BusyBox, a size-optimized POSIX shell & utilities.

depends:
- public-stacks/runtime-minimal.bst
- components/busybox.bst
