# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

build-depends:
- public-stacks/buildsystem-python-setuptools.bst

depends:
- components/python3.bst

variables:
# https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/issues/1913
  (?):
  - target_arch == "aarch64":
      local_flags: -mbranch-protection=none

sources:
# requires pypi tarball specifically
- kind: pypi
  name: protobuf
  exclude:
  - '*rc*'
  ref:
    sha256sum: 31850dc4fd9169be656bcf8f02821cf58f952e50470e5d528490e07d0cdf6019
    suffix: 09/7c/fce343fae4aba7b09f027d29c98eb005dc464f7ba12eb3b6b43187c3a178/protobuf-7.37.1.tar.gz
