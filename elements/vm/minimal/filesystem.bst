kind: compose
description: |
  Here the element dependencies are composed into a single filesystem.
  The integration commands are run and
  docs, debug and development files that are not needed in the final filesystem
  are excluded at this point.

build-depends:
- vm/minimal/deps.bst
- vm/minimal/manifest.bst

config:
  exclude:
  - debug
  - devel
  - doc
