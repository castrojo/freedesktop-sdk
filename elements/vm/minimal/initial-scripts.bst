# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: collect_initial_scripts

description: |
  This element collects all the setup or bootime scripts
  into a single target directory,
  from all the elements that will eventually go into the filesystem.

build-depends:
- vm/minimal/deps.bst

config:
  path: /etc/fdsdk/initial_scripts
