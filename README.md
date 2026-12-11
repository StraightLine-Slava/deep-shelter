# Deep Shelter

A cozy first-person organizing game in a 1986 bunker. **M1 core loop is implemented:** one graybox room, ten item types, thirty objects and three shelf sections. M2 scale technology has not started.

## Play

Use **Godot 4.7.2 stable**, standard edition. Open `project.godot`, press **F5**, then select **Enter the sorting room**. Choose **English / Русский** before entering to change language.

```sh
godot --editor --path /workspace
godot --path /workspace
```

For UI/gameplay inspection on a machine without Vulkan:

```sh
godot --path /workspace --rendering-method gl_compatibility
```

The project default remains Forward+ with Jolt. Compatibility on the Cloud software renderer is an inspection fallback, not the shipping Low/Deck preset or target performance evidence.

| Action | Keyboard/mouse | Gamepad |
| --- | --- | --- |
| Move / look | WASD / mouse | Left / right stick |
| Pick up / place | LMB; hold to repeat | RT; hold to repeat |
| Drop stack | Q | B |
| Inspect / return | F; mouse rotates item | X; right stick rotates item |
| Sprint | Hold Shift | Hold L3 |
| Crouch | Hold C | Hold R3 |
| Jump | Space | A |
| Pause/settings | Esc | Start |
| Frame-time monitor | F3 | Back |

Carry identical items, aim at the matching labeled section, and hold to place the stack. A ghost marks the next slot. Wrong-category placement preserves the item and flashes amber. The pantry stacks cans in a pyramid, supplies fill front-to-back, and books stand with a leaning end book. Complete all 30 placements to finish the room. There is no timer or penalty.

Pause exposes FOV, separate mouse/gamepad sensitivity, invert Y, head bob and reduced motion. Preferences persist; **room progress resets when leaving/restarting**. World saves are scheduled for M6. Full rebinding UI is also M6; input actions already live in editable project data.

## Verify

Linux, Bash, Python 3 and GNU `timeout`:

```sh
cd /workspace
./tools/check.sh
./tools/check_failure_paths.sh
```

Set `GODOT_BIN` if the exact pinned engine is elsewhere. The harness runs headless import, all first-party scripts, GUT, menu startup and room startup. It isolates user preferences, rejects engine errors/warnings and deprecated GUT calls, and requires a nonempty successful JUnit report. Reports go to `.artifacts/check/`.

The failure-path check uses a fresh project copy, then injects an intentional failing assertion and untyped script into that copy to prove both fail the build. It never modifies working project scripts.

On Windows, import in the pinned editor and run the GUT bottom panel, or use the Godot console executable with `--headless --path <project-folder> --script addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`. The complete Bash harness has been verified on Linux only.

## Authoring

- Item/category/shelf definitions: `data/items/`, `data/categories/`, `data/shelves/`.
- Spawn identities and room references: `data/rooms/training.tres`.
- Player/interaction/audio tuning: `data/tuning/`.
- Reproducible placeholder source: `data/authoring/m1.json`.
- Editable room scene: `scenes/rooms/training_room.tscn`.

```sh
python3 tools/generate_m1_assets.py
python3 tools/build_graybox.py
./tools/check.sh
```

Generators overwrite their generated assets/scenes. Edit the JSON source for repeatable changes, or preserve manual scene edits separately. Purchased models remain untouched in `assets/third_party/`; our wrapper scene is selected with the item's `scene_override` JSON field. See `docs/ART_GUIDE.md` for dimensions, pivots, labels and replacement requirements.

Settings live at `user://settings.cfg` (Linux default `~/.local/share/DeepShelter/settings.cfg`). Invalid settings are preserved and reported; rename the invalid file as a backup and restart for defaults.

## Status

Read `docs/M1_REPORT.md` for delivered behavior, verification and manual checks. Software-rendered screenshots are in `docs/screens/m1/`. The Cloud host cannot verify Forward+ or the required 60 FPS on target hardware; a physical gamepad and a 30-minute manual session are also still pending.

Architecture, milestone boundaries, deferred work and dependency provenance are in `docs/ARCHITECTURE.md`, `docs/MILESTONE_PLAN.md`, `docs/BACKLOG.md` and `docs/DEPENDENCIES.md`. Stop before M2 until the user authorizes it.
