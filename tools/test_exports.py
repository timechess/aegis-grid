"""Regression checks for both exporters. Run with python tools/test_exports.py."""
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import export
import export_signal


class ExportChecks(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        for module in (export, export_signal):
            change = patch.object(module, "ROOT", self.root)
            change.start()
            self.addCleanup(change.stop)

    def test_both_exporters_reject_source_folders_before_building(self):
        for name in ("src", "assets", "addons", "tests", "tools", ".git", ".godot"):
            out = self.root / "build" / ".." / name / "child"
            with self.subTest(folder=name):
                with self.assertRaisesRegex(SystemExit, "outside project sources"):
                    export_signal.build("unused", out, self.root)
                with self.assertRaisesRegex(SystemExit, "outside project sources"):
                    export.build(SimpleNamespace(output=out), self.root)
                self.assertFalse((self.root / name).exists())

    def test_verified_archives_and_manifest_share_a_destination(self):
        out = export.output_directory(self.root / "build" / "signal")
        package = self.root / "example.zip"
        package.write_bytes(b"data")
        export.publish([package], out)
        digest = sha256(b"data").hexdigest()
        self.assertEqual((out / package.name).read_bytes(), b"data")
        self.assertEqual((out / "SHA256SUMS.txt").read_bytes(), f"{digest}  example.zip\n".encode())
        self.assertTrue((self.root / "build/.gdignore").is_file())
        self.assertFalse((out / ".gdignore").exists())

    def test_failed_copy_preserves_previous_packages_and_manifest(self):
        out = self.root / "dist"
        out.mkdir()
        files = [self.root / name for name in ("first.zip", "second.zip")]
        for src in files:
            src.write_bytes(b"new")
            (out / src.name).write_bytes(b"previous")
        (out / "SHA256SUMS.txt").write_bytes(b"previous")

        def corrupt_second(src, dest):
            dest.write_bytes(src.read_bytes() if src == files[0] else b"")
            return dest

        with patch.object(export.shutil, "copyfile", corrupt_second):
            with self.assertRaisesRegex(SystemExit, "Copy failed for second.zip"):
                export.publish(files, out)
        self.assertEqual({p.name for p in out.iterdir()}, {"first.zip", "second.zip", "SHA256SUMS.txt"})
        self.assertTrue(all(p.read_bytes() == b"previous" for p in out.iterdir()))


if __name__ == "__main__":
    unittest.main()
