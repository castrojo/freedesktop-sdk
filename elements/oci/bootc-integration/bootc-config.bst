# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: manual

depends:
- public-stacks/runtime-gnu.bst
- components/shadow.bst

variables:
  strip-binaries: ''

config:
  install-commands:
  - install -Dm644 -t "%{install-root}%{indep-libdir}/composefs" setup-root-conf.toml
  - install -Dm644 -t "%{install-root}%{indep-libdir}/tmpfiles.d" 10-bootc.conf
  - install -Dm644 -t "%{install-root}/etc/default" useradd
  - "%{install-extra}"

public:
  bst:
    integration-commands:
      # Required for bootc to create the image
    - mkdir /boot
    - mkdir /sysroot

    - rm --verbose --recursive --force /root

      # It doesn't exist but it will get created
      # by the 10-bootc.conf tmpfiles
    - ln -s /var/home /home
    - ln -s /var/roothome /root
    - touch /etc/machine-id

sources:
- kind: local
  path: files/bootc
