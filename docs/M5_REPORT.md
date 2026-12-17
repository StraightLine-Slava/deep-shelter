# M5 — Full bunker implementation and self-audit

Status: implemented content and runtime, verification in progress. M6 has not started. This report distinguishes automated coverage from manual and target-hardware acceptance; all earlier milestone limitations remain open unless explicitly closed below.

## Delivered

- Nine authored rooms on two floors around a shared hub and physical staircase: airlock, workshop, library/radio, infirmary, living quarters, pantry, cold storage, armory and generator room. A sealed vault leads to daylight after required completion.
- 200 production ItemDefs: 128 supply types, 48 robots with distinct head/body/arm silhouette combinations, and 24 lore objects. The bunker contains exactly **7,680 required units + 72 optional finds = 7,752 instances**, 80 sections of 96 cells, 40 physical shelf groups and 40 offline Jolt piles. Ten categories use authored subcategories and bilingual labels.
- One global ownership model shares hands, cart and room-specific chute queues across rooms. Per-room read models share actual section state and retain fixed required denominators. Room restoration/rewards never count optional finds. Lamp themes apply to every room and restore each room's own authored colors.
- Hanging hooks use one depth row with top alignment. Crate bins pack columns and rest items on the highest overlapping bounds below. The earlier patterns and M1–M4 fixtures remain available.
- Collectibles move into the archive without consuming held supplies and appear in their fixed living-room cabinet slots. Lore comprises eight notes, eight cassettes and eight terminal logs; the clipboard and physical readers expose discovered records. Cassettes have original placeholder tones and transcripts, not voice acting. Optional records never block the ending.
- The terminal can construct a sorting chute at each authored room entrance. Each queue routes to that room's shelves, retains unrouteable items and shares the authoritative conservation count. Tubes and flight paths use the room floor height. The cart steps up/down the real staircase; the cat returns home when the player leaves the living quarters.
- ItemImporter, ItemValidator editor dock, actual 256px transparent studio IconBaker, command-line counterparts and an original normalized glTF example. Source files remain unchanged and existing import outputs are rejected. See `ART_GUIDE.md`.
- A baked static lighting base with 483 mesh users and eight 512 × 512 texture layers. Nine room probes/environments and dynamic restoration lights sit above that base. The main-menu full-content entry launches `scenes/rooms/bunker.tscn`.

## Verification completed so far

The pinned engine remains `4.7.2.stable.official.ed1daf0bf`; GUT remains 9.7.1.

| Check | Evidence / meaning |
| --- | --- |
| Domain increment | 98 tests / 3,397 assertions; committed under `verification/m5/domain/` |
| Expanded suite | 102 tests passed before the final documentation/lighting pass; final rerun recorded below when complete |
| Content validator | 200 types, nine rooms, 80 sections; no identity, localization, centered-footprint, room/section-boundary or connection errors |
| Pure required-only playthrough | 7,680 placements, 291 earned stars, all 80 sections, daylight unlocked before any optional find; 7,752 conserved after archiving all finds |
| Production adapter playthrough | Real pickup/place adapters, shelf reconstruction, animation callbacks, archive and ending; 7,680 placements, 48 cabinet entries and 24 records; final physical controller walk through the opened door; 73,522 ms in the recorded headless run |
| Physical navigation | 39 continuous input-driven checkpoints, all nine entrances, both stair directions and cart ascent/descent; capsule/gravity/step-up collisions remain enabled |
| Runtime regression | Nine independent chute builds/queues, repeat-build idempotence, floor-correct pipes, archive preserving carried supplies, readers, cabinet and room light-theme restoration |
| Asset pipeline | Original offset glTF normalized to a centered 0.16 m cube with 0.164 m footprint; source hash unchanged, overwrite rejected; actual icon/import/validation pipeline completed in 974 ms after Godot source import |
| Studio icons | All 200 PNGs are 256 × 256 with transparent background and visible pixels; robot contact sheet inspected |
| Initial graphics | All rooms, staircase and locked vault captured using actual software OpenGL rendering; not a GPU/Deck performance result |
| Lightmap | Genuine editor bake completed in 3 min 39 s; headless verifier resolved 483 users and 512 × 512 × 8 layers |

