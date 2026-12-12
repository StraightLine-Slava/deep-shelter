# M2 follow-up — heterogeneous item rendering

Handoff date: **2026-12-12**. The demonstrated diversity draw-call blocker is addressed for the measured workloads. **Overall M2 performance acceptance remains open:** command/pool maxima exceed 4 ms, the Cloud software renderer became slower, and reference GPU/Steam Deck measurements are unavailable. M3 has not started.

## Delivered

- An offline geometry-table/material-atlas compiler and shared MultiMesh shader preserve the existing ten authored shapes, bilingual labels, normals and supported material properties. Source scenes remain available for held/flying items and explicit legacy rendering.
- The compiler chooses at most two geometry budgets per catalog, minimizing padding across equally weighted types. Piles and sections share physical batches across types while retaining the existing logical per-type stable-ID ownership and swap maps. This changes the original physical per-type batching contract deliberately to address its draw-count multiplier.
- Geometry, custom row/flag data, hidden instances, removal, growth and settling remain synchronized. Pickup/place do not rebuild the catalog. Unsupported material features produce a bake error; `ItemDef.atlas_enabled = false` explicitly preserves the source renderer. Existing baked descriptors can opt out on scene instantiation without rebaking.
- A stronger synthetic audit generates 160 different geometry/material variants from ten base recipes and distributes 10,000 instances across four pile pools and 80 section pools. It is a rendering fixture, not 160 finished game items or a campaign level.
- Reproducible source-versus-atlas image comparison, full-scene profiling with `--legacy` comparison option, cold-command profiling and raw evidence accompany the change.

## Results

The actual ten-type, four-pile scene drops from **96 to 8 item draw calls**, and from 800 to 727 scene descendants. After sorting it uses 12 item surfaces. The stronger 160-variant workload measures **168 item draw calls across 84 pools**, below 200; its single-pool legacy baseline measures 384. These figures exclude unimplemented final shadow/effect passes and do not guarantee the budget for arbitrary additional sections, atlases or fallback materials.

The image comparison has **0% silhouette mismatch** and mean absolute RGB error **0.0118978** on a 0–1 scale over 27,268 foreground pixels. The authored shapes and labels remain recognizable; the two paths are not pixel-identical.

The reduced submission count has a cost: the stronger audit submits about 2.38 times its expanded source triangle vertices, with geometry texture fetches. On Cloud llvmpipe, full-scene overview median frame time rose from **205.523 to 289.145 ms**. Placement reached **5.944 ms**, fill-to-120 **14.000 ms**, and pool updates **37.324 ms**. This is not an FPS optimization claim or strict hitch acceptance. See [PERF_ATLAS.md](PERF_ATLAS.md) for complete timing tables, headless/cold results, memory costs, reproduction commands and limitations.

## Verification

`./tools/check.sh`: **69 tests, 1,483 assertions**, no failed/skipped cases. Clean headless import, typed first-party script validation, GUT, menu startup, 30-item room startup and 10,000-item stress startup pass. The added coverage checks geometry/normals, culling bounds, distinct labels, two-budget selection, shared resource identity, stable cross-type swap/growth, hidden/custom data and explicit legacy selection.

`./tools/check_failure_paths.sh` repeats the checks in a fresh cache-free copy and confirms an intentional failing assertion and an untyped script are rejected. Evidence is in [verification/m2-atlas](verification/m2-atlas/), including the clean JUnit report and failure-path summary.

Graphics-backed scripted runs perform 120 real ray-selected pickup/place pairs, fill a section to 120 cells, verify actual GPU instance buffers and conserve all 10,000 IDs. The original room also completes at 30/30 items, 3/3 sections and three stars. Captures are in [screens/m2-atlas](screens/m2-atlas/). These are engine-driven checks; no manual physical-controller, Inspector-button, reference GPU or Deck validation is claimed. Compatibility graphics retain the host's V-Sync driver warning; the headless check suite is clean.

## Run and inspect

Use **Godot 4.7.2 stable**, standard edition, and open `project.godot`.

1. Press **F5**, enter the sorting room and complete its three sections.
2. Open `scenes/rooms/stress_room.tscn` and press **F6** for the 10,000-item fixture. It has 360 shelf slots, not a fully sortable 10,000-item level.
3. Move with WASD, pick/place with LMB, inspect with F, and drop with Q. Pick a dropped item again after it settles; verify identity and inventory remain consistent. F3 shows the frame-time monitor.
4. On hardware without Vulkan, use `godot --path . --rendering-method gl_compatibility`. Use default Forward+ on the supported target GPU.

Source archive: `.artifacts/deep-shelter-m2-atlas.zip`, containing tracked source, baked assets, dependencies, documentation and evidence. Extract it and open its `project.godot`; generated engine caches are intentionally absent.

## Remaining work

Next acceptance work is a controlled atlas/legacy comparison on reference GPU and Steam Deck, with strict pickup/place and pool-update maxima, final-content memory and render passes. Keep the legacy fallback until that comparison establishes the appropriate release choice. M3 art, restoration and lighting have not started; they require a separate milestone continuation. Existing world-save and input-rebinding work remains scheduled for M6.
