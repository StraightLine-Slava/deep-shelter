# Placeholder asset pipeline — M2 atlas follow-up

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

Four visual families are supported now: can, bottle, box and book. Each uses a **shared baked 256×256 bilingual EN/RU PNG label**. No item scene contains a runtime SubViewport. Localized hover/HUD text remains dynamic. Pillow rasterizes the bundled OFL font; these are generated textures, not external images. The training catalog retains SVG icons. M5 uses the studio thumbnail baker described below.

`ItemRenderBaker` extracts static mesh parts, transformed relative to the visual root, with their surface materials. `ItemDef.render_data` points to the baked `.res` descriptor. Unsupported scripts, viewports, collision bodies, skeletons and skinned nodes are rejected. Held/flying visuals use the same static source scene; piles and shelves use its baked mesh/material resources. After editing any source scene, **rebake and regenerate the ItemDef reference** with the command sequence above. Imported animated models require a static wrapper; the baker does not silently discard animation.

The source catalog has 24 surfaces across ten types. The atlas compiler now expands their triangles into a shared floating-point geometry table and bakes diffuse colors/textures into a shared atlas. A MultiMesh vertex shader selects the type using instance custom data. Physical draws share at most two vertex-budget groups per pile/section; logical IDs and per-type ownership remain separate. The ten-type room uses 48- and 768-vertex templates. Different catalogs choose the minimum-padding split into at most two power-of-two triangle budgets. This reduces draw calls while increasing vertex fetch/padding work; see `PERF_ATLAS.md`.

Shelf labels are physical plates with a color strip, a category shape and text/count. Plate dimensions/font sizing and frame thickness are exported Resource fields. Completion colors the label and fades the under-shelf emission on. The editor dock label generator remains part of the later tooling pass.

## Add or replace an item

1. Add a unique item entry to the authoring JSON with category, English/Russian name, primitive family, meter dimensions, palette color and material-sound enum.
2. Ensure the category section has enough geometric capacity. For example, a three-layer pyramid with base width five has 5 + 4 + 3 = 12 cells. Confirm the item's rotated bounds fit if using leaning books.
3. Run the generators and checks. Review spawn positions on the worktop: adding content can require adjusting scatter columns/spacing and the authored room. Do not leave floating items outside the surface.
4. Inspect the item at 1.5 m and in inspect mode, its collision, pickup/placement, label direction and shelf fit. Short labels remain clearer at small physical sizes; hover tags provide the full localized name.

For purchased models, put originals under `assets/third_party/<pack>/`, never modify those files, and create a normalized wrapper under `scenes/props/`. Set the item's JSON `scene_override` to a project-relative wrapper path such as `scenes/props/purchased/can.tscn`, then regenerate. Adjust declared dimensions/collision as data and rerun validation. Alternatively change the `ItemDef.scene` Resource directly for an experiment, but the next generator run overwrites that generated definition.

No gameplay code changes are needed for a wrapper meeting the contract. Multiple static mesh surfaces are extracted by the M2 rendering baker and validated before gameplay. The budget is measured by `tools/profile_diversity.gd`, including an optional 84-pool distributed audit. Legacy material fallbacks are included in actual item draw counters. The M5 workshop below adds automatic imported AABB measurement, import mapping and the validation dock.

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

## Shared geometry/material compiler

`tools/bake_item_render_data.gd` now writes `data/render/catalog_atlas.res` once and makes each descriptor reference its row. It preserves positions, transformed normals, roughness, metallic values and unlit labels. The material atlas uses 256 px tiles, eight-pixel edge gutters and mipmaps; the geometry table uses unfiltered RGBA float texels. The physical dummy meshes have conservative custom AABBs covering all type geometry in their budget group. Hidden instances retain their row/flag through growth and swap removal.

The atlas path supports opaque, back-face-culled static triangle geometry, vertex normals, normalized 0–1 UVs, diffuse textures no larger than 256 px, scalar metallic/roughness, and standard per-pixel or unlit shading. It rejects custom shaders, transparency, normal/roughness/metallic maps, emission/detail/triplanar/displacement/fading and special lighting modes instead of silently stripping them. Source scenes are still used directly for held/flying visuals.

