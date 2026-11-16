# SPDX-FileCopyrightText: 2026 Aleix Pol Gonzalez <aleix.pol@codethink.co.uk>
# SPDX-License-Identifier: LGPL-2.1-or-later

# pylint: disable=redefined-outer-name

import tarfile

from buildstream_plugins_community.sources._utils import TarStager


def test_stage_root_file(tmp_path):
    source = tmp_path / "README"
    source.write_text("release contents", encoding="utf-8")
    archive = tmp_path / "release.tar.xz"
    with tarfile.open(archive, "w:xz") as tar:
        tar.add(source, arcname="README")
    checkout = tmp_path / "checkout"
    checkout.mkdir()
    TarStager(archive).stage(checkout)
    assert (checkout / "README").read_text(
        encoding="utf-8"
    ) == "release contents"


def test_stage_root_dir(tmp_path):
    (tmp_path / "potato").mkdir()
    source = tmp_path / "potato" / "README"
    source.write_text("release contents", encoding="utf-8")
    archive = tmp_path / "release.tar.xz"
    with tarfile.open(archive, "w:xz") as tar:
        tar.add(source, arcname="README")
    checkout = tmp_path / "checkout"
    checkout.mkdir()
    TarStager(archive).stage(checkout)
    assert (checkout / "README").read_text(
        encoding="utf-8"
    ) == "release contents"


def test_stage_wrapped_directory(tmp_path):
    source_dir = tmp_path / "potato"
    source_dir.mkdir()
    (source_dir / "README").write_text("release contents", encoding="utf-8")
    archive = tmp_path / "release.tar.xz"
    with tarfile.open(archive, "w:xz") as tar:
        tar.add(source_dir, arcname="potato")
    checkout = tmp_path / "checkout"
    checkout.mkdir()
    TarStager(archive).stage(checkout)
    assert (checkout / "README").read_text(
        encoding="utf-8"
    ) == "release contents"
    assert list(checkout.iterdir()) == [checkout / "README"]
