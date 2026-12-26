# M7 · Ship preparation in progress

## Open floors

Choose an empty slot for the new default. Both 44 × 46 m halls have open sightlines to the central staircase. Each floor has 42 patches of 106 scattered objects, with the center aisle and the approaches to the wall racks left free. The lower floor uses blue markings and the upper one uses gold. Start downstairs. The upgrade terminal, readers and cabinet are upstairs along the wall beyond the rail. The vault is downstairs.

[![Following a telephone to the upstairs racks](screens/m7/halls/guide.png)](screens/m7/halls/guide.png)

[Russian slot menu](screens/m7/halls/layout.png) · [Start facing the stairs](screens/m7/halls/stairs.png) · [Upper landing](screens/m7/halls/floor.png) · [Household goods](screens/m7/halls/delivery.png)

| Floor | Loose objects at start, including optional finds | Ordinary supplies to carry to the other floor | Spaces on shelves |
| --- | ---: | ---: | ---: |
| 1 · lower | 4,452 | 2,704 | 3,392 |
| 2 · upper | 4,452 | 1,682 | 5,440 |

The counter tracks deliveries to this floor. The number of objects on the ground starts out equal on both floors. The shelves have different capacities because each category has its own destination. In total 4,386 of the 8,832 supplies need a trip between floors. Pick up a supply for a direction and distance to the next turn, the stairs or a compatible rack. Inspect with F to see the destination. Tab lists racks by floor.

### Open floor verification

* The [suite](verification/m7/halls/junit.xml) passed 155 tests. After editing the menu and item messages we reran the [binding and localization tests](verification/m7/halls/labels.xml) against both imported translations. Distribution and routing tests check per-cell clearance, floor contact, equal counts, deliveries in both directions and paths around the rail. [The access probe](verification/m7/halls/access.log) checks 8,904 objects, 98 shelf sections and three devices. [The stair run](verification/m7/halls/walk.log) uses movement and ray interactions for one delivery in each direction, then drives the cart up and down.
* [The menu replay](verification/m7/halls/slots.log) starts all three layouts and resumes each with another option selected. [The scripted run](verification/m7/halls/playthrough.log) fills 98 sections and reaches daylight before collecting optional finds. [The reverse-order run](verification/m7/halls/fullsave.log) checks a compressed endgame save in a fresh scene, including all robots, records and stars. These runs automate placement.
* [Graphics captures](verification/m7/halls/gl.log) use the Russian HUD at 1280 × 800, Low, OpenGL Compatibility on Linux Mesa llvmpipe. The software driver warns that VSync control is unavailable. The in-game views precede a routing tie fix at rail corners. The [menu check](verification/m7/halls/menu.log) uses the final Russian text. They show the scene and interface only. No physical GPU timing, native Windows, Steam, Deck or controller sign-off. Previous M7 limitations remain open.
* [Unsigned archives](verification/m7/halls/SHA256SUMS) were extracted and checked for startup, pickup and save recovery under [Linux](verification/m7/halls/extracted-linux.log) and [Wine](verification/m7/halls/wine-windows.log). These checks were headless. Wine reports its Bluetooth and window ghosting limitations.

### Reproduce the open floor checks

Run from the project root in Bash with the [pinned Godot](../.godot-version). Use a fresh profile for the replay scenes. The menu test creates three disposable slots. The last two commands require a graphics display.

```sh
./tools/check.sh
./tools/build_desktop.sh
export XDG_DATA_HOME="$(mktemp -d)"
for check in access playthrough; do
  godot --headless --path . --fixed-fps 60 "res://tools/verify_bunker_${check}.tscn" -- --halls
done
godot --headless --path . -- --verify-bunker --halls
mkdir -p .artifacts/halls
for source in docs/verification/m7/halls/*.{gd,tscn}.txt; do
  cp "$source" ".artifacts/halls/$(basename "$source" .txt)"
done
godot --headless --path . res://.artifacts/halls/slots.tscn
for scene in walk fullsave; do
  godot --headless --path . --fixed-fps 60 "res://.artifacts/halls/${scene}.tscn" -- --halls
done
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/halls/menu.tscn
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/halls/capture.tscn -- --halls
```

