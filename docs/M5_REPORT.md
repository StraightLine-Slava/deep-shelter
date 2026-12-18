# M5 — Full bunker implementation and self-audit

The automated checks pass from initial content validation through the daylight ending. Human playthrough and target hardware acceptance remain open. M6 has not started.

| Pantry on arrival | Restored pantry |
| --- | --- |
| [![Unsorted supplies](screens/m5/pantry.png)](screens/m5/pantry.png) | [![Shelves after restoration](screens/m5/pantry-restored.png)](screens/m5/pantry-restored.png) |

[Hub](screens/m5/hub.png) · [Workshop](screens/m5/workshop.png) · [Robot cabinet](screens/m5/cabinet.png) · [Tapes](screens/m5/tapes.png) · [Clipboard](screens/m5/completed-clipboard.png) · [Ending spoiler](screens/m5/daylight.png)

Open [the offline gallery](screens/m5/index.html) from a local checkout for Russian captions and a collapsible ending.

## Run and check by hand

Use standard Godot 4.7.2. Import `project.godot`, press **F5**, select the language and choose **Enter the bunker — full content** / **Войти в бункер — все комнаты**. The terminal command from the repository root is `godot --path .`. Returning to the menu resets the world.

1. Walk from the airlock with WASD. Use LMB to pick up a supply, F to inspect it and Q to drop it. Aim at a matching section and hold LMB to place the stack. Confirm wrong shelves leave the stack in hand.
2. Carry an item across the stairs in both directions. Check room signs and compare lighting before and after crossing 30%, 70% and 100% restoration. Verify label contrast at normal distance.
3. Visit the living quarters for the CRT and robot cabinet. Buy and push the cart, then build chutes for different rooms. Check that each tray delivers to its own shelves and retains unrouteable supplies.
4. Open the clipboard with Tab. Collect a cassette and terminal log, then open their entries on the library readers. Check that robots fill their own slots and optional finds leave the required total unchanged.
5. Finish the 80 sections and walk through the lower vault. Pause and resume at the overlook, then walk back inside. The regular HUD should return. Repeat key interactions with a physical controller when available.

## Delivered

- The upper floor connects the airlock, workshop, library/radio, infirmary and living quarters. Take the central stairs down to the pantry, cold storage, armory and generator room. A sealed vault leads to daylight after required completion.
- The 200 production ItemDefs cover 128 supply types, 48 robots with distinct head/body/arm silhouette combinations, and 24 lore objects. The bunker contains exactly **7,680 required units + 72 optional finds = 7,752 instances**, 80 sections of 96 cells, 40 physical shelf groups and 40 offline Jolt piles. Ten categories use authored subcategories and bilingual labels.
- One global ownership model shares hands, cart and room-specific chute queues across rooms. Per-room read models share actual section state and retain fixed required denominators. Room restoration/rewards never count optional finds. Lamp themes apply to every room and restore each room's own authored colors.
- Hanging hooks use one depth row with top alignment. Crate bins pack columns and rest items on the highest overlapping bounds below. The earlier patterns and M1–M4 fixtures remain available.
- Collectibles move into the archive without consuming held supplies and appear in their fixed living-room cabinet slots. Lore comprises eight notes, eight cassettes and eight terminal logs. The clipboard and physical readers expose discovered records. Cassettes have original placeholder tones and transcripts. Voice acting is absent. Optional records never block the ending.
- The terminal can construct a sorting chute at each authored room entrance. Each queue routes to that room's shelves, retains unrouteable items and shares the authoritative conservation count. Tubes and flight paths use the room floor height. The cart steps up/down the real staircase. The cat returns home when the player leaves the living quarters.
- ItemImporter, ItemValidator editor dock, actual 256px transparent studio IconBaker, command-line counterparts and an original normalized glTF example. Source files remain unchanged and existing import outputs are rejected. See `ART_GUIDE.md`.
- A baked static lighting base with 483 mesh users and eight 512 × 512 texture layers and 40 verified dynamic-object probes. Nine room probes/environments and dynamic restoration lights sit above that base. The main-menu full-content entry launches `scenes/rooms/bunker.tscn`.

## Verification

The checks use Godot `4.7.2.stable.official.ed1daf0bf` and GUT 9.7.1.

