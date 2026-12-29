"""Install the pinned Windows build host and both x64 desktop runtimes."""
import hashlib
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile

BASE = Path(__file__).resolve().parents[1] / ".local/gdnc"
URL = "https://github.com/anomaleigh/gdnc/releases/download/godot-4.8.stable/"
# Upstream reuses this release URL. These four hashes pin GDNC 1.0.0-rc7.
ASSETS = {
    "gdnc-addon-4.8.stable": (".", "c186cad5f5897b66c3a13402d3f5b1c2be2d630e51b839357ec2bef084fdb662"),
    "gdnc-host-4.8.stable-windows-x86_64": ("host", "b5ccb88da1910335214adb59b730776cb3dc813a1507f5e72fc66a993600e561"),
    "gdnc-runtime-4.8.stable-windows-x86_64": ("host/runtime/windows-x86_64", "ce3054963b9ee25eeb5fa3d86e5acf373f3f9ea87918e25d5bd42482855f2e8b"),
    "gdnc-runtime-4.8.stable-linux-x86_64": ("host/runtime/linux-x86_64", "985c5dc5113161b0ce39c7530714e1f30ed604497750c14ad39f28aa20cfd0a5"),
}


def sha256(path):
    with path.open("rb") as stream:
        h = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
        return h.hexdigest()


def verified_archive(name, expected, cache, tmp):
    archive = cache / (name + ".zip")
    if archive.is_file() and sha256(archive) == expected:
        return archive

    download = tmp / archive.name
    subprocess.run(["curl.exe", "-fsSL", "--retry", "3", "--proto", "=https",
                    "--connect-timeout", "30", "--max-time", "600", "-o", str(download),
                    URL + archive.name], check=True)
    actual = sha256(download)
    if actual != expected:
        raise SystemExit(
            f"SHA256 mismatch for {archive.name} (expected {expected}, got {actual}). "
            f"Restore the pinned archive to {cache} or review all four GDNC archives together."
        )
    download.replace(archive)
    return archive


def install():
    cache = BASE.parent / "gdnc-archives"
    cache.mkdir(parents=True, exist_ok=True)
    (BASE.parent / ".gdignore").touch()
    with TemporaryDirectory(dir=BASE.parent) as tmp:
        stage = Path(tmp) / "gdnc"
        for name, (target, digest) in ASSETS.items():
            archive = verified_archive(name, digest, cache, Path(tmp))
            with ZipFile(archive) as z:
                z.extractall(stage / target)
        host = stage / "host"
        version = (host / "VERSION").read_text(encoding="utf-8").splitlines()
        if len(version) != 2 or version[0] != "4.8.stable" or not version[1]:
            raise SystemExit("Expected a GDNC host for Godot 4.8 stable")
        for platform in ("windows-x86_64", "linux-x86_64"):
            runtime = host / "runtime" / platform / "VERSION"
            if runtime.read_text(encoding="utf-8").splitlines() != version:
                raise SystemExit(f"GDNC host and {platform} runtime versions differ")
        shutil.copytree(stage, BASE, dirs_exist_ok=True)
    print("GDNC installed in", BASE)


if __name__ == "__main__":
    install()
