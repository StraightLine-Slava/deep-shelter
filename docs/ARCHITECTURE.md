# Deep Shelter — Architecture

M0–M6 are implemented. The [M5 report](M5_REPORT.md) covers the full bunker and automated verification. Physical input, GPU timing, renderer shutdown diagnostics and manual playthrough acceptance remain open. [M6 persistence](M6_REPORT.md) is implemented. [M7](M7_REPORT.md) is in progress.

M1 was authorized on 2026-12-11. Its implemented allocator uses a section-local integer cell grid: multi-cell footprints reserve contiguous cells, stacking tapers by layer, and leaning books reserve their conservative rotated bounds. Visual scenes use center pivots, meters and +Z label-facing direction. An isolated organizing session owns stable integer instance IDs across world, inventory and sections; animation only presents committed transactions. GameState exposes the resulting progress counters; the room's OrganizingSession owns item identity and placement state.

## 1. Product and engineering contract

Deep Shelter is a calm first-person organizing game set in a warm, tactile 1986 bunker. Its central loop is pick up → identify → carry → place. Restoration lighting makes progress visible; progression rewards items, sections, shelves, rooms and discovery without timers or failure penalties.

The full target is 150–200 item types, 7,000–9,000 items, 8–10 rooms across two floors plus a final chamber, 48 collectibles and 24 lore items. Earlier milestone sections preserve their original design contracts. The implementation sections and milestone reports record delivered functionality.

- Godot latest stable 4.x at implementation time; verify the release, then pin the exact engine version, download checksum and compatible GUT version. Upgrades require rerunning checks.
- GDScript with typed variables, parameters, return values, collections and signals. First-party warnings are errors, including untyped declarations. Dynamic engine/JSON boundaries are explicitly validated and converted to typed models.
- Forward+ is the primary renderer; built-in Jolt is selected and smoke-tested on the pinned version. Runtime piles never use continuous rigid-body simulation.
- No C# without measured evidence and user approval.
- Tunable content belongs in Resources, scenes or external data. Algorithms and structural constants may live in code; economy values, item definitions, movement tuning and room content may not.
- Finish and report one milestone at a time. No implementation of the next milestone before approval. Deferred work is tracked in `docs/BACKLOG.md`, not hidden in in-scope stubs.

## 2. Project layout

The project root is `/workspace`, with Git remote `https://github.com/StraightLine-Slava/deep-shelter.git`.

```text
res://
  project.godot
  addons/                   # pinned GUT, GodotSteam only in staged Steam exports
  assets/
    placeholder/            # generated geometry, labels and palette materials
    third_party/            # untouched purchased/imported source assets
    audio/music/            # licensed or generated placeholder tracks
    audio/sfx/
    textures/ decals/ ui/
  data/
    categories/ items/ shelves/ upgrades/ rooms/ lore/
    tuning/                 # movement, interaction, economy, audio, quality
    localization/           # strings.csv, English and Russian
  scenes/
    main/ player/ world/ rooms/ props/ ui/
  scripts/
    core/                   # autoloads, bootstrap, persistence boundaries
    data/                   # typed Resource schemas and validation
    gameplay/               # interaction, carry, slots, piles, progression
    platform/               # optional Steam client and callback ownership
    rendering/              # quality, restoration, batching, outlines
    tools/                  # @tool import, bake and validation tooling
  shaders/
  tests/
    unit/ integration/ fixtures/ performance/
  tools/                    # check, bake, simulation and export entry points
  docs/
```

Runtime code does not depend on editor plugins or GUT. Test fixtures are excluded from shipping content discovery. Third-party code retains its license and provenance; project warning policy must not be disabled to accommodate it. A dependency that cannot run cleanly requires a compatible version or a documented, narrowly scoped upstream fix.

## 3. Ownership, startup and dependency direction

Resources → pure domain services → application state → scene adapters → presentation. Domain code must run headless and must not query cameras, UI nodes or the scene tree to calculate results.

Autoload registration order:

