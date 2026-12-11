# Placeholder asset pipeline — M1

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
python3 tools/build_graybox.py
./tools/check.sh
```

These standard-library Python utilities are offline authoring tools. All runtime logic and engine tests use typed GDScript. They generate `.tres` Resources, `.tscn` primitive visuals, SVG icons and original PCM tones; nothing is downloaded during generation.

Four visual families are supported now: can, bottle, box and book. Each has a readable label rendered through a 256×256 one-shot `SubViewport` and applied to a mesh. The 30-item M1 scene uses individual visual nodes. **Before M2 instancing, bake these labels into shared textures/atlases:** do not carry hundreds or thousands of runtime viewports into the full bunker. SVG icons are placeholders; the studio thumbnail baker remains M5.

Shelf labels are physical plates with a color strip, a category shape and text/count. Plate dimensions/font sizing and frame thickness are exported Resource fields. Completion colors the label and fades the under-shelf emission on. The editor dock label generator remains part of the later tooling pass.

## Add or replace an item

1. Add a unique item entry to the authoring JSON with category, English/Russian name, primitive family, meter dimensions, palette color and material-sound enum.
2. Ensure the category section has enough geometric capacity. For example, a three-layer pyramid with base width five has 5 + 4 + 3 = 12 cells. Confirm the item's rotated bounds fit if using leaning books.
3. Run the generators and checks. Review spawn positions on the worktop: adding content can require adjusting scatter columns/spacing and the authored room. Do not leave floating items outside the surface.
4. Inspect the item at 1.5 m and in inspect mode, its collision, pickup/placement, label direction and shelf fit. Short labels remain clearer at small physical sizes; hover tags provide the full localized name.

For purchased models, put originals under `assets/third_party/<pack>/`, never modify those files, and create a normalized wrapper under `scenes/props/`. Set the item's JSON `scene_override` to a project-relative wrapper path such as `scenes/props/purchased/can.tscn`, then regenerate. Adjust declared dimensions/collision as data and rerun validation. Alternatively change the `ItemDef.scene` Resource directly for an experiment, but the next generator run overwrites that generated definition.

No gameplay code changes are needed for a wrapper meeting the contract. Multiple mesh surfaces are supported as individual visuals in M1. The M2 rendering baker must extract surfaces and enforce a surface/material budget before MultiMesh conversion. Automatic imported AABB measurement, import mapping and the validation dock are explicitly deferred to M5.

## Audio provenance

M1 includes four pickup and four place variants for each of the seven material classes: 56 original generated tones. Their sample rate/duration/base frequencies are authored in JSON. Bank routing, voice limits, ±8% pitch variation and rhythmic placement pitch live in `AudioPalette`. Chime/rejection sounds use the generated bank. Replace streams in Resources without changing interaction code; final recorded ambience/music/SFX remain M6.

Keep the font's OFL notice and dependency hashes. There is no purchased art or third-party audio in the current room.
