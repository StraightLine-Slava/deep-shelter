# M4 — Progression handoff, 2026-12-14

Status: **implementation delivered; manual acceptance remains open**. The user authorized M4 after M3. This milestone adds a playable progression workshop and deterministic economy simulations. It does not claim a completed bunker, measured human pacing or target-hardware performance. M5 has not started.

## Play and inspect

Open the project in pinned Godot **4.7.2.stable.official.ed1daf0bf**, press F5 and select **Enter the pantry — upgrades**. The workshop has 60 items and six sections, with two sections per category. M1 training (30), M2 stress (10,000) and M3 visual pantry (30) remain independent scenes.

Aim at the CRT to the right of the shelves and press LMB/RT. Tab/Y opens the clipboard. R/RB activates the purchased scanner; L/LB toggles the flashlight. Interact with the cart or chute to deposit/retrieve items. The cart menu starts/stops pushing. Build the purchased chute from the terminal; it retains unknown categories until a section of that category has been completed.

The small workshop earns **20 stars**: three discoveries, six sections, three shelves worth two each, and a five-star room reward. It cannot naturally fund the entire **274-star** catalog. **Esc → Graphics / restoration → Developer: grant test stars once** grants 500 test stars once; sort 36 items to unlock tier 3. The terminal/clipboard explicitly marks this test session, and the grant is tracked separately from earned currency. It is not used in pacing simulations. This is a development fixture; a full economy playthrough needs M5 content.

## Delivered behavior

| System | Implementation and evidence |
| --- | --- |
| Economy | Section +1, shelf +2, room +5, first category +1, every 100 committed placements +1 globally. Tier gates at 25% and 60%. Idempotent receipts, prerequisite/currency checks and expected-level purchase replay protection. |
| Carry / movement | Capacity 8/12/20, Sweep Pickup, walk/sprint ×1.2, jump velocity ×1.25, five-metre Label Reader, Mixed Satchel. Mixed placement selects a matching carried item. Label reading does not increase pickup reach. Held visuals are bounded to six; ownership counts the full stack. |
| Search | Magnet radii 2/3/4 m, same-type collection with architecture line-of-sight checks; nearest available matching shelf glow and HUD direction/distance; scanner reveals small items through walls for three seconds with a ten-second cooldown. Hover and scanner flags coexist in shared batches. |
| Utilities | 120-item collision-aware pushable cart, bounded visible cargo, 80-item sorting chute queue and visible tube transit. Unknown/full categories remain retrievable. World, hands, storage and shelves share one conservation model. |
| Comfort | Two generated original radio loops, two lamp themes, poster, following collision-aware placeholder cat and flashlight tint. Choices cycle/toggle at the terminal. Radio remains tied to the restored room audio stage. |
| Interface | Physical CRT interaction, pausing terminal, localized costs/rejection reasons, rooms/categories clipboard, 48-slot collectible tracker, discovered lore transcripts and 20 internal achievements. Verified pickups populate collectible/lore data; their actual full content is M5. |
| Photo boundary | Purchased entitlement is functional and tested. Full photo camera remains M7, as specified in the approved plan. |

There are **17 upgrade families / 23 purchasable levels**. Costs, effects, achievements, the workshop layout and radio source frequencies are authored in `data/authoring/m4.json`; `tools/build_progression.py` reproduces their generated assets. Runtime timing/placement tuning lives in `data/tuning/progression.tres`. The runtime validates tuning/catalog data before activating controls.

## Verification

- `./tools/check.sh`: **93 tests, 3165 assertions, all passed**, plus import, first-party typed-script validation, menu/training/stress/pantry/workshop startup and lightmap linkage. GUT remains pinned to 9.7.1.
- Integration tests sort all 60 workshop items using actual picking rays, verify all purchased effects, reject stale UI button activation, test long-range label-only targeting, exercise cart/magnet/scanner/compass and category-gated chute delivery, move the cart and cat through CharacterBody physics, and confirm conservation.
- Pure tests cover reward replay, exact tier boundaries, purchase prerequisites/balance/replay, storage capacity and failed placement, mixed carrying, collectible/lore archive idempotence, invalid catalog/tuning rejection and both pacing scenarios.
- `./tools/check_failure_paths.sh`: clean import/test/startup in an isolated cold copy, then deliberate failing-assertion and untyped-script rejection. See retained logs in `verification/m4/` for the final result.
- `python3 tools/build_progression.py`: byte-for-byte regeneration verified for authored Resources, scene, CSV and radio assets.
- `godot --headless --path . --script tools/simulate_pacing.gd`: raw transaction/purchase timelines retained in `verification/m4/pacing.json`.
- `tools/capture_progression.gd`: real renderer captures at 1280×800, Compatibility Low and **Forward+ Medium**, on software Mesa llvmpipe/LLVM 19.1.7. Twelve captures per run; the main gallery retains the Forward+ sequence. It verifies CRT ray interaction, panel bounds and 60-item conservation. Shader screenshots place the camera behind the opaque front wall. Chute transit is paused halfway for the still; scanner expiry is tested separately. See [gallery](screens/m4/index.html).

