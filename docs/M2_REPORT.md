# M2 — Scale technology

Historical M2 baseline. The subsequent atlas follow-up and current status are in [M2_ATLAS_REPORT.md](M2_ATLAS_REPORT.md).

Handoff date: **2026-12-12**. Systems are implemented and automated functional checks pass. **Performance acceptance remains open**: the full-diversity draw-call audit exceeds the budget, observed timing maxima exceed 4 ms, and target GPU/Steam Deck validation is unavailable. M3 has not started.

## Delivered

- Offline `@tool` PileSpawner/PileBaker workflow with area, weighted mix, count, seed and stable-ID range. Baking runs in an isolated process/world, waits for actual Jolt sleep, records transforms/metadata and atomically replaces output. Cancellation and timeout preserve the previous bake.
- Four 2,500-item piles, all genuinely simulated to sleep: seeds 1986–1989, 279 / 348 / 280 / 282 physics frames. Their 10,000 transforms are committed; runtime never simulates the original piles.
- Shared bilingual PNG labels and static render descriptors. No runtime per-item SubViewports. Replacement wrapper scenes are baked as data; unsupported dynamic/skinned structures are rejected.
- Dense MultiMesh batches with stable ID ↔ instance index maps, swap removal, hidden instances and custom flags. Piles and shelves have no per-item visual nodes after placement. Held/flying and hovered representations remain deliberately small and temporary.
- Spatial hash, incremental nearest-K search, 256 pooled StaticBody proxies within roughly five meters, 192 scan candidates and at most 24 new bindings per physics frame. Aiming reserves potentially occluding items before raycasting; overload delays selection rather than picking through omitted colliders.
- Conservative fake settling of a bounded neighborhood, synchronized renderer/hash/collider transforms, and safe interruption when an animated item is removed. Unbound static neighbors are included as supports.
- Sixteen reusable temporary dropped RigidBodies, natural-sleep conversion into a loose MultiMesh pile, and a 12-second bounded freeze/convert fallback for persistent contact jitter. Pool exhaustion leaves the carried stack owned by the inventory and shows feedback.
- Both the original sorting room and a new playable 10,000-item stress room use the same interaction/domain adapters. Three 120-cell stress sections exercise canonical full-capacity placement. That fixture intentionally has 360 shelf slots, not a complete 10,000-item campaign.
- Reproducible graphics/headless/cold-command profiling, actual MultiMesh buffer checks and a separate 160-type rendering audit. See `PERF.md` for complete methods, measurements and limitations.

## Verification

`./tools/check.sh`: **61 tests, 1,379 assertions**, no failed/skipped/deprecated cases and no headless engine warnings/errors. The harness imports, validates every first-party script, runs GUT, and independently starts the menu, 30-item room and 10,000-item room.

Coverage includes stable swap mappings, hidden/grown batches, negative spatial cells, incremental query budgets, motion/deletion during a scan, cross-pile duplicate rejection, nearest-pool saturation, ray occlusion safety, real ray identity after removal, natural dropped-body sleep/recycling, pool exhaustion, cancellation/timeout of real physics bakes, interrupted settling/flights, canonical 120-cell reconstruction and all previous controller/core-loop checks. The full stress fixture retains all 10,000 IDs after transfers between separate piles and shelves.

`./tools/check_failure_paths.sh` passes on a **fresh cache-free project copy**, then correctly rejects an intentional failing test and an untyped script. Evidence: `verification/m2-junit.xml`, `verification/m2/failure-paths.txt` and the raw performance JSON/log files in `verification/m2/`.

Graphics-backed scripted runs exercised 120 actual ray-selected pickup/place pairs, then filled a section to 120, conserved 10,000 IDs and verified real MultiMesh transform/custom-data buffers. Screenshots are in `screens/m2/`. A second graphics-backed run also completed the original room at 30/30 items, 3/3 sections and three stars with batched shelves; close-up inspection and completed-shelf captures are included. These are engine-driven checks, not a claim of a manual gamepad/comfort playtest.

## Performance outcome

The ten-type/four-pile fixture measures **96 item draw calls** (142 total minus 46 non-item calls). Adding placed batches for all ten types gives 120 item surfaces; the final observed scene has 169 total draw calls including feedback. There are 800 scene descendants, not 10,000 item nodes. Engine static memory after graphics warmup is approximately 102.7 MiB; this is not total RSS/VRAM.

The separate synthetic 160-type audit measures **384 item draw calls**, even with only one batch per type and no shadows. It repeats ten visual recipes to isolate the type/batch multiplier and does not claim 160 finished content assets. This fails the whole-bunker <200 target and shows why the ten-type success cannot close acceptance.

Graphics-backed synchronous command p95: pickup 1.699 ms, placement 2.045 ms; observed maxima are 6.135 ms and 3.908 ms. The fill-to-120 path reaches 16.561 ms maximum. These wall-clock measurements include main-thread scheduling and synchronization. The strict <4 ms maximum is therefore not established; `PERF.md` retains all failures, including pool-update stalls.

Cloud is limited to two CPU-equivalents and uses llvmpipe software graphics. Overview median is 205.523 ms/frame, far from the target FPS. Forward+ cannot initialize on this host; Compatibility emits a driver V-Sync warning that is preserved in the logs. No reference GPU, Steam Deck, release-export or 30-minute physical-controller result is implied.

## Run and test by hand

Use the pinned Godot 4.7.2 standard editor. Open `project.godot`.

- **F5 → Enter the sorting room** runs the 30-item room. Fill all three sections to verify the original loop with batched shelving.
- Open `scenes/rooms/stress_room.tscn`, then **F6**, or run `godot --path /workspace res://scenes/rooms/stress_room.tscn`. This Cloud host needs `--rendering-method gl_compatibility`; use the default Forward+ on supported target hardware.
- Move through the central aisles, aim at exposed items, pick with LMB/RT, inspect with F/X and place on the matching labeled section. Hold to repeat identical-item pickup/placement.
- Drop a stack with Q/B, wait for it to stop, then pick it up again. Check that counts stay constant and there is no sustained pile simulation or explosion.
- Inspect a dense pile edge while moving/turning quickly; check collider warmup, occlusion, hover identity and settling. Teleport/overload can temporarily delay a target while the bounded pool catches up.
- In the editor, inspect `Bakers/stress0` and its settings, then exercise Bake/Cancel on a copied output path. The underlying CLI and failure paths are verified; the Inspector buttons still need manual desktop confirmation.
- Run the profiler commands in `PERF.md` on the reference GPU and Deck. Verify actual input/frame hitches, full presets and a longer play session before accepting performance.

World saves, rebinding UI, full bunker content, final lighting/shaders and exports remain in their originally scheduled milestones. Leaving/restarting resets room progress.

## Review boundary and next step

Implementation commits: `f355584` (shared labels/render batches), `70aee90` (pile/pool/shelf integration), `ce2e8d7` (10k stress fixture, optimization and profiler), followed by this handoff/evidence commit. Everything is local; no remote was created and nothing was published.

Stop before M3. Resolve the measured draw-budget conflict first: the proposed alternatives are distant static geometry merged by room/material atlas, or an explicitly revised visible-room budget with occlusion and one-surface asset constraints. Both preserve stable ownership, but change the rendering contract and need new benchmarks. Target-hardware validation of the strict hitch budget is also still required. These are explicit M2 acceptance blockers, not hidden deferrals to later content production.
