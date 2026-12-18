# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

"""
Build element plugin for Kbuild, the Linux Kernel build system.

Kbuild is used in the Linux kernel, and in some other projects including
U-Boot and BusyBox.

Kbuild uses Make, and this element aims to follow conventions established in
the Make build element from the Apache BuildStream Plugins project. See:
<https://apache.github.io/buildstream-plugins/elements/make.html>.

Upstream documentation of Kbuild is here:
<https://docs.kernel.org/kbuild/index.html>
"""

from buildstream import BuildElement


class KBuildElement(BuildElement):
    BST_MIN_VERSION = "2.0"


def setup():
    return KBuildElement
