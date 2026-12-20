# M7 · Ship preparation in progress

## Photo mode

The tier 3 photo upgrade costs 10 stars. Buy it at the terminal, open pause and select **Photo mode**. [Movement, shutter and file locations](../README.md#photo-mode) are documented in the play guide. Camera speed, sprint multiplier, collision clearance, flight radius and lens transitions live in [photo_mode.tscn](../scenes/ui/photo_mode.tscn). The camera checks the structural collision layer. It can move through supplies and uses the lighting environment of the player's current room.

| Russian controls in Compatibility | Amber PNG from the in-game shutter |
| --- | --- |
| ![Camera controls](screens/m7/photo-ru.png) | ![Warm pantry photograph](screens/m7/amber.png) |

The camera offers natural, amber, cool and monochrome looks. Exposure is a screen-space adjustment. Forward+ supplies native depth blur. Compatibility explains the unavailable control. The mode hides the whole gameplay canvas including save notices. Capturing from flight returns to the panel with a filename or error. Repeated captures in the same second use numbered suffixes.

## Verification

Godot 4.7.2 standard, GUT 9.7.1. Run `./tools/check.sh` and `./tools/check_saves.sh`. The [test report](verification/m7/photo/junit.xml) records 120 passing cases and 7,495 assertions. Checks include a real upgrade purchase in the progression fixture, locked access, blocking a drop during flight, obstruction by the floor, B navigation, lens reset, inventory and player pose, same-second PNG preservation and a first launch with a simulated SteamDeck flag followed by a saved manual override. [Navigation](verification/m7/photo/bunker_navigation.log), [content](verification/m7/photo/bunker_content.log), [access](verification/m7/photo/bunker_access.log) and [three-process save recovery](verification/m7/photo/restart.log) passed.

To reproduce the [Compatibility capture](verification/m7/photo/gl-final.log) on a graphics display, use a disposable Linux profile under the project root. The script grants the entitlement in memory, frames the pantry, presses the pause menu button, saves natural and adjusted images and returns to gameplay. It does not touch player slots. Use `forward_plus` and `en` to exercise the English lens controls.

```sh
XDG_DATA_HOME="$PWD/.artifacts/photo/home" godot --path . --audio-driver Dummy \
  --rendering-method gl_compatibility --fixed-fps 60 res://tools/capture_photo.tscn -- ru
```

The Cloud host uses Mesa llvmpipe and the [M5 CPU workaround](M5_REPORT.md#graphics-host-limitation-and-workaround). Compatibility still reports unsupported V-Sync. These scripted captures cannot establish physical device performance or comfort.

## Outstanding acceptance

Steam application configuration, GodotSteam integration, cloud conflict tests, crash fault injection, fresh-machine startup, a warning-free 30-minute playthrough, and physical GPU, controller and Deck verification remain open. Earlier [backlog](BACKLOG.md) and [visual review](VISUAL_REVIEW.md) limitations still apply.