| Service | Responsibility | Initial delivery |
| --- | --- | --- |
| `EventBus` | Explicit typed signals for committed state changes; never a string-based command bus | M0 |
| `Settings` | Typed defaults, validated application, separate settings file and change notifications | M0 baseline; full UI/remapping/localization in M6 |
| `ItemDB` | Load a deterministic content catalog, reject duplicates and malformed definitions, provide ID lookup | M0 minimal item/category schemas and validator; richer tooling M1/M5 |
| `GameState` | Session lifecycle and authoritative counters; domain transactions added with their milestones | M0 baseline; gameplay M1; economy M4 |
| `SaveManager` | Own save-path/slot conventions and honest availability reporting | M0 lifecycle only; actual persistence M6 |
| `AudioDirector` | Own Music, Ambience, SFX and UI buses, bus gains and routing | M0 baseline; interaction SFX M1; full audio/ducking M6 |
| `SteamBridge` | Own the optional Steam client, poll callbacks and reconcile earned bunker achievements | M7 |
| `InputDevices` | Keep the last input device across scenes and report loss of the active controller | M7 |

`InputDevices` subscribes to Godot connection changes in `_ready`. The menu, room and binding overlay report input before consuming it. `InputDeviceTracker` uses the thresholds in `input_policy.tres` to filter drift. Switching pads updates the device ID without changing the displayed controls. A disconnect clears that ID before notifying the room. Live play pauses and blocks repeated interaction until release. Open menus retain focus and a flying photo camera returns to its panel. Losing the last connected pad also cancels a pending gamepad binding started with the mouse. Connection alone never selects a device or resumes play.

A bootstrap scene initializes the gameplay services in dependency order, checks results and then enables the application. Avoid cross-autoload work in field initializers. Startup errors are reported with resource paths and actionable reasons; failed data validation prevents gameplay. Tests can inject catalogs and construct isolated state without depending on global singletons.

M0 deliberately exposes no fake save/load or future upgrade methods. An unavailable save capability is explicit, not a method that returns success without writing. An empty gameplay catalog is valid during M0, and separate fixtures exercise valid and invalid catalog loading. M1 requires populated playable content.

Signals carry stable IDs and typed payloads, such as item ID, section ID and count. A command validates and commits once before emitting an event. UI, animation and audio cannot award currency or mutate ownership independently.

## 4. Data contracts and validation

Definitions are immutable authored Resources. Mutable session state is separate. Stable `StringName` IDs are used in saves and references; file paths are not persistent identity. Catalog manifests list resources explicitly and are sorted before validation, avoiding dependence on directory ordering or editor-only discovery.

- `CategoryDef`: ID, localized name key, color, shape symbol and floor zone. Shape is always visible for color accessibility.
- `ItemDef`: ID, name key, category, subcategory, visual scene, simple collision shape, size class, footprint, maximum stack, material-sound enum, weight feel, icon, optional lore and collectible flag.
- `ShelfSectionDef`: stable section identity, category/subcategory acceptance, usable volume, spacing, fill pattern and computed capacity. Authored limits cannot exceed geometric capacity or the approximately 120-unit section content budget.
- `UpgradeDef` and typed effect/level Resources: ID, tier, cost, prerequisites and effect parameters. Effects are validated types, not executable strings.
- `RoomDef`: ID, section references, ambient profile and ordered restoration stages.
- `LoreEntry`, `PileData`, `QualityPreset`, `PlayerTuning`, `InteractionTuning` and `EconomyDef`: introduced when used by their milestone.

Validation rejects empty/duplicate IDs, missing references, missing localization, nonpositive footprints and stacks, invalid enums, unsupported visual structures, unreachable upgrade prerequisites and inconsistent restoration thresholds. Validation severity is explicit; production content must have zero errors. Tests assert expected invalid-data diagnostics without emitting unhandled engine errors.

M0 implements only the schema fields needed for catalog validation and baseline settings. The full ItemDef contract and the ten representative placeholders arrive in M1; full editor diagnostics, import and thumbnail tooling arrive by M5.

## 5. Gameplay transactions and deterministic shelving

The player is a `CharacterBody3D`. A separate interaction query resolves a target to a stable item/section handle, regardless of whether the source is an individual placeholder, pooled collider or MultiMesh instance. Input actions drive commands; keyboard and gamepad share the same command path.

Ownership follows an explicit state machine: pile/loose world → inventory → section, or inventory → loose world. Pickup and placement reserve their source/destination, validate capacity and category, commit ownership once and then animate the result. Interrupted tweens never duplicate or delete an item. Wrong placement preserves state and only triggers gentle item/label/audio feedback.

The slot allocator is a pure service with typed inputs and a deterministic result containing transforms, occupied cells and rejection reasons. Coordinates use a documented section-local convention, quantized dimensions and stable ID ordering. No global random state or unordered dictionary traversal affects placement.