The adapter playthrough selects authored IDs programmatically. It does **not** claim a human sorting session, physical ray reachability of every one of the 7,752 items, or human pacing. The separate navigation audit starts from a declared landing fixture; it does not teleport between its room checkpoints. Cart tests establish their own initial fixture at each landing. Test-only upgrade setup in the adapter regression is not economy acceptance evidence.

## Defects found and corrected

- Lower-floor shelf legs previously measured height from world zero. They now use their room floor; generated section volumes are checked against room bounds.
- Resource Transform3D serialization reversed side-shelf rotations. Corrected the matrix ordering and revalidated every section.
- Airlock shelving blocked the entrance despite a valid abstract connection graph. The physical navigation audit caught it; the center doorway is now clear and the route is part of the main harness.
- A single-room terminal/chute assumption prevented construction outside living quarters. The terminal now lists every room; repeated construction cannot duplicate bodies/pipes.
- Chute pipes and delivery animations used a global Y height. Both now follow each room's floor.
- The cart lacked stair stepping and could lose contact at risers. It now uses bounded collision probes and requires a valid landing.
- Crate items reserved cells but could float between unequal heights. Their canonical vertical placement now follows actual overlapping support bounds.
- The generated hub lacked end caps and continuous stairwell protection. Added end walls, corridor ceilings, landing guards and sloping handrails; reran the physical route.
- Standalone SceneTree tools compiled gameplay types before autoload identifiers existed. Gameplay verification now uses ordinary tool scenes, after normal autoload initialization.
- Import/output failures and invalid startup definitions now propagate a nonzero smoke-test exit instead of leaving a stalled test process.

## Graphics host limitation and workaround

The Cloud VM reports a recent Xeon model while masking AVX512-FP16. Mesa 25.0.7 with LLVM 19.1.7 inferred that instruction from the model name and crashed with `SIGILL` in `llvmpipe-0` on `vmovw`. Both OpenGL and Vulkan were affected; disabling occlusion and reducing vector width did not fix it. A Cloud-only LLVM CPU-name interposer selects `skylake-avx512` while Mesa retains detected feature flags. Its source and the instruction backtrace are retained in `verification/m5/graphics-driver/`. It is not loaded by the game or shipped as a game dependency.

Compile and use only on this affected inspection host:

```sh
cc -shared -fPIC -O2 docs/verification/m5/graphics-driver/cpu_override.c \
  -o .artifacts/llvm_cpu_override.so
DISPLAY=:91 LP_NUM_THREADS=2 LD_PRELOAD="$PWD/.artifacts/llvm_cpu_override.so" \
  godot --path . --rendering-method gl_compatibility res://tools/capture_bunker.tscn
```

Forward+ additionally uses the isolated Mesa Vulkan ICD documented in the earlier graphics reports. The lightmap editor still emitted the previously observed outside-tree `get_node()` shutdown error and seven leaked Texture RIDs. Compatibility still emits the unsupported V-Sync warning. These are recorded diagnostics, not a warning-free graphics acceptance claim.

## Remaining acceptance gates

- Final graphics inspection and representative draw/frame measurements are being recorded; software rasterization cannot establish the GTX/RX/Deck FPS or <4 ms hitch budgets.
- Human start-to-finish sorting, comfort/readability and physical controller/Deck measurements remain unverified. Automated transactions and navigation are separate evidence.
- No purchased asset pack was supplied. The original glTF proves the static import/replacement mechanism; arbitrary FBX/material rigs require their own import and visual validation.
- M4 real-human upgrade pacing/manual utility checks, M3 renderer diagnostics and M2 strict timing gates remain open. No previous limitation is implicitly closed by this milestone.
- World saves, full rebinding, final audio/UI/localization polish belong to M6. Exiting the bunker currently resets world progress. Full photo mode/Steam/exports remain M7.