The graphics sequence uses the visibly marked test budget and scripted actions. It is not a human/controller playtest or a performance benchmark. The run used two CPU equivalents / 8 GiB and software rendering; no target FPS claim is made.

## Pacing and assumptions

| Scenario | First purchase | Largest gap through 90% | Time to 90% |
| --- | ---: | ---: | ---: |
| Typical | 6.31 min | 11.41 min | 106.32 min |
| Conservative | 6.85 min | 12.28 min | 113.82 min |

Both meet the declared simulated targets: first purchase below seven minutes, no gap above fifteen minutes through 90%. Both buy all 23 levels, earn 290 stars, spend 274 and retain 16. The final purchase occurs at 96.25% completion. The maximum-gap calculation includes the interval from the last purchase to 90%.

The hypothetical layout has eight rooms of 1000 items, 80 sections, 40 shelves and ten categories. The simulator executes actual organizing, reward and purchase transactions; this layout is not the M5 bunker. Purchase order and timing assumptions are explicit Resources in `data/progression/pacing_*.tres`.

| Assumption | Typical | Conservative |
| --- | ---: | ---: |
| Onboarding | 30 s | 30 s |
| Search per item before upgrades | 1.15 s | 1.35 s |
| Round trip per carried batch | 8 s | 8.5 s |
| Pickup / placement | 0.18 / 0.075 s | same |
| Terminal visit / room transition | 8 / 25 s | same |
| Initial carrying capacity | 4 | 4 |

Sweep divides search time by the square root of capacity; magnet divides it by `1 + radius × 0.1`; scanner applies a 0.85 factor. Speed and cart capacity amortize travel. The chute receives no speculative throughput bonus. These are declared modeling assumptions, not measured player behavior. The conservative scenario is a modest slowdown, not a worst-case human estimate. Human pacing and alternate purchase strategies still require playtesting.

## Self-audit corrections

- Expanded the separate M4 fixture to six sections so a completed category can still have an empty destination for the chute. Original training/stress/M3 fixtures were preserved.
- Deep-copy negative catalog fixtures using `DEEP_DUPLICATE_ALL`; corrupting a test UpgradeDef can no longer contaminate the shared catalog.
- Moved room/storage and simulator mutations out of `assert`: release builds must execute these operations when assertions are removed. This is a source correction, not a claim that a release export has been tested; export validation remains M7.
- Changed scanner/hover overlay accounting to preserve both flags and reveal scanned geometry through walls; verified on both renderers.
- Removed a network dependency in headless checks: the isolated GUT update cache is seeded from its pinned vendored compatibility table with the current timestamp. No addon source was changed, and warnings are still rejected. A failed online GUT update previously interrupted the cold-copy check.

## Open acceptance gates and retained limitations

- **Manual proof of every upgrade on physical input, human pacing, 30-minute comfort session and Steam Deck/reference GPU measurements remain open.** Automated and software-rendered evidence cannot close these gates.
- Forward+ capture still reports the known M3 **seven leaked Texture RIDs at shutdown**; Compatibility reports unsupported V-Sync control. The earlier editor bake `get_node` shutdown diagnostic remains unresolved. No warning-free graphics acceptance is claimed.
- M2 strict <4 ms interaction hitch and target frame-time gates remain open. M3 profile/hardware limits are preserved in `M3_REPORT.md` and `PERF_M3.md`.
- Placeholder cart/cat/pipe art and terminal presentation are functional; final UI/audio/localization polish remains M6. The cat follows directly with collision handling; it has no whole-bunker navigation yet.
- World save/load remains M6: leaving the scene resets progression. Full bunker, 48 collectible assets, 24 lore entries and ending remain M5. Full photo camera and platform exports remain M7.

Implementation commits: `c01f763` (transactional domain/pacing) and `5eb8a32` (playable adapters, fixtures, interface and verification harness). Evidence hashes are in `verification/m4/manifest.json`.

M4 stops here for review. The next authorized milestone would be M5; it has not begun.