M1 delivers `FRONT_TO_BACK`, `STACKED` and `LEANING_BOOKS`. `HANGING_HOOKS` and `CRATE_BIN` follow before full content validation in M5. Tests cover containment, overlap, exact capacity, rejection, mixed footprints, stable ordering and reproducibility.

Saving only per-type counts requires layout to be a canonical function of the entire count set. Each placement computes this canonical layout; existing items that change slots settle with a short tween. Group order is stable by item ID. Packing is bounded by the section limit and benchmarked in M2. If this cannot meet the interaction budget, any switch to persisted slot assignments must be documented as a save-contract change, not silently introduced.

Placed item visuals use MultiMesh batches per item type, section and mesh/material surface since M2. There are no per-item scene nodes after placement. Section, shelf and room completion are idempotent state transitions, so reloading or replaying an event cannot award stars twice.

## 6. Piles, batching and asset replacement

`PileBaker` runs an isolated editor/offline physics simulation and stores final transforms, stable instance IDs, item IDs, seed and bake schema version in `PileData`. Identical bake seeds are useful for authoring but do not guarantee identical physics across engine versions; the saved transforms are authoritative.

Runtime piles use MultiMesh batches and a spatial hash. An amortized proximity pool binds simple colliders to nearby stable instance IDs. M2 uses an incremental nearest-K max heap over spatial cells (192 candidate entries/frame), 256 StaticBody proxies and at most 24 new bindings/frame, reserving half for the current aim ray. Before raycasting, every intersecting item AABB must have a bound collider. Excess ray density delays selection instead of allowing pickup through an unbound occluder. The pool is camera/player-local; it does not allocate one collider for every item within five meters when a pile exceeds its capacity. Removing an item updates both renderer indices and reverse maps atomically. Fake settling updates affected transforms and spatial entries without restarting pile physics. The pool must prevent interaction with already removed or obscured instances.

Dropped items use a bounded temporary rigid-body pool (16 bodies), then convert to loose-pile instances on sleep. Persistent physics jitter has a 12-second freeze-and-convert fallback; this preserves identity and bounds runtime body use. A body remains a separately ray-pickable world item until conversion. Pool exhaustion has a defined fallback that preserves inventory ownership and provides feedback; items are never silently discarded. Worst-case drop bursts belong in the M2 stress test.

Purchased assets remain untouched in `assets/third_party/<pack>/`. Our wrapper scenes normalize meters, pivot, facing, scale, bounds and collision. The M2 editor/CLI baker extracts supported static mesh surfaces into render descriptors for MultiMesh use. Resource validation requires a valid descriptor before gameplay. The same descriptor feeds individual held visuals and world batches. Unsupported animated or excessive-surface assets are reported by the validator. A replacement satisfying this contract needs data rebaking, not gameplay code changes.

M2 placeholder labels are shared baked bilingual PNGs generated offline with Pillow and the bundled font. Future labels may also be authored with SubViewport rendering, then baked to textures/atlases. Thousands of live per-item SubViewports would violate the batching goal. Shared materials, atlas regions and instance custom data preserve identity without material duplication. IconBaker renders 256×256 transparent thumbnails from a fixed studio rig. ItemImporter measures AABBs and emits editable definitions using an explicit category CSV.

Proposed art standards, finalized in `docs/ART_GUIDE.md`: 1 Godot unit = 1 meter, 0.5 m architectural grid, 512 px/m props, 1024 px/m hero objects, ORM-packed PBR textures and no pure black/white base colors. Modular geometry and UV2 must be bake-ready.

## 7. Rendering and restoration decisions

Use a baked static base with dynamic restoration lights. This preserves LightmapGI bounce and avoids streaming four large lightmap sets per room. Bake only persistent illumination into the base; lights that turn on later cannot leave strong permanent baked illumination in the dark stage. Quality and memory measurements in M3 determine whether a room needs an alternate approach.

Each room has a box-projected reflection probe, practical light rig, local fog and restoration controller. Stage boundaries are data-driven: 0 below 30%, 1 from 30% to below 70%, 2 from 70% to below 100%, 3 at completion. Transitions take 3–5 seconds with staggered relay sounds and no camera shake. A debug menu can force all four stages; forced state is distinct from saved progression.

Renderer constraints and professional alternatives:

