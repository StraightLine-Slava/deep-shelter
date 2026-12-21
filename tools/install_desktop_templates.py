"""Install only pinned desktop templates into a private XDG data directory."""
import hashlib
import json
from pathlib import Path
import shutil
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PIN = json.loads((ROOT / "tools/dependencies.lock.json").read_text())["godot"]
VERSION = PIN["version"].split(".official.")[0]
TARGET = ROOT / ".tools/desktop/godot/export_templates" / VERSION
NAMES = ["linux_release.x86_64", "linux_debug.x86_64",
         "windows_release_x86_64.exe", "windows_debug_x86_64.exe"]


def install(archive):
    digest = hashlib.sha512()
    with archive.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    if digest.hexdigest() != PIN["export_templates_sha512"]:
        raise SystemExit("Export archive checksum mismatch")
    with zipfile.ZipFile(archive) as source:
        for name in NAMES:
            source.getinfo("templates/" + name)
        TARGET.mkdir(parents=True, exist_ok=True)
        for name in NAMES:
            target = TARGET / name
            with source.open("templates/" + name) as data, target.open("wb") as output:
                shutil.copyfileobj(data, output)
            target.chmod(0o755)
    print("Verified SHA512 and installed desktop templates", VERSION)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python3 tools/install_desktop_templates.py <archive.tpz>")
    install(Path(sys.argv[1]))