| Check | Evidence / meaning |
| --- | --- |
| Domain increment | [98 tests / 3,397 assertions](verification/m5/domain/junit.xml) in the initial domain check |
| Expanded suite | [103 tests / 5,505 assertions](verification/m5/runtime/junit.xml), zero failures or skipped tests. Import, script validation and startup passed for the menu and all five gameplay scenes |
| Content validator | [200 types, nine rooms, 80 sections](verification/m5/runtime/bunker_content.log). Zero identity, localization, centered-footprint, room/section-boundary or connection errors |
| Pure required-only playthrough | 7,680 placements, 291 earned stars, all 80 sections, daylight unlocked before any optional find. 7,752 conserved after archiving all finds |
| Production adapter playthrough | [7,680 placements](verification/m5/runtime/adapter-playthrough.log) using the game’s pickup, placement and animation callbacks. The player walked through the opened door, paused and resumed before any optional pickups. After the ending the archive held 48 robots and 24 records |
| Physical navigation | [44 checkpoints](verification/m5/runtime/navigation.json) from the airlock spawn, including a ray pickup, all nine entrances, vault collision, both stair directions and two separate cart tests |
| Access | [All 7,752 item centers and 80 shelf targets](verification/m5/runtime/bunker_access.log) within reach from valid standing positions. CRT, tape player and log reader opened with gameplay interaction rays |
| Runtime regression | Nine independent chute builds/queues, repeat-build idempotence, floor-correct pipes, archive preserving carried supplies, readers, cabinet and room light-theme restoration |
| Asset pipeline | Original offset glTF normalized to a centered 0.16 m cube with 0.164 m footprint. Source hash unchanged, overwrite rejected. The initial pipeline completed in 974 ms after Godot source import. [Second catalog check](verification/m5/content/import-isolation.log) completed in 1,881 ms with matching source and original icon hashes after repeat import rejection |
| Harness failure paths | [Clean project passed](verification/m5/failure-paths/summary.log). The harness rejected an intentional failed assertion and an untyped declaration |
| Studio icons | All 200 PNGs are 256 × 256 with transparent background and visible pixels. See the [robot contact sheet](screens/m5/robots.jpg) |
| Graphics | Software OpenGL captures of the hub, workshop, pantry, cabinet, tapes, clipboard and ending. See measurements below |
| Lightmap | Genuine editor bake completed in 3 min 39 s. 483 users and 512 × 512 × 8 layers loaded headlessly. [Forward+ verification](verification/m5/content/lightmap-graphics.log) also resolved 40 dynamic-object probes |

### How to reproduce

Run these commands separately at the repository root. The final two require a graphics display. See the host workaround below for the affected Cloud VM.

```sh
./tools/check.sh
./tools/check_failure_paths.sh
godot --path . --audio-driver Dummy --rendering-method gl_compatibility --fixed-fps 60 res://tools/verify_bunker_playthrough.tscn
godot --path . --audio-driver Dummy --rendering-method gl_compatibility res://tools/profile_bunker.tscn
```

The main harness runs the pure playthrough, navigation and access checks at the end. The separate game-scene playthrough selects authored IDs programmatically, advances flight tweens in batches and suspends rasterization between captures. It checks the real vault trigger and collision, then walks forward under simulated input from z = −29 m, in front of the door. It places the player back inside to check HUD restoration. The reported 145,833 ms includes the first capture and the optional pickups, and excludes the final four captures. Script runtime cannot establish human sorting speed.

The navigation test starts at the authored spawn, picks up the first targeted supply and retains it during the continuous route. Cart checks use their own starting positions on each landing and a speed of 1.5 m/s. The separate access audit samples standing capsules in each room and casts rays up to 2.7 m against permanent architecture and interaction areas. It assumes loose supplies in front of the target can be cleared. It cannot certify a continuous walk to every stance or every pickup order.

## Defects found and corrected

- Lower-floor shelf legs previously measured height from world zero. They now use their room floor. Generated section volumes are checked against room bounds.
- Resource Transform3D serialization reversed side-shelf rotations. Corrected the matrix ordering and revalidated every section.
- Airlock shelving blocked the entrance despite a valid abstract connection graph. The physical navigation audit caught it. The center doorway is now clear and the route is part of the main harness.
- A single-room terminal/chute assumption prevented construction outside living quarters. The terminal now lists every room. Repeated construction cannot duplicate bodies/pipes.
- Chute pipes and delivery animations used a global Y height. Both now follow each room's floor.
- The cart lacked stair stepping and could lose contact at risers. It now uses bounded collision probes and requires a valid landing.
- Crate items reserved cells but could float between unequal heights. Their canonical vertical placement now follows actual overlapping support bounds.
- The generated hub lacked end caps and continuous stairwell protection. Added end walls, corridor ceilings, landing guards and sloping handrails and reran the physical route.
- Standalone SceneTree tools compiled gameplay types before autoload identifiers existed. Gameplay verification now uses ordinary tool scenes, after normal autoload initialization.
- Import/output failures and invalid startup definitions now propagate a nonzero smoke-test exit instead of leaving a stalled test process.
- A cold import of the bunker lightmap exceeded 180 seconds while software rendering ran on the two-CPU host. The editor import now has a 360-second limit. All other checks retain their 180-second limit.
- The CRT case blocked its interaction area. The enlarged target now passes an in-game ray test. The same audit opens both physical archive readers.
- HUD notifications could cover the ending. The ending now has its own layer above the normal layout, with pause, resume, return and notification expiry checks. Idle hints now announce the open vault and switch to completion after the player returns inside.
- Example CSV files were imported as translation tables. The fixture now uses the Keep importer. Explicit model imports scope new icons to the destination catalog and reject repeat writes to an existing catalog.

