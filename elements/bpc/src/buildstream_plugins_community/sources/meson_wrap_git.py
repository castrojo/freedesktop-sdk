"""
meson-wrap-git - extension of the git-module source plugin
================================================================

The plugin tracks sources for the meson wrap at the `path` in the previously staged sources.
Only works for [wrap-git] wrap format.

**Host dependencies**

  * dulwich

**Usage:**

.. code:: yaml

   # Specify the git_module source kind
   kind: meson_wrap_git

   # The name of the meson wrap-git
   # Given the below the plugin will look for a wrap file named subprojects/dependency.wrap
   name: dependency

   # Specify the repository url, using an alias defined
   # in your project configuration is recommended
   url: upstream:foo.git

   # Specify the commit ref, this must be specified in order to
   # checkout sources and build, but can be automatically updated with bst source track.
   ref: d63cbb6fdc0bbdadc4a1b92284826a6d63a7ebcd

   # Declare the format of ref after tracking.
   ref-format: git-describe

   # Modify the default version guessing pattern
   #
   version-guess-pattern: \'(\\d+)\\.(\\d+)(?:\\.(\\d+))?\'

   # Override the version guessing with an explicit version
   #
   version: 5.9
"""

import configparser
from pathlib import Path

from ._git_utils import (
    REF_REGEX,
    GitMirror,
    RefFormat,
    verify_version,
    resolve_ref,
)
from ._utils import VersionGuesser

from buildstream import Source, SourceError


class MesonWrapGit(Source):
    BST_REQUIRES_PREVIOUS_SOURCES_TRACK = True
    BST_REQUIRES_PREVIOUS_SOURCES_STAGE = True
    BST_MIN_VERSION = "2.0"

    def configure(self, node):
        CONFIG_KEYS = [
            "ref",
            "url",
            "name",
            "ref-format",
            "version",
            "version-guess-pattern",
        ]

        node.validate_keys(Source.COMMON_CONFIG_KEYS + CONFIG_KEYS)
        self.ref = None
        self.load_ref(node)
        self.url = node.get_str("url")
        self.mark_download_url(self.url)
        self.name = node.get_str("name")
        self.wrap_file_path = Path("subprojects") / f"{self.name}.wrap"
        self.ref_format = node.get_enum(
            "ref-format", RefFormat, RefFormat.SHA1
        )
        self.guesser = VersionGuesser()
        self.guesser.configure(node)

    def preflight(self):
        verify_version()

    def get_unique_key(self):
        return self.guesser.augment_unique_key({"ref": self.ref})

    # loading and saving refs
    def load_ref(self, node):
        if "ref" not in node:
            return
        ref = node.get_str("ref")
        if REF_REGEX.match(ref) is None:
            raise SourceError(f"ref {ref} is not in the expected format")
        self.ref = ref

    def get_ref(self):
        return self.ref

    def set_ref(self, ref, node):
        self.ref = ref
        node["ref"] = ref

    def is_cached(self):
        mirror = GitMirror(
            self,
            self.url,
            self.ref,
        )
        return mirror.has_ref()

    def track(self, previous_sources_dir):
        wrap_file_path = f"{previous_sources_dir}/{self.wrap_file_path}"
        if not Path(wrap_file_path).exists():
            raise SourceError(f"{wrap_file_path} does not exist")

        config = configparser.ConfigParser()
        config.read(wrap_file_path)
        wrap = config["wrap-git"]
        ref = wrap["revision"]

        ref = resolve_ref(self, self.url, ref, self.ref_format, [])

        assert REF_REGEX.match(ref) is not None

        return ref

    def get_source_fetchers(self):
        yield GitMirror(
            self,
            self.url,
            self.ref,
            guesser=self.guesser,
        )

    def stage(self, directory):
        dir = self._get_dir_from_wrapfile(f"{directory}/{self.wrap_file_path}")
        Path(dir).mkdir(exist_ok=True, parents=True)
        mirror = GitMirror(
            self,
            self.url,
            self.ref,
        )
        mirror.stage(dir)

    def init_workspace(self, directory):
        dir = self._get_dir_from_wrapfile(f"{directory}/{self.wrap_file_path}")
        Path(dir).mkdir(exist_ok=True, parents=True)
        mirror = GitMirror(
            self,
            self.url,
            self.ref,
        )
        mirror.init_workspace(dir)

    def _get_dir_from_wrapfile(self, wrap_file_path):
        wrap_file_path = Path(wrap_file_path)
        if not wrap_file_path.exists():
            raise SourceError(f"{wrap_file_path} does not exist")

        config = configparser.ConfigParser()
        config.read(wrap_file_path)
        wrap = config["wrap-git"]

        directory = wrap.get("directory", self.name) 

        return wrap_file_path.parent / directory

def setup():
    return MesonWrapGit