For a replacement requiring those material features, set **`atlas: false` in its authoring JSON** (or `ItemDef.atlas_enabled = false` before a manual bake). The normal renderer preserves its materials and contributes its original surfaces to draw-call accounting. This is an explicit data choice; unsupported materials do not quietly change appearance. Regenerate after changing the JSON choice. Disabling atlas rendering on an existing descriptor takes effect on scene instantiation without rebaking, because its original meshes/materials are retained. Enabling it requires a valid atlas bake. The catalog validator rejects an atlas-enabled item without a valid baked atlas reference.

`tools/compare_item_renderers.gd` compares the original and pooled paths from exactly the same camera and lighting, checks silhouette coverage and color error, and saves both images. It is a graphics test; headless buffer mocks cannot replace it. Large atlases increase memory use, and padded geometry increases vertex work. Future assets and final M3 materials must be profiled again; a low draw count is not proof of a faster GPU frame.

## M3 pantry kit and restoration authoring

`data/authoring/m3.json` describes the 8 × 8 × 3.5 m pantry envelope, practicals, prop dimensions, material palette, scatter and restoration targets. `python3 tools/build_pantry.py` regenerates an editable `scenes/props/kit/pantry_kit.tscn`, a separately playable `pantry_room.tscn`, textures and original placeholder audio. It preserves the existing bake; **rebake after changing static geometry, UV2, lighting or materials**. The generator does not validate that an old bake still represents new geometry. `tools/verify_pantry_bake.gd` checks mesh path linkage and nonempty textures, not visual freshness.

The wall grid is 2 m; structural trim is 0.05–0.2 m. Kit props use actual meter dimensions and simple collision. Current kit pieces are editable primitive nodes in one packed room kit. Replace a node with an imported wrapper at the same transform/path, mark static architecture for GI, generate UV2 and rebake. Purchased files stay untouched under `assets/third_party/`. Target texture density remains 512 px/m for props and 1024 px/m for hero/readable labels; the generated grain is inexpensive placeholder variation, not a finished texture set.

The one LightmapGI set stores constant base irradiance and probe data. Stage lights are excluded from baking; they fade at runtime. This avoids four texture sets and avoids instantly swapping baked light at 30%/70% thresholds. The two constant dim fill lights bake both direct and indirect light; they do not need dynamic shadow passes. Low and Deck also disable the main practical shadow. The bake uses two bounces, interior mode and low-frequency base lighting; stage practicals supply most of the visible contrast. Dynamic item instances and held meshes use GI probes. A MultiMesh samples GI as a batch; it does not provide independent per-item light probes across an entire bunker. Keep physical pools local to each pile/section.

Run `./tools/bake_pantry.sh` on a Vulkan-capable editor display. The first-party editor plugin invokes the real **Bake Lightmaps** action because Godot does not expose `LightmapGI.bake()` to GDScript. The runner works in an isolated project copy and copies back only the verified lightmap assets and matching kit scene. It checks a fresh bake timestamp, nonempty textures/users and graphics-backed probe points; a failed or canceled bake cannot silently reuse the old bake. The standalone verifier checks paths/textures headless, but probe contents require a graphics renderer. The normal editor's Bake button remains available. Lightmap files (`pantry.lmbake`, `pantry.exr`, its importer settings) must be committed together. Generated primitive meshes have UV2; imported replacements need unwrapped UV2. Inspect the bake at the actual camera distance before accepting imported content.

`RoomDef.restoration` owns the four `RestorationStage` values. Thresholds are 0 / 0.3 / 0.7 / 1.0. `RoomAtmosphere` blends from the current state, so changing targets midway is continuous. Only one designated fluorescent flickers; reduced motion disables that flicker and CRT animation. Room completion drives the stages through the existing ownership model. Debug forcing changes appearance only; choosing Automatic restores the actual progress target. Stage 3 removes dust, powers the CRT, starts the radio and spins the fan. Audio files are original generated placeholders; the final audio pass remains M6.