- Godot uses a viewport environment; independent overlapping `WorldEnvironment` nodes do not blend room grading automatically. Room volumes feed one environment controller that interpolates exposure, fog and supported adjustments. LUT blending needs a dedicated tested implementation if retained.
- AgX availability is checked against the pinned release; Filmic is the documented fallback. No unsupported property names are assumed.
- Hover outlines on MultiMesh need an additional hull pass or a small isolated hover representation. Per-instance custom data gates the effect; a flag alone does not create an outline.
- One MultiMesh renders one mesh with its surfaces; arbitrary imported scenes and materials cannot be batched as one draw automatically. The asset baker and surface budget enforce this constraint.
- Forward+ effects such as volumetric fog, SSIL and SSR cannot simply be enabled in Mobile. Low/Deck presets explicitly disable unsupported effects. A renderer change may require restart; the settings UI must say so.
- SDFGI is an optional measured Ultra alternative, not an additive requirement on top of LightmapGI. Record memory, performance and dynamic-light trade-offs.
- Lightmap/probe/occluder baking and visual validation require a graphics-capable run. A passing headless test is not evidence of visual quality.

High/Ultra target SSAO, SSIL, SSR, subtle bloom, local volumetric haze and TAA or the supported upscaler. Presets also control shadows, render scale, LOD, particles, visibility and sharpening. Small items fade around 25 m; room occlusion uses baked occluders. CRT, scanner, compass, category plates and top-surface dust each have isolated shaders and representative test scenes in M3.

## 8. Progression, audio and interface

The economy definition stores section +1, shelf +2, room +5, every 100 placements +1, and first category discovery +1 star. Tier gates are 25% and 60% of bunker completion. Gate denominators are explicitly authored valid placements; collectibles and optional lore do not accidentally block the main ending.

A deterministic pacing simulator uses declared travel/search/placement assumptions and purchase policy. It reports first purchase and gaps until 90%, across conservative and typical scenarios. Simulation estimates do not replace playtests. Baseline hold/sweep handling is designed in M1; the M4 Sweep Pickup upgrade controls its availability through data rather than creating another interaction implementation.

AudioDirector routes material variants, bounded pitch variation, rhythmic placement feedback and interface sounds. The bunker chooses a looping atmosphere from the restoration profile by room ID. Restoration dust controls its gain. One radio in the living quarters plays the selected station. With distance, its stereo pan narrows to the centre without restarting the stream. Cassettes use the SFX bus. A transient tape flag scales Music and Ambience from the latest preferences, including mute. Completion, replacement, closing a panel and leaving the scene clear that flag.

`GameplayBindings` derives two inputs per gameplay action from the project defaults. The settings file holds validated differences. A collision swaps the two affected assignments on the same device family. Menu navigation stays fixed. The modal settings layer temporarily removes focus from underlying controls and captures events before the scene acts on them. The HUD resolves prompts through the current InputMap and fades after inactivity. Reduced motion and high contrast suppress this fade. Category symbols are always visible. The theme combines JetBrains Mono and an original reward glyph.

## 9. Persistence boundary (M6)

`BunkerSaves` attaches only to the explicitly selected bunker run. `BunkerSnapshot` copies ownership and presentation values. `SaveManager` serializes `SaveFile` worker operations. `BunkerRestore` validates a detached session before replacing the live model, rebuilding the shelf layouts and reattaching the UI. The disk format preserves the ordered instance IDs in addition to the per-type counts so that the exact ownership partition can be verified before loading. Layout still depends only on the counts. See [M6_REPORT.md](M6_REPORT.md) for the full schema and replay procedure.

Use versioned DTOs independent of live nodes. Debug saves are inspectable JSON; release saves use a documented compressed encoding of the same validated schema. Store pile removal bitsets, section counts, loose transforms, inventory, currency, purchases, discovered/completed IDs, collectibles, lore, restoration, playtime and relevant content version. Settings have their own versioned file. Three save slots have explicit selection; no slot is overwritten by inference.

Snapshot authoritative state on the main thread; encode/compress/write the immutable snapshot on a worker. Serialize write requests and check completion on shutdown. Write a temp file on the same filesystem, flush/close, validate and promote with backup handling appropriate to the platform. Preserve the previous known-good save and recover from interrupted promotion. Atomic rename alone cannot guarantee durability on power loss.

