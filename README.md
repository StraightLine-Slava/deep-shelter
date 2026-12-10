# Deep Shelter

A cozy first-person organizing game set in a 1986 bunker. **M0 foundation is implemented.** The current runnable screen checks service readiness, input and language switching. The player, room and organizing loop begin in M1, which has not been started.

## Run

Use **Godot 4.7.2 stable**, standard edition. The exact build is pinned in `.godot-version`; GUT 9.7.1 is vendored under `addons/gut`. No C# or package-manager install is required.

Open `project.godot` in Godot and press **F6** with `scenes/main/foundation.tscn` open, or **F5** to run the project. From this workspace:

```sh
godot --editor --path /workspace
godot --path /workspace
```

The project defaults to Forward+ and Jolt. For inspecting only the M0 UI on a machine without Vulkan:

```sh
godot --path /workspace --rendering-method gl_compatibility
```

Compatibility is a UI inspection fallback; it does not establish support for later Forward+ graphics. Cloud graphics limitations are recorded in `docs/M0_REPORT.md`.

## Verify

On Linux, or a shell with Bash, Python 3 and GNU `timeout`:

```sh
cd /workspace
./tools/check.sh
./tools/check_failure_paths.sh
```

Set `GODOT_BIN` to another path to the exact pinned engine if necessary. The check performs import, first-party script validation, GUT tests and startup smoke. It isolates user preferences in a temporary data directory, rejects engine warnings/errors and GUT deprecations, requires a nonempty successful JUnit report, and retains logs under `.artifacts/check/`. The failure-path check uses a fresh temporary project copy and proves that test failures and untyped declarations produce nonzero results. It never injects broken files into the working project.

On Windows, import the project in the pinned editor, then run GUT from the enabled bottom panel or invoke the Godot console executable with `--headless --path <project-folder> --script addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`. The full Bash harness has been verified on Linux only.

## Manual M0 checks

1. Launch the project; verify six ready services and no project diagnostics in the Godot output.
2. Use arrow keys/Tab and Enter to select **Check controls**. WASD and IJKL should update move/look values; LMB should update the interaction value.
3. Connect a gamepad. D-pad/left stick navigates buttons, A activates, and either stick/RT updates the live panel. Prompts should switch to gamepad after intentional input and return with keyboard/mouse use. Small stick drift should not switch them. Bindings accept any controller slot.
4. Switch **English / Русский**; inspect text and restart to confirm the preference persists. Press F3/Back to toggle the FPS monitor.
5. Exit normally. World saves and gameplay are explicitly unavailable at M0; do not expect a playable room.

Authored defaults live in `data/tuning/default_preferences.tres`; input actions are in `project.godot`, with device-switch policy in `data/tuning/input_policy.tres`. Settings are stored separately at `user://settings.cfg` (Linux default: `~/.local/share/DeepShelter/settings.cfg`). Invalid settings cause an explanatory startup failure and are preserved; rename the invalid file to keep a backup and relaunch to use defaults.

## Project references

- `docs/ARCHITECTURE.md`: ownership, contracts, renderer choices and future systems.
- `docs/MILESTONE_PLAN.md`: approved milestone boundaries and acceptance gates.
- `docs/M0_REPORT.md`: current evidence, limitations and next step.
- `docs/BACKLOG.md`: explicitly deferred work.
- `docs/DEPENDENCIES.md` and `tools/dependencies.lock.json`: versions, hashes and licenses.

Only M0 is authorized and implemented. Stop before M1 until the user approves the next milestone.
