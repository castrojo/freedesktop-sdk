# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: manual

description: |
  This element should be consumed through ovmf-maybe.bst
  as this is specific to select arches. Certain variables are set to
  a stub value to enable tracking

build-depends:
- public-stacks/runtime-minimal.bst
- public-stacks/buildsystem-make.bst
- components/acpica-tools.bst
- components/python3.bst
- components/nasm.bst
- components/sed.bst
# Uses libuuid only
- components/util-linux-libs.bst

environment:
  JOBS: "%{max-jobs}"

environment-nocache:
- JOBS

variables:
  notparallel: True

  arch-args: "none"
  arch-opts: "none"
  platform: "none"
  build-dir: "none"
  shell: "none"

  build-args: >-
    -n "${JOBS}"
    --buildtarget=RELEASE
    --tagname=GCC
    --platform='%{platform}'
    %{arch-args}
    %{opts}

  opts: >-
    -D TPM1_ENABLE
    -D TPM2_ENABLE
    -D TPM2_CONFIG_ENABLE
    -D SECURE_BOOT_ENABLE
    %{arch-opts}

  code: '%{build-dir}/FV/OVMF_CODE.fd'
  vars: '%{build-dir}/FV/OVMF_VARS.fd'

  (?):
  - target_arch == "x86_64":
      arch-args: >-
        --arch=IA32
        --arch=X64
      arch-opts: >-
        -D SMM_REQUIRE
      platform: OvmfPkg/OvmfPkgIa32X64.dsc
      build-dir: Build/Ovmf3264/RELEASE_GCC
      shell: '%{build-dir}/X64/Shell.efi'

  - target_arch == "aarch64":
      arch-args: >-
        --arch=AARCH64
      arch-opts: ''
      platform: ArmVirtPkg/ArmVirtQemu.dsc
      build-dir: Build/ArmVirtQemu-AArch64/RELEASE_GCC
      code: '%{build-dir}/FV/QEMU_EFI.fd'
      vars: '%{build-dir}/FV/QEMU_VARS.fd'
      shell: '%{build-dir}/AARCH64/Shell.efi'

config:
  build-commands:
  - |
    if [ "%{platform}" == "none" ]; then
      echo "Unsupported arch, use ovmf-maybe"
      exit 1
    fi

  - |
    rm -rfv "%{build-root}/%{build-dir}"
    mkdir -p "%{build-root}/%{build-dir}"
    cp -vf StackCookieValues*.json "%{build-root}/%{build-dir}"

  - |
    . ./edksetup.sh
    make -C BaseTools/Source/C -j${JOBS}
    build %{build-args}

  install-commands:
  - |
    if [ "%{target_arch}" = "aarch64" ]; then
       truncate --size=64M '%{code}' '%{vars}'
    fi

  - |
    install -Dm644 -t "%{install-root}%{datadir}/ovmf" '%{code}' '%{vars}' '%{shell}'

  - |
    %{install-extra}

sources:
- kind: git_repo
  url: github:tianocore/edk2.git
  track: edk2-stable*
  ref: edk2-stable202611-0-g556dcfb466e9f05affeaff881d738807f8156d3c
- kind: git_module
  path: CryptoPkg/Library/OpensslLib/openssl
  url: github:openssl/openssl.git
  ref: 8cf17aaeb4599f8af87fefd810b5b5fee90fe69e
- kind: git_module
  path: CryptoPkg/Library/MbedTlsLib/mbedtls
  url: github:Mbed-TLS/mbedtls.git
  ref: 0bebf8b8c7f07abe3571ded48a11aa907a1ffb20
- kind: git_module
  path: SecurityPkg/DeviceSecurity/SpdmLib/libspdm
  url: github:DMTF/libspdm.git
  ref: f55cf6d48ec69b4ac60a63903e9c6a2cb0fd155d
- kind: git_module
  path: UnitTestFrameworkPkg/Library/CmockaLib/cmocka
  url: github:tianocore/edk2-cmocka.git
  ref: 1cc9cde3448cdd2e000886a26acf1caac2db7cf1
- kind: git_module
  path: MdeModulePkg/Universal/RegularExpressionDxe/oniguruma
  url: github:kkos/oniguruma.git
  ref: 4ef89209a239c1aea328cf13c05a2807e5c146d1
- kind: git_module
  path: MdeModulePkg/Library/BrotliCustomDecompressLib/brotli
  url: github:google/brotli.git
  ref: db24a98aed38a16de78cc05ca15cdd8dc2a0d92d
- kind: git_module
  path: BaseTools/Source/C/BrotliCompress/brotli
  url: github:google/brotli.git
  ref: db24a98aed38a16de78cc05ca15cdd8dc2a0d92d
- kind: git_module
  path: RedfishPkg/Library/JsonLib/jansson
  url: github:akheron/jansson.git
  ref: e9ebfa7e77a6bee77df44e096b100e7131044059
- kind: git_module
  path: UnitTestFrameworkPkg/Library/GoogleTestLib/googletest
  url: github:google/googletest.git
  ref: 86add13493e5c881d7e4ba77fb91c1f57752b3a4
- kind: git_module
  path: UnitTestFrameworkPkg/Library/SubhookLib/subhook
  url: github:tianocore/edk2-subhook.git
  ref: 83d4e1ebef3588fae48b69a7352cc21801cb70bc
- kind: git_module
  path: MdePkg/Library/BaseFdtLib/libfdt
  url: github:devicetree-org/pylibfdt.git
  ref: f48b96548e2d8baef79ae2d5a2a2f8de3382260f
- kind: git_module
  path: MdePkg/Library/MipiSysTLib/mipisyst
  url: github:MIPI-Alliance/public-mipi-sys-t.git
  ref: 370b5944c046bab043dd8b133727b2135af7747a
- kind: git_module
  path: MdePkg/Library/ArmTransferListLib/libtl
  url: github:TF-Shared/transfer-list-library.git
  ref: cc54d78fec7de17fac2ec892ca958d386e14b0d2
- kind: local
  path: files/ovmf
