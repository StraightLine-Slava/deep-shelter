# Desktop test builds

These unsigned x86_64 archives run without a Godot editor. Extract the whole ZIP to a writable folder. Keep the executable, its matching `DeepShelter.pck` and the notices together.

- **Windows** — launch `DeepShelter.exe`.
- **Linux** — launch `./DeepShelter.x86_64`. If the extraction tool dropped the executable bit, run `chmod +x DeepShelter.x86_64` first.
- **Older graphics drivers** — append `--rendering-method gl_compatibility` when launching from a terminal. This mode omits depth blur and other Forward+ effects.

Use the language switch in the entrance, enter the full bunker and choose an empty slot to start. Test builds share the normal DeepShelter user directory with the editor. Back up valuable saves before testing. The [play guide](../README.md#play) covers controls and slots. The release menu omits the test-star grant, restoration override and shader previews. The player camera upgrade still costs 10 stars in tier 3.

## Rebuild on Linux

Use standard Godot 4.7.2 on PATH or set `GODOT_BIN` to the editor binary. Install Python 3, curl, zip and unzip. Run from the project root. If you have the matching official export templates installed already, skip the download and installation commands.

```sh
mkdir -p .tools
curl -fL https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz \
  -o .tools/Godot_v4.7.2-stable_export_templates.tpz
python3 tools/install_desktop_templates.py .tools/Godot_v4.7.2-stable_export_templates.tpz
./tools/check.sh
./tools/build_desktop.sh
```

The installer checks [the pinned archive hash](../tools/dependencies.lock.json) and writes to the ignored `.tools/desktop` directory. The build accepts `linux`, `windows` or `all`. It writes archives, SHA-256 sidecars and logs to `.artifacts/build`. A failed run does not replace that target's previous successful archive. Check exit status and [build evidence](M7_REPORT.md) before using an archive.

The build rejects engine errors and warnings, mounts each PCK in a clean directory, checks for runtime content, rejects unexpected top-level directories and writes third-party notices. It excludes uploads, editor plugins, test code, import examples, authoring data, documentation and development tools. Runtime validators remain included. The Linux check starts the actual executable with an isolated user profile. The Windows executable needs a separate launch test on Windows.

## Local Linux smoke tests

From an extracted Linux archive, run these commands in a fresh disposable profile.

```sh
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
./DeepShelter.x86_64 --headless -- --smoke-test
./DeepShelter.x86_64 --headless -- --verify-bunker
```

Expect `FOUNDATION_READY` followed by `BUNKER_READY items=7752 shelves=80 slot=none held=1`. The second command enters the packaged bunker without selecting a save slot and invokes one pickup transaction. It waits for the model to appear under the player's hand and checks item conservation. This covers a failure that a menu-only check missed. It does not exercise a controller, render a frame on a hardware GPU or prove a full playthrough.
