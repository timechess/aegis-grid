"""Regression checks for both exporters. Run with python tools/test_exports.py."""
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch

if __package__:
    from . import export, export_signal
else:
    import export
    import export_signal


class ExportChecks(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        change = patch.object(export, "ROOT", self.root)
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

    def test_packages_need_licenses_but_no_player_guides(self):
        for name in ("LICENSE", "docs/licenses/GODOT_LICENSE.txt", "docs/licenses/GODOT_COPYRIGHT.txt",
                     "assets/fonts/OFL.txt"):
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(name, encoding="utf-8")
        licenses = {"LICENSE.txt", "GODOT_LICENSE.txt", "GODOT_COPYRIGHT.txt"}
        signal = self.root / "signal"
        signal.mkdir()
        export.add_licenses(signal)
        self.assertEqual({p.name for p in signal.iterdir()}, licenses)
        game = self.root / "web"
        game.mkdir()
        export.add_game_notices(game, "1.2.3", SimpleNamespace(itch=False, source_url=None))
        self.assertEqual({p.name for p in game.iterdir()}, licenses | {"OFL.txt"})
        args = SimpleNamespace(itch=True, source_url="https://example.org/source.zip")
        export.add_game_notices(game, "1.2.3", args)
        self.assertEqual((game / "SOURCE.txt").read_text("utf-8").splitlines(),
                         ["Aegis-Grid-1.2.3-Source.zip", args.source_url])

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

    def test_failed_install_restores_the_entire_previous_release(self):
        files = [self.root / name for name in ("first.zip", "second.zip")]
        for src in files:
            src.write_bytes(b"new")
        original = Path.replace
        for blocked in ("second.zip", "SHA256SUMS.txt"):
            with self.subTest(blocked=blocked):
                out = self.root / ("failed-" + blocked)
                out.mkdir()
                previous = {"first.zip": b"previous", "SHA256SUMS.txt": b"old list", "notes": b"untouched"}
                for name, data in previous.items():
                    (out / name).write_bytes(data)

                def refuse_one(src, dest):
                    if dest == out / blocked:
                        raise PermissionError("file is in use")
                    return original(src, dest)

                with patch.object(Path, "replace", refuse_one), self.assertRaises(PermissionError):
                    export.publish(files, out)
                self.assertEqual({p.name: p.read_bytes() for p in out.iterdir()}, previous)

    def test_directory_in_place_of_an_archive_is_rejected_before_install(self):
        out = self.root / "dist"
        (out / "second.zip").mkdir(parents=True)
        files = [self.root / name for name in ("first.zip", "second.zip")]
        for src in files:
            src.write_bytes(b"new")
        with patch.object(Path, "replace", side_effect=AssertionError("started installing")):
            with self.assertRaisesRegex(SystemExit, "second.zip"):
                export.publish(files, out)
        self.assertEqual(list(out.iterdir()), [out / "second.zip"])

    def test_unrestorable_backup_survives_cleanup_even_without_hard_links(self):
        out = self.root / "dist"
        out.mkdir()
        archive = self.root / "first.zip"
        archive.write_bytes(b"new")
        (out / archive.name).write_bytes(b"previous")
        original = Path.replace

        def lock_after_first_install(src, dest):
            if dest.name == "SHA256SUMS.txt" or dest.exists() and dest.read_bytes() == b"new":
                raise PermissionError("file is in use")
            return original(src, dest)

        with patch.object(export.os, "link", side_effect=OSError("not supported")), \
                patch.object(Path, "replace", lock_after_first_install), \
                self.assertRaisesRegex(OSError, "Recovery incomplete") as failure:
            export.publish([archive], out)
        backup, = out.glob(".previous-*")
        self.assertIn(str(backup), str(failure.exception))
        self.assertEqual((backup / archive.name).read_bytes(), b"previous")


if __name__ == "__main__":
    unittest.main()
