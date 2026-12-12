# M2 performance evidence

Historical M2 baseline. The subsequent atlas follow-up and current status are in [PERF_ATLAS.md](PERF_ATLAS.md).

Measured 2026-12-11–12 with Godot **4.7.2.stable.official.ed1daf0bf**, Jolt, development/editor executable. **M2 performance acceptance is open.** The ten-type fixture passes the item draw-call budget; the 160-type audit fails it. Observed command maxima exceed 4 ms. No reference GPU or Steam Deck result is claimed.

## Machine and method

Cloud Linux x86_64, Intel Xeon Platinum 8573C, **2 CPU-equivalents quota** (`cpu.max = 200000 100000`), 8 GiB container limit. Graphics: Mesa 25.0.7, llvmpipe LLVM 19.1.7 software OpenGL, Compatibility, 1280×800, one directional light without shadows. Project default remains Forward+; this host lacks the required Vulkan surface extension. Compatibility emits a retained driver V-Sync warning. Headless logs pass without warnings; graphics logs are not claimed warning-free.

The fixture has four independently simulated 2,500-item piles, ten authored types, three categories and four material-sound classes (metal, glass, cardboard and paper). It includes cans, a bottle, boxes and books with body/cap/label surfaces. Three 120-cell shelf sections exercise the maximum section size. All 10,000 stable IDs are conserved. It is not the final bunker or the final lighting/shader workload.

`tools/profile_m2.gd` loads a fresh stress room, warms up 30 frames, then:

1. Measures 120 full-view frame intervals. Every pile is visible.
2. Reads engine draw counters with all item batches visible, then hides only those batches and reads the otherwise unchanged view after four frames. The difference is the measured item pass count.
3. Runs 120 real ray-selected pickup/place transactions in a dense pile, timing synchronous game commands, target queries and subsequent frame intervals. No target failed in this run. Flight/audio/renderer adapters are included in the commands; no ownership shortcuts are used for these 120 samples.
4. Fills the food section to 120, using stable-ID sourcing to isolate the actual placement path from search. This additional 89-command series includes canonical repacking and feedback, and conserves every ID.
5. Checks actual graphics MultiMesh buffers for hidden zero-scale transforms and custom-data flags. Headless's dummy RenderingServer cannot validate those buffer reads.

The report's `*_cpu_ms` fields are **wall-clock elapsed time on the main thread**, not CPU-cycle accounting. They include scheduling/preemption and engine synchronization; they are not GPU hitch measurements. Frame intervals include rendering/pacing. The short interval from a post-command callback to the next process frame is not a complete end-to-end input latency measurement. The reported p95 uses sorted zero-based index `floor(sample_count × 0.95)`, clamped to the last sample; maximum is retained and no outliers were removed.

`--cold` runs a separate fresh process with no explicit warmup: after three physics frames needed for collider binding, it performs the first pickup and first placement. It measures process scene-loading work, not OS boot, import time or a cold filesystem cache. The regular run's first-use timings are also retained, but are not mislabeled as cold GPU shader compilation.

## Results

Evidence: `verification/m2/{graphics,headless,cold,diversity}.json`, graphics logs, and `screens/m2/`.

| Workload | Result |
| --- | --- |
| Initial items / authored types | 10,000 / 10 |
| Item draw calls, measured by visibility difference | **96** (142 total − 46 non-item) |
| After all types are represented on shelves | 120 item surfaces; 169 total calls including remaining feedback |
| Scene descendants, independent of per-item count | 800 |
| Static collider proxies / temporary body capacity | 256 / 16; no active pile RigidBodies |
| Engine static memory after warmup, graphics | 107,709,773 bytes (about 102.7 MiB); engine static peak 108,027,766 bytes |
| Engine static memory, headless | 95,016,361 bytes (about 90.6 MiB) |
| Load/instantiate/initialize stress scene | 821.654 ms graphics; 766.646 ms headless |
| Overview frame interval, graphics, median / p95 / max | 205.523 / 322.866 / 378.233 ms |
| Post-command frame interval, graphics, median / p95 / max | 87.104 / 206.875 / 332.199 ms |
| Fresh-process first pickup / first place, graphics | 2.065 / 0.463 ms |
| Frames following cold commands, median / max | 79.464 / 217.380 ms |