## Representative rendering measurements

The [measurement summary](verification/m5/runtime/performance.json) and [renderer log](verification/m5/runtime/performance.log) cover the initial 7,752-item bunker. The two-CPU Cloud host used Mesa llvmpipe, Compatibility, Low, a 1280 × 800 viewport and 0.75 configured 3D scale. No other benchmark was running.

| View | Median ms | Max ms | Median draws | Max draws | Piles hidden | Draw difference |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| hub | 788.9 | 1834.1 | 270 | 270 | 270 | 0 |
| workshop | 756.3 | 2194.2 | 378 | 378 | 369 | 9 |
| pantry | 1470.7 | 2125.9 | 263 | 263 | 248 | 15 |

The profiler freezes player and room physics for each view, so the interaction hint remains blank. Each fixed camera warmed up for 12 frames. The profiler recorded 20 successive post-draw wall-clock intervals and whole-frame draw counts. Each median averages the two middle observations. The final column subtracts the draw count after hiding loose piles for five frames from the visible median. It measures the net change in that view, including any change in visibility. Filled shelves, input latency, pickup hitches and worst-case camera paths need separate measurements. Software frame times cannot predict GPU or Deck performance.

## Graphics host limitation and workaround

The Cloud VM reports a recent Xeon model while masking AVX512-FP16. Mesa 25.0.7 with LLVM 19.1.7 inferred that instruction from the model name and crashed with `SIGILL` in `llvmpipe-0` on `vmovw`. Both OpenGL and Vulkan were affected. Disabling occlusion and reducing vector width did not fix it. A Cloud-only LLVM CPU-name interposer selects `skylake-avx512` while Mesa retains detected feature flags. Its source and the instruction backtrace are retained in `verification/m5/graphics-driver/`. Disable the Mesa shader cache for these runs as well. Previously cached machine code may still contain the unsupported instruction. The interposer is used only for these inspection runs. Normal game startup has no dependency on it.

On this host, compile the workaround and apply the environment variables only to the inspection command.

```sh
cc -shared -fPIC -O2 docs/verification/m5/graphics-driver/cpu_override.c \
  -o .artifacts/llvm_cpu_override.so
DISPLAY=:91 LP_NUM_THREADS=2 MESA_SHADER_CACHE_DISABLE=true LD_PRELOAD="$PWD/.artifacts/llvm_cpu_override.so" \
  godot --path . --rendering-method gl_compatibility res://tools/capture_bunker.tscn
```

Forward+ additionally uses the isolated Mesa Vulkan ICD documented in the earlier graphics reports. One accelerated headless navigation run concurrent with software Vulkan shader compilation emitted a Jolt job-pool warning. The harness rejected that run. Shelf frames now use a single compound body per section. Repeated navigation and full checks passed. The [warning](verification/m5/runtime/contention-warning.log) remains recorded because its root cause is unproven. The lightmap editor still emitted the previously observed outside-tree `get_node()` shutdown error and seven leaked Texture RIDs. Compatibility still emits the unsupported V-Sync warning. These diagnostics remain open.

## Remaining acceptance gates

- Software rasterization cannot establish the GTX/RX/Deck FPS or <4 ms hitch budgets.
- Human start-to-finish sorting, comfort/readability and physical controller/Deck measurements remain unverified. Automated transactions and navigation are separate evidence.
- No purchased asset pack was supplied. The original glTF proves the static import/replacement mechanism. Arbitrary FBX/material rigs require their own import and visual validation.
- M4 real-human upgrade pacing/manual utility checks, M3 renderer diagnostics and M2 strict timing gates remain open. No previous limitation is implicitly closed by this milestone.
- World saves, full rebinding, final audio/UI/localization polish belong to M6. Exiting the bunker currently resets world progress. Full photo mode/Steam/exports remain M7.
