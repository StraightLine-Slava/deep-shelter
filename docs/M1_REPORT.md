# M1 — Core loop in a graybox room

Date: 2026-12-11. **Implementation and automated functional checks complete; manual feel and target-hardware acceptance remain pending.** M2 has not started.

## Delivered

- First-person CharacterBody3D controller with smooth acceleration/deceleration, walk/sprint, crouch with standing-clearance checks, jump, and step-up over the authored 0.2 m crate.
- Mouse/gamepad look, gamepad soft snap to visible valid targets, FOV 70–110, separate sensitivities, invert Y, optional bob and reduced motion.
- Raycast targeting with an outline and localized name/category shape; next-slot ghost preview on matching shelves.
- Pickup/carry/place/drop/inspect. Holding pickup sweeps identical types only; holding placement drains the stack rhythmically. Carry is limited to four by tuning, with Mixed Satchel still unavailable.
- Short flight tweens, held sway/turn lag, placement pop, particles, material sound variants, rising place pitch and gentle rejection feedback. Inspection rotates the held visual while preserving camera orientation.
- Stable instance ownership with transactional rejection, no-loss drops and idempotent section completion. Animations never own inventory state.
- Three deterministic allocator patterns with multi-cell footprints, category acceptance and canonical reconstruction independent of dictionary/arrival order.
- A data-authored graybox room, ten ItemDefs across three categories, thirty physical-size primitives, readable viewport labels, placeholder icons and three physical shelf-label plates.
- Section completion, green label/light strip, chime, star-to-HUD animation and the configurable +1-star M1 reward. Full progression/economy remains M4.
- Main-menu room entry, English/Russian UI and a pause settings panel. Leaving the room explicitly resets its progress; world persistence remains M6.

## Automated verification

`./tools/check.sh` passes with **46 tests and 949 assertions**, no failed/skipped/deprecated tests, and no engine warnings/errors in the headless logs. It imports, validates all first-party scripts, runs GUT, and verifies independent menu and room startup markers. The room reports 30 items and three sections.

The suite includes the existing foundation checks plus allocator containment/nonoverlap/capacity/pyramid/leaning/determinism, actual visual bounds against footprints, material-bank variants, identity conservation, rejection/full-capacity behavior, real raycast pickup, complete 30-item scene transactions, loose-body drop/re-pickup, movement/jump/crouch/step-up, pause/settings, hold-sweep/stack placement, inspect rotation and visible-target gamepad assistance.

The full scene test finishes at **30/30 placed, 3/3 sections, 3 stars**, with no remaining world/inventory items and all 30 identities conserved. A fresh project copy passes; intentional failing assertions and untyped declarations are rejected by the verification harness. Final JUnit evidence is in `docs/verification/m1-junit.xml`; latest working logs are under `.artifacts/check/` and `.artifacts/failure-paths/`.

## Visual evidence and performance limits

`tools/capture_room.gd` runs the real room through pickup, carry, inspection and complete placement with a graphics-backed engine, and captures startup, hover, carry, inspect, completion and pause views. Final images are under `docs/screens/m1/`. Raw timing metadata is in `docs/verification/m1-software-timing.json`.

The host uses Mesa llvmpipe software rendering with Compatibility at 1280×800. Its measured frame times are **not a hardware acceptance result**. The required 60 FPS has not been demonstrated here. Forward+ cannot initialize on this host because the Vulkan surface extension is unavailable; Compatibility still emits a driver-level V-Sync warning. These host diagnostics are retained in the visual log and are not suppressed or counted as a clean Forward+ run.

Final completed-room sample: 120 frames, median 79.862 ms, p95 109.048 ms, maximum 200.137 ms, with 57 draw calls in the captured view. This is a narrow software-renderer observation, not a worst-room measurement, pickup latency benchmark, or proof of the M2 draw-call budget.

No physical gamepad was attached. Synthetic gamepad tests validate mappings, navigation, triggers, activation and aim-assist behavior, but do not establish controller comfort, Steam Deck performance or a 30-minute warning-free manual play session. The desktop-control tool could not start, so graphics verification used engine captures rather than manual desktop input.

## Run and test by hand

Open `project.godot` in Godot 4.7.2, press F5 and select **Enter the sorting room**. For direct launch: `godot --path /workspace res://scenes/rooms/training_room.tscn`. For this Cloud host only, add `--rendering-method gl_compatibility` to inspect the room.

1. Walk around the worktop; verify acceleration/deceleration, sprint, jump, the left-side low crate and crouching under the right-side beam.
2. Pick a can and sweep identical cans while holding LMB/RT. Check the capacity limit and inability to switch type mid-hold.
3. Aim at the wrong section: verify the stack remains, the label flashes amber and only the held item shakes. Then inspect the next-slot ghost on the correct section and hold to place.
4. Drop with Q/B, wait for the objects to settle, and re-pick them. Inspect with F/X and rotate using mouse/right stick; the camera should remain steady.
5. Fill all three sections. Verify counts, orderly layouts, green labels/light strips and exactly one star per completed section.
6. Test FOV/sensitivities/invert/bob/reduced motion in pause. Restart to verify preferences persist and the room deliberately resets. Repeat in Russian and on a physical controller.
7. On target hardware, verify ≥60 FPS and inspect a 30-minute session log before claiming full M1 acceptance.

## Boundaries and remaining work

M1 uses individually instanced items and temporary RigidBodies for drops. MultiMesh, baked piles, collider pooling and sleeping-body conversion are M2. Full materials/lightmaps/restoration/shaders are M3. Progression, general rebinding UI, world saves, Steam and exports remain in their specified milestones. The current label viewports must become baked shared textures before large-scale instancing.

Implementation commits: `d8bca20` (data, allocator and ownership) and `a12e59e` (controller, room, interaction and verification), followed by the label-plate polish and handoff documentation commits. All work is local; nothing was published or pushed.

Next: stop for user review. Begin **M2: scale technology** only on authorization, carrying the unverified physical-controller and target-performance criteria explicitly.
