kind: collect_manifest
description: |
  Create a manifest of all the dependencies that will be in the filesystem

build-depends:
- vm/minimal/deps.bst

config:
  path: /usr/manifest.json