Engine static memory excludes some driver allocations and is not whole-process RSS or a VRAM measurement. Different overview and dense cameras have different rasterization costs, so their frame intervals must not be subtracted to infer pickup overhead.

| Main-thread path | Headless median / p95 / max ms | Graphics median / p95 / max ms |
| --- | --- | --- |
| Pickup, 120 samples | 0.272 / 0.484 / 1.160 | 0.629 / 1.699 / **6.135** |
| Placement, 120 samples | 0.700 / 1.719 / **5.051** | 0.721 / 2.045 / 3.908 |
| Additional placements through full 120-cell section, 89 samples | 1.237 / 3.775 / **13.465** | 1.358 / 2.282 / **16.561** |
| Target query, 120 samples | 0.349 / 0.516 / 0.817 | 0.295 / 0.944 / **4.590** |
| Pool updates, 2,546 / 4,282 samples | 0.913 / 1.819 / **27.393** | 0.803 / 1.992 / **114.660** |

The strict <4 ms maximum is **not met by these measurements**. The host's quota and software rendering can contribute to long stalls, but these logs alone cannot attribute every maximum to the host. Do not discard maxima as “just noise” or infer target-hardware success from good percentiles. A release build on the reference GPUs and Deck must capture CPU/GPU frame timelines and input frames before acceptance.

Measured optimization: the original scan sorted all nearby instances in one frame, and the original allocator restarted its search from the first cell for every item. M2 now scans at most 192 candidates per frame into a bounded nearest-K heap, reserves half the 24 collider-bind budget for ray occluders, and resumes same-type slot searches after the previous allocation. Functional layout/conservation tests pass. The improved percentiles do not remove the observed maximum-time failures.

## Full-diversity audit and unresolved contract

`tools/profile_diversity.gd` renders **10,000 instances in 160 separate type batches**, repeating the ten authored mesh/material recipes sixteen times. This is a synthetic rendering audit, not 160 finished ItemDefs. All batches are visible; even this best-case single-batch-per-type setup costs **384 measured item draw calls**, matching its 384 mesh surfaces. There are no shadow passes or duplicate per-section batches in this audit.

Thus the ten-type fixture's 96 calls does **not** establish the requested whole-bunker <200 budget at 150–200 types. Per-type/per-section/per-surface batching can exceed that budget even with few instances. Increasing an instance count is cheap; increasing independently visible batches/material passes is not.

Proposed design decision before accepting M2:

- Preserve the current near-player interaction batches and stable-ID domain, but **merge distant static geometry by room and material atlas**, rebuilding dirty chunks outside pickup/placement. This changes the rendering contract for distant items and needs its own removal/culling/transition benchmarks.
- Alternatively define the budget as **visible items per room**, enforce occlusion/room visibility and reduce replacement assets to one surface where possible. This revises the whole-bunker criterion and still requires a measured worst-room content fixture.

Neither change has been silently substituted into this milestone. M3 visual production has not started. The decision and target-hardware hitch validation remain acceptance blockers.

## Reproduce

Run from the project root with the pinned engine. Avoid running import/tests or other benchmarks simultaneously with profiling.

```sh
./tools/check.sh

godot --headless --path . --script tools/profile_m2.gd -- \
  --output=res://.artifacts/m2-cpu --samples=120

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_m2.gd -- --output=res://.artifacts/m2-graphics --samples=120

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_m2.gd -- --cold --output=res://.artifacts/m2-cold

godot --path . --rendering-method gl_compatibility --audio-driver Dummy --disable-vsync \
  --script tools/profile_diversity.gd
```

On Cloud, graphics commands used `DISPLAY=:0` and the current Xorg `XAUTHORITY` path. This is host-specific; do not copy that path to another machine. On a supported target GPU, omit the Compatibility override to test the project's actual Forward+ configuration, record the GPU/driver/build/resolution, and keep those results separate from these software-renderer files.

Cold-import/rejection verification: `./tools/check_failure_paths.sh`. It creates a separate fresh project, verifies all tests/smokes, then demonstrates that an intentional failing test and an untyped declaration fail the harness.
