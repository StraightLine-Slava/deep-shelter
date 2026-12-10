# Backlog

M0 implementation is complete; automated acceptance passes. Hardware acceptance items remain visible below. There are no known unfinished M0 code stubs.

## M0 hardware validation still needed

- Open and run on a Vulkan-capable machine with Forward+ and confirm zero graphics-driver diagnostics. This Cloud machine uses llvmpipe and lacks required Vulkan surface support. Its Compatibility render also emits a driver V-Sync warning.
- Verify a physical gamepad/Steam Deck, including reconnection, sticks, trigger and button prompts. Synthetic input tests pass for navigation, activation, drift handling, RT and a nonzero controller slot; no physical controller was attached.
- The full game's 30-minute warning-free play session and performance budgets cannot be evaluated on this M0 shell.

## Scheduled scope, not implemented yet

| Milestone | Work |
| --- | --- |
| M1 | Player/camera, aim assist, step-up, pickup/carry/place/drop/inspect, three allocator patterns, section completion, ten item types/three categories, interaction feedback and placeholder pipeline |
| M2 | Offline pile simulation, instancing, collider pools, settling/recycling, stress scene and profiler evidence |
| M3 | Pantry visual slice, lightmaps, restoration, shaders, quality presets and actual Deck measurements |
| M4 | Economy, upgrades, pacing simulator, clipboard, achievements and comfort unlocks |
| M5 | Complete bunker content, remaining allocator patterns, import/thumbnail/validator tools, collectibles/lore/ending |
| M6 | World save/load/migrations/backups, full settings and remapping UI, audio polish, final menus and complete localization |
| M7 | Steam integration, exports, photo mode, crash fault injection, platform and shipping validation |

M0's `SaveManager` owns valid slot paths and explicitly reports persistence unavailable. `InputBinding` is a typed data contract for future remapping; there is no remapping screen yet. The empty playable catalog is intentional and validated; fixtures provide representative item data for tests. Settings persistence is implemented separately from world saves.