`SaveFile.LOAD_ORDER` lists the primary, `.bak` and `.tmp` in order. A damaged committed file still occupies its slot. An isolated empty or invalid temporary file with the current writer prefix permits a new session. A retry stages through `.next` to protect that fragment or a valid recovery source. Neither `.next` nor `.bak.next` is a load candidate. The [M7 crash harness](M7_REPORT.md#interrupted-slot-writes) exercises a disposable copy of the writer.

Autosave every two minutes, on room completion and on graceful quit. The user-facing save time target is <200 ms; record snapshot stall and total completion separately. Failed writes surface an actionable message and retain recovery data.

Migration dispatch accepts known versions only. Deliver actual fixture-backed v1 → current migration with M6; do not create callable empty migrations for hypothetical versions. This resolves the brief's migration-stub wording while retaining its no-in-scope-stubs rule. Round-trip, corrupt file, unknown version, backup recovery and interrupted write tests are mandatory.

## 10. Verification and budgets

`tools/check.sh` will locate the pinned engine, run a headless editor import, run GUT noninteractively, and return nonzero on import, parse, test or first-party warning failure. A startup smoke run follows. Logs and test reports are retained. Run import and tests after every meaningful implementation change; documentation-only preparation cannot run them before a project exists.

Tests are layered: pure Resource/domain GUT tests, scene integration tests, deterministic simulation tests and separate graphics/performance sessions. M0 includes meaningful bootstrap, catalog validation, settings and input-map tests; allocator tests arrive in M1, progression in M4, save/migrations in M6.

| Budget | Measurement and delivery |
| --- | --- |
| GTX 1660 / RX 5600 class, 1440p High, 60+ FPS | Representative worst-room capture; document hardware and build |
| Steam Deck, 1280×800, stable 45–60 FPS | Physical Deck validation; do not substitute cloud/software GPU numbers |
| Under 2,000 worst-room draw calls | Include architecture, effects, shadows and items |
| Under 200 item draw calls | Test representative visible diversity and mesh surfaces, not a single repeated mesh |
| Pickup/place hitch under 4 ms | Record incremental CPU work and total frame time, warm/cold paths and percentiles/max |
| SSD startup under 10 s; save under 200 ms | Repeatable release-build measurements, with hardware and sample count |
| 30-minute clean play session | No engine errors/warnings; manual evidence remains separate from headless checks |

The whole-bunker <200 item draw-call aspiration is tight with 150–200 types and multiple sections/surfaces. Preserve the goal by combining spatial batching, room visibility, low surface counts and LOD. M2 must explicitly measure and report any conflict with per-section batching; do not claim the target from a nonrepresentative stress scene.

## 11. Current state and review gate

The user approved the design before coding. The project uses Godot 4.7.2 and GUT 9.7.1; exact hashes and provenance are recorded in `tools/dependencies.lock.json` and `docs/DEPENDENCIES.md`. All six autoloads, typed Resources, settings persistence, input bindings, localized menu and verification tooling are implemented. M1 adds ten ItemDefs, thirty instances, three shelf sections, a first-person controller and the full core loop. World saving remains explicitly unavailable.

M2 adds `PileBaker`/`PileSpawner`/`PileData`, shared render descriptors, dense stable-ID MultiMesh arrays, pooled proximity collisions, fake settling and dropped-body recycling. Both the original room and the 10,000-item stress scene use these adapters. `OrganizingSession` remains the ownership authority; presentation never awards progress independently. Shelf animations retain canonical destination poses separately from intermediate animation poses, so interruption/repacking cannot strand a placed item in the wrong slot.

`tools/check.sh` performs import, explicit validation of every first-party script, 69 GUT tests, and independent menu/sorting-room/stress startup smokes. `tools/check_failure_paths.sh` verifies a cold copy and two rejection paths. See `docs/M2_ATLAS_REPORT.md` and `docs/PERF_ATLAS.md` for evidence and unresolved acceptance gates.

The original M2 renderer required 96 item draws for the ten-type fixture and 384 for a synthetic 160-type single-pool audit. The authorized follow-up replaces physical per-type/per-surface batches with heterogeneous geometry-table instancing. The current ten-type fixture requires eight item draws; the strengthened 160-variant audit with four piles and 80 sections measures 168. This closes the demonstrated draw-count failure for those workloads, not the unmeasured final bunker or target GPU frame-time gates. See `PERF_ATLAS.md` for the vertex-work and memory trade-offs. M3 was subsequently authorized and is reported below.

## M2 follow-up — heterogeneous instancing (implemented, 2026-12-12)

Following the user's instruction to continue resolving M2, the renderer now uses a shared geometry table and material atlas, retaining MultiMesh transforms and stable-ID mappings. Physical batches group items into at most two power-of-two triangle budgets within each pile/section; logical per-type batches remain the ownership adapter. A vertex shader fetches the selected type's position/normal/UV/material data from a baked texture using INSTANCE_CUSTOM and VERTEX_ID. Padded triangles collapse to zero area. This changes the physical per-type/per-surface batching contract explicitly; it avoids duplicating all static geometry or rebuilding a mesh on pickup.

The compiler rejects unsupported material features instead of flattening them silently; the existing renderer remains an explicit per-item data choice and a `--legacy` profiler option. Tests cover geometry equivalence, IDs across shared-batch swap removal, hidden/moving instances, culling bounds and the two-group partition. Graphics checks cover material appearance, actual GPU custom data and draw count. The compiler selects the two-group split minimizing padded vertex counts for equally weighted catalog types; different room distributions can have more padding. Current profiling records that cost explicitly. This is M2 work, not the M3 visual milestone.

## M3 implemented visual slice — 2026-12-13

The user authorized continuation after the M2 atlas report. The independently selectable pantry slice uses the existing interaction domain. Room-owned Resources define four restoration stages (30%, 70%, 100%), transition timing, practical-light levels, grading, fog, ambient life and audio. One baked base supplies constant irradiance and 75 probes; five practicals supply dynamic stage lighting. Five data-defined quality profiles control supported renderer features, scaling, LOD, particles and visibility. A debug panel exposes stage forcing and shader previews without granting progression upgrades. The M1 training and M2 stress fixtures remain intact. Actual Deck/reference GPU performance remains an external acceptance gate.


## M4 implemented progression — 2026-12-14

The user authorized M4 after the M3 handoff. A pure `ProgressionState` observes committed `OrganizingSession` transactions, records idempotent receipts and validates purchases with an expected-level version. Room/section/shelf identities determine rewards; UI and animations never issue currency. Typed upgrade effects and levels, reward values and achievement thresholds are authored in `data/authoring/m4.json` and generated Resources. `ProgressionRoom` extends the pantry with a separate 60-item/six-section fixture, retaining independent M1–M3 fixtures. Physical CRT/cart/chute interactions open a pausing `ProgressionPanel`; movement, carrying, search effects and cosmetics apply from purchased Resources. The chute routes only previously completed categories and retains unrouteable queue entries. Scanner/hover share bounded per-batch overlay counts; scanner flags survive hover changes and clear on expiry/removal. The compass highlights the nearest available matching section. Collectibles and lore populate the clipboard from verified pickups; their full content remains M5. A data-driven eight-room/8,000-item simulator estimates pacing with real ownership/reward transactions; it is not a physical playtest or M5 content. Cart/chute storage joins the same ownership accounting as world, hands and shelves. Per-type stack caps are separate from total carrying capacity. Room and storage registration execute outside assertions so release builds retain the transactions. Photo entitlement is M4; camera implementation remains M7. See `M4_REPORT.md` for evidence and open acceptance gates.

## M5 authorized content pass

Use one global `OrganizingSession` for stable ownership across a contiguous two-floor bunker. Per-room read models share authoritative section states and inventory, while retaining fixed required-item denominators. `BunkerSession` routes verified receipts to the correct room, prevents foreign-room placement from counting toward completion and keeps optional robots/lore in a separate archive container. Optional finds never enter the vault-unlock denominator. The existing M1–M4 scenes remain independent fixtures.

Author nine work rooms around upper/lower hubs, an accessible stair connection and a sealed daylight chamber. Room placement, sections, piles, signs, categories and tuning are Resources/JSON. Full-bunker content validation must check unique identities, exact allocations, bounds, optional counts and room connectivity before enabling play. M5 also delivers the final two allocator patterns and import/validation/icon authoring tools.

## M5 implementation — full content

`data/authoring/m5.json` authors the production catalog and contiguous bunker. `BunkerRoom` extends the verified progression adapter with `BunkerDef`, global ownership, per-room restoration, room chute queues, optional archive/cabinet, readers and guarded daylight ending. Nine room projections share global inventory/SectionState objects; only required items enter their denominators. The original fixture catalogs/scenes remain independent. Item definitions and tuning remain Resources; production content is 200 types / 7,752 instances / 80 sections / 40 baked piles.

First-party editor tooling lives in `addons/item_workshop/`; import/validation/icon logic is shared with CLI verification. New source assets are normalized into wrappers without rewriting the source. Imported materials explicitly use the supported non-atlas path until a catalog bake. `tools/check.sh` now includes full-bunker validation, required-only transaction completion, startup, navigation with a carried item and permanent-obstruction checks from valid player stances. Each shelf uses one compound frame body. A separate area receives placement rays. An additional production-adapter playthrough exercises every required placement and the physical ending. See `M5_REPORT.md` for methodological limits and unresolved manual/hardware gates.

## M7 open floors

New slots default to `bunker-halls-1`. [The layout](../data/bunker/halls.tres) provides the rack centers and yaw, scatter area, seed and starting positions. [The compiler](../tools/build_halls.gd) reuses each dispatch item ID with its type, shuffles them together and assigns 106 items to each of 84 patches. Each patch samples 106 of 132 cells without replacement, with orientation and jitter limited by the rotated footprint. These are static floor placements. The coverage test checks contact, footprint containment and uniqueness in place of the Jolt sleep checks used for simulated piles. Shipping [open.res](../data/bunker/open.res) fixes packet order and save mask indices. Changing these needs migration or a new content ID.

`OpenHallBuilder` replaces the room walls, occluders and lightmap before the kit enters the tree. It keeps the staircase and vault. Each former room ID identifies a bank of shelves with its own restoration lights, progress and rewards. The nearest bank gives local context. The HUD sums placement counters by destination floor. For the first carried item it picks the nearest compatible section with capacity. `OpenHallPlan.waypoint` routes around the stair opening and through the correct landing. The HUD shows the horizontal distance to this waypoint. The compass upgrade adds a highlight.

Use `-- --halls` for direct bunker runs. Normal play takes its layout from the selected save or the new-game menu. The selection never rewrites an occupied slot.

## M7 scattered supplies

The production menu selects the content revision before entering the bunker. Local recovery checks primary, backup and temporary files in load order. An existing slot's content takes precedence over the new-game selection. The v2 envelope covers `bunker-1`, `bunker-dispatch-1` and `bunker-halls-1`. The v1 migration still targets classic. A different cloud layout can open in an unused slot. The restore validator checks content identity before staging a session.

The [dispatch manifest](../data/authoring/dispatch.json) controls nine extra loads, the rack geometry and the shuffle seed. The [model table](../data/authoring/dispatch.csv) supplies shape, finish, sound and translations. [The compiler](../tools/build_dispatch.gd) copies the 40 original piles, bakes nine more in Jolt, then permutes supply ID and type together within equal collision envelopes. All current supplies have the same mass. Robots and records retain their original poses. The game loads the compiled resource directly. A changed pile order, seed or instance identity needs a new content revision or explicit migration because saves reference pile-local mask bits.

A spawn room owns the pile transform, pickup bounds and floor contacts. The destination room owns the supply's progress, available shelves, restoration and rewards. `BunkerSession` builds all room views before assigning IDs to them. A nonempty `BunkerDef.destinations` maps each category to one room. The workshop accepts both tools and electronics. The validator checks that every delivery category has matching capacity. The direct scene and verification tools use classic by default. Pass `-- --dispatch` for the expanded map. Training, pantry and stress fixtures remain independent.

## Production bunker visuals after M6

The supply style table maps stable IDs to original geometry recipes and package artwork. Scene meshes, the shared atlas and studio icons use the same generator. Gameplay continues to use the original ItemDefs and pickup boxes. The [art guide](ART_GUIDE.md) describes the rebuild path.

Each production room receives batched fittings, a procedural surface finish and localized practical lights at runtime. Restoration profiles supply their colors and energies. The structural lightmap remains the ambient base. PileContacts groups soft floor shadows by room for the original pile records. It derives the display transform from the saved pose and mesh bounds. Settling and save restoration share the same movement path. Removing a record also removes its contact. Loose rigid bodies and shelves use their existing drawing paths. See the [visual comparison](VISUAL_REVIEW.md).

### Passage and shelf lighting

`BunkerDressing` installs [ServiceLights](../scenes/props/kit/service_lights.tscn) once on the production kit. It reads the original hub light positions, slab bounds, stairs and room origins. The scene supplies the colors, ranges, energies and fade distances. A single MultiMesh holds the fittings across both floors. Quality changes leave its visibility range alone because the batch center can be far from a visible fixture. The individual lights still fade by distance. Visual layers 2 and 3 separate the upper and lower concrete surfaces. Downward-facing ceiling panels under the landings receive the lower lights. Stairs on layer 1 receive both. Physics layers are unchanged.

`BunkerRoom` opts its shelves into the shared enamel material before adding them to the tree. The rear liner has no collider. The shader draws the task strips, stamped edges and plate details in local coordinates. The earlier room fixtures retain their own frame materials. `RoomAtmosphere.sync_bulb` mirrors the actual light color and energy during restoration, flicker and lamp theme changes.

### Bunker interaction display

`TrainingRoom._update_target` resolves the ray, shelf preview and optional long-range label before asking the room to describe the result. The production room attaches `BunkerHud` to the shared layout at runtime. It reuses the generated labels and icon so the scene generator and the earlier room fixtures stay independent of this presentation. The gameplay display follows the idle fade and hides during pause. Menus and save notices have their own visibility.

The display reads the current session on refresh, including after a save replaces the model. Room totals exclude optional finds. Ordinary pickups share the read-only `pickup_error` check with the transaction. Optional finds go directly to the archive and never require free hands. For mixed loads, `next_for_section` checks both the accepted item category and the destination room. The shelf prompt uses the existing ghost and selects the same item as placement, without a second layout calculation.

## M6 and M7 session boundaries

The three menu slots use validated snapshots of the production bunker. Worker writes, recovery, migration, settings and their limitations are detailed in [M6](M6_REPORT.md). The first startup derives the graphics default from the Steam Deck environment flag or Valve DMI identity. The settings file then overrides that default.

A purchased camera unlocks a temporary PhotoMode layer inside the paused ProgressionRoom. The layer owns an independent Camera3D, a private screen material and Forward+ lens attributes. Only the temporary camera moves. The room hides the gameplay canvas and suppresses hand, placement, hover, scanner and compass visuals. The shutter hides the controls through the next completed draw and writes a PNG outside slot storage. Returning to pause restores the player camera and active guides. Camera state and photos do not enter save snapshots.

## Desktop packaging

The player scene owns the hand beneath its camera. Rooms instantiate the player without adding a new child below an inherited camera during export. The five editor fixtures share that hierarchy. On room exit the audio director stops pooled feedback and clears the streams.

The [build script](../tools/build_desktop.sh) creates separate unsigned Windows and Linux x86_64 archives from standard Godot templates. It audits each pack in a directory outside the source tree. The Linux executable accepts `-- --verify-bunker` through the normal entry scene, loads the production room without a save slot and checks pickup, model attachment and audio completion. It then opens a fresh bunker, exercises compressed backup recovery through the same local reader as the slot menu, and writes only to a private automatically removed temporary directory. Debug grants and stage previews are absent from the release menu.


## Steam client lifecycle

The [optional Steam build](steam/README.md) adds a custom feature and a private staging copy of the pinned GDExtension. The regular project contains no native Steam library or App ID. The Steam autoload stays disabled until an explicitly configured export initializes the client and verifies its app and user identity.

After successful slot attachment, `BunkerSaves` lends the live progression state to `SteamBridge` until the scene exits. The bridge reads earned identifiers from the catalog every two seconds and on exit. It never mutates progression, the snapshot or the save thread. Only the native API boundary in `SteamSession` uses dynamic calls. The single outstanding achievement batch waits for the matching store callback. Failed or unanswered batches remain eligible for retry even when Steam's local cache already reflects the unlock. Account changes end this connection. No platform queue or account identifier is written to disk.

### Manual Steam Cloud transfer

The optional slot menu asks `SteamSession` for the signed-in account's Remote Storage permissions. The regular picker still offers all three local slots without a connection. Each [comparison](../scripts/platform/steam_cloud.gd) belongs to one menu session and one local path. It holds the original bytes of the local primary and cloud copies A and B. Before an upload or in-place restore it checks the local file and each readable copy again. A separate destination is allowed even if the source primary is damaged. The game checks the remote copies again and requires an unused destination when choosing the slot and when attaching the room. It never loads the damaged source into that destination. A failed cloud read disables writes. The player can still open a healthy sibling. A verified client write requires an exact readback. This is an optimistic check against the Steam client cache, with no distributed locking.

The selected copy is passed once through `SaveManager` to `BunkerSaves.attach`. For an in-place restore, `BunkerRestore` checks the occupied primary against the production room so a damaged primary cannot become the next backup. Both restore paths validate the candidate against the room before committing it. Normal game saves still use the serialized worker and rotate the prior primary into the backup. No Steam operation runs in that worker. The [Steam guide](steam/README.md#steam-cloud-backups) describes recovery limits and service configuration.
