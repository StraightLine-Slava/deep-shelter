# M4 verification — 2026-12-14

- `check.log`, `junit.xml`: complete pinned-engine check; 93 tests, 3165 assertions, zero failures.
- `failure-paths.log` and `failure/`: cold-copy pass, intentional assertion rejection and untyped-script rejection.
- `generator.log`: M4 JSON generator reproduces Resources, scene, CSV and audio byte-for-byte.
- `pacing.json`: final typical/conservative reports and every purchase timestamp. The original domain increment remains under `domain/` for history.
- `forward-capture.log`: twelve real Forward+ Medium captures; known seven Texture RID shutdown warning retained.
- `compatibility-capture.log`: twelve Compatibility Low captures; known unsupported V-Sync warning retained. This earlier capture had stale target text while physics was paused; the capture tool now refreshes target/compass before each still. The final gallery uses Forward+.

## Reproduce

```sh
./tools/check.sh
./tools/check_failure_paths.sh
python3 tools/build_progression.py
godot --headless --path . --script tools/simulate_pacing.gd
# A working X11/Wayland display and Vulkan driver are required here:
godot --path . --audio-driver Dummy --script tools/capture_progression.gd -- \
  --preset=medium --output=res://.artifacts/m4-forward
```

Cloud captures used Xorg dummy display `:91`, `LP_NUM_THREADS=2`, isolated `XDG_DATA_HOME`, Mesa 25.0.7-2+deb13u1 llvmpipe with LLVM 19.1.7, and its Vulkan ICD selected by `VK_DRIVER_FILES`. Libraries were unpacked in ignored `.tools/vulkan/root`; the process used its `usr/lib/x86_64-linux-gnu` through `LD_LIBRARY_PATH`. This is software rendering, not Steam Deck or reference-GPU evidence. The capture script asserts CRT interaction, panel viewport bounds and conservation; it is not a benchmark or manual playthrough.

Negative checks intentionally emit errors in copied projects. Those are expected rejection evidence and are separate from the clean check. Before the final harness fix, cold-copy import failed when GUT's online version request failed. The harness now seeds its temporary update cache from pinned vendored compatibility data; it does not modify GUT or suppress engine diagnostics.
