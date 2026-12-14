# M3 renderer verification and performance limits

Evidence collected 2026-12-13–14 with Godot **4.7.2.stable.official.ed1daf0bf**, GUT **9.7.1**. This is a **software-renderer diagnostic**, not Steam Deck/reference GPU acceptance.

## Environment and method

Cloud Linux x86_64, Intel Xeon Platinum 8573C host, two CPU equivalents and 8 GiB container memory. No hardware GPU. Vulkan **1.4.305**, Mesa **25.0.7-2+deb13u1**, **llvmpipe (LLVM 19.1.7, 256 bits)** with `LP_NUM_THREADS=2`. The Mesa driver was unpacked under `.tools/vulkan/`; it is not a game dependency or included in the source archive. A real X11 renderer was used, with Forward+ and a 1280 × 800 viewport. Audio was Dummy.

`tools/capture_pantry.gd` uses a fixed camera in the restored pantry with thirty unsorted items. It applies each profile, waits twelve process frames, captures its image and records ten consecutive process-frame intervals. No bake or test suite ran concurrently with the timed capture. The report contains total rendering draw calls, including room architecture/passes; this is not M2's item-only draw metric. Median is the upper middle sorted sample; with only ten samples, the recorded p95 equals the maximum. This short diagnostic cannot characterize a sustained play session, thermal behavior or rare stalls. It is not a GPU timestamp profiler.

```sh
godot --path . --audio-driver Dummy --script tools/capture_pantry.gd -- \
  --preset=high --samples=10 --output=res://.artifacts/m3-reviewed
```

On this cloud host, the command additionally used `DISPLAY=:0`, the display's Xauthority, `VK_DRIVER_FILES=.tools/vulkan/root/usr/share/vulkan/icd.d/lvp_icd.json`, the unpacked driver library directory in `LD_LIBRARY_PATH`, and `LP_NUM_THREADS=2`. Later non-timing checks used a separate Xorg dummy display `:91` after the workspace resumed. These are environment details, not required settings for a normal GPU machine.

## Recorded results

| Profile | Render scale | AA | Median frame interval (ms) | p95 / max (ms) | Total draws |
| --- | ---: | --- | ---: | ---: | ---: |
| Low | 0.75 | None | 1354.677 | 2118.652 | 165 |
| Medium | 0.85 | TAA | 2248.956 | 3464.756 | 381 |
| High | 1.00 | TAA | 3545.793 | 4847.857 | 381 |
| Ultra | 1.00 | TAA | 3639.943 | 4052.834 | 381 |
| Deck profile | 0.80 | FSR2 | 2138.689 | 3339.869 | 166 |

Raw values are in `verification/m3/presets.json`; the corresponding images are under `screens/m3/quality-*.png`. **None of these results meets 60 FPS.** They establish that the software renderer exercised each profile, not that the game reaches its frame budget on a Deck.

The earlier pantry capture used runtime shadowing from both constant base lights and reported 769 total draws. Baking their direct light and hiding them at runtime reduced the current High/Ultra total to 381; disabling the main practical shadow also reduces Low/Deck draws. The frame intervals did not show a corresponding speedup in these short software runs. Different sample counts and cloud scheduling prevent a controlled timing comparison. Reduced draw count alone is not performance acceptance.

Low disables SSAO/SSIL/SSR/volumetric fog/glow. Medium enables SSAO/glow. High/Ultra enable the listed effects; Ultra raises shadow/fog quality. Deck enables SSAO/glow, FSR2 and a reduced particle/visibility budget. All use the same baked base by default. MSAA replaces temporal AA/FSR2; experimental SDFGI replaces LightmapGI only on Forward+.

## Visual and correctness evidence

- Matched High-preset stages: `screens/m3/stage-0.png` through `stage-3.png`. Stage 0 was recaptured after increasing initial practical energy; later stages and timed restored-stage values were unchanged.
- The base bake has 140 linked users, one 128 × 128 × 8 texture array and 75 real probe points. Headless verification does not inspect probe contents.
- Actual captures demonstrate the selected MultiMesh hull, scanner pulse, three category-colored compass silhouettes through the front wall, readable powered CRT and bounded pause/graphics controls.
- The scene uses 151 mesh nodes in the authoring kit; 140 are static bake users. Dynamic practicals and animated props are excluded from the static bake.
- The original M2 fixtures and ownership tests remain in the full regression suite. The pantry test picks/places all thirty instances via real ray targeting and reaches restoration stage 3 without loss or duplication.

## Graphics diagnostics and open gates

The main Forward+ capture completed and saved every requested image. It emitted **`7 RIDs of type "Texture" were leaked` at renderer shutdown**. This is retained as a real unresolved diagnostic, not removed from the log. The isolated editor lightmap bake also emitted **`Can't use get_node() with absolute paths from outside the active scene tree`** while shutting down. A successful bake result and usable textures do not make that editor run warning-free.

Compatibility uses software OpenGL 4.5 and reports that changing V-Sync is unsupported by its driver. Forward+-only fog/effects are disabled on that path. Compatibility images are fallback inspections, not a replacement for Forward+ or the Deck profile.

`tools/audit_render_shutdown.gd` supports `--empty`, `--lightmap-only`, `--without-lightmap` and the full kit to help separate engine/resource shutdown from game logic. Removing the LightmapGI node after loading the kit still loads its referenced resource, so that variant alone cannot exonerate the lightmap resource. The empty scene exited cleanly. The isolated lightmap node emitted the expected missing-baked-node warning (its 140 meshes are deliberately absent), but no texture-leak warning. Both the full static kit and the kit with its LightmapGI node removed still emitted the seven-texture shutdown warning. Thus the warning reproduces without the pantry gameplay scripts, but its precise engine/resource cause remains unresolved. Keep the raw diagnostics with any upstream reproduction.

Pending acceptance: sustained physical Steam Deck/reference GPU runs, strict M2 pickup/place hitch checks, physical-controller comfort and a 30-minute representative warning-free session. Experimental SDFGI is not an accepted performance option. Final populated bunker draw/vertex/fog/shadow budgets must be measured again in M5–M7.
