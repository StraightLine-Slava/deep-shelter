# Backlog

M0–M6 systems and content are implemented. [M5_REPORT.md](M5_REPORT.md) records automated completion, access checks and software rendering measurements. Physical input, a human playthrough and target hardware checks remain open. Earlier limitations are tracked below.

## Hardware/manual validation still needed

- Test both Windows launch paths on a clean Windows machine. Check [passage lighting and shelf labels](M7_REPORT.md#bunker-lighting) at gameplay distance on a physical GPU. Compare frame times on both floors with the added local lights.

- Run Forward+ on a hardware GPU/Steam Deck and confirm zero graphics diagnostics. Cloud now supports software Vulkan via isolated Mesa llvmpipe. Its Compatibility render emits a driver V-Sync warning; Forward+ lightmap runs and editor bake shutdown diagnostics are recorded in `M3_REPORT.md`.
- Verify a physical gamepad/Steam Deck, including reconnection, sticks, trigger and button prompts. Synthetic tests cover navigation, drift, RT, transfer between controllers, [disconnect and manual resume](M7_REPORT.md#controller-loss-and-return), photo flight and rebinding. Check the [sorting prompts](M7_REPORT.md#sorting-in-the-bunker) at maximum text size on the handheld, including user remaps. No physical controller was attached.
- The full game's performance budgets remain later acceptance gates; the M1 room does not represent full-bunker scale.
- M1 now has a playable room. Verify ≥60 FPS, readable labels at 1.5 m, actual mouse/controller comfort and a 30-minute session on target hardware. Cloud Compatibility renders it but uses slow software rasterization; it is not acceptance evidence for the reference GPU.

## Remaining checks and scheduled work

| Milestone | Work |
| --- | --- |
| M2 acceptance | Verify strict hitch/FPS budgets and geometry-table vertex cost on target hardware; inspect editor bake buttons manually |
| M3 acceptance | Actual Steam Deck measurements, physical input/comfort session, renderer shutdown diagnostics and hardware preset inspection |
| M4 acceptance | Human pacing/purchase strategy playtests, physical-input proof of every upgrade, extended comfort session |
| M5 acceptance | Human full sorting/accessibility, physical input, purchased-asset review and target-GPU performance; automated evidence is in M5_REPORT.md |
| M6 acceptance | Target storage timings, physical pad remapping, listening and bilingual layout checks on hardware |
| M7 | Live Steam achievement and presence validation, two-device Steam Cloud conflict and recovery checks with the real client, native Windows recovery and clean-machine tests, signing and shipping validation. Verify camera controls on a physical gamepad and Deck |

M6 includes three independent save slots, controls, audio settings and localized menus. The [M6 report](M6_REPORT.md) covers persistence, validation and remaining limits. Preferences persist separately. Only menu-launched bunker sessions write world data.

M2 replaced per-item viewports with shared PNG labels and descriptors, converted world/shelf rendering to MultiMesh, and recycles sleeping dropped bodies. Stable IDs and transactional ownership remain tested. The geometry-table/material-atlas follow-up now passes the strengthened draw-count audit; see `PERF_ATLAS.md`. Full target-hardware performance remains open. The simpler legacy renderer is retained for materials outside the atlas contract and controlled GPU comparisons.

The stress scene deliberately has only three 120-cell sections for profiling; it cannot be sorted to 100%. M5 now supplies the separate complete 7,752-instance bunker. The strengthened 160-type audit generates subdivision, dimension and material-tint variants of ten base recipes. It stresses separate geometry rows and a large material atlas, but is not a claim that 160 finished game items exist.

## Visual-slice limitations to carry into later content

- The current reflection probe captures once; it does not rebake for every restoration stage. Inspect changing highlights on target hardware before accepting reflective replacement assets.
- Imported meshes can use generated LODs. Geometry-table MultiMeshes currently use per-pool distance culling; true per-type LOD needs another geometry representation and profiling.
- M2's 168-item-draw result excludes M3 architecture, shadow and post-processing passes. Re-audit the fully populated bunker; the pantry's total rendering counter is a separate metric.
- The separate M3 scene retains shader previews. M4 workshop uses purchased scanner/compass mechanics and a labeled one-time test budget; it is not the full bunker economy playthrough.
- The lightmap is a low-resolution base (128 × 128 × 8, 140 users, 75 probes). Imported production assets require new UV2, baking and visual review. The generator preserves an existing bake and cannot detect stale geometry automatically.
