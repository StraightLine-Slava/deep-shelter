"""Kill disposable Godot writers at save boundaries and check a fresh process."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT_BIN", "godot")
STAGES = ("opened", "partial", "flushed", "promoted")
BACKUP_STAGES = ("copied", "rotated")
CASES = ("first", "replace", "backup", "temp")

# Only the disposable script has a checkpoint. The parent terminates its own
# child after the marker closes, leaving the save handle in its current state.
CHECKPOINT = r'''
static func _checkpoint(stage: String) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args[0] != "interrupt" or args[3] != stage:
		return
	var path: String = ProjectSettings.globalize_path("res://ready")
	var marker: FileAccess = FileAccess.open(path + ".writing", FileAccess.WRITE)
	marker.store_string(stage)
	marker.close()
	if DirAccess.rename_absolute(path + ".writing", path) != OK:
		return
	while true:
		OS.delay_msec(100)
'''


def instrument(source):
    # Patch the original flush before adding the second flush for partial writes.
    edits = [
        ('\tfile.flush()', '\tfile.flush()\n\t_checkpoint("flushed")'),
        ('\tfile.store_buffer(bytes)', r'''	_checkpoint("opened")
	if "partial" in OS.get_cmdline_user_args() and OS.get_cmdline_user_args()[0] == "interrupt":
		file.store_buffer(bytes.slice(0, mini(40, bytes.size())))
		file.flush()
		_checkpoint("partial")
	file.store_buffer(bytes)'''),
        ('\treturn DirAccess.rename_absolute(temp, path)', r'''	error = DirAccess.rename_absolute(temp, path)
	if error == OK:
		_checkpoint("promoted")
	return error'''),
    ]
    for line, stage in (
        ('error = DirAccess.copy_absolute(path, backup + ".next")', "copied"),
        ('error = DirAccess.rename_absolute(backup + ".next", backup)', "rotated"),
    ):
        anchor = "\t\t" + line
        edits.append((anchor, anchor + '\n\t\tif error == OK:\n\t\t\t_checkpoint("' + stage + '")'))
    for anchor, replacement in edits:
        if source.splitlines().count(anchor) != 1 or source.count(anchor + "\n") != 1:
            raise RuntimeError(f"SaveFile checkpoint needs review: {anchor!r}")
        source = source.replace(anchor + "\n", replacement + "\n", 1)
    return source + "\n" + CHECKPOINT


PROBE = r'''extends SceneTree

const Disk = preload("res://save_file.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = ProjectSettings.globalize_path("res://slot.save")
	var data: Dictionary = Disk.read("res://v1.json")
	var ok: bool = false
	if data.is_empty():
		quit(1)
		return
	var compressed: bool = args[2] == "zstd"
	match args[0]:
		"seed":
			ok = _seed(path, data, args[1], compressed)
		"interrupt":
			data.play_ms = 300
			var writer: Thread = Thread.new()
			var recovery: bool = args[1] in ["backup", "temp"]
			if writer.start(Disk.write.bind(path, data, compressed, recovery)) == OK:
				printerr("Missed checkpoint, writer returned ", writer.wait_to_finish())
		"verify":
			ok = _verify(path, data, compressed, args[3], args[4].to_int(), args[5].to_int())
	if ok:
		print("SAVE_PROBE_OK ", args[0])
	quit(0 if ok else 1)

func _seed(path: String, data: Dictionary, scenario: String, compressed: bool) -> bool:
	if scenario == "first":
		return not Disk.exists(path)
	data.play_ms = 100
	if Disk.write(path, data, compressed) != OK:
		return false
	if scenario == "temp":
		return DirAccess.rename_absolute(path, path + ".tmp") == OK
	data.play_ms = 200
	if Disk.write(path, data, compressed) != OK:
		return false
	if scenario == "backup":
		var damaged: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		damaged.store_string("broken")
		damaged.close()
	return true

func _verify(path: String, data: Dictionary, compressed: bool, expected: String, generation: int, backup: int) -> bool:
	var source: String = "empty"
	var actual: int = 0
	if Disk.exists(path):
		source = "unreadable"
		for suffix: String in Disk.LOAD_ORDER:
			var restored: Dictionary = Disk.read(path + suffix)
			if not restored.is_empty():
				source = "primary" if suffix.is_empty() else suffix
				actual = int(restored.play_ms)
				break
	var previous: int = 0
	if FileAccess.file_exists(path + ".bak"):
		previous = int(Disk.read(path + ".bak").get("play_ms", -1))
	print("Found ", source, " generation=", actual, " backup=", previous)
	if source != expected or actual != generation or previous != backup:
		return false
	data.play_ms = 400
	var recovery: bool = source in [".bak", ".tmp"]
	if Disk.write(path, data, compressed, recovery) != OK:
		return false
	if int(Disk.read(path).get("play_ms", -1)) != 400:
		return false
	if source == "primary" or source == ".bak":
		return int(Disk.read(path + ".bak").get("play_ms", -1)) == generation
	if source == ".tmp":
		return int(Disk.read(path + ".tmp").get("play_ms", -1)) == generation
	return true
'''


def expected(scenario, stage):
    backup = 100 if scenario in ("replace", "backup") else 0
    if scenario == "replace" and stage in ("rotated", "promoted"):
        backup = 200
    if stage == "promoted":
        return "primary", "300", str(backup)
    if scenario == "replace":
        return "primary", "200", str(backup)
    if scenario == "backup":
        return ".bak", "100", "100"
    if scenario == "temp":
        return ".tmp", "100", "0"
    if stage == "flushed":
        return ".tmp", "300", "0"
    return "empty", "0", "0"


def run_child(folder, operation, scenario, encoding, *args):
    env = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1")
    for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        (folder / key).mkdir(exist_ok=True)
        env[key] = str(folder / key)
    cmd = [
        GODOT, "--headless", "--path", str(folder), "--script", "res://probe.gd",
        "--", operation, scenario, encoding, *args,
    ]
    log = folder / (operation + ".log")
    marker = folder / "ready"
    try:
        with log.open("wb") as output, subprocess.Popen(
            cmd, env=env, stdout=output, stderr=subprocess.STDOUT
        ) as child:
            try:
                if operation == "interrupt":
                    deadline = time.monotonic() + 20
                    while child.poll() is None and time.monotonic() < deadline:
                        if marker.exists() and marker.read_text() == args[0]:
                            break
                        time.sleep(0.02)
                    else:
                        raise RuntimeError("Writer missed the requested checkpoint")
                    child.kill()
                    child.wait(timeout=10)
                elif child.wait(timeout=20) != 0:
                    raise RuntimeError(f"{operation} exited with {child.returncode}")
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait(timeout=10)
        report = log.read_text(errors="replace")
        if "ERROR:" in report or "WARNING:" in report:
            raise RuntimeError("Unexpected Godot diagnostic")
        if operation != "interrupt" and f"SAVE_PROBE_OK {operation}" not in report.splitlines():
            raise RuntimeError(f"Missing {operation} confirmation")
    except Exception:
        print(cmd)
        if log.exists():
            print(log.read_text(errors="replace"))
        raise


def main():
    version = subprocess.check_output([GODOT, "--version"], text=True).strip()
    if version != (ROOT / ".godot-version").read_text().strip():
        raise RuntimeError(f"Unexpected engine version: {version}")
    source = (ROOT / "scripts/saves/save_file.gd").read_text(encoding="utf-8")
    patched = instrument(source)
    count = 0
    for encoding in ("json", "zstd"):
        for scenario in CASES:
            stages = STAGES + BACKUP_STAGES if scenario == "replace" else STAGES
            for stage in stages:
                print(encoding, scenario, stage, flush=True)
                with tempfile.TemporaryDirectory(prefix="shelter-crash-") as scratch:
                    folder = Path(scratch)
                    (folder / "project.godot").write_text(
                        'config_version=5\n[application]\nconfig/name="SaveProbe"\n'
                    )
                    (folder / "probe.gd").write_text(PROBE, encoding="utf-8")
                    shutil.copyfile(ROOT / "tests/fixtures/saves/v1.json", folder / "v1.json")
                    writer = folder / "save_file.gd"
                    writer.write_text(source, encoding="utf-8")
                    run_child(folder, "seed", scenario, encoding)
                    writer.write_text(patched, encoding="utf-8")
                    run_child(folder, "interrupt", scenario, encoding, stage)
                    writer.write_text(source, encoding="utf-8")
                    run_child(folder, "verify", scenario, encoding, *expected(scenario, stage))
                    count += 1
    if count != 36:
        raise RuntimeError(f"Incomplete scenario matrix: {count}")
    print(f"SAVE_CRASH_CHECK_OK {count}")


if __name__ == "__main__":
    main()
