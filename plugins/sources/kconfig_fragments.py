# SPDX-FileCopyrightText: Freedesktop-SDK Developers
# SPDX-License-Identifier: MIT

"""
kconfig - stage kconfig fragments
=================================

This plugin stages kconfig fragments. It is a companion to the `kbuild` element
plugin, which will merge and apply the fragments during `configure-commands`.

**Usage:**

.. code:: yaml

   FIXME


Reporting `SourceInfo <https://docs.buildstream.build/master/buildstream.source.html#buildstream.source.SourceInfo>`_
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
FIXME
"""

import contextlib
import os
import shutil
from pathlib import Path

from buildstream import Source, SourceError, utils

#
# Soft import of buildstream symbols only available in newer versions
#
with contextlib.suppress(ImportError):
    from buildstream import SourceInfoMedium, SourceVersionType


class KConfigFragmentsSource(Source):
    BST_MIN_VERSION = "2.0"
    BST_REQUIRES_PREVIOUS_SOURCES_STAGE = True
    BST_EXPORT_MANIFEST = True

    def configure(self, node):
        # FIXME: are these good names?
        CONFIG_KEYS = [
            "path",
            "fragments",
            "destination",
        ]

        node.validate_keys(Source.COMMON_CONFIG_KEYS + CONFIG_KEYS)

        self.path = self.node_get_project_path(
            node.get_scalar("path"), check_is_dir=True
        )
        self.fullpath = Path(self.get_project_directory()).joinpath(self.path)

        self.fragments = node.get_str_list("fragments")

        self.destination = node.get_str("destination", ".config-fragments")

    def preflight(self):
        pass

    def __get_fragments(self) -> [str]:
        for f in self.fragments:
            yield str(self.fullpath.joinpath(f))

    def get_unique_key(self):
        return [utils.sha256sum(p) for p in self.__get_fragments()] + ['etra']

    def is_resolved(self):
        return True

    def is_cached(self):
        return True

    def load_ref(self, node):
        pass

    def get_ref(self):
        return None

    def set_ref(self, ref, node):
        pass

    def fetch(self):
        pass

    def __get_staged_fragments(self, directory):
        return Path(directory).iterdir()

    def stage(self, directory):
        destination = Path(directory).joinpath(self.destination)
        destination.mkdir(exist_ok=True)

        existing_staged_fragments = [
            int(f.name.split("-", 1)[0])
            for f in self.__get_staged_fragments(directory)
            if f.name.split("-", 1)[0].isdigit()
        ]
        index = max(existing_staged_fragments, default=-1) + 1

        with self.timed_activity(f"Staging kconfig fragments from: {self.path} to {self.destination}"):
            for fragment in self.__get_fragments():
                fragment_path = Path(fragment)

                if not fragment_path.is_file():
                    raise SourceError(f"Not a regular file: {fragment_path}")

                name = f"{index:06d}-{fragment_path.name}"
                shutil.copy2(fragment_path, destination.joinpath(name))
                index += 1

    def export_manifest(self):
        return {
            "type": "kconfig_fragments",
            "path": self.path,
            "fragments": self.fragments,
            "destination": self.destination,
        }

    def collect_source_info(self):
        # FIXME
        # Report one SourceInfo for each patch in the queue
        return [
            # We only optionally support BuildStream 2.5.x. In practice, this
            # codepath will not be reached unless we are running BuildStream 2.5.x.
            #
            self.create_source_info(
                os.path.join(self.path, patch),
                SourceInfoMedium.LOCAL,
                SourceVersionType.SHA256,
                utils.sha256sum(os.path.join(self.fullpath, patch)),
            )
            for patch in sorted(os.listdir(self.fullpath))
        ]


def setup():
    return KConfigFragmentsSource

