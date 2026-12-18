# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: compose
description: |
  Minimal OS image based on `public-stacks/runtime-busybox.bst`.

  This element composes artifacts based on split-rules to produce the root
  filesystem.


build-depends:
- vm/minimal-busybox/deps.bst

config:
  exclude:
  - debug
  - devel
  - doc
  - tests
  - shells
  include-orphans: True
  (?):
  - ("locale" not in minimal_vm):
      exclude:
        (>):
        - locale