The room uses a box-projected reflection probe, runtime Forward+ FogVolume, renderer-aware fog fallback, scuff decals, GPU dust and the existing pickup/place/star feedback. Reflection capture is intentionally static for cost; it represents the room's initial capture, not a continuously recaptured reflection for each relay. Realtime stage lighting and SSR on High/Ultra supply changing highlights. The painted floor is rough enough that stale sharp mirror reflections are avoided.

Shader roles:

- `atlas_outline.gdshader`: actual heterogeneous MultiMesh geometry fetch, custom green channel selection, inverted hull. Only a group containing a selected instance receives an overlay pass; unselected vertices collapse. Original/loose visuals retain the bounded conventional hull.
- `heterogeneous_items.gdshader`: custom blue channel scanner pulse while red retains the geometry row and green retains hover. Swap, hide and growth preserve all channels.
- `scanner_pulse.gdshader`: matching overlay for loose source meshes; the M3 debug preview is not the M4 scanner upgrade.
- `compass_glow.gdshader`: low-alpha depth-test-off section silhouette. The preview meshes opt out of CPU occlusion culling; actual upgrade logic/arrow belongs to M4.
- `crt.gdshader`: curved sample coordinates, scanlines, subtle flicker and emissive phosphor with restoration power control.
- `category_plate.gdshader`: category strip and completion emission; the existing label text still carries its shape and localized name.
- `dust_layer.gdshader`: world-space triplanar grain, upward-facing dust and controllable wetness/roughness. The worktop's dust amount follows restoration.

Low/Medium/High/Ultra/Deck profiles are editable Resources in `data/rendering/`. They control supported screen effects, fog/glow, positional shadow atlas, render scale, TAA/FSR2, particle ratio, viewport LOD threshold and item visibility range. MSAA 2× replaces TAA/FSR2 when selected. Low and Compatibility use distance fog; Forward+-only effects are disabled on other renderers. SDFGI is an explicit experimental replacement for LightmapGI, not the default Ultra mode. Primitive placeholders have fixed topology; viewport LOD thresholds benefit imported meshes with generated LODs. Heterogeneous geometry-table batches currently use distance culling rather than native per-type mesh LOD; introducing true per-row LOD requires a separately baked geometry-table representation and renewed draw/vertex audits.

The preset visibility range applies per physical batch (20–30 m), not individually to each item; pools remain spatially local. High-quality fading is used on Forward+. The single-room envelope also has wall occluders generated from the same dimensions. The M5 bunker keeps all rooms resident and shares inventory and shelf state across them.

## M5 catalog, workshop and imported models

`data/authoring/m5.json` is the authoring source for the nine-room bunker: 128 required supply types, 48 robot silhouettes and 24 optional lore objects. It produces 200 production ItemDefs, 7,680 required units, 72 finds, 80 sections and 40 offline piles. The ten-type training/stress catalog remains independent. Each section has 96 cells; hooks have a single depth row and crate contents physically rest on the highest overlapping item below.

The generated supply models use [supply_styles.csv](../data/authoring/supply_styles.csv). Each of the 128 supply IDs maps to a model, an enamel color and a short English caption. The label generator in `tools/supply_models.py` takes the Russian name from the JSON. It prints the artwork on flat panels or a UV-mapped sleeve. Shared materials and shapes keep related products recognizable. The 48 robots and 24 records have separate recipes.

For a visual-only edit, run the asset generator, editor import, descriptor bake, studio icon bake and editor import in the sequence below. Verify that the new model fits the existing box. The supply regression checks scene transforms against the baked descriptors, measures visual bounds and counts distinct geometry layouts independently of label colors.

