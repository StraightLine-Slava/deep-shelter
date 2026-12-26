# Deep Shelter

A cozy first-person organizing game in a 1986 bunker. In **Open floors**, start downstairs facing a central staircase. Search both halls for 8,832 supplies of 164 kinds, 48 collectible robots and 24 optional records. Carry your finds to the labeled racks along the walls.

[![Central staircase between the two open floors](docs/screens/m7/halls/stairs.png)](docs/M7_REPORT.md#open-floors)

[Two floors and the delivery guide](docs/M7_REPORT.md#open-floors) · [36 new models and their destinations](docs/screens/m7/dispatch/index.html) · [Room signs, shelf and inspection views](docs/M7_REPORT.md#scattered-supplies) · [Classic bunker](docs/M5_REPORT.md) · [M5 gallery with optional ending spoilers](docs/screens/m5/index.html)

![Deep Shelter entrance at night](docs/screens/m6/entrance-en.png)

[Lighting and supply comparison](docs/VISUAL_REVIEW.md) · [Offline comparison slider](docs/screens/visual-review/index.html) · [Save slots and controls](docs/M6_REPORT.md)

[![Illuminated steps and lower landing](docs/screens/m7/light/after/stairs.png)](docs/M7_REPORT.md#bunker-lighting)

[Before and after lighting changes](docs/M7_REPORT.md#bunker-lighting)

## Play

**Windows x64** — extract the entire ZIP, then open `DeepShelter.exe`. If the graphics driver cannot start Vulkan, close the game and run `DeepShelter-OpenGL.cmd` in the same directory. The [bilingual guide](tools/windows/START-HERE.txt) ships in the ZIP.

**Запуск на Windows** — щёлкните по ZIP правой кнопкой и выберите «Извлечь всё». Откройте `DeepShelter.exe`. Нажмите **English / Русский** и выберите **Войти в бункер**. Для первого запуска выберите пустой слот. Если экран остаётся чёрным, закройте игру и запустите `DeepShelter-OpenGL.cmd` из той же папки.

**Два открытых этажа.** В меню слотов оставьте «Два открытых этажа · общая лестница» и выберите пустой слот. На каждом этаже по 4 452 вещи. Возьмите предмет левой кнопкой мыши. Стрелка слева вверху подскажет путь к лестнице и нужной полке у стены. Нажмите **F** для осмотра или **Tab** для списка стеллажей. Терминал улучшений находится наверху у дальней стены за перилами. Старые сохранения открываются с прежней планировкой.

**Testing a downloaded ZIP?** [Windows and Linux startup, packaging and troubleshooting](docs/DESKTOP_BUILDS.md). Extract the executable and its matching PCK together. See [M7 progress](docs/M7_REPORT.md) for current desktop checks and limitations.

The regular game runs without Steam. See [optional Steam builds](docs/steam/README.md) for achievements, Rich Presence and service test requirements. In a configured Steam build, use **Choose a save slot → Steam Cloud backups** to compare and transfer saves manually. [Two-device instructions](docs/steam/README.md#steam-cloud-backups).

Use **Godot 4.7.2 stable**, standard edition. Open `project.godot`, press **F5**, then select **Enter the bunker** and pick a save slot. Choose **English / Русский** before entering to change language.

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
| Move / look | WASD / mouse or arrow keys | Left / right stick |
| Pick up / place | LMB; hold to repeat | RT; hold to repeat |
| Drop stack | Q | B |
| Inspect / return | F; mouse rotates item | X; right stick rotates item |
| Sprint | Hold Shift | Hold L3 |
| Crouch | Hold C | Hold R3 |
| Jump | Space | A |
| Clipboard | Tab | Y |
| Scanner (purchased) | R | RB |
| Flashlight | L | LB |
| Pause/settings | Esc | Start |
| Frame-time monitor | F3 | Back |

If your active controller disconnects, the game pauses and keeps your items in hand. Select **Return to the room** with a replacement controller, keyboard or mouse. Reconnecting alone leaves the game paused. Release RT before picking up or placing more items. In photo mode, the camera stops where you left it and the controls reappear.

Choose an empty slot to start **Open floors**. Carry different supplies from one category together, aim at the matching labeled section, and hold to place the stack. A ghost marks the next slot. Wrong-category placement preserves the item and flashes amber. The pantry stacks cans in a pyramid, supplies fill front-to-back, and books stand with a leaning end book. Sort 8,832 supplies into 98 sections. For nine rooms, choose Scattered supplies or the classic local layout (7,680 supplies in 80 sections) before selecting an empty slot. Classic starts with identical stacks. Existing slots always use their saved layout. Look for hooks and open crates as well as ordinary shelves. Walk through the vault at the far end of the lower floor once all required sections are complete. Sweep pickup and mixed carrying become available after purchase. There is no timer or penalty.

### Reading the bunker HUD

The upper left tracks supplies placed in the current floor or room. In Open floors, follow the arrow to the next turn, the stairs or a matching shelf. The distance is to that waypoint. Press **F / X** for the destination floor and shelf label. The upper right tracks bunker totals and available stars. Look at a supply to see its icon and the button to pick it up. A green ring means the action is available. An amber ring comes with a reason, such as full hands or a shelf that cannot take what you are carrying.

In Scattered supplies, the lower left shows the category and destination floor for the first item in hand. It confirms when you reach the right room. Inspect the item (**F / X**) for the room name. The classic HUD shows that name immediately. When carrying a mixed stack, aim at a shelf to see which item will go there next. The scanner shortcut appears after purchase and counts down until you can scan again. [See the example in the pantry](docs/M7_REPORT.md#sorting-in-the-bunker).

### Saves and settings

**Start through the main menu to save progress.** Choose one of three slots. Empty slots start a new game and existing ones continue from disk. Automatic saves run every two minutes of play, when a room is completed, when returning to the menu and on graceful window close. A failed write leaves the game open. For recovery and file locations see the [M6 report](docs/M6_REPORT.md). Training and direct scene runs with F6 are separate unsaved sessions.

Choose **Controls and sound** in the main menu or pause screen to set the five volumes, HUD text size, contrast and gameplay controls. Pick a binding in either column, then press the new key, mouse button, pad button or stick direction. An occupied control swaps with the previous one. Escape or ten seconds of inactivity cancels capture. **Reset controls** restores both columns. Menu navigation stays available independently of gameplay bindings. Use **Back** to save.

Pause also exposes FOV, separate mouse and gamepad sensitivity, invert Y, head bob and reduced motion. Reduced motion stops camera drift in the menu. In the bunker, open the graphics panel to choose a preset or individual effects. Preferences are shared across slots.

## Bunker progression

Use the CRT with LMB/RT. Look for the Upgrades sign upstairs beyond the rail, or visit the living quarters in the room layouts. Category discoveries, completed sections, shelves and rooms earn stars. Upgrade tiers open at 25% and 60%. The scripted required-only run earns 339 stars with scattered supplies, or 291 in classic. All 23 upgrade levels together cost 274.

Open the clipboard with **Tab / Y** to review rooms, categories, collectibles, lore and achievements. The 48 tin robots appear in the upstairs display cabinet. The 24 records include notes, cassettes and terminal logs. The tape player and log reader are next to the upstairs terminal in Open floors and in the library in room layouts. All finds are optional, including after the vault opens.

After purchasing the cart, interact with it to deposit/retrieve held items and start/stop pushing. After purchasing the chute, choose a room at the terminal and deposit items in the tray at that entrance. It routes only categories whose section you have already completed, retaining unknown/full-category items for later retrieval. Radio/lamp themes, poster, cat and flashlight choices are in the terminal after purchase. Radio follows the restored room’s audio stage. The tier 3 camera upgrade unlocks **Photo mode** in the pause menu.

### Photo mode

Buy the camera at the terminal for 10 stars and open it from pause. Choose **Fly camera** to hide the controls. Use your movement and look bindings to frame the shot, jump and crouch to change height, and sprint to move faster. Interact saves a PNG. The camera panel updates its hints when you switch between mouse and gamepad. Esc or B normally returns to the panel. If you assigned that button to a flight control, use your pause binding to return instead. From the panel, Esc or B always returns to the pause menu. Change the field of view, exposure and film look or reset the camera. Forward+ also provides focus distance and depth blur.

Images stay in `user://photos/` (Linux default `~/.local/share/DeepShelter/photos/`, Windows `%APPDATA%\DeepShelter\photos\`). The camera has a seven-metre radius. Moving it leaves the player at the original position. [Photo examples and verification](docs/M7_REPORT.md).

### Separate M4 fixture

Run `scenes/rooms/progression_room.tscn` with **F6** for the 60-item workshop. Its normal rewards total 20 stars. To inspect all upgrades here, choose **Esc → Graphics / restoration → Developer: grant test stars once** and sort 36 items to open tier 3. The eight-room pacing simulation is a separate scenario.

## Pantry graphics and restoration

Press **Esc → Graphics / restoration** to select Low, Medium, High, Ultra or Deck; toggle screen effects, MSAA 2×, experimental SDFGI and sharpening. Graphics preferences persist. Deck is selected automatically when the SteamDeck environment or Valve Jupiter/Galileo DMI identifies the device; this detection has unit tests but has not been tested on a physical Deck.

Placing items drives restoration at 30%, 70% and 100%, with four-second staged light transitions. In debug builds the same panel can force stages or preview scanner/compass shaders. **Automatic** returns to actual progress; stage/shader debug controls do not grant upgrades; the separately labeled M4 test-budget button grants test stars only. Reduced motion disables the fluorescent flicker and CRT animation. The default uses baked LightmapGI; SDFGI is experimental.

Compare the four actual renderer captures in [the stage gallery](docs/screens/m3/index.html). [ART_GUIDE](docs/ART_GUIDE.md) describes kit regeneration and baking. [PERF_M3](docs/PERF_M3.md) distinguishes software-renderer measurements from hardware acceptance.

## Load-test scene

Open `scenes/rooms/stress_room.tscn` and press **F6**, or run:

```sh
godot --path /workspace res://scenes/rooms/stress_room.tscn
```

This fixture contains four genuinely baked 2,500-item piles and three 120-cell test sections. It exercises the same movement, picking, carry, drop and placement code as the sorting room. Its 360 available shelf slots intentionally do not constitute a full 10,000-item game level. Walk along the central aisles, pick from the edges and drop a stack to watch it settle. Restart to reset the fixture. This remains a technical load test. The unchanged M3 slice can be opened directly as `scenes/rooms/pantry_room.tscn`; M1 is `training_room.tscn`.

## Verify

Linux, Bash, Python 3 and GNU `timeout`:

```sh
cd /workspace
./tools/check.sh
./tools/check_saves.sh
python3 tools/check_save_crashes.py
./tools/check_failure_paths.sh
```

Set `GODOT_BIN` if the exact pinned engine is elsewhere. The harness runs headless import, all first-party scripts, GUT, menu startup, sorting-room startup, 10,000-item stress startup, pantry/workshop/bunker startups and both lightmap checks. It also runs the full content validator, required-only playthrough, 44 navigation checkpoints and an access audit of 7,752 items, 80 section targets and three readers. It isolates user preferences, rejects engine errors/warnings and deprecated GUT calls, and requires a nonempty successful JUnit report. Reports go to `.artifacts/check/`.

The [save checks](docs/M7_REPORT.md#interrupted-slot-writes) use disposable profiles. Four independent launches check the menu and bunker, then the crash harness interrupts 36 separate writer processes.

For an accelerated playthrough using the game scene and for graphics measurements, run the following separately. Both write to `.artifacts/`. See [M5_REPORT](docs/M5_REPORT.md) for what they measure.

```sh
godot --path . --rendering-method gl_compatibility --fixed-fps 60 res://tools/verify_bunker_playthrough.tscn
godot --path . --rendering-method gl_compatibility res://tools/profile_bunker.tscn
```

The failure-path check uses a fresh project copy, then injects an intentional failing assertion and untyped script into that copy to prove both fail the build. It never modifies working project scripts.

On Windows, import in the pinned editor and run the GUT bottom panel, or use the Godot console executable with `--headless --path <project-folder> --script addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`. The complete Bash harness has been verified on Linux only.

## Authoring

- Full bunker source and regeneration steps are in `data/authoring/m5.json` and [ART_GUIDE](docs/ART_GUIDE.md#m5-catalog-workshop-and-imported-models). The commands below rebuild earlier fixtures.
- Item/category/shelf definitions: `data/items/`, `data/categories/`, `data/shelves/`.
- Spawn identities and room references: `data/rooms/training.tres`.
- Player/interaction/audio tuning: `data/tuning/`.
- Reproducible placeholder source: `data/authoring/m1.json`.
- M4 economy, costs, fixtures and original radio themes: `data/authoring/m4.json` → `python3 tools/build_progression.py`.
- M4 pacing assumptions: `data/progression/pacing_*.tres`; run `godot --headless --path . --script tools/simulate_pacing.gd`.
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

Read [M5_REPORT](docs/M5_REPORT.md) for the full bunker, [M4_REPORT](docs/M4_REPORT.md) for progression and [M3_REPORT](docs/M3_REPORT.md) for the earlier visual slice, self-audit and remaining acceptance gaps, and [PERF_M3](docs/PERF_M3.md) for measurements. Historical M2 results remain in `docs/M2_ATLAS_REPORT.md` / `docs/PERF_ATLAS.md`; original M1/M2 reports are retained. M3 evidence is under `docs/screens/m3/` and `docs/verification/m3/`.

Architecture, milestone boundaries, deferred work and dependency provenance are in `docs/ARCHITECTURE.md`, `docs/MILESTONE_PLAN.md`, `docs/BACKLOG.md` and `docs/DEPENDENCIES.md`. M6 is ready for manual testing. See [M6_REPORT](docs/M6_REPORT.md) for the current work and open checks.
