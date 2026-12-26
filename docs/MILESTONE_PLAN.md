# Deep Shelter — Milestone Plan

M0–M6 are implemented. [M7](M7_REPORT.md) is in progress. Manual gameplay, hardware measurements and the previous acceptance limits remain open.

## Working agreement

1. Review this plan and `ARCHITECTURE.md` before implementation.
2. Implement one milestone at a time. Stop after its report; start the next only when the user says so.
3. Keep architecture, this plan and the backlog current. No unfinished in-scope stubs or hidden deferrals.
4. Use small logical commits after verification. The user supplied and authorized `StraightLine-Slava/deep-shelter`; push there when requested. Do not create other remotes, force-push or rewrite shared history implicitly.
5. After every meaningful code/configuration/content change, run headless import and the relevant GUT suite. Fix errors and warnings before reporting completion.
6. Record exact verification commands, results, engine/dependency versions and honest hardware limits. An unmeasured criterion remains pending.

## M0 — Foundation

### Documentation checkpoint (current)

- [x] Read the complete user brief.
- [x] Inspect the workspace for existing project files and instructions.
- [x] Write `docs/ARCHITECTURE.md`.
- [x] Write `docs/MILESTONE_PLAN.md`.
- [x] User review before coding.

The documentation checkpoint was approved before implementation. Current results are in `docs/M0_REPORT.md`: 26 passing GUT tests, clean headless checks, cold-copy and negative-path verification, and software-rendered UI captures. No target performance result is claimed.

### Implementation sequence (delivered)

**Commit 1: Project and verification harness**

- Verify and pin latest stable Godot 4.x and compatible GUT; record versions, checksums and licenses.
- Initialize the project/folder structure, ignore generated caches, retain importable source assets and configure Forward+ and built-in Jolt.
- Enable first-party warnings as errors, including untyped declarations, using settings verified on that release.
- Install pinned GUT and implement `tools/check.sh`: headless import → GUT suite → startup smoke, with failure propagation and saved logs.
- Add a meaningful minimal scene lifecycle test so the first harness run proves code execution, not merely discovery of zero tests.
- Run import and tests.

**Commit 2: Typed services and data boundary**

- Add EventBus, Settings, ItemDB, GameState, SaveManager and AudioDirector with the bounded M0 responsibilities in the architecture.
- Add explicit bootstrap sequencing, typed errors/results and a clear startup failure display.
- Add minimal item/category schemas and deterministic catalog loading/validation. Empty playable content is intentional in M0; fixtures cover valid and rejected entries.
- Implement settings defaults, validation and basic separate-file round-trip; add audio buses and apply gains.
- Expose session lifecycle and save capability state without fake persistence methods. Save/load itself remains M6.
- Test catalog duplicates/references, settings validation/persistence, initialization and clean session reset. Run import and tests.

**Commit 3: Input foundation and runnable shell**

- Configure semantic input actions for movement, look, sprint, crouch, jump, interact, drop, inspect, clipboard, pause, UI navigation and debug display.
- Include keyboard/mouse, gamepad sticks/buttons and RT trigger, with explicit deadzones and separate look sensitivities. Validate required bindings and action names.
- Provide a minimal localized foundation screen identifying the build and service readiness, with keyboard/gamepad UI navigation. It is not the M1 graybox or the final 3D main menu.
- Establish Settings contracts for FOV, head bob, motion reduction and remapping data. Deliver user-facing rebinding editor in M6; do not imply it is usable in M0.
- Add a diagnostic input view for device detection, analog values and contextual prompt switching.
- Run import, GUT and startup smoke, then inspect the editor and running shell where graphics are available.

**Commit 4: Handoff documentation**

- Write README run instructions, `docs/BACKLOG.md`, dependency provenance and M0 verification evidence.
- Update both planning documents to describe what actually shipped.
- Run final checks and inspect repository status. Commit only intended project files.

### Acceptance