Use the shipped resource for testing. For content authoring, `godot --headless --path . --script tools/build_halls.gd` rebuilds it from the dispatch catalog and [floor plan](../data/bunker/halls.tres). Preserve save identity as described in the [architecture notes](ARCHITECTURE.md#m7-open-floors).

## Scattered supplies

Choose Scattered supplies before starting a new slot to keep the nine separate rooms with mixed supplies. The layout stays the same across new games and reloads. The local supplies option starts the original game. Existing saves keep their own layout. The following results describe the earlier two-layout build.

| In the bunker | Classic | Scattered supplies |
| --- | ---: | ---: |
| Supply designs | 128 | 164 |
| Required supplies | 7,680 | 8,832 |
| Optional robots and records | 48 + 24 | 48 + 24 |
| Baked piles | 40 | 49 |
| Shelf sections | 80 | 98 |
| Required supplies outside the destination | 0 | 5,301 |
| Of those, on the opposite floor | 0 | 2,858 |

You can start a trip with different items of one category. A later upgrade lets you mix categories. The carry panel shows the first item's category and destination floor, then confirms the correct room. Inspect with **F** or **X** on the controller to reveal its name. Door signs show example objects and category names. The new [illustrated inventory](screens/m7/dispatch/index.html) groups all 36 additions by destination.

| Airlock | Workshop entrance |
| --- | --- |
| ![Loose supplies for both floors](screens/m7/dispatch/mix.png) | ![Workshop with tool and electronics signs](screens/m7/dispatch/workshop.png) |
| **Extra pantry rack** | **Rotary phone inspection** |
| ![Two shelf sections with 64 slots each](screens/m7/dispatch/rack.png) | ![The inspection panel reveals the living quarters](screens/m7/dispatch/inspect.png) |

| Forward+ High · mixed pile | Forward+ High · held model |
| --- | --- |
| ![Airlock and loose supplies with volumetric fog](screens/m7/dispatch/forward.png) | ![Examining the phone under the airlock lamps](screens/m7/dispatch/forward-inspect.png) |

The [Forward+ run](verification/m7/dispatch/vk.log) completed both views at 1280 × 800. The existing shutdown warning for seven texture RIDs recurred. Compatibility reported that the display driver could not change V-Sync. The four [Compatibility captures](verification/m7/dispatch/gl.log) used the Low profile at 1280 × 800 with Russian labels. A short-range, shadowless fill light softens dark faces on near supplies and held models. The door panels sit in front of the conduits. Inspection text sits below the hand model. The Windows ZIP includes the updated [bilingual instructions](../tools/windows/START-HERE.txt).

### Verification of the new layout

* The [content audit](verification/m7/dispatch/content.log) found nine destinations at every source. It filled 98 sections with 8,832 supplies, awarded 339 stars and accounted for 8,904 instances. The [scripted production run](verification/m7/dispatch/playthrough.log) exercised pickup, placement and the final walk to daylight before collecting the optional finds. It invoked the adapters directly for bulk placements.
* A [separate trip](verification/m7/dispatch/trip.log) picked up sliced peaches with a ray in the airlock, walked down the stairs and around the pantry table, then targeted the new rack. The delivery added one to pantry progress and zero to airlock progress. The [navigation run](verification/m7/dispatch/navigation.log) covered 44 checkpoints including the cart. The [reachability audit](verification/m7/dispatch/access.log) checked 8,904 items, 98 sections and three readers against permanent obstructions. It treats movable clutter as cleared in turn.
* A [reverse-order domain run](verification/m7/dispatch/fullsave.log) finished all deliveries, obtained the 72 optional finds and reopened its 25,818-byte compressed snapshot in a fresh scene. All 98 sections were complete and the ending, 339 stars and all 8,904 instances survived.
* The [menu replay](verification/m7/dispatch/slots.log) created one slot of each layout. Each retained the held supply and original content when resumed with the opposite checkbox setting. The [test suite](verification/m7/dispatch/junit.xml) passed 153 tests and 9,070 assertions including cross-room placement, both snapshot encodings, load protection and model bounds. Classic [content](verification/m7/dispatch/bunker_content.log), [navigation](verification/m7/dispatch/bunker_navigation.log) and [access](verification/m7/dispatch/bunker_access.log) also passed.
* A [fresh import](verification/m7/dispatch/clean-summary.log) repeated all 153 tests and the classic fixture checks. The [failure-path check](verification/m7/dispatch/failure-paths.log) rejected both an intentional assertion failure and an untyped declaration in the isolated copy.
* The [unsigned desktop packages](verification/m7/dispatch/SHA256SUMS) passed the [Linux](verification/m7/dispatch/Linux-pack.log) and [Windows](verification/m7/dispatch/Windows-pack.log) pack audits. From fresh extractions, [Linux](verification/m7/dispatch/extracted-linux.log) and [Windows under Wine](verification/m7/dispatch/wine-windows.log) ran headless menu startup and the expanded bunker. Both picked up a supply, recovered a compressed save with the backup preserved and retained all 8,904 items.

The cloud display used the [Mesa workaround](M5_REPORT.md#graphics-host-limitation-and-workaround) and disabled optimizations via GALLIVM_PERF=nopt for the Vulkan run. Wine reported its Bluetooth service and window ghosting diagnostics. The scripted tests do not measure manual sorting time, enjoyment or travel balance. The graphics runs used Mesa software rendering. Hardware GPU, native Windows, physical controller, Deck performance and the prior release gates below remain open. M7 remains in progress.

### Reproduce the scattered layout checks

Start from the committed assets with the pinned engine. Use the same arguments after the executable name to check an extracted package with the last command.

```sh
./tools/check.sh
godot --headless --path . --script tools/validate_bunker.gd -- --dispatch --playthrough
for check in navigation access playthrough; do
  godot --headless --path . --fixed-fps 60 "res://tools/verify_bunker_${check}.tscn" -- --dispatch
done
godot --headless --path . -- --verify-bunker --dispatch
```

The [capture](verification/m7/dispatch/capture.gd.txt), [menu](verification/m7/dispatch/slots.gd.txt), [full save](verification/m7/dispatch/fullsave.gd.txt) and [walk](verification/m7/dispatch/trip.gd.txt) scripts are stored with their scene files as plain text. Replay them on Linux with an isolated profile. The menu replay writes two disposable saves.

```sh
mkdir -p .artifacts/dispatch
for source in docs/verification/m7/dispatch/*.{gd,tscn}.txt; do
  cp "$source" ".artifacts/dispatch/$(basename "$source" .txt)"
done
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . res://.artifacts/dispatch/slots.tscn
godot --headless --path . --fixed-fps 60 res://.artifacts/dispatch/trip.tscn -- --dispatch
godot --headless --path . --fixed-fps 60 res://.artifacts/dispatch/fullsave.tscn -- --dispatch
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/dispatch/capture.tscn -- --dispatch
godot --path . --rendering-method forward_plus --audio-driver Dummy --fixed-fps 60 res://.artifacts/dispatch/capture.tscn -- --dispatch --output=res://.artifacts/dispatch/vk
```

Run ./tools/check_failure_paths.sh to repeat the clean import and the two negative checks. The [architecture notes](ARCHITECTURE.md#m7-scattered-supplies) describe the data model and save compatibility. Asset authors can rebuild the [models and atlas](verification/m7/dispatch/icons.log) and [compile the layout](verification/m7/dispatch/bake.log) with the following sequence. Treat the committed baked poses as the save baseline. Check for identity or mask changes before shipping a rebake.

```sh
python3 tools/build_bunker_assets.py --dispatch
godot --headless --editor --import --path .
godot --headless --path . --script tools/bake_item_render_data.gd -- --catalog=res://data/dispatch_catalog.tres --output=res://data/render/dispatch
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --script tools/bake_bunker_icons.gd -- --dispatch
python3 tools/build_bunker_assets.py --dispatch
godot --headless --editor --import --path .
godot --headless --path . --fixed-fps 60 --script tools/build_dispatch.gd
```

## Bunker lighting

Warm ceiling lamps mark the upper landing. Cool lights over the lower walkways leave the center clear for the stairs. Each step has amber markers, and light strips under the shelves pick out the front edges. Room signs now have dark backplates. Choosing a lamp theme changes both the visible bulbs and the light they cast.

| Before · `ce2ee73` | After |
| --- | --- |
| ![Stairwell with dark steps and gaps above the walls](screens/m7/light/before/stairs.png) | ![Cool lower landing, warm staircase and edge lights](screens/m7/light/after/stairs.png) |
| ![Old upper landing](screens/m7/light/before/landing.png) | ![Upper landing with suspended fittings and walkway markings](screens/m7/light/after/landing.png) |
| ![Original pantry entrance](screens/m7/light/before/passage.png) | ![Pantry sign with a lit passage](screens/m7/light/after/passage.png) |
| ![Original shelf undersides](screens/m7/light/before/rack.png) | ![Enamel shelves with task strips and ribbed panels](screens/m7/light/after/rack.png) |
| ![Original view towards the airlock door](screens/m7/light/before/entrance.png) | ![Airlock with window frame, sign and shelf markers](screens/m7/light/after/entrance.png) |

The [local comparison slider](screens/visual-review/index.html) starts with these five pairs. The [before](verification/m7/light/before.log) and [after](verification/m7/light/after.log) runs used the same positions, Russian text, 1280 × 800, Compatibility, Low and reduced motion. The camera script disables the HUD and player movement. In the shelf view it forces stage 3 without moving any supplies. OpenGL reported the existing V-Sync warning on this software driver. Small lettering at the far end of a room still needs a closer view at Low.

One early capture showed light pools without the housings on Low. The item draw distance was hiding the whole group of fixtures when its center was far from the camera. The fixtures now remain visible while each light fades separately. Separate lighting layers keep the lower lamps from shining through the upper floor. The [runtime tests](../tests/unit/test_bunker_runtime.gd) cover these settings, shelf backing clearance and theme changes.

### Forward+ haze at High

The [first Vulkan frame](verification/m7/light/vk-haze.log) exposed a separate problem. The hub set conventional fog but left volumetric fog at the engine default. This washed out the railings and the far doors at High. I stopped that run after capturing the landing. The hub now uses the same volumetric conversion as the rooms, with density 0.0035 and the hub fog color. Both images below include the new fittings. The sixth view in the slider compares them.

| Initial High pass | Corrected High pass |
| --- | --- |
| ![Fog obscures the far doors](screens/m7/light/before/fog.png) | ![Visible handrails, lamps and doors](screens/m7/light/after/fog.png) |

The [repeat](verification/m7/light/vk.log) captured the same view with software Vulkan and completed. Godot again reported seven leaked texture RIDs at shutdown. The cause is unresolved. These captures do not measure frame rates on physical hardware.

### Automated checks

* `./tools/check.sh` passed [149 tests with 8,499 assertions](verification/m7/light/junit.xml), the [content audit](verification/m7/light/bunker_content.log), [44 navigation checkpoints](verification/m7/light/bunker_navigation.log) and [access to all 7,752 items, 80 sections and three devices](verification/m7/light/bunker_access.log). Godot 4.7.2 and GUT 9.7.1 ran in a disposable profile.
* Before the fog correction, the [scripted playthrough](verification/m7/light/playthrough.log) placed 7,680 supplies through the production pickup and placement methods, walked through the open vault and reached the ending before optional finds. It also accounted for all 48 robots and 24 records. Reproduce with a fresh Linux profile and `godot --headless --path . --fixed-fps 60 res://tools/verify_bunker_playthrough.tscn`.

### Reproduce the views

Run `./tools/check.sh` on Linux with the pinned Godot editor. Use a graphics display and a fresh profile for each pass. To compare against `ce2ee73`, copy the same two capture files into that checkout after import. The Cloud host used the [Mesa workaround](M5_REPORT.md#graphics-host-limitation-and-workaround) with two software worker threads. The Vulkan run used `GALLIVM_PERF=nopt`.

```sh
mkdir -p .artifacts/light
cp docs/verification/m7/light/capture.gd.txt .artifacts/light/capture.gd
cp docs/verification/m7/light/capture.tscn.txt .artifacts/light/capture.tscn
for renderer in gl_compatibility forward_plus
do
  XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/light/profile.XXXXXX")" \
    godot --path . --rendering-method "$renderer" --audio-driver Dummy --fixed-fps 60 \
      res://.artifacts/light/capture.tscn -- --output="res://.artifacts/light/$renderer"
done
```

## Windows startup

The [Windows build](DESKTOP_BUILDS.md#windows-startup-help) includes [English and Russian instructions](../tools/windows/START-HERE.txt) and a windowed OpenGL launcher. Extract all six files together. Start with `DeepShelter.exe`. If the driver fails to open Vulkan, close the game and run `DeepShelter-OpenGL.cmd`.

| Direct EXE · 1280 × 800 | OpenGL launcher · 1024 × 640 |
| --- | --- |
| ![Windows menu on software Vulkan](screens/m7/light/windows-direct.png) | ![Windows menu on software OpenGL](screens/m7/light/windows-menu.png) |

* `./tools/build_desktop.sh` produced [unsigned desktop archives](verification/m7/light/SHA256SUMS). The pack audits passed for [Windows](verification/m7/light/Windows-pack.log) and [Linux](verification/m7/light/Linux-pack.log). Both ZIPs passed an integrity check and were extracted into a path containing spaces. The two Windows text files matched their sources after decoding the line endings and UTF-8 signature. With the EXE or PCK missing, the launcher printed the extraction hint and returned exit code 1.
* The extracted [Windows EXE under Wine 10](verification/m7/light/wine-windows.log) and [Linux executable](verification/m7/light/extracted-linux.log) passed [startup, pickup and backup recovery](DESKTOP_BUILDS.md#local-desktop-smoke-tests). Both recovered one held item, preserved the backup and accounted for 7,752 items. Wine reported the Bluetooth driver failure and a window ghosting stub.
* In separate Wine runs, `DeepShelter.exe` with no flags and `cmd /c DeepShelter-OpenGL.cmd` both displayed the menu in an isolated X display. The [direct](verification/m7/light/launcher-default.log) and [OpenGL](verification/m7/light/launcher-opengl.log) logs show WASAPI failing to open an audio device and falling back to dummy audio. Wine could not report the SDR white level. An [earlier capture](verification/m7/light/early-display-close.log) lost the Vulkan presentation surface when the script stopped the X display with the game still open. On repeat, both windows received a normal close request before stopping the display. Both closed and their launch commands returned success. The presentation error did not recur. Native Windows launch, audio, hardware performance and the [remaining acceptance checks](#outstanding-acceptance) are still open.

## Sorting in the bunker

Look at a supply to see the item, its category and the current pickup binding. The lower left shows what you are carrying and where the first item belongs. When a shelf can take something from a mixed stack, the prompt names the item that will actually go on that shelf. The upper left tracks the current room. The upper right tracks bunker totals and available stars. The scanner shortcut appears after purchase and shows the cooldown in seconds.

| Pickup and placement in the pantry | Feedback |
| --- | --- |
| ![Garden peas and the left mouse button](screens/m7/hud-take-ru.png) | ![The stack contains peas, so the player cannot take jam yet](screens/m7/hud-blocked-ru.png) |
| ![Shelf preview with the controller binding and destination](screens/m7/hud-place-ru.png) | ![One item in the section, room and bunker](screens/m7/hud-placed-en.png) |

The first capture exposed a low-contrast pickup binding and a missing star count after pickup. Separate HUD formatting for the bunker fixed both. The [repeat](verification/m7/hud/gl.log) used the Low preset at 1280 × 800 with Russian text at the maximum menu setting of 120% and English text at 100%. The [headless replay](verification/m7/hud/replay.log) checked the same actions and stayed within the screen bounds for the star count. The script positions the camera, waits for physics to bind the pile colliders, aims at a real supply and uses the room's interaction path. A synthetic D-pad press switches the prompts. The driver was software OpenGL with the [Mesa workaround](M5_REPORT.md#graphics-host-limitation-and-workaround) and the existing unsupported V-Sync warning.

* `./tools/check.sh` ran [148 tests and 8,304 assertions](verification/m7/hud/junit.xml) with Godot 4.7.2 and GUT 9.7.1. The new [HUD tests](../tests/integration/test_bunker_hud.gd) cover blocked pickup, full hands, optional finds, distant labels, mixed loads, remapping, high contrast, scanner cooldown and pause. A [two-room fixture](../tests/unit/test_bunker_session.gd) also checks that a matching category from the wrong room cannot hide a valid item later in the stack.
* The [scripted production run](verification/m7/hud/playthrough.log) placed 7,680 supplies in 80 sections, reached daylight before optional finds and finished with all 48 robots, 24 records and 7,752 items accounted for. It invokes the room's pickup and placement methods directly, advances tweens and walks through the exit using movement input.
* The first full check overlapped the desktop export. It stopped after the [navigation log](verification/m7/hud/navigation-concurrent.log) recorded a Jolt job limit warning between the upper landing and the lower floor. All 44 waypoints were reached. A [similar warning](M5_REPORT.md#graphics-host-limitation-and-workaround) occurred in M5. The cause remains unconfirmed. Repeating the entire suite separately passed without warnings, including the [content audit](verification/m7/hud/bunker_content.log), [44 waypoints](verification/m7/hud/bunker_navigation.log) and [access to every item, shelf and reader](verification/m7/hud/bunker_access.log).
* `./tools/build_desktop.sh` produced the [unsigned archives](verification/m7/hud/SHA256SUMS) and audited both packs ([Linux](verification/m7/hud/Linux-pack.log), [Windows](verification/m7/hud/Windows-pack.log)). Extracted copies passed [startup, pickup and backup recovery](DESKTOP_BUILDS.md#local-desktop-smoke-tests) on [Linux](verification/m7/hud/extracted-linux.log) and [Windows under Wine 10](verification/m7/hud/wine-windows.log). Wine reported its Bluetooth driver failure and window ghosting stub. Both headless runs recovered the held item and preserved the backup.

Reproduce on Linux after running the project checks. The last command requires a display.

```sh
mkdir -p .artifacts/hud
cp docs/verification/m7/hud/capture.gd.txt .artifacts/hud/capture.gd
cp docs/verification/m7/hud/capture.tscn.txt .artifacts/hud/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/hud/profile.XXXXXX")" \
  godot --headless --path . --fixed-fps 60 res://tools/verify_bunker_playthrough.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/hud/profile.XXXXXX")" \
  godot --headless --path . --fixed-fps 60 res://.artifacts/hud/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/hud/profile.XXXXXX")" \
  godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/hud/capture.tscn
```

The controller and camera images below record earlier builds. Manual play, handheld legibility, native Windows and [other acceptance checks](#outstanding-acceptance) remain open.

## Controller loss and return

The game remembers which controller you used in the menu. Unplugging that controller during play opens pause with **Return to the room** selected. The stack stays in hand. To continue, select the button with a controller, keyboard or mouse. Connecting a controller leaves the game paused. A held trigger must be released before another pickup or placement. Disconnecting an idle controller leaves play uninterrupted.

| Active controller removed | Resumed with a different controller |
| --- | --- |
| ![Russian pause message and focused return button](screens/m7/pad-lost.png) | ![Pantry with restored RT and Start prompts](screens/m7/pad-resumed.png) |

The [graphics run](verification/m7/pad/gl.log) used the full bunker, Russian text at 120%, Low and a 1280 × 800 viewport. The camera and room physics were fixed for matching shots. Device 2 disconnected first, then the active device 4. Device 6 connected and sent A through the viewport to resume. The run reported 7,752 items. These events were simulated. Mesa llvmpipe used software OpenGL with the [host workaround](M5_REPORT.md#graphics-host-limitation-and-workaround) and reported the existing unsupported V-Sync warning.

* `./tools/check.sh` passed [144 tests and 8,131 assertions](verification/m7/pad/junit.xml) on Godot 4.7.2. [Device tracking](../tests/unit/test_input.gd) covers drift and handover. [Room and binding tests](../tests/integration/test_pad_recovery.gd) cover the menu transition, inventory, held RT and interrupted rebinding. [Progression tests](../tests/integration/test_progression_room.gd) cover clipboard focus and camera pose when flight stops.
* The [content run](verification/m7/pad/bunker_content.log) placed 7,680 supplies across 80 sections. All 44 [navigation checkpoints](verification/m7/pad/bunker_navigation.log) and the [access check](verification/m7/pad/bunker_access.log) passed.
* `./tools/build_desktop.sh` produced [unsigned standalone archives](verification/m7/pad/SHA256SUMS) after the [Linux](verification/m7/pad/Linux-pack.log) and [Windows](verification/m7/pad/Windows-pack.log) pack audits. On unpacked copies, the [desktop smoke and recovery checks](DESKTOP_BUILDS.md#local-desktop-smoke-tests) passed on [Linux](verification/m7/pad/extracted-linux.log) and [Windows under Wine 10](verification/m7/pad/wine-windows.log). Both recovered the held item and preserved the backup. Wine reported its Bluetooth driver failure and window ghosting stub. These checks ran headlessly.

Reproduce the images after the project checks on a Linux graphics display with the pinned editor. The capture requires a disposable profile.

```sh
mkdir -p .artifacts/pad
cp docs/verification/m7/pad/capture.gd.txt .artifacts/pad/capture.gd
cp docs/verification/m7/pad/capture.tscn.txt .artifacts/pad/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/pad/profile.XXXXXX")" \
  godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/pad/capture.tscn
```

Physical disconnects, OS device enumeration and gameplay feel still require a controller and Steam Deck. GPU performance, fresh machines, native Windows, live Steam services and a warning-free 30-minute play session remain open.

## Recovery into a free slot

Open **Steam Cloud backups**, choose the slot containing your backup and select **Play from copy**. When there is an existing local save the confirmation screen now offers separate, unused slots. A primary that fails decoding, a recovery-only file, a test grant or a pending temporary file prevents in-place replacement. A valid cloud backup can still be opened elsewhere. A structurally readable primary also passes full game validation before an in-place restore proceeds. The [transfer guide](steam/README.md#steam-cloud-backups) describes both options.

| Local files protected | Choose a free slot |
| --- | --- |
| ![Cloud comparison with protected local data](screens/m7/protected.png) | ![Open copy B in a separate slot](screens/m7/destination.png) |

The [menu replay](verification/m7/recovery/rescue.log) preserved a four-byte primary in slot 2 byte for byte. It resumed copy B at 942 seconds and saved in slot 3 with all 7,752 items. Slot 1 stayed empty. The test client received no writes. The [new test](../tests/integration/test_steam_cloud.gd) also checks that a primary, backup, temporary file or staging file appearing after confirmation prevents the transfer. A changed Steam login or a lost connection blocks loading. These checks use an in-memory client. They cannot establish server synchronization.

Reproduce after the ordinary checks on Linux. Use a new disposable profile for each invocation. The [graphics run](verification/m7/recovery/gl.log) at 1280 × 800 used the [Mesa workaround](M5_REPORT.md#graphics-host-limitation-and-workaround) and logged the existing unsupported V-Sync warning.

```sh
mkdir -p .artifacts/release-check
cp docs/verification/m7/recovery/capture.gd.txt .artifacts/release-check/capture.gd
cp docs/verification/m7/recovery/capture.tscn.txt .artifacts/release-check/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/release-check/profile.XXXXXX")" \
  godot --path . --headless --fixed-fps 60 res://.artifacts/release-check/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/release-check/profile.XXXXXX")" \
  godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/release-check/capture.tscn
```

## Compressed backup check in desktop exports

The [desktop check](DESKTOP_BUILDS.md#local-desktop-smoke-tests) now confirms that a compressed slot survives a damaged primary. It uses a fresh bunker and a private temporary directory, without selecting any player slot. The first [editor trial](verification/m7/recovery/initial.log) rejected the resaved inventory. A minimal reproduction showed that Godot array equality distinguishes integer IDs from the floating-point numbers returned by JSON parsing. The check now compares the exact inventory length and the individual numeric ID. The [repeat](verification/m7/recovery/roundtrip.log) passed. No disk format change was needed.

* The regular and clean-import runs of `./tools/check.sh` passed [139 tests and 8,001 assertions](verification/m7/recovery/junit.xml) on Godot 4.7.2. The [content check](verification/m7/recovery/bunker_content.log) confirmed 7,680 placements. The [navigation](verification/m7/recovery/bunker_navigation.log) and [access](verification/m7/recovery/bunker_access.log) checks passed.
* The first desktop build stopped on a [GUT update error](verification/m7/recovery/gut-update.log). The builder now uses an isolated editor profile and the same pinned GUT compatibility table as the ordinary project checks. Diagnostics still stop the build. After the fix, `./tools/build_desktop.sh` produced both [standard unsigned ZIPs](verification/m7/recovery/SHA256SUMS). [Linux pack](verification/m7/recovery/Linux-pack.log) and [Windows pack](verification/m7/recovery/Windows-pack.log) checks passed. Each archive held exactly one executable, the game pack and the two notices.
* Extracted copies on [Linux](verification/m7/recovery/extracted-linux.log) and [Windows under Wine 10](verification/m7/recovery/wine-windows.log) passed the startup, pickup and compressed recovery checks. Wine logged the Bluetooth driver and window ghosting diagnostics again. The standard archives run independently of Steam and do not show the Cloud menu.
* The [negative checks](verification/m7/recovery/failure-paths.log) ran the suite from a fresh import and correctly rejected both a deliberately failing assertion and an untyped variable.

### Offline Steam recovery checks

The earlier [recovery archives](verification/m7/recovery/SHA256SUMS) contain the game at `4a2a04b`. The optional [Steam builder](steam/README.md) now requires Linux recovery to pass before keeping a build. An initial import under concurrent load timed out after 600 seconds. Repeating `python3 tools/build_steam.py .tools/steam/godotsteam-4.24.zip` separately completed without changing the timeout. Both sets of native libraries matched the pinned ZIP byte for byte.

| GodotSteam 4.24 with App ID 0 | Pack | Extension and menu | Pickup and backup recovery |
| --- | --- | --- | --- |
| Linux x86_64 | [Audit](verification/m7/recovery/steam/Linux-pack.log) | [Startup](verification/m7/recovery/steam/Linux-start.log) | [Recovered](verification/m7/recovery/steam/Linux-bunker.log) |
| Windows x86_64 under Wine 10 | [Audit](verification/m7/recovery/steam/Windows-pack.log) | [Startup](verification/m7/recovery/steam/windows-smoke-test.log) | [Recovered](verification/m7/recovery/steam/windows-verify-bunker.log) |

Both binaries passed `--headless -- --smoke-test` and `--headless -- --verify-bunker`. The extension check now includes the six Cloud methods. These checks ran without Steam initialization, server access or player saves. The Windows checks have the same Wine diagnostics as the regular build. Native Windows and live Steam checks remain open.

## Manual Steam Cloud backups

The [Steam build guide](steam/README.md#steam-cloud-backups) covers setup and transfer between devices. A configured Steam client can keep two named backups for each of three slots. The player chooses when to make or load a copy. A comparison is discarded on cancel. Local autosaves and ordinary builds remain independent of the service. Back has initial focus on confirmation screens.

| Russian comparison | Resume confirmation |
| --- | --- |
| ![Local slot and two backups](screens/m7/cloud-ru.png) | ![Resume from B with Back selected](screens/m7/cloud-confirm.png) |

* On the pinned Godot 4.7.2 engine, `./tools/check.sh` passed [138 tests with 7,934 assertions](verification/m7/cloud/junit.xml), [7,680 required placements](verification/m7/cloud/bunker_content.log), [44 navigation checkpoints](verification/m7/cloud/bunker_navigation.log) and [shelf and reader access](verification/m7/cloud/bunker_access.log). The [four local launches](verification/m7/cloud/restart.log) passed with `./tools/check_saves.sh`.
* [Six tests](../tests/integration/test_steam_cloud.gd) use two local paths and an in-memory Steam client. They cover stale comparisons, permissions, account changes, short reads, oversized data, denied and truncated writes, unreadable siblings, future schemas, test grants, invalid ownership, backup rotation and synthetic controller cancellation. The first focused run reported mixed numeric assertion types and controls still queued for removal. The tests now check the decoded numbers as floats and wait for deferred deletion. The final suite reported neither issue.
* In a separate [menu-to-bunker run](verification/m7/cloud/play.log), slot 2 resumed copy B at 942 seconds with 7,752 items. The primary still contained the original 662 seconds until the worker saved. The old primary then became the backup. Slots 1 and 3 stayed empty. The [graphics pass](verification/m7/cloud/gl.log) used Compatibility at 1280 × 800 and default UI scale. The host's software OpenGL driver again warned about unsupported V-Sync.
* The Linux GodotSteam 4.24 [method probe](verification/m7/cloud/native.log) checked 17 native signatures including the six Cloud methods and the existing callback without starting Steam. In a disposable Godot project with the pinned extension, copy [the probe](verification/m7/cloud/contract.gd.txt) as `cloud_api.gd` alongside `scripts/platform/steam_session.gd` and `scripts/saves/save_file.gd` at the project root. Run `godot --headless --editor --import` followed by `godot --headless --script cloud_api.gd`.

Reproduce the menu check after running the full suite on Linux. Both commands use the test client and fresh profiles. The second command needs a graphics display. This host used the [Mesa workaround](M5_REPORT.md#graphics-host-limitation-and-workaround).

```sh
mkdir -p .artifacts/cloud
cp docs/verification/m7/cloud/capture.gd.txt .artifacts/cloud/capture.gd
cp docs/verification/m7/cloud/capture.tscn.txt .artifacts/cloud/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/cloud/profile.XXXXXX")" \
  godot --path . --headless --fixed-fps 60 res://.artifacts/cloud/capture.tscn
XDG_DATA_HOME="$(mktemp -d "$PWD/.artifacts/cloud/profile.XXXXXX")" \
  godot --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 res://.artifacts/cloud/capture.tscn
```

No credentials or App ID were used. No Steam server transfer, conflict prompt or replication between physical devices was exercised. The earlier packaged builds below predate the backup menu.

## Optional Steam integration

The [Steam build guide](steam/README.md) covers opt-in exports, App ID handling and remaining service checks. Added GodotSteam 4.24 achievement reconciliation for the [20 production achievements](steam/achievements.csv), localized Rich Presence tokens for English and Russian, and a separate build path. The normal editor and standard exports remain independent of Steam. The game never sends test-budget achievements to Steam. A failed store stays pending until the correct app confirms it or the process exits. A changed Steam identity closes the session.

* [132 GUT tests with 7,743 assertions](verification/m7/steam/junit.xml) passed on Godot 4.7.2. A [clean import](verification/m7/steam/failure-paths.log) passed the same 132 tests. The harness rejected a deliberately failing assertion and an untyped variable. Five tests use an in-memory Steam client to verify offline play, batching, a missed callback, store and lookup failures, an account change, test-grant exclusion and reconciliation. The [four-launch save test](verification/m7/steam/restart.log), [content](verification/m7/steam/bunker_content.log), [navigation](verification/m7/steam/bunker_navigation.log) and [access checks](verification/m7/steam/bunker_access.log) also passed.
* The [native API probe](verification/m7/steam/native.log) checked the 11 methods and the storage callback on the Linux extension without initializing a Steam account. To reproduce, copy [the probe](verification/m7/steam/contract.gd.txt) as `contract.gd` and the version of `scripts/platform/steam_session.gd` from `d0a2cb2` into the root of an imported Godot 4.7.2 scratch project with the pinned extension. Run `godot --headless --path . --script contract.gd` there.
* An initial disposable editor import using paths containing `..` reported an ObjectDB snapshot directory error and aborted after import. A repeat with normalized profile paths exited cleanly. The separate Steam project uses absolute paths. No Steam credentials were supplied and no online state was changed.

### Disconnected Steam exports

Ran `python3 tools/build_steam.py .tools/steam/godotsteam-4.24.zip` with App ID 0. The [Linux pack](verification/m7/steam/Linux-pack.log) and [Windows pack](verification/m7/steam/Windows-pack.log) contained only GodotSteam under addons. The two native libraries for each platform matched the pinned ZIP byte for byte. Both directories included the engine, font and GodotSteam notices. The builder also rejected a mismatched ZIP and out-of-range App IDs. The ordinary pack passed the standard audit and was rejected in Steam mode.

| Environment | Offline startup | Bunker |
| --- | --- | --- |
| Linux x86_64 | [Extension and menu](verification/m7/steam/Linux-start.log) | [Pickup](verification/m7/steam/linux-bunker.log) |
| Windows x86_64 under Wine 10 | [Extension and menu](verification/m7/steam/windows-smoke-test.log) | [Pickup](verification/m7/steam/windows-verify-bunker.log) |

The startup command was `--headless -- --smoke-test`. Both executables reported `STEAM_EXTENSION_READY` and `FOUNDATION_READY`. With `--headless -- --verify-bunker` each confirmed a held item and conserved 7,752 objects. Wine again reported its Bluetooth driver and window ghosting diagnostics. The Steam builds are local test directories. Neither native Windows operation nor live account behavior is established by these checks.

### Standard builds with the Steam client disabled

The [current archive hashes](verification/m7/steam/SHA256SUMS) identify the ordinary unsigned builds of the game code at `8c5069c`. Ran `./tools/build_desktop.sh`, extracted both ZIPs and checked the hashes. The [Linux executable](verification/m7/steam/extracted-linux.log) and [Windows executable under Wine](verification/m7/steam/wine-windows.log) passed both startup and bunker pickup. Each ZIP contains only the executable, matching PCK, Godot notices and JetBrains Mono license. Use the [desktop launch guide](DESKTOP_BUILDS.md).

## Previous integrated desktop builds

The [archive checksums](verification/m7/integration/SHA256SUMS) identify the unsigned x86_64 builds with both recovery and camera changes. See [launch instructions](DESKTOP_BUILDS.md) for Windows and Linux. The checks under Earlier desktop test builds cover a previous revision.

| Check | Result |
| --- | --- |
| `./tools/check.sh` | [127 passing tests, 7,695 assertions](verification/m7/integration/junit.xml). All 7,680 required placements completed in the [content check](verification/m7/integration/bunker_content.log). It conserved 7,752 items and awarded 291 stars. [Navigation](verification/m7/integration/bunker_navigation.log) reached 44 checkpoints. The [access check](verification/m7/integration/bunker_access.log) covered 80 shelves and three readers. |
| `./tools/check_saves.sh` and `python3 tools/check_save_crashes.py` | All four [menu and bunker launches](verification/m7/integration/restart.log) and 36 [forced writer exits](verification/m7/integration/crash.log) passed. Details are in [Interrupted slot writes](#interrupted-slot-writes). |
| `./tools/check_failure_paths.sh` | The [isolated harness](verification/m7/integration/failure-paths.log) passed from a clean import and rejected both a deliberate failing assertion and an untyped declaration. This copied project included the four-launch save check before the final camera placeholder edit. The full suite above was rerun after that edit. |
| `./tools/build_desktop.sh` | Mounted the [Linux](verification/m7/integration/Linux-pack.log) and [Windows](verification/m7/integration/Windows-pack.log) packs independently. Both ZIPs passed extraction and checksum checks. Each contained its executable, game pack, Godot notices and the unchanged JetBrains Mono license. |
| Extracted executables | [Linux](verification/m7/integration/extracted-linux.log) and [Windows under Wine 10](verification/m7/integration/wine-windows.log) passed `--headless -- --smoke-test` and `--headless -- --verify-bunker`. Each confirmed one held model in the scene and retained 7,752 items. Wine reported the Bluetooth service failure and the unimplemented window ghosting function again. These runs used the Cloud host. Native Windows and fresh-machine checks remain open. |

## Photo mode

The tier 3 photo upgrade costs 10 stars. Buy it at the terminal, open pause and select **Photo mode**. [Movement, shutter and file locations](../README.md#photo-mode) are documented in the play guide. Camera speed, sprint multiplier, collision clearance, flight radius and lens transitions live in [photo_mode.tscn](../scenes/ui/photo_mode.tscn). The camera checks the structural collision layer. It can move through supplies and uses the lighting environment of the player's current room.

| Russian controls in Compatibility | Amber PNG from the in-game shutter |
| --- | --- |
| ![Camera controls](screens/m7/photo-ru.png) | ![Warm pantry photograph](screens/m7/amber.png) |

| Forward+ controls in English | Forward+ depth of field at 1.6 m |
| --- | --- |
| ![Focus controls](screens/m7/photo-en.png) | ![Selective focus in the pantry](screens/m7/depth-of-field.png) |

The camera offers natural, amber, cool and monochrome looks. Exposure is a screen-space adjustment. Forward+ supplies native depth blur. Compatibility explains the unavailable control. The mode hides the whole gameplay canvas including save notices. Capturing from flight returns to the panel with a filename or error. Repeated captures in the same second use numbered suffixes.

## Camera controls and language checks

The panel tracks the latest input device, including D-pad navigation and mouse movement above the configured threshold. During flight, a custom camera action on B or Esc takes priority over the fixed menu binding. The hint then displays the user's pause binding for returning to the panel. Inside the panel the fixed cancel button still returns to pause.

An independent check of the tracked resources on `1f3fb20` found 531 unique keys. All 531 English and 531 Russian values decoded from the two OptimizedTranslation resources matched the CSV. The placeholder sequences agreed across languages. The 19 gameplay action captions and five mouse captions were present. The two bundled TrueType character maps covered all 149 distinct printable characters checked across the localized values, controller labels, axis signs and reward star. The check excludes arbitrary OS key names and dynamic player data.

The [binding tests](../tests/unit/test_bindings.gd) compare the imported messages with the CSV, check the four localized camera placeholders and report missing font characters. The [room test](../tests/integration/test_progression_room.gd) assigns B to jump, switches devices, checks that B keeps flight active, returns with Start and closes the panel with B. The [Godot 4.7.2 run](verification/m7/integration/junit.xml) passed 127 tests with 7,695 assertions, including these checks. Reproduce with `./tools/check.sh`. The button caption comes from a fourth format argument in both languages. This lets translators change the wording without matching a literal button name. Text fit at maximum UI scale and physical controller and Deck tests remain open. The [updated Russian panel](screens/m7/photo-ru.png) fits at 1280 × 800 with the default scale. The [Compatibility capture](verification/m7/integration/gl-ru.log) saved both PNGs and resumed play. The software driver still reported unsupported V-Sync. The Forward+ screenshots predate this control update.

## Earlier photo verification

Godot 4.7.2 standard, GUT 9.7.1. Run `./tools/check.sh` and `./tools/check_saves.sh`. The [test report](verification/m7/photo/junit.xml) records 120 passing cases and 7,495 assertions. Checks include a real upgrade purchase in the progression fixture, locked access, blocking a drop during flight, obstruction by the floor, B navigation, lens reset, inventory and player pose, same-second PNG preservation and a first launch with a simulated SteamDeck flag followed by a saved manual override. [Navigation](verification/m7/photo/bunker_navigation.log), [content](verification/m7/photo/bunker_content.log), [access](verification/m7/photo/bunker_access.log) and [three-process save recovery](verification/m7/photo/restart.log) passed.

To reproduce the [Compatibility capture](verification/m7/photo/gl-final.log) on a graphics display, use a disposable Linux profile under the project root. The script grants the entitlement in memory, frames the pantry, presses the pause menu button, saves natural and adjusted images and returns to gameplay. It does not touch player slots. Use `forward_plus` and `en` to exercise the English lens controls.

```sh
XDG_DATA_HOME="$PWD/.artifacts/photo/home" godot --path . --audio-driver Dummy \
  --rendering-method gl_compatibility --fixed-fps 60 res://tools/capture_photo.tscn -- ru
```

The Cloud host uses Mesa llvmpipe and the [M5 CPU workaround](M5_REPORT.md#graphics-host-limitation-and-workaround). Compatibility still reports unsupported V-Sync. The initial English Forward+ run reached a natural capture before the 490-second timeout. A [repeat in Russian](verification/m7/photo/forward-plus.log) with `GALLIVM_PERF=nopt` completed both PNG writes and returned to gameplay. Software Vulkan reported seven leaked texture RIDs at shutdown, a diagnostic also seen in M5. The cause remains open. These scripted captures cannot establish physical device performance or comfort.

## Earlier desktop test builds

[Download prerequisites and instructions](DESKTOP_BUILDS.md) cover the two unsigned x86_64 exports. The [checksums](verification/m7/desktop/SHA256SUMS) identify the archives produced in this run. The archives are separate deliverables. No binary or engine cache is tracked in Git.

| Check | Observed result |
| --- | --- |
| Godot templates | Verified the standard 4.7.2 TPZ against its release SHA-512. A mismatched file was rejected. |
| Package contents | The [Linux](verification/m7/desktop/Linux-pack.log) and [Windows](verification/m7/desktop/Windows-pack.log) packs mounted outside the source tree. Both include the bunker, camera, English and Russian resources, catalog, atlas and Deck profile. |
| Linux x86_64 | The [extracted archive](verification/m7/desktop/extracted-linux.log) passed menu startup and three independent headless bunker launches in an isolated profile. Each run had one held model, one item in inventory, 80 shelf sections and 7,752 items conserved. |
| Windows x86_64 | The [extracted EXE under Wine 10](verification/m7/desktop/wine-windows.log) passed headless menu startup and the bunker pickup check. Wine reported a Bluetooth driver failure and an unimplemented window ghosting function. Native Windows, controller and graphical compatibility remain unverified. |
| Final project checks | [121 tests with 7,508 assertions](verification/m7/desktop/junit.xml), [content](verification/m7/desktop/bunker_content.log), [navigation](verification/m7/desktop/bunker_navigation.log), [access](verification/m7/desktop/bunker_access.log) and [save restart/recovery](verification/m7/desktop/restart.log) passed. The isolated [failure-path run](verification/m7/desktop/failure-paths.log) passed on the earlier 120-test revision before the hand and audio fixes. |

The [initial Linux export](verification/m7/desktop/initial-missing-hand.log) could enter the menu but failed to find Player/Camera/Hand in the bunker. The hand is now part of player.tscn, with the same pose as in the original five rooms. The release check now waits for a real pickup visual. An [early exit](verification/m7/desktop/early-exit.log) also left a [pickup WAV and its playback](verification/m7/desktop/pickup-audio.log) alive. The check now waits for both audio and animation. Exiting any gameplay room stops and clears pooled effects. These observations do not establish the cause of the separate M6 follow-up shutdown diagnostic.

## Interrupted slot writes

A first save can stop after opening the temporary file and leave no usable snapshot. The menu now treats an empty file or a failed decode with a recognized writer prefix as an unused slot **only** when neither the primary nor the backup exists. The retry stages through `.next` and leaves the fragment intact. A complete temporary snapshot remains recoverable. Unknown prefixes, unreadable files and future snapshots keep the slot occupied. The check cannot distinguish all forms of corruption from a truncated write. A rejected write against a damaged primary now returns before opening the temporary file.

Run the ordinary checks and the [crash harness](../tools/check_save_crashes.py) with the pinned engine on Linux. Set `GODOT_BIN` to override the executable.

```sh
./tools/check.sh
./tools/check_saves.sh
python3 tools/check_save_crashes.py
./tools/check_failure_paths.sh
```

The harness creates a fresh temporary project for each case. The seed and verification processes load the original writer. Only the middle process runs an instrumented copy. Its worker pauses at a marker so the parent can terminate that child. The final process checks the selected generation, backup contents and a subsequent write. Each row runs in JSON and Zstd.

| Initial disk state | Interruption before primary promotion | Immediately after promotion |
| --- | --- | --- |
| First write | Empty after opening or writing 40 bytes. Recover the new temporary snapshot after a full flush. | New primary |
| Existing primary and backup | Keep the primary. The previous backup changes only after backup rotation. | New primary and previous primary as backup |
| Damaged primary and valid backup | Recover the backup even with a flushed temporary snapshot. | New primary and unchanged backup |
| Only a valid temporary save | Keep the original temporary snapshot while staging through `.next`. | New primary |

The replacement case adds stops after copying and rotating the backup. The expected completion marker is `SAVE_CRASH_CHECK_OK 36`. This checks process interruption and disk selection. Power loss and filesystem durability require separate tests. The bunker restart check covers actual scene restoration.

**Process recovery verified on Linux** — The [36 interruptions](verification/m7/integration/crash.log) passed on the pinned Godot 4.7.2 build with both encodings. The separate [four-process bunker check](verification/m7/integration/restart.log) went through the slot picker on every launch. A four-byte DSZ2 prefix offered a new session. A normal save, damaged primary with intact backup, and a sole complete temporary snapshot each offered Continue. Each restored session had 7,677 placements and conserved 7,752 items. The checks also covered hand, cart, chute, progression, remapped controls, ending reload, slot isolation and preservation of the recovery file during the next save.

## Outstanding acceptance

Steam application configuration, live achievements and presence, live Steam Cloud conflict and recovery tests, native Windows recovery, fresh-machine startup, a warning-free 30-minute playthrough, and physical GPU, controller and Deck verification remain open. Earlier [backlog](BACKLOG.md) and [visual review](VISUAL_REVIEW.md) limitations still apply.
