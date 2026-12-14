# M3 evidence

Validated implementation commit: `e5e7867` (2026-12-14). Documentation/evidence is committed separately.

- `headless-check.log`, `junit.xml`: all 77 tests / 1,743 assertions, all smoke scenes and lightmap linkage pass.
- `fresh-copy-check.log`, `failure-paths.log`: clean import and deliberate failure propagation pass. The two `intentional-*-failure.log` files are expected negative fixtures, not failures in the delivered project.
- `forward-capture.log`, `presets.json`: actual llvmpipe Forward+ rendering and short frame-interval diagnostic. No Deck hardware evidence.
- `stage0-recapture.log`: final initial-stage light adjustment; same camera/High profile as the gallery.
- `graphics-bake-verification.log`: 140 baked users and 75 graphics-backed probes. `lightmap-bake.log` retains the real editor bake and its shutdown diagnostics.
- `settings-forward.log`, `settings-compat.log`: actual renderer mode/effect/experimental GI switch assertions pass.
- `shutdown-*.log`: minimal reproduction variants; see `../../PERF_M3.md`. The isolated lightmap has no meshes by design and reports missing baked users. Full kit variants reproduce the texture shutdown warning without gameplay scripts.
- `shell-capture.log`: EN/RU UI bounds pass at 1280 × 800; software OpenGL's V-Sync warning is retained.

The renderer warnings are genuine unresolved graphics acceptance items. Do not interpret clean headless logs as proof of warning-free graphics or target frame rates. Images are raw Godot captures under `../../screens/m3/`; stage and close-up profile differences are documented in the report/gallery.
