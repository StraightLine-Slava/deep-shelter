# M3 pantry slice and self-audit — 2026-12-14

M3 implementation is delivered for review. **Full acceptance remains open:** this workspace has no hardware GPU or Steam Deck, and graphics shutdown diagnostics remain under investigation. M4 has not started. Historical M2 timing/hitch gates remain open independently of this milestone.

## Built and how to run

Open `project.godot` in Godot **4.7.2.stable.official.ed1daf0bf**, press F5, then **Enter the pantry — visual slice**. The separate M1 sorting room and M2 stress scene are retained. WASD/mouse move/look, LMB picks and places, Q drops, F inspects, Esc pauses, F3 shows the frame monitor. The pantry can also run directly:

```sh
godot --path . res://scenes/rooms/pantry_room.tscn
```

The 8 × 8 × 3.5 m pantry contains a cream/green modular primitive kit, steel ribs/pipes, door, crates, three category racks, worktable, signs, wear, radio, CRT and fan. Thirty existing items use the tested M1/M2 ownership/picking/placement system. Placeholder architecture, textures and original generated audio have reproducible authoring sources; they are not final purchased art.

Room Resources drive restoration at 0 / 30 / 70 / 100 percent. Four-second interruptible transitions stagger practical lights, grading, fog, dust, CRT power and room life. The LightmapGI base has **140 static mesh users, 128 × 128 × 8 texels and 75 probe points** verified with a real graphics renderer. Dynamic items use GI probes; stage practicals are excluded from the bake. The static reflection probe is captured once.

The graphics panel exposes five profiles, screen effects, MSAA 2×, sharpening, experimental SDFGI and restoration/shader previews. Preferences persist independently of world progress. Deck detection has unit coverage; a physical device has not been checked. Shader previews cover selected heterogeneous MultiMesh outlines, scanner pulse, compass through walls, CRT, category strips and dust/wet roughness. These previews do not implement or grant M4 upgrades.

## Self-audit: faults found and corrected

The review did not conclude that all previous work was already correct. It found and fixed:

| Fault | Correction and evidence |
| --- | --- |
| Main menu overflow after adding the pantry entry | Reduced spacing/title size; 1280 × 800 EN/RU control bounds checked by the capture tool |
| Pantry entry not following localization/order | Translation key and position immediately after the training-room entry; updated controller navigation test and M3 badge |
| Ambient light sampled a nonexistent sky; initial practicals were too dim | Explicit color ambient source and increased initial practical energy; regression assertion verifies the authored enum, and stage 0 was recaptured |
| Black powered CRT | Corrected unshaded shader output; close-up captured in the renderer |
| Coplanar wall trim flickered | Gave trim physical separation and rebaked geometry |
| Dust appeared as oversized squares | Billboard preserves particle scale; stage 3 hides residual particles |
| Noisy grain and damaged small signs | Smoothed placeholder grain and lossless imports for text textures |
| TAA/FSR2 changes emitted a mode conflict | Disable old temporal/MSAA state before changing scaling; exercise profile/mode switches |
| Stable light/environment properties rewritten every frame | Full state interpolation runs during transitions/events; idle processing only animates flicker/fan |
| Constant fill lights produced dynamic shadow passes | Bake their direct/indirect contribution and hide them in the normal lightmap path; Low/Deck also disable the main practical shadow |
| Outline culling did not include the hull thickness | Expanded shared-batch bounds to contain the outline |
| Dust material shared across room instances | Scene-local material; regression checks independent dust/CRT/environment resources |
| Headless probe check could imply false confidence | Graphics-backed probe point validation; headless report explicitly says probe checking is unavailable |
| Failed bake could be confused with an old bake | Require newer bake timestamp, nonempty textures/users and probe points |
| Editor bake rewrote unrelated source resources | Bake in an isolated project, copy back only verified lightmap assets and matching kit |

## Verification

All **77 GUT tests / 1,743 assertions** pass. The final test summary and measurements are stored in `verification/m3/` and [PERF_M3](PERF_M3.md). The harness imports from source, compiles all first-party scripts, runs GUT, checks main menu/training/stress/pantry startup and verifies lightmap paths/textures. A separate fresh-copy check proves that an intentional failing assertion and an untyped declaration fail the build.

Forward+ and Compatibility settings audits pass; the Forward+ run verifies actual FSR2 → MSAA → TAA transitions, the effects switch, reduced motion and SDFGI → baked GI switching.

The pantry integration test uses real physics rays to pick all thirty authored items, places them in valid sections, and verifies three completed sections, no remaining world/inventory items and restoration stage 3. Other checks cover interrupted transitions, debug return to automatic progress, scanner/hover channel preservation, removal of inactive outline passes, and Low → High shadow restoration.

Graphics captures are actual Godot output, not generated illustrations. The [stage gallery](screens/m3/index.html) shows identical camera framing for all four forced stages. Forced stages retain the same unsorted items to isolate lighting; the real completion loop is covered separately by the integration test. Captures also show MultiMesh hover, scanner, compass, powered CRT and pause/graphics UI. All five profile captures use the fully restored stage. Shader close-ups were taken after the Deck-profile pass; the stage gallery uses High. The graphics-menu screenshot demonstrates layout; its initially constructed dropdown is not a live readback of the profiler’s programmatic profile changes.

These are scripted graphics inspections and automated input/physics checks. No physical-controller comfort assessment, audio listening acceptance or 30-minute human play session is claimed. Audio was disabled with `--audio-driver Dummy` during graphics checks. No website was published. Source and verification materials are prepared for the user-specified public GitHub repository `StraightLine-Slava/deep-shelter`. Implementation commit: `e5e7867`; data/profile foundation: `5946ec6`. The user’s requirement to commit completed work is recorded in root `AGENTS.md`.

## Known limits and acceptance gates

- Actual Steam Deck/reference GPU FPS, hitch bounds and thermals are unmeasured. The cloud Vulkan device is **llvmpipe software rendering**. A profile named Deck is not a Deck hardware result.
- Graphics diagnostics and their reproduction are recorded in `PERF_M3.md`; headless success is not a claim of warning-free graphics.
- The reflection capture is static. Imported mesh LOD is supported by viewport settings, but geometry-table batches currently have per-pool distance culling rather than per-type LOD.
- Shader proof controls are developer previews. Full scanner/compass behavior, economy and upgrades belong to M4.
- Settings persist; room progress resets on restart/exit. World saves and full remapping remain M6.
- The low-resolution placeholder lightmap must be rebaked and inspected when replacing architecture/materials. Generator output preserves existing bake files and cannot detect visual staleness.
- M2 item-only draw-call evidence does not establish the draw budget of a fully populated bunker with M3 shadows and effects.

Next milestone after review is M4 progression, with its existing data-driven economy and pacing acceptance plan. The remaining M2/M3 gates stay visible in `BACKLOG.md`; they are not silently marked complete.
