# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: script

build-depends:
- components/fakecap.bst
- filename: vm/boot/efi.bst
  config:
    location: '/sysroot/efi'

- vm/deploy-tools.bst
- filename: vm/minimal/filesystem.bst
  config:
    location: '/sysroot'
- vm/minimal/initial-scripts.bst
- vm/prepare-image.bst

environment:
  E2FSPROGS_FAKE_TIME: '%{source-date-epoch}'
  LD_PRELOAD: /usr/libexec/fakecap/fakecap.so
  FAKECAP_DB: /fakecap

variables:
  uuidnamespace: df2427db-01ec-4c99-96b1-be3edb3cd9f6
  build-root: /repart

config:
  commands:
  - mkdir -p /fakecap /tmp /var/tmp
  - mkdir -p "%{build-root}/repart.d"
  - |
    prepare-image.sh \
       --sysroot /sysroot \
       --seed "%{uuidnamespace}" \
       --rootpasswd "root" > "%{build-root}/vars"

  - |
    . "%{build-root}/vars"
    efi_part_uuid="$(uuidgen -s --namespace "%{uuidnamespace}" --name partition-efi)"
    root_part_uuid="$(uuidgen -s --namespace "%{uuidnamespace}" --name partition-root)"

    # Calculate sizes with ~5% and ~10% headroom (rounded up to MiB)
    efi_kb=$(du -sk /sysroot/efi | cut -f1)
    efi_mb=$(( (efi_kb * 105 / 100 / 1024) + 2 ))

    total_kb=$(du -sk /sysroot | cut -f1)
    root_kb=$(( total_kb - efi_kb ))
    root_mb=$(( (root_kb * 110 / 100 / 1024) + 16 ))

    cat > "%{build-root}/repart.d/10-efi.conf" <<EOF
    [Partition]
    Type=esp
    Label=EFI
    UUID=${efi_part_uuid}
    Format=vfat
    CopyFiles=/efi:/
    SizeMinBytes=${efi_mb}M
    SizeMaxBytes=${efi_mb}M
    EOF

    cat > "%{build-root}/repart.d/20-root.conf" <<EOF
    [Partition]
    Type=root
    Label=root
    UUID=${root_part_uuid}
    Format=ext4
    CopyFiles=/:/
    ExcludeFiles=/efi
    SizeMinBytes=${root_mb}M
    SizeMaxBytes=${root_mb}M
    EOF

  - |
    find /sysroot -type f -exec du -B1 {} '+' | sort -n > "%{install-root}/file_sizes_B.tsv"
    du -B1 /sysroot | sort -n > "%{install-root}/dir_sizes_B.tsv"

  - du -h --max-depth=3 /sysroot | grep '^[^0]' | sort -rh
  - |
    . "%{build-root}/vars"
    hash_seed="$(uuidgen -s --namespace "%{uuidnamespace}" --name hash-seed)"

    export SYSTEMD_REPART_MKFS_OPTIONS_VFAT="--invariant -F32 -i${id_efi} -n EFI"
    export SYSTEMD_REPART_MKFS_OPTIONS_EXT4="-U ${uuid_root} -E hash_seed=${hash_seed}"

    systemd-repart \
      --definitions="%{build-root}/repart.d" \
      --empty=create \
      --size=auto \
      --dry-run=no \
      --offline=yes \
      --seed="%{uuidnamespace}" \
      --root=/sysroot \
      "%{install-root}/disk.img"
  - du -BM "%{install-root}/disk.img"

