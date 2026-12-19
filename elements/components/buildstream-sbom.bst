# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

kind: pyproject

description: "A tool to produce an SBoM (Software Bill of Materials) describing a BuildStream element and its dependencies."

build-depends:
- public-stacks/buildsystem-python-setuptools.bst
- components/_private/git-minimal.bst
- components/python3-setuptools-scm.bst

depends:
- components/python3.bst

runtime-depends:
- components/askalono.bst
- components/osv-scanner.bst
- components/python3-pyyaml.bst

sources:
- kind: git_repo
  url: gitlab:buildstream/buildstream-sbom.git
  track: '*.*'
  ref: 1.3.1-0-gb2b625283eb4e9c56deec10f30851b5005aa6abb