- Project opens without parse/import errors or warnings.
- All six autoloads initialize in a deliberate order and expose real M0 behavior.
- Required keyboard and gamepad actions exist; connected-device testing is recorded separately from binding tests.
- GUT discovers and passes the expected tests headless; deliberate validation failures are asserted cleanly.
- `tools/check.sh` exits successfully on the good project and demonstrably propagates test failure through a temporary isolated test fixture.
- Startup smoke completes cleanly. Record any unavailable editor/GPU/controller checks as pending rather than claiming complete acceptance.

### M0 report format

Report what was built, exact run/test commands, manual checks, known issues and the next proposed step. Include commit IDs and concise check results. Stop before M1.

## M1 — Core loop in a graybox room

Delivered: controller, complete interaction loop, three allocator patterns, ten item types/three categories, thirty instances, section completion and feedback, plus pause camera settings. All 46 tests (949 assertions) pass. A graphics-backed scripted run places all items and captures the actual room. See `M1_REPORT.md`, `ART_GUIDE.md`, `screens/m1/` and `verification/m1-junit.xml`. The cloud software-renderer measurement does not meet or establish the target-hardware 60 FPS criterion; manual comfort/controller acceptance is unverified.

Implementation sequence: (1) typed item/shelf resources, deterministic three-pattern allocator and ownership transactions with tests; (2) data-authored room, ten item types, controller and interaction presentation; (3) integration/input/visual checks and milestone report. The original M1 delivery used individual nodes; M2 has now replaced the world and shelf representations with MultiMesh. Section capacity is derived from the authored cell grid, with footprints consuming whole cells. Stacked rows taper to form a can pyramid. A canonical ID ordering rebuilds layouts independently of pickup order.

Deliver a smoothly accelerating CharacterBody3D controller, sprint/crouch/jump/step-up, configurable camera and gamepad aim assistance. Build target queries, hover feedback, pickup/carry/place/drop/inspect, held-stack motion, wrong-category feedback, contextual prompts and section completion. Include generated material SFX and basic motion/particle feedback now, with final polish later.

Create 10 item types across three categories through the placeholder pipeline. Implement three allocator patterns: front-to-back, stacked and leaning books. Full ItemDef fields, label-readable visuals and shared individual/batched asset contracts must be exercised by these examples. Sweep input exists with a data gate for the later upgrade.

Acceptance: allocator tests prove deterministic layout, bounds, nonoverlap, mixed-item grouping and capacity; ownership tests prove no loss/duplication; mouse and gamepad loop feels good; measured 60 FPS in the graybox on documented hardware. Record manual feedback and settings behavior. Stop before M2.

## M2 — Scale technology

Implemented: offline Jolt baking with cancellation/timeout and atomic output, four genuinely sleeping 2,500-body bakes, shared label/render resources, MultiMesh world/shelves, stable swap mappings, spatial hash and incremental nearest-K collider allocation, bounded fake settling, 16 reusable loose bodies and a playable 10,000-item stress scene. The suite now contains 69 tests, including natural sleep/recycling, saturation safety, interruption and cross-pile conservation. Detailed results and run instructions: `M2_ATLAS_REPORT.md`, `PERF_ATLAS.md`, `ART_GUIDE.md`.

**Atlas follow-up implemented.** Physical batches now share a geometry table/material atlas and use at most two triangle budgets per pile/section. The ten-type scene measures eight item draws; the strengthened 160-variant, four-pile/80-section audit measures 168. The original per-type/per-surface limitation is addressed in these workloads. `M2_ATLAS_REPORT.md` and `PERF_ATLAS.md` retain the measured increase in software-rendered frame time and all timing maxima. **Overall performance acceptance is still open:** reference GPU/Deck and strict <4 ms hitch validation are pending. The user subsequently authorized M3.

Deliver offline PileBaker/PileData, MultiMesh piles and shelf rendering, stable instance maps, spatial hashing, amortized proximity colliders, fake settling and temporary dropped-body recycling. Include pool exhaustion behavior and interruption tests.

Create a 10,000-item stress scene with realistic type/material diversity and dense near-player interactions. Profile rendering, memory and pickup/place paths after warmup and from cold state. Verify picking after removals, cross-pile ownership and deterministic shelf reconstruction.

