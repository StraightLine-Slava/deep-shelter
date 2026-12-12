# M2 atlas follow-up — performance evidence

Date: 2026-12-12. **The demonstrated item draw-count problem is addressed. Overall performance acceptance is still open.** A geometry-table shader reduces draw submissions but does more vertex work. The Cloud software renderer is slower in the recorded full-scene run; this is not presented as an FPS improvement.

The original baseline remains in `PERF.md` and `verification/m2/`. Current raw JSON/logs are under `verification/m2-atlas/`, and images under `screens/m2-atlas/`. Same pinned Godot 4.7.2/Jolt; Cloud Xeon 8573C, two CPU-equivalents quota, Mesa llvmpipe LLVM 19.1.7 Compatibility at 1280×800. Forward+ and actual reference GPU/Deck acceptance remain unavailable. The existing graphics-driver V-Sync warning is retained.

## Rendering design and cost

Each type has a row in a baked RGBA-float geometry table. A shared MultiMesh vertex shader fetches position, normal, UV, metallic/roughness and unlit state. Scalar instance custom data selects the row; MultiMesh still supplies per-item transforms. Logical per-type stable-ID mappings remain, but physical batches share geometry/material resources across types within each pile or section.

The offline compiler chooses at most **two triangle budgets per catalog**, minimizing the total padded vertex count for equally weighted types. Source triangles are expanded into the table; unused template vertices collapse into zero-area triangles. No geometry rebuild or full-catalog upload occurs on pickup, placement, hiding, settling or swap removal. Larger geometry tables, more vertex fetches and padding are explicit trade-offs.

Unsupported materials require the explicit `ItemDef.atlas_enabled = false` path, preserving their original rendering. It is also possible to compare the whole scene with `tools/profile_m2.gd -- --legacy`; this changes the in-process choice only, not saved assets. Additional atlases and legacy surfaces add calls, so the final content catalog must be audited again.

## Measured draw counts

| Workload | Original per-type/surface path | Atlas path |
| --- | --- | --- |
| Actual 10,000-item scene, four piles, ten authored types | 96 item calls; 142 total | **8 item calls; 54 total** |
| Same scene after sorting, all ten types represented on shelves | 120 item surfaces; 169 total including feedback | **12 item surfaces; 61 total including feedback** |
| Strengthened synthetic 160-variant audit, one pool | **384 item calls** | Single-pool topology is bounded to two physical groups; the stronger distributed case below was measured |
| Strengthened audit: four pile pools plus 80 section pools, 10,000 items total | Not separately measured with 84 legacy pools | **168 measured item calls** |

The 160-variant workload has ten base authored recipes, each with sixteen generated changes to subdivision counts, dimensions and material tint. It has **160 distinct geometry rows**, a **4896×4896 material atlas** and a **3072×480 float geometry table**. This exercises more than repeated IDs referencing ten identical rows. It still is synthetic content, not 160 finished game ItemDefs.

The distributed case keeps 5,000 instances across four pile pools and 5,000 across 80 section pools, all visible. Every pool uses both geometry groups, yielding 84×2 = 168 calls. There are no shadow passes or final M3 effects. The strict <200 result applies to this defined workload; arbitrary numbers of sections, additional atlases, fallback materials or extra passes are not covered.

The varied audit expands **6,123,432 source triangle vertices** to **14,592,000 submitted template vertices** (about 2.38× padding). Indexed source geometry can additionally reuse vertices, whereas this shader fetches expanded triangle vertices. These are workload counts, not measured GPU invocation counters. Its material atlas occupies about 122 MiB including RGBA8 mipmaps, plus a 22.5 MiB float geometry table, before driver overhead. This large synthetic texture set is not the memory size of the actual ten-type scene.

## Actual scene timing

The method is unchanged from `PERF.md`: 30 warmup frames, 120 overview intervals, visibility-difference draw counting, 120 real ray-selected pickup/place pairs, then another 89 placements to fill a 120-cell section. All 10,000 identities remain conserved; real GPU instance transforms and custom-data row/flag values are checked.

