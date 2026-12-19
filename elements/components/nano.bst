# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: autotools
description: GNU nano

build-depends:
- public-stacks/buildsystem-autotools.bst
- components/groff.bst
- components/texinfo.bst

depends:
- public-stacks/runtime-minimal.bst
- bootstrap/ncurses.bst
- components/file.bst

config:
  build-commands:
    (>):
    # Uncomment include for syntax highlighting in template nanorc
    - |
      sed -i 's,^# \(include .*/[*][.]nanorc\)$,\1,' '%{build-dir}/doc/sample.nanorc'

  install-commands:
    (>):
    - install -Dm644 '%{build-dir}/doc/sample.nanorc' '%{install-root}/etc/nanorc'
    - rm "%{install-root}/usr/share/info/dir"

sources:
- kind: git_repo
  url: savannah:nano.git
  track: v*
  ref: v9.4-0-g4998d2b821667b38e5ae705649a2d9fa226e741d
- kind: git_repo
  url: savannah:gnulib.git
  directory: gnulib
  ref: v0.1-2785-gc01635497d830f181a2607279135b3fff041b936