Acceptance: 10k items, under 200 item draw calls in the defined representative visible workload, pickup/place hitch below 4 ms, and reproducible `docs/PERF.md` evidence including hardware, settings and measurement method. If all-bunker diversity breaks the goal, report the measured limitation and proposed batching change before accepting M2. Stop before M3.

## M3 — Visual vertical slice

Implemented and audited: independently playable modular pantry, baked base/probes, four restoration stages, six shader roles, five graphics profiles and debug controls. See `M3_REPORT.md`, `PERF_M3.md` and the matched-camera stage gallery. Automated checks and software Forward+ captures do not close actual Deck, physical-controller or warning-free graphics acceptance. Stop before M4.

Build one pantry from the modular placeholder kit with cream/green walls, warm tungsten and cool teal practicals, stencil signage, readable labels and intentional wear. Deliver baked LightmapGI base, room reflection probe, fog, decals, dust/interaction particles and the specified outline, scanner, compass, CRT, category plate and dust-layer shaders.

Implement all four restoration stages and debug forcing, staged 3–5 second transitions, environment interpolation and quality presets (Low/Medium/High/Ultra/Deck). Implement graphics setting controls needed to assess these presets; complete settings UX remains M6. Record the dynamic-light/baked-base choice and any measured exceptions. Establish `docs/ART_GUIDE.md` and finalize asset replacement standards.

Acceptance: matched-camera screenshots for stages 0–3 under `docs/screens/`, clean visual checks on all presets, MultiMesh hover proof, and Deck preset measurements on actual Steam Deck hardware. Cloud GPU captures may supplement but cannot replace Deck results. Record unavailable hardware as a blocking acceptance item. Stop before M4.

## M4 — Progression

Implemented: a separate 60-item/six-section workshop, 17 upgrade families/23 levels, transactional rewards/storage, physical terminal/cart/chute, timed scanner, shelf compass, comfort unlocks, clipboard and 20 internal achievements. The 93-test suite passes. Typical/conservative simulations meet the declared timing targets; real human pacing and physical-input acceptance remain open. See `M4_REPORT.md` and `screens/m4/`. Stop before M5.

Deliver the data-driven stars economy, discovery/completion idempotence, tier gates at 25%/60%, upgrade terminal, all upgrade mechanics, clipboard and internal achievements. Include the physical sorting chute, cart, and functional late-game comfort/cosmetic unlocks. Use representative placeholder content for radio themes, posters and the cat. Photo-mode unlock integration can be tested here; full camera/photo functionality is explicitly M7.

Create deterministic pacing simulations with documented search/travel/placement assumptions and purchase order, including conservative scenarios. Economy data must be tuned through resources, not special cases in the simulator. Account for completion rewards and the fixed per-100-item trickle.

Acceptance: first purchase under seven minutes (aiming for five to seven), no inter-purchase gap above 15 minutes through 90%, tests for progression math/prerequisites/reward replay, and manual proof that every delivered upgrade works. Report simulator assumptions alongside its results. Stop before M5.

## M5 — Full bunker content

Implemented: nine rooms/two floors, 200 production ItemDefs, 7,752 instances, 80 sections, 48 robots/24 optional records, daylight ending, final patterns and import/validation/icon tools. Current verification and unresolved acceptance are recorded in `M5_REPORT.md`. The user authorized M6 after this handoff.

Complete the hub/spoke bunker, all rooms, two floors and the sealed final chamber. Generate at least 150 ItemDefs, author 7,000–9,000 placed/scattered items and bake piles. Keep section sizes within the content budget. Add all 48 distinct placeholder tin robots, cabinet progression, 24 lore entries, optional playback/reading and the daylight ending.

Complete remaining hanging-hook/crate-bin allocator patterns, ItemImporter, ItemValidator dock and IconBaker. Validate purchased-asset replacement through a representative supported model. Expand art/authoring documentation with the process for adding an item in under two minutes.

Acceptance: full start-to-finish playthrough, zero content validator errors, accessible required items, reachable ending without optional lore, representative performance regression checks and reproducible content counts. Stop before M6.

## M6 — Audio, UI, saves, settings and localization

Implemented three explicit bunker slots, worker writes, migration, backup recovery, restart tests, night entrance, localized control remapping, HUD accessibility, room audio and tape ducking. See [M6 evidence](M6_REPORT.md).

