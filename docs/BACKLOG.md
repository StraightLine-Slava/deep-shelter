# Backlog

M0–M2 systems are implemented and automated functional checks pass. M2 performance acceptance remains open; these are measured limits, not claimed passes or hidden stubs.

## Hardware/manual validation still needed

- Open and run on a Vulkan-capable machine with Forward+ and confirm zero graphics-driver diagnostics. This Cloud machine uses llvmpipe and lacks required Vulkan surface support. Its Compatibility render also emits a driver V-Sync warning.
- Verify a physical gamepad/Steam Deck, including reconnection, sticks, trigger and button prompts. Synthetic input tests pass for navigation, activation, drift handling, RT and a nonzero controller slot; no physical controller was attached.
- The full game's performance budgets remain later acceptance gates; the M1 room does not represent full-bunker scale.
- M1 now has a playable room. Verify ≥60 FPS, readable labels at 1.5 m, actual mouse/controller comfort and a 30-minute session on target hardware. Cloud Compatibility renders it but uses slow software rasterization; it is not acceptance evidence for the reference GPU.

## Scheduled scope, not implemented yet

| Milestone | Work |
| --- | --- |
| M2 acceptance | Verify strict hitch/FPS budgets and geometry-table vertex cost on target hardware; inspect editor bake buttons manually |
| M3 | Pantry visual slice, lightmaps, restoration, shaders, quality presets and actual Deck measurements |
| M4 | Economy, upgrades, pacing simulator, clipboard, achievements and comfort unlocks |
| M5 | Complete bunker content, remaining allocator patterns, import/thumbnail/validator tools, collectibles/lore/ending |
| M6 | World save/load/migrations/backups, full settings and remapping UI, audio polish, final menus and complete localization |
| M7 | Steam integration, exports, photo mode, crash fault injection, platform and shipping validation |

`SaveManager` owns valid slot paths and explicitly reports persistence unavailable. `InputBinding` is a typed data contract for future remapping; there is no rebinding screen yet. The catalog now contains ten playable item types. Settings persistence is implemented separately from world saves; returning to the menu resets the room.

M2 replaced per-item viewports with shared PNG labels and descriptors, converted world/shelf rendering to MultiMesh, and recycles sleeping dropped bodies. Stable IDs and transactional ownership remain tested. The geometry-table/material-atlas follow-up now passes the strengthened draw-count audit; see `PERF_ATLAS.md`. Full target-hardware performance remains open. The simpler legacy renderer is retained for materials outside the atlas contract and controlled GPU comparisons.

The stress scene deliberately has only three 120-cell sections for profiling; it cannot be sorted to 100%. The complete 7,000–9,000-item bunker is M5. The strengthened 160-type audit generates subdivision, dimension and material-tint variants of ten base recipes. It stresses separate geometry rows and a large material atlas, but is not a claim that 160 finished game items exist.
