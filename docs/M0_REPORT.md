# M0 — Foundation report

Date: 2026-12-10. Status: **implementation complete; automated acceptance passes; target hardware checks pending**. M1 has not begun.

## Delivered

- Godot 4.7.2 project with Forward+ as its default renderer and Jolt selected and exercised by a falling-body test.
- Pinned GUT 9.7.1, full directory structure, strict first-party warning settings, and Linux CI-style scripts with JUnit/log artifacts.
- Typed EventBus, Settings, ItemDB, GameState, SaveManager and AudioDirector, explicitly initialized by the bootstrap.
- Minimal item/category/catalog Resources and deterministic catalog validation/lookup. Invalid reloads clear catalog availability instead of retaining stale content.
- Authored settings defaults, validated versioned ConfigFile reads, independent snapshots, temp-file replacement writes, localization application and audio-bus gains/muting.
- Semantic keyboard/mouse/gamepad actions, deadzones, any-controller bindings, device detection and the typed future rebinding contract.
- A native 1280×800 foundation screen with focus-visible navigation, input diagnostics, FPS monitor and English/Russian switching. The catalog, world saving and room status are represented honestly.

## Verification

| Check | Result |
| --- | --- |
| `./tools/check.sh` | Pass: headless import, all first-party scripts, GUT and startup marker; zero engine errors/warnings |
| GUT | 26 passing tests, 389 assertions; no failed, skipped or deprecated tests |
| Fresh project without `.godot` | Same import/test/startup sequence passes |
| Intentional failed assertion in isolated copy | Nonzero result; expected GUT failure captured |
| Intentional untyped declaration in isolated copy | Nonzero result; Godot reports “Variable … has no static type. (Warning treated as error.)” |
| Official engine checksum | SHA512 archive verified; installed binary matches archive |
| GUT provenance | Vendored sources match the pinned archive byte-for-byte |
| UI captures | English default, English input panel and Russian input panel rendered and inspected; all visible controls inside 1280×800 bounds |
| Native editor start | Opens in Compatibility, but host graphics-driver diagnostics remain (below) |

Coverage includes invalid catalog references/IDs/assets/footprints, sorted lookup, failure-safe reload, preference type/range/version validation, full settings round-trip/replacement, snapshot isolation, bus gains/muting, session reset/playtime, slot bounds, initialization, Jolt, input actions/deadzones, synthetic controller focus/activation, language persistence and CSV translation coverage.

`tools/check.sh` isolates all test preferences from real user data. `tools/check_failure_paths.sh` copies only project-owned inputs to a temporary directory. Failed fixtures never enter the real project. Detailed latest logs remain under `.artifacts/check/` and `.artifacts/failure-paths/` in the workspace. Re-run the scripts to regenerate them from the source archive.

The final passing JUnit snapshot is retained at `docs/verification/m0-junit.xml`.

## Implementation commits

- `6729a31`: approved architecture and milestone plan.
- `31eccae`: pinned engine/GUT and strict headless verification.
- `918b999`: typed services and validated data boundaries.
- `9047dda`: localized shell, controller diagnostics and expanded checks.

The following documentation commit contains this report, updated planning documents and screenshots. All changes remain local; no remote repository was created or pushed.

## Graphics evidence and limits

Screenshots under `docs/screens/m0/` were captured by `tools/capture_shell.gd` with the Compatibility renderer on Mesa llvmpipe (LLVM 19.1.7, 256 bits), not a hardware GPU. They establish UI appearance and Russian glyph/layout coverage only.

The host cannot initialize Forward+ because `VK_KHR_surface` is unavailable. Compatibility renders the screen but reports “Could not set V-Sync mode” from the host graphics driver. The native editor also probes Vulkan and reports the same unsupported-extension errors. These are recorded rather than suppressed or treated as a successful zero-warning graphics acceptance run. The project remains configured for Forward+.

The desktop-control tool could not start, so visual verification used a graphics-backed Godot capture script. No manual clicking, physical controller test, Steam Deck test, 30-minute playtest or target frame-rate claim is implied. No game room exists in M0.

## Run and test by hand

Open `project.godot` in the pinned Godot editor and press F5, or run `godot --path /workspace`. See `README.md` for the software-rendering fallback and Windows GUT invocation.

Check service readiness, keyboard focus/activation, gamepad navigation and RT, automatic input prompts, stick drift, the English/Russian toggle and preference persistence after restart. F3/Back toggles the monitor. Confirm a clean output log on a Vulkan-capable target machine.

## Next step

Await user authorization for **M1: core loop in a graybox room**. Carry the two hardware validation items forward explicitly; do not mark them verified from synthetic or software-rendered evidence.