Deliver full ambience/music/SFX and tape ducking; polished HUD/clipboard/upgrade UI; 3D main menu; all settings and key rebinding; full English/Russian localization and glyph coverage.

Implement three save slots, versioned JSON/debug and compressed/release encoding, typed snapshot boundaries, backups, recovery, timed/room/quit autosave, separate settings storage and real v1 migration fixtures. Wire all existing gameplay state into persistence. Do not use migration placeholders as a substitute for tested behavior.

Acceptance: save round-trip/migration/corruption/recovery tests, inventory and world conservation across reload, localized strings, functioning keyboard/gamepad rebinding and restart persistence, safe interrupted audio/UI flows, and measured save-time evidence. Stop before M7.

The [visual follow-up](VISUAL_REVIEW.md) covers the requested lighting, surface and supply revisions to existing rooms. M6 manual and target-hardware checks remain open.

## M7 — Ship preparation

Work started after the M6 visual follow-up. Photo mode is playable. Unsigned Windows and Linux x86_64 test builds use the [desktop export workflow](DESKTOP_BUILDS.md). The Windows ZIP includes a bilingual guide and a windowed OpenGL launcher. [Lighting checks](M7_REPORT.md#bunker-lighting) cover the landings, stairs and shelf labels. A startup test verifies the existing Deck default and manual quality override. The bunker HUD shows room progress, carry destinations and context-sensitive controls. Synthetic controller tests cover input prompts across scenes, disconnects and manual resume. Linux interruption tests cover 36 writer exits and a four-launch bunker restart check. The [Steam target](steam/README.md) adds optional achievements, Rich Presence and manual Steam Cloud backups. Live service validation, including cross-device sync and conflicts, remains open. See [current evidence](M7_REPORT.md).

Integrate version-compatible GodotSteam achievements, cloud saves and rich presence. Add Deck preset detection/override, full photo mode, crash-safe save fault-injection checks, Windows/Linux export presets and build automation. Audit licenses, input glyphs, fonts, optional effects defaults and asset provenance.

Acceptance: clean exports run on fresh target machines; Steam integration works with supplied app configuration; cloud conflict/recovery behavior is tested; a 30-minute representative play session produces zero warnings/errors; desktop and Deck frame budgets, load/save timings and gamepad UX are measured. Deck Verified-quality is a target, not a claim of Valve certification.

Release dependencies such as Steam credentials/app ID, licensed art/audio and physical hardware are recorded explicitly when needed. No publishing or commercial-release action is implied by local build work.

## Scope decisions and outstanding evidence

- The user reviewed and approved these two documents before M0 coding.
- M0 defines all named autoloads but implements only genuine foundation behavior. Save persistence belongs in M6.
- Placeholder generation starts in M1; bulk import, validation dock and icons are complete by M5.
- Baseline interaction feedback starts in M1; M3 delivers visual quality, M6 delivers final audio/UI coverage.
- Runtime restoration uses baked base plus dynamic stages initially; validate in M3.
- Godot 4.7.2 and compatible GUT 9.7.1 are pinned and verified. Engine warning settings and Jolt are tested. The Cloud host now runs software OpenGL and Vulkan through an isolated Mesa llvmpipe driver; target GPU and physical-controller checks remain pending.
- Performance targets remain acceptance gates until measured on appropriate hardware; headless success cannot establish them.
- Changes to these decisions are recorded with reasons and affected acceptance criteria before the corresponding milestone is closed.

## M3 authorization and implementation — 2026-12-12 to 2026-12-13

The user authorized continuation after the M2 atlas report. Build an independently selectable pantry slice using the existing interaction domain. Room-owned Resources define four restoration stages (30%, 70%, 100%), transition timing, practical-light levels, grading, fog, ambient life and audio. Use one baked base with dynamic practicals. Five data-defined quality profiles control supported renderer features, scaling, LOD, particles and visibility. A debug panel exposes stage forcing and shader previews without granting progression upgrades. Keep the M1 training and M2 stress fixtures intact. Actual Deck/reference GPU performance remains an external acceptance gate.
