"""Offline checks for the exact archives used by the release workflow."""
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from zipfile import ZipFile

if __package__:
    from . import install_gdnc as gdnc
else:
    import install_gdnc as gdnc


def package(path, text):
    data = BytesIO()
    with ZipFile(data, "w") as archive:
        archive.writestr(path, text)
    return data.getvalue()


class CompilerChecks(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.local = Path(temp.name) / ".local"
        self.installed = self.local / "gdnc"
        self.cache = self.local / "gdnc-archives"
        self.archives = {}
        self.pins = {}
        for name, (target, _) in gdnc.ASSETS.items():
            data = package("addons/gdnc/plugin", "installed") if target == "." else package("VERSION", "4.8.stable\nbuild-a\n")
            self.archives[name + ".zip"] = data
            self.pins[name] = (target, sha256(data).hexdigest())
        settings = patch.multiple(gdnc, BASE=self.installed, ASSETS=self.pins)
        settings.start()
        self.addCleanup(settings.stop)
        network = patch.object(gdnc.subprocess, "run", side_effect=self.download)
        self.curl = network.start()
        self.addCleanup(network.stop)

    def download(self, command, check):
        self.assertTrue(check)
        path = Path(command[command.index("-o") + 1])
        self.assertEqual(command[-1], gdnc.URL + path.name)
        path.write_bytes(self.archives[path.name])

    def test_verified_cache_survives_upstream_replacement(self):
        gdnc.install()
        self.assertEqual(self.curl.call_count, 4)
        self.assertEqual({p.name for p in self.cache.iterdir()}, set(self.archives))
        self.archives.clear()
        self.curl.reset_mock()
        plugin = self.installed / "addons/gdnc/plugin"
        plugin.write_text("stale", encoding="utf-8")
        gdnc.install()
        self.curl.assert_not_called()
        self.assertEqual(plugin.read_text(encoding="utf-8"), "installed")

    def test_corrupt_cache_refetches_only_the_affected_file(self):
        gdnc.install()
        self.curl.reset_mock()
        bad = next(self.cache.glob("gdnc-host-*.zip"))
        bad.write_bytes(b"partial")
        gdnc.install()
        self.assertEqual(self.curl.call_count, 1)
        self.assertEqual(bad.read_bytes(), self.archives[bad.name])

    def test_refuses_changed_download_and_preserves_installation(self):
        gdnc.install()
        plugin = self.installed / "addons/gdnc/plugin"
        plugin.write_text("previous", encoding="utf-8")
        bad = next(self.cache.glob("gdnc-runtime-*-linux-*.zip"))
        bad.write_bytes(b"incomplete")
        self.archives[bad.name] = package("VERSION", "4.8.stable\nchanged\n")
        with self.assertRaisesRegex(SystemExit, "SHA256 mismatch"):
            gdnc.install()
        self.assertEqual(plugin.read_text(encoding="utf-8"), "previous")
        self.assertEqual(bad.read_bytes(), b"incomplete")

    def test_inconsistent_pins_cannot_mix_host_and_runtime(self):
        name = next(n for n, (target, _) in self.pins.items() if target.endswith("linux-x86_64"))
        other = package("VERSION", "4.8.stable\nbuild-b\n")
        self.archives[name + ".zip"] = other
        self.pins[name] = (self.pins[name][0], sha256(other).hexdigest())
        with self.assertRaisesRegex(SystemExit, "linux-x86_64 runtime versions differ"):
            gdnc.install()
        self.assertFalse(self.installed.exists())


if __name__ == "__main__":
    unittest.main()
