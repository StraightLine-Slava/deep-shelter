# Backlog

M0 and M1 implementation is complete; automated functional checks pass. Hardware/manual acceptance items remain visible below. There are no known unfinished M0/M1 code stubs.

## Hardware/manual validation still needed

- Open and run on a Vulkan-capable machine with Forward+ and confirm zero graphics-driver diagnostics. This Cloud machine uses llvmpipe and lacks required Vulkan surface support. Its Compatibility render also emits a driver V-Sync warning.
- Verify a physical gamepad/Steam Deck, including reconnection, sticks, trigger and button prompts. Synthetic input tests pass for navigation, activation, drift handling, RT and a nonzero controller slot; no physical controller was attached.
- The full game's performance budgets remain later acceptance gates; the M1 room does not represent full-bunker scale.
- M1 now has a playable room. Verify ≥60 FPS, readable labels at 1.5 m, actual mouse/controller comfort and a 30-minute session on target hardware. Cloud Compatibility renders it but uses slow software rasterization; it is not acceptance evidence for the reference GPU.

## Scheduled scope, not implemented yet

| Milestone | Work |
| --- | --- |
| M2 | Offline pile simulation, instancing, collider pools, settling/recycling, stress scene and profiler evidence |
| M3 | Pantry visual slice, lightmaps, restoration, shaders, quality presets and actual Deck measurements |
| M4 | Economy, upgrades, pacing simulator, clipboard, achievements and comfort unlocks |
| M5 | Complete bunker content, remaining allocator patterns, import/thumbnail/validator tools, collectibles/lore/ending |
| M6 | World save/load/migrations/backups, full settings and remapping UI, audio polish, final menus and complete localization |
| M7 | Steam integration, exports, photo mode, crash fault injection, platform and shipping validation |

`SaveManager` owns valid slot paths and explicitly reports persistence unavailable. `InputBinding` is a typed data contract for future remapping; there is no rebinding screen yet. The catalog now contains ten playable item types. Settings persistence is implemented separately from world saves; returning to the menu resets the room.

Before M2 scaling, bake the M1 one-shot label viewports into shared textures/atlases, convert individual visuals to MultiMesh batches and convert sleeping loose bodies back into pile data. Preserve the tested stable IDs and transactional ownership while changing rendering/query adapters.
