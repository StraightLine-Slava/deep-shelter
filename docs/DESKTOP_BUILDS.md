# Desktop test builds

These unsigned x86_64 archives run without a Godot editor. Extract the whole ZIP to a writable folder. Keep the executable, its matching `DeepShelter.pck` and the notices together.

- **Windows** — right-click the ZIP and choose **Extract All**. Open the extracted directory and double-click `DeepShelter.exe`. [START-HERE.txt](../tools/windows/START-HERE.txt) in the archive includes Russian and English instructions.
- **Linux** — launch `./DeepShelter.x86_64`. If the extraction tool dropped the executable bit, run `chmod +x DeepShelter.x86_64` first.
- **Older graphics drivers** — append `--rendering-method gl_compatibility` when launching from a terminal. This mode omits depth blur and other Forward+ effects.

Use the language switch in the entrance, enter the full bunker and choose an empty slot to start. Test builds share the normal DeepShelter user directory with the editor. Back up valuable saves before testing. The [play guide](../README.md#play) covers controls and slots. The release menu omits the test-star grant, restoration override and shader previews. The player camera upgrade still costs 10 stars in tier 3.

## Windows startup help

| Symptom | Next step |
| --- | --- |
| The game cannot load its data or the launcher asks for extraction | Extract the complete archive again into a new folder. Check that the matching `DeepShelter.pck` is beside the EXE. Opening a file inside the ZIP can leave the data behind. |
| Vulkan error or persistent black window | Close the game. Open [DeepShelter-OpenGL.cmd](../tools/windows/DeepShelter-OpenGL.cmd) beside the EXE. It starts a 1024 × 640 window using Compatibility and the same save slots. Launch the regular EXE next time to retry Forward+. |
| The game still closes at startup | Press Win+R, enter `%APPDATA%\DeepShelter\logs` and look for `godot.log`. Keep the exact error text, Windows version, graphics card model and which launch method failed. A failure before engine startup can leave no log. |

A regular desktop archive requires neither Steam nor the Godot editor. The test builds are unsigned. Compare the download against the supplied SHA256SUMS using `Get-FileHash .\DeepShelter-Windows-x86_64.zip` in PowerShell.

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

The script creates a temporary editor profile, links the installed templates and seeds GUT from the bundled compatibility table to avoid an online version lookup. The build rejects engine errors and warnings, mounts each PCK in a clean directory, checks for runtime content, rejects unexpected top-level directories and writes third-party notices. It excludes uploads, editor plugins, test code, import examples, authoring data, documentation and development tools. Runtime validators remain included. The Linux check starts the actual executable with an isolated user profile. The Windows executable needs a separate launch test on Windows.

## Local desktop smoke tests

From an extracted Linux archive, run these commands in a fresh disposable profile.

```sh
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
./DeepShelter.x86_64 --headless -- --smoke-test
./DeepShelter.x86_64 --headless -- --verify-bunker
```

On Windows, run the same flags in PowerShell with `.\DeepShelter.exe` from the extracted directory. Use a disposable OS profile. The smoke check prints `FOUNDATION_READY`. The bunker check must exit successfully and print both lines below.

```text
RECOVERY_OK format=DSZ2 backup=preserved held=1 conserved=7752
BUNKER_READY items=7752 shelves=80 slot=none held=1
```

The bunker check performs a pickup, waits for the held model and audio, then loads a fresh room. It writes two compressed snapshots to a temporary directory, truncates the test primary, reads the backup and saves again. It verifies the item ID, total item count, play time and unchanged backup bytes. It does not select a player slot or contact Steam. The check runs headless. Controller, hardware rendering and full-session tests are separate.
