# Deep Shelter · Lighting and supplies

The first six scenes in the slider show [M7 lighting](M7_REPORT.md#bunker-lighting). The other five show the earlier M6 comparisons below.

[Open the comparison slider locally](screens/visual-review/index.html) or click either image below for the original 1280 × 800 capture. The same fixed cameras look at the same piles in both builds.

| M6 baseline | Revised bunker |
| --- | --- |
| ![Original airlock](screens/visual-review/before/airlock.png) | ![Airlock with cooler fills and a lit path to the exit](screens/visual-review/after/airlock.png) |
| ![Original workshop](screens/visual-review/before/workshop-detail.png) | ![Workshop tools and fastener cases](screens/visual-review/after/workshop-detail.png) |
| ![Original food supplies](screens/visual-review/before/pantry-detail.png) | ![Tins, jars and cartons on the pantry floor](screens/visual-review/after/pantry-detail.png) |
| ![Original pantry at entry](screens/visual-review/before/pantry.png) | ![Task lamp over the pantry table](screens/visual-review/after/pantry.png) |
| ![Original pantry with stage 3 lights](screens/visual-review/before/pantry-restored.png) | ![Revised pantry with stage 3 lights](screens/visual-review/after/pantry-restored.png) |

The last row forces lighting stage 3 with the piles intact to isolate the lighting change. In ordinary play the player has already put the supplies away at this stage.

## Art direction

Six public [Bunker Tidy Up screenshots on Steam](https://store.steampowered.com/app/5212940/Bunker_Tidy_Up/) informed the use of localized lighting and easily distinguished shapes. All meshes, package illustrations and room finishes in this update were made for Deep Shelter.

- The original airlock lost much of its detail in shadow. The new environment uses an explicit ambient color. Cool service lights alternate with warmer fixtures, and the workbench has a dedicated lamp. The four progression stages still control light intensity, dust and fog.
- Painted wall panels, worn safety markings, conduit brackets, cupboard vents and door trim give the rooms scale. Wider shelf signs separate category names from the counter. Distant text and small package print still need close viewing at Low.
- The [128 supply recipes](../data/authoring/supply_styles.csv) use 65 model keys and an 18-color palette. A spanner, pliers and a screwdriver now have distinct working ends. Similar groceries share containers but vary by lid, bilingual label and color. The [art guide](ART_GUIDE.md) covers regeneration.

<p>
<img width="110" alt="Spanner" src="../assets/placeholder/bunker/icons/b_tools_01.png">
<img width="110" alt="Pliers" src="../assets/placeholder/bunker/icons/b_tools_02.png">
<img width="110" alt="Screwdriver" src="../assets/placeholder/bunker/icons/b_tools_03.png">
<img width="110" alt="Tomato tin" src="../assets/placeholder/bunker/icons/b_food_03.png">
<img width="110" alt="Pear halves" src="../assets/placeholder/bunker/icons/b_food_06.png">
<img width="110" alt="Mineral water" src="../assets/placeholder/bunker/icons/b_drinks_02.png">
<img width="110" alt="Mug" src="../assets/placeholder/bunker/icons/b_household_01.png">
</p>

Original pile objects have soft floor contacts in nine room batches. Slim items resting in oversized pickup boxes receive a display offset. Their saved transforms, collision boxes and shelf dimensions stay unchanged. Contacts follow settling and disappear on pickup. They only cover the original piles, so items dropped elsewhere have no artificial floor shadow.

## Reproduction

Use the pinned Godot 4.7.2 editor and a graphics display. For the baseline, use commit `1cc5adf` with only the updated `tools/capture_bunker.gd` copied in. Run the following after import in each checkout with separate output directories.

```sh
godot --path . --audio-driver Dummy --rendering-method gl_compatibility \
  --fixed-fps 60 res://tools/capture_bunker.tscn -- --art-review \
  --output=res://.artifacts/visual/after
```

These captures use the Low preset at 0.75 render scale with the HUD hidden and physics paused for the player and room. The Cloud machine used Mesa llvmpipe with the [M5 CPU workaround](M5_REPORT.md#graphics-host-limitation-and-workaround). Its driver reports unsupported V-Sync. The [before](verification/visual-review/before.log) and [after](verification/visual-review/after.log) logs record whole-frame draw counts. The five views added 6–18 draws each. The shared atlas grew from 2.77 to 4.06 MiB on disk. These single frames cannot establish frame rate or memory use on a physical GPU.

## Verification

- `tools/check.sh` passed [117 tests with 7,285 assertions](verification/visual-review/junit.xml), [44 navigation checkpoints](verification/visual-review/bunker_navigation.log) and [access checks](verification/visual-review/bunker_access.log) for 7,752 items, 80 shelves and three devices. The [content run](verification/visual-review/bunker_content.log) placed all 7,680 required supplies and conserved every item. The training and stress fixtures remain independent.
- The [descriptor bake](verification/visual-review/bake.log) and [icon bake](verification/visual-review/icons.log) covered all 200 item types. Regenerating assets reproduced the tracked supply scenes and artwork. The two final graphics passes produced byte-identical PNGs for all five viewpoints.
- The [first restart check](verification/visual-review/restart-first.log) wrote the slot successfully but failed the diagnostic gate on exit with six leaked objects and three resources still in use. Four isolated verbose creation runs did not reproduce it. The [repeat](verification/visual-review/restart-repeat.log) and [final restart test](verification/visual-review/restart.log) passed creation, resume, ending reload and backup recovery. The original exit diagnostic remains unexplained.

This update leaves the static kit, original lightmap, Jolt poses and save schema in place. The previous [M5](M5_REPORT.md) and [M6](M6_REPORT.md) manual playthrough, listening, controller, Steam Deck and physical GPU checks remain open. M7 has not started.