The **Item Workshop** editor dock validates the production catalog/full bunker, imports a folder through a CSV mapping, and renders transparent 256 × 256 three-quarter studio icons. It does not modify purchased source files. Supported sources are static glTF/GLB/FBX scenes that Godot has already imported. Animated or scripted scenes are rejected. The importer recenters the measured visual bounds, converts the declared source units into meters, creates a wrapper, derives a conservative box collider/footprint, and saves an ItemDef/render descriptor. Imported materials initially use the explicit non-atlas rendering path; combining them into the production atlas is a separate validated bake. Fresh imports reject existing outputs. Each new catalog keeps generated PNG and texture resources under its own `icons/` folder, so the same item ID in a second catalog cannot replace the first icon. The explicit studio bake action regenerates icons for the selected catalog.

### Add a mapped item

1. Copy the licensed source into a project asset folder; let Godot finish importing. Keep textures alongside the source as required by that format.
2. Create a CSV row with `file,id,category,name_key,subcategory,meters_per_unit,max_stack,material_sound`. Category is a Resource path; `name_key` must exist in both English and Russian. `meters_per_unit` is 1 for a meter-based model, 0.01 for centimeters. Keep IDs stable and reserve `catalog` for the generated catalog file.
3. Set **Imported glTF / FBX folder** and **Category mapping CSV** in Item Workshop, then click **Import mapped static models**. Output goes to `data/items/imported/workshop/` and `scenes/props/imported/workshop/`; its actual studio icon is assigned automatically.
4. Add the ItemDef/category to the desired catalog and press **Validate item catalog**. Place a representative item, check the +Z label/front, footprint and scale, then bake production batches/piles if needed.

The mapped import, normalization, icon render and validation are automated. The original offset-cube glTF fixture completed this pipeline in 974 ms after source import on the Cloud host; this is tool timing, not a measured novice editing session. The short workflow targets under two minutes once source import and translations are ready. No purchased pack was supplied: this verifies the supported replacement path with an original glTF, not arbitrary FBX files or a commercial art pack.

The same pipeline is available from the CLI (choose a new output directory if the example already exists):

```sh
godot --headless --editor --path . --import
godot --path . --script tools/import_items.gd -- \
  --folder=res://tests/fixtures/import \
  --mapping=res://tests/fixtures/import/example.csv \
  --output=res://data/items/imported/my_example --icons
```

`--icons` needs a graphics display. The committed `data/items/imported/example/catalog.tres` and normalized wrapper are a reproducible example, separate from the 200-item production catalog. Without `--icons`, the importer retains the mapped/default icon until the studio pass.

### Regenerate production content

```sh
python3 tools/build_bunker_assets.py
python3 tools/build_bunker_content.py
python3 tools/build_bunker_world.py
godot --headless --editor --path . --import
godot --headless --path . --script tools/bake_item_render_data.gd -- \
  --catalog=res://data/bunker_catalog.tres --output=res://data/render/bunker
godot --headless --path . --fixed-fps 60 --script tools/bake_bunker_piles.gd
python3 tools/build_bunker_content.py
godot --path . --script tools/bake_bunker_icons.gd
python3 tools/build_bunker_assets.py
godot --headless --editor --path . --import
./tools/bake_bunker.sh
./tools/check.sh
```

Run only the stages affected by a change. Visual mesh edits require new descriptors and icons. Rebake physical piles when collision geometry or sizes change. Rebake the lightmap when changing the static kit or the lights that contribute to the bake. Keep the final editor-saved kit paired with its bake. Pile inputs use an explicit shuffled type sequence: counts and instance IDs are deterministic; committed natural-sleep Jolt results are the authoritative poses, not a promise of bitwise cross-platform physics.

To replace an existing generated visual, set its JSON `scene_override` to the normalized wrapper path and update `size` to enclose the new model. Preserve its ID, category and required count. Rebuild its render representation and icons, rebake affected piles, and rerun the complete content/ownership validator. The generator adds the authored label clearance to Z; the validator rejects visuals outside the centered footprint. A material unsupported by the atlas compiler must remain explicitly on the non-atlas path or be adapted deliberately.
