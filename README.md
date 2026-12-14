# Deep Shelter

A cozy first-person organizing game in a 1986 bunker. **M3 pantry visual slice is implemented:** a playable 30-item room, four restoration stages, baked base lighting, practical lights, shaders and five graphics profiles. The M1 training room and M2 10,000-item stress fixture remain available. Target GPU/Steam Deck acceptance and renderer shutdown diagnostics remain open; see [M3 report](docs/M3_REPORT.md).

## Play

Use **Godot 4.7.2 stable**, standard edition. Open `project.godot`, press **F5**, then select **Enter the pantry — visual slice**. Choose **English / Русский** before entering to change language.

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

## Pantry graphics and restoration

Press **Esc → Graphics / restoration** to select Low, Medium, High, Ultra or Deck; toggle screen effects, MSAA 2×, experimental SDFGI and sharpening. Graphics preferences persist. Deck is selected automatically when the SteamDeck environment or Valve Jupiter/Galileo DMI identifies the device; this detection has unit tests but has not been tested on a physical Deck.

Placing items drives restoration at 30%, 70% and 100%, with four-second staged light transitions. The same panel can force stages or preview scanner/compass shaders. **Automatic** returns to actual progress; debug controls do not grant M4 upgrades. Reduced motion disables the fluorescent flicker and CRT animation. The default uses baked LightmapGI; SDFGI is experimental.

Compare the four actual renderer captures in [the stage gallery](docs/screens/m3/index.html). [ART_GUIDE](docs/ART_GUIDE.md) describes kit regeneration and baking. [PERF_M3](docs/PERF_M3.md) distinguishes software-renderer measurements from hardware acceptance.

## Load-test scene

Open `scenes/rooms/stress_room.tscn` and press **F6**, or run:

```sh
godot --path /workspace res://scenes/rooms/stress_room.tscn
```

This fixture contains four genuinely baked 2,500-item piles and three 120-cell test sections. It exercises the same movement, picking, carry, drop and placement code as the sorting room. Its 360 available shelf slots intentionally do not constitute a full 10,000-item game level. Walk along the central aisles, pick from the edges and drop a stack to watch it settle. Restart to reset the fixture. This remains a technical load test; select the pantry from the main menu for the M3 visual slice.

## Verify

Linux, Bash, Python 3 and GNU `timeout`:

```sh
cd /workspace
./tools/check.sh
./tools/check_failure_paths.sh
```

Set `GODOT_BIN` if the exact pinned engine is elsewhere. The harness runs headless import, all first-party scripts, GUT, menu startup, sorting-room startup, 10,000-item stress startup, pantry startup and lightmap resource linkage. It isolates user preferences, rejects engine errors/warnings and deprecated GUT calls, and requires a nonempty successful JUnit report. Reports go to `.artifacts/check/`.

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
godot --headless --editor --import
godot --headless --script tools/bake_item_render_data.gd
python3 tools/generate_m1_assets.py
python3 tools/build_graybox.py
python3 tools/build_stress_scene.py
./tools/check.sh
```

Generators overwrite their generated assets/scenes. Edit the JSON source for repeatable changes, or preserve manual scene edits separately. Purchased models remain untouched in `assets/third_party/`; our wrapper scene is selected with the item's `scene_override` JSON field. See `docs/ART_GUIDE.md` for dimensions, pivots, labels and replacement requirements.

Settings live at `user://settings.cfg` (Linux default `~/.local/share/DeepShelter/settings.cfg`). Invalid settings are preserved and reported; rename the invalid file as a backup and restart for defaults.

## Status

Read [M3_REPORT](docs/M3_REPORT.md) for the delivered slice, self-audit and remaining acceptance gaps, and [PERF_M3](docs/PERF_M3.md) for measurements. Historical M2 results remain in `docs/M2_ATLAS_REPORT.md` / `docs/PERF_ATLAS.md`; original M1/M2 reports are retained. M3 evidence is under `docs/screens/m3/` and `docs/verification/m3/`.

Architecture, milestone boundaries, deferred work and dependency provenance are in `docs/ARCHITECTURE.md`, `docs/MILESTONE_PLAN.md`, `docs/BACKLOG.md` and `docs/DEPENDENCIES.md`. M3 stops for review; M4 has not started. World saves, full rebinding and final audio/UI remain later milestones.
