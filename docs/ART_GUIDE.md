# Placeholder asset pipeline — M2

These are intentional primitive placeholders, not final art. The room uses pale green/cream concrete, muted painted steel, wood and warm practical lights. M3 owns the final visual slice, baked lighting, decals and advanced materials.

## Coordinate and scale contract

- One Godot unit = one meter. Item visual root is a `Node3D` with a **center pivot** and unit scale. Labels face local **+Z**; +Y is up.
- `ItemDef.scene` contains visual nodes only. Runtime world/carry/shelf adapters own interaction and collision.
- `ItemDef.collision_shape` is a simple centered shape. `slot_footprint` conservatively encloses the visual, including caps and labels. GUT checks every authored mesh against this volume.
- The shelf origin is its lower-left-front corner. Slots advance +X, then -Z, then +Y. Grid cell dimensions are in `ShelfSectionDef`; capacity is computed, never an independent hand-entered count.
- Cans occupy a tapered 4/3/2 pyramid; supplies use a 4×1×3 grid; books use a 3×1×3 grid. Mixed footprints reserve whole cells and use canonical lexical item order.
- Provisional architecture grid: 0.5 m. Final texturing targets remain 512 px/m props and 1024 px/m hero items; ORM-packed PBR and UV2 bake requirements are finalized in M3.

## Generate placeholders

The JSON in `data/authoring/m1.json` defines categories, item dimensions/colors/material sounds, section grids, spawns and audio authoring parameters. Run:

```sh
python3 tools/generate_m1_assets.py
godot --headless --editor --import
godot --headless --script tools/bake_item_render_data.gd
python3 tools/generate_m1_assets.py
python3 tools/build_graybox.py
python3 tools/build_stress_scene.py
./tools/check.sh
```

These Python utilities are offline authoring tools. Label generation additionally requires Pillow 13.0.0; the existing Cloud installation was used. All runtime logic and engine tests use typed GDScript. They generate `.tres` Resources, `.tscn` primitive visuals, SVG icons and original PCM tones; nothing is downloaded during generation.

Four visual families are supported now: can, bottle, box and book. Each uses a **shared baked 256×256 bilingual EN/RU PNG label**. No item scene contains a runtime SubViewport. Localized hover/HUD text remains dynamic. Pillow rasterizes the bundled OFL font; these are generated textures, not external images. SVG icons are placeholders; the studio thumbnail baker remains M5.

`ItemRenderBaker` extracts static mesh parts, transformed relative to the visual root, with their surface materials. `ItemDef.render_data` points to the baked `.res` descriptor. Unsupported scripts, viewports, collision bodies, skeletons and skinned nodes are rejected. Held/flying visuals use the same static source scene; piles and shelves use its baked mesh/material resources. After editing any source scene, **rebake and regenerate the ItemDef reference** with the command sequence above. Imported animated models require a static wrapper; the baker does not silently discard animation.

The current catalog has 24 surfaces across ten types: cans/bottle have body, cap and label; boxes/books have body and label. Surface count is a real draw-call multiplier. See `PERF.md` before increasing type diversity. Per-type/per-section MultiMeshes do not make multiple materials a single draw.

Shelf labels are physical plates with a color strip, a category shape and text/count. Plate dimensions/font sizing and frame thickness are exported Resource fields. Completion colors the label and fades the under-shelf emission on. The editor dock label generator remains part of the later tooling pass.

## Add or replace an item

1. Add a unique item entry to the authoring JSON with category, English/Russian name, primitive family, meter dimensions, palette color and material-sound enum.
2. Ensure the category section has enough geometric capacity. For example, a three-layer pyramid with base width five has 5 + 4 + 3 = 12 cells. Confirm the item's rotated bounds fit if using leaning books.
3. Run the generators and checks. Review spawn positions on the worktop: adding content can require adjusting scatter columns/spacing and the authored room. Do not leave floating items outside the surface.
4. Inspect the item at 1.5 m and in inspect mode, its collision, pickup/placement, label direction and shelf fit. Short labels remain clearer at small physical sizes; hover tags provide the full localized name.

For purchased models, put originals under `assets/third_party/<pack>/`, never modify those files, and create a normalized wrapper under `scenes/props/`. Set the item's JSON `scene_override` to a project-relative wrapper path such as `scenes/props/purchased/can.tscn`, then regenerate. Adjust declared dimensions/collision as data and rerun validation. Alternatively change the `ItemDef.scene` Resource directly for an experiment, but the next generator run overwrites that generated definition.

No gameplay code changes are needed for a wrapper meeting the contract. Multiple static mesh surfaces are extracted by the M2 rendering baker and validated before gameplay. The surface budget is measured by `tools/profile_diversity.gd`; full-content acceptance remains blocked by the 160-type audit. Automatic imported AABB measurement, import mapping and the validation dock are explicitly deferred to M5.

## Audio provenance

M1 includes four pickup and four place variants for each of the seven material classes: 56 original generated tones. Their sample rate/duration/base frequencies are authored in JSON. Bank routing, voice limits, ±8% pitch variation and rhythmic placement pitch live in `AudioPalette`. Chime/rejection sounds use the generated bank. Replace streams in Resources without changing interaction code; final recorded ambience/music/SFX remain M6.

Keep the font's OFL notice and dependency hashes. There is no purchased art or third-party audio in the current room.

## Pile authoring and rebaking

The stress scene contains four `PileSpawner` markers under `Bakers`. Select one in the editor; expand its `PileBakeSettings` to edit area, weighted item mix, count, seed and first stable instance ID. Keep ID ranges disjoint across all room piles. The marker transform is the runtime placement; bake settings describe local coordinates. The Inspector button starts a separate headless Godot process, so the editor world is never used as a temporary physics sandbox. The Cancel button preserves the previous baked resource. Inspector button interaction itself has not been manually exercised on this Cloud desktop; the same underlying CLI is tested.

Equivalent command:

```sh
godot --headless --path /workspace --fixed-fps 60 --script tools/bake_pile.gd -- \
  --settings=res://data/piles/stress0_settings.tres \
  --output=res://data/piles/stress0.tres
```

Repeat for stress1–3, then `python3 tools/build_stress_scene.py` and `tools/check.sh`. The baker uses centered simple collision shapes, seeded nonoverlapping starting poses, a local floor and enclosing walls. It waits for every body to sleep for 30 consecutive physics frames, then atomically replaces `PileData`. A timeout/cancellation returns failure and preserves the previous output; it never labels an unfinished simulation as baked. Status JSON is written beside the output. The authoring volume must fit the initial bodies; increase it when validation rejects a dense starting layout.

The seed reproduces initial conditions, **not guaranteed bit-identical physics across engine/hardware versions**. Committed transforms are authoritative. Bake metadata records engine, seed and frame count. The stress room's four piles use IDs 0–2499, 2500–4999, 5000–7499 and 7500–9999.

`data/authoring/m2.json` controls stress-room placements and section geometry. `data/tuning/piles.tres` controls the 5 m collider radius, 256 proxies, 24 binds per physics frame, 192 scan entries per frame, 16 temporary dropped bodies and bounded settling. Exhaustion preserves carried ownership and asks the player to let dropped items settle. Runtime piles have no active rigid-body simulation.