| Measurement | Earlier graphics baseline | Atlas graphics run |
| --- | --- | --- |
| Scene descendants | 800 | **727** |
| Engine static memory after warmup | 107,709,773 bytes | 112,493,030 bytes |
| Scene load/instantiate/initialize | 821.654 ms | 918.571 ms |
| Overview median / p95 / max | 205.523 / 322.866 / 378.233 ms | **289.145 / 488.544 / 914.302 ms** |
| Post-command frame median / p95 / max | 87.104 / 206.875 / 332.199 ms | 97.068 / 193.739 / 231.017 ms |
| Pickup main-thread median / p95 / max | 0.629 / 1.699 / 6.135 ms | 0.659 / 1.632 / 3.949 ms |
| Place main-thread median / p95 / max | 0.721 / 2.045 / 3.908 ms | 0.739 / 1.306 / **5.944 ms** |
| Fill-to-120 main-thread median / p95 / max | 1.358 / 2.282 / 16.561 ms | 1.275 / 2.198 / **14.000 ms** |
| Pool-update median / p95 / max | 0.803 / 1.992 / 114.660 ms | 0.785 / 2.108 / **37.324 ms** |

These are separate Cloud runs, not a tightly controlled native-GPU A/B experiment. Main-thread timings use elapsed wall clock, including scheduling and engine synchronization; frame intervals include rendering/pacing. The p95 uses sorted zero-based index `floor(n×0.95)`. No outliers were removed. Engine static memory is not whole-process RSS or VRAM.

The draw reduction does **not** justify calling this faster overall. Software-rendered overview time regressed, and maxima still violate the strict 4 ms requirement. Keep the legacy path and benchmark both on GTX 1660/RX 5600-class hardware and Deck before choosing release defaults or claiming acceptance. If the geometry-fetch path is GPU-bound there, investigate indexed geometry tables, more selective grouping/LOD or the legacy path for appropriate items, retaining the measured draw budget.

Fresh-process cold run, no explicit warmup (only three physics frames for binding): scene load 899.294 ms; first pickup 2.595 ms; first place 0.624 ms. Following ten frame intervals had median 88.668 ms and maximum 242.121 ms. This is not a cold filesystem cache or total input-to-display latency claim.

The separate headless run preserves all 10,000 identities and fills 120 cells. Pickup median / p95 / max is 0.270 / 0.790 / 0.978 ms; placement is 0.679 / 1.286 / 1.917 ms. Fill-to-120 still peaks at 16.553 ms and pool update at 30.688 ms. These results isolate non-rendering behavior and do not establish graphical FPS or the strict hitch limit. Headless draw counters are zero and are not used as graphics evidence.

## Appearance and correctness

`tools/compare_item_renderers.gd` captures source scenes and atlas rendering with identical orthographic camera and lights. Across 27,268 foreground pixels, silhouette mismatch is **0%** and mean absolute RGB difference is **0.0118978** on a 0–1 scale (about three 8-bit levels). This meets the comparison's 1% silhouette / 4% RGB thresholds. Texture filtering, atlas quantization and the unlit-label implementation explain possible color differences; the result is close, not bit-identical. It covers the authored material contract, not arbitrary purchased shaders.

Unit/integration tests check geometry/normals and conservative culling bounds, distinct label tiles, padding, optimal two-group partition, shared-resource identity, hidden/flagged instances through growth/removal, duplicate-ID rejection across types, explicit legacy opt-out and the existing complete gameplay loop.

## Reproduce

Run benchmarks separately from import, tests and other benchmarks. Use the pinned engine and record your GPU/driver/resolution/build. On reference hardware omit the Compatibility override to test the actual Forward+ configuration.

```sh
./tools/check.sh

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_m2.gd -- --output=res://.artifacts/atlas-gpu --samples=120

# Controlled source-renderer comparison on the same target machine:
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_m2.gd -- --legacy --output=res://.artifacts/legacy-gpu --samples=120

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_m2.gd -- --cold --output=res://.artifacts/atlas-cold

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_diversity.gd -- --distributed

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_diversity.gd -- --legacy

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/compare_item_renderers.gd
```

Cloud uses `DISPLAY=:0` and the current Xorg XAUTHORITY file, which changes when the desktop runtime restarts. It must not be hard-coded for other machines. Graphics control could not initialize, so captures were driven by the engine; no manual desktop/controller inspection is claimed.
