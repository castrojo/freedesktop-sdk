# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: script
description: Generate bootc composefs initramfs

build-depends:
- public-stacks/runtime-gnu.bst
- components/bootc.bst
- components/dbus.bst
- components/dracut.bst
- components/findutils.bst
- components/linux.bst
- components/os-release.bst
- components/pkg-config.bst
- components/sed.bst
- components/shadow.bst
- components/systemd.bst
- components/tzdata.bst
- components/util-linux-full.bst

config:
  commands:
  - |
    set -eu

    mkdir -p /tmp /var/tmp

    set -- /usr/lib/modules/*
    test "$#" -eq 1
    test -d "$1"
    kver="${1##*/}"

    test -f "/usr/lib/modules/$kver/vmlinuz"

    depmod -b / "${kver}"

    echo '%{libdir}' >/etc/ld.so.conf

    # Enable bootc's composefs root setup in Dracut.
    mkdir -p /usr/lib/dracut/dracut.conf.d
    cat > /usr/lib/dracut/dracut.conf.d/50-bootc.conf <<'EOF'
    add_dracutmodules+=" bootc "
    EOF

    mkdir -p "/usr/lib/modules/$kver"
    DRACUT_NO_XATTR=1 dracut \
      --force \
      --xz \
      --reproducible \
      --no-hostonly \
      --no-machineid \
      --omit " ostree " \
      --kver "$kver" \
      "/usr/lib/modules/$kver/initramfs.img"

    mkdir -p "%{install-root}/usr/lib/modules/$kver"
    cp "/usr/lib/modules/$kver/vmlinuz" "%{install-root}/usr/lib/modules/$kver/vmlinuz"
    cp "/usr/lib/modules/$kver/initramfs.img" "%{install-root}/usr/lib/modules/$kver/initramfs.img"
