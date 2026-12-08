kind: script

description: |
  Prepares a sysroot directory along with a vars.txt structured for a systemd-confext + systemd-repart image layout

  Produces:
  - a sysroot with embedded EFI/UKI and /etc config
    - `/usr/share/factory/efi` with the EFI/UKI
    - `/usr/share/confexts/%{image-name}-base-config/`: The `/etc` dir packaged as a system configuration extension.
    - `/usr/lib/tmpfiles.d/extensions.conf` and `%{image-name}-initial-usr.conf`:
         Rules to create /var/lib/extensions
         and restore file ownership (recorded with fakecap and save-perms.py)
  - `/vars.txt` with image metadata

build-depends:
- vm/save-perms.bst
- components/fakecap.bst
- components/jq.bst
- vm/deploy-tools.bst
- vm/minimal/initial-scripts.bst
- filename: vm/minimal/filesystem.bst
  config:
    location: '/sysroot'

variables:
  sysroot-seed: df2427db-01ec-4c99-96b1-be3edb3cd9f6
  install-root: '/sysroot'

environment:
  LD_PRELOAD: /usr/libexec/fakecap/fakecap.so
  FAKECAP_DB: /fakecap

environment-nocache:
- EROFS_WORKERS

config:
  commands:
  - mkdir /fakecap
  - |
    prepare-image.sh \
       --sysroot /sysroot \
       --initscripts /etc/fdsdk/initial_scripts \
       --seed "%{sysroot-seed}" \
       --noroot --noboot >'%{install-root}/vars.txt'
  - |
    mv -T /sysroot/efi /sysroot/usr/share/factory/efi

  - |
    mkdir -p /sysroot/usr/lib/confexts/%{image-name}-base-config
    mv -T /sysroot/etc /sysroot/usr/lib/confexts/%{image-name}-base-config/etc
    mkdir -p /sysroot/usr/lib/confexts/%{image-name}-base-config/etc/extension-release.d
    cat <<EOF >/sysroot/usr/lib/confexts/%{image-name}-base-config/etc/extension-release.d/extension-release.%{image-name}-base-config
    ID="%{image-id}"
    CONFEXT_LEVEL="%{image-version}"
    EOF

  - |
    cat >/sysroot/usr/lib/tmpfiles.d/extensions.conf<<EOF
    d /var/lib/extensions
    EOF

  - mkdir -p /sysroot/usr/lib/tmpfiles.d/
  - save-perms.py /sysroot /sysroot/usr/lib/tmpfiles.d/freedesktopos-initial-usr.conf /usr /etc
