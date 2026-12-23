"""Stage local, unsigned Steam builds without modifying the regular exports."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PIN = json.loads((ROOT / "tools/dependencies.lock.json").read_text())["godotsteam"]
GODOT = os.environ.get("GODOT_BIN", "godot")
TARGETS = {"Linux": "x86_64", "Windows": "exe"}


def stage(project, archive, app_id):
    # Include the import fixtures referenced by source scenes. Export filters still apply.
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "assets", "data", "scenes", "scripts", "shaders",
         "tests/fixtures", "default_bus_layout.tres"], cwd=ROOT
    ).decode().split("\0")
    for name in filter(None, paths):
        target = project / name
        target.parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(ROOT / name, target)

    # No editor plugins in the staging project. The only addon is the pinned runtime.
    config = (ROOT / "project.godot").read_text()
    before, marker, after = config.partition("[editor_plugins]")
    if not marker or "\n[" not in after or "[steam]" in config:
        raise RuntimeError("Review project settings before staging Steam")
    config = before + "[" + after.split("\n[", 1)[1]
    config += f"\n[steam]\n\ninitialization/app_data/app_id={app_id}\n"
    config += "initialization/processes/initialize_on_startup=false\n"
    config += "initialization/processes/embed_callbacks=false\n"
    (project / "project.godot").write_text(config)
    presets = (ROOT / "export_presets.cfg").read_text()
    for old, new in [('custom_features=""', 'custom_features="steam"'),
                     ('exclude_filter="addons/*,', 'exclude_filter="')]:
        if presets.count(old) != len(TARGETS):
            raise RuntimeError("Review desktop export filters before staging Steam")
        presets = presets.replace(old, new)
    (project / "export_presets.cfg").write_text(presets)
    with zipfile.ZipFile(archive) as source:
        for name in source.namelist():
            if name == "addons/godotsteam/godotsteam.gdextension" or name.startswith(
                ("addons/godotsteam/linux64/", "addons/godotsteam/win64/")
            ):
                source.extract(name, project)


def build(archive, app_id, targets):
    if hashlib.sha256(archive.read_bytes()).hexdigest() != PIN["archive_sha256"]:
        raise SystemExit("GodotSteam ZIP checksum mismatch")
    if not 0 <= app_id <= 0xffffffff:
        raise SystemExit("Expected a uint32 App ID or 0 for a disconnected build")
    if subprocess.check_output([GODOT, "--version"], text=True).strip() != (ROOT / ".godot-version").read_text().strip():
        raise SystemExit("Godot version mismatch")
    dest = ROOT / ".artifacts/steam-builds"
    dest.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    if (ROOT / ".tools/desktop/godot/export_templates").is_dir():
        env["XDG_DATA_HOME"] = str(ROOT / ".tools/desktop")
    with tempfile.TemporaryDirectory(dir=dest) as scratch:
        project = Path(scratch) / "project"
        stage(project, archive, app_id)
        output = Path(scratch) / "output"
        output.mkdir()

        def checked(label, args, extra_env=None):
            log = dest / (label + ".log")
            print("Running", label, flush=True)
            with log.open("wb") as stream:
                result = subprocess.run(args, stdout=stream, stderr=subprocess.STDOUT, env={**env, **(extra_env or {})}, timeout=600)
            report = log.read_text(errors="replace")
            if result.returncode or "ERROR:" in report or "WARNING:" in report:
                raise RuntimeError(f"Check {log} for diagnostics")
            return report

        editor = [GODOT, "--headless", "--path", str(project)]
        checked("import", editor + ["--editor", "--import"])
        for platform in targets:
            folder = output / platform
            folder.mkdir()
            exe = folder / ("DeepShelter." + TARGETS[platform])
            checked(platform, editor + ["--export-release", platform, str(exe)])
            api = "libsteam_api.so" if platform == "Linux" else "steam_api64.dll"
            extension = "libgodotsteam." + platform.lower() + ".template_release.x86_64."
            extension += "so" if platform == "Linux" else "dll"
            for name in [exe.name, "DeepShelter.pck", api, extension]:
                if not (folder / name).is_file() or not (folder / name).stat().st_size:
                    raise RuntimeError(f"Missing {name} in {platform}")
            with zipfile.ZipFile(archive) as source:
                (folder / "GodotSteam-MIT.txt").write_bytes(source.read("addons/godotsteam/license.md"))
            shutil.copyfile(ROOT / "assets/ui/fonts/OFL.txt", folder / "JetBrainsMono-OFL.txt")
            empty = Path(scratch) / "empty"
            empty.mkdir(exist_ok=True)
            checked(platform + "-pack", [GODOT, "--headless", "--path", str(empty), "--script",
                    str(ROOT / "tools/audit_desktop_pack.gd"), "--", str(folder / "DeepShelter.pck"), "steam"])
            if platform == "Linux":
                report = checked("Linux-start", [str(exe), "--headless", "--", "--smoke-test"],
                                 {"XDG_DATA_HOME": str(Path(scratch) / "profile")})
                if not {"STEAM_EXTENSION_READY", "FOUNDATION_READY"} <= set(report.splitlines()):
                    raise RuntimeError("Missing Steam or game startup confirmation")
                recovery = checked("Linux-bunker", [str(exe), "--headless", "--", "--verify-bunker"],
                                   {"XDG_DATA_HOME": str(Path(scratch) / "profile")})
                expected = {"RECOVERY_OK format=DSZ2 backup=preserved held=1 conserved=7752",
                            "BUNKER_READY items=7752 shelves=80 slot=none held=1"}
                if not expected <= set(recovery.splitlines()):
                    raise RuntimeError("Missing offline bunker or recovery confirmation")
        final = Path(tempfile.mkdtemp(prefix=f"app-{app_id}-", dir=dest))
        for folder in output.iterdir():
            folder.rename(final / folder.name)
        print("STEAM_BUILD_OK", final)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--app-id", type=int, default=0)
    parser.add_argument("--target", choices=[*TARGETS, "all"], default="all")
    args = parser.parse_args()
    build(args.archive, args.app_id, TARGETS if args.target == "all" else [args.target])
