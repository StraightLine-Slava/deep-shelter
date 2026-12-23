# Dependency provenance

Verified on 2026-12-10. Exact digests are in `tools/dependencies.lock.json`.

| Dependency | Pin | Source | License and handling |
| --- | --- | --- | --- |
| Godot, standard Linux x86_64 | 4.7.2.stable.official.ed1daf0bf | https://github.com/godotengine/godot/releases/tag/4.7.2-stable | MIT plus bundled third-party notices; engine is not vendored |
| GUT | 9.7.1, for Godot 4.7.x | https://github.com/bitwes/Gut/releases/tag/v9.7.1 | MIT; original `addons/gut/LICENSE.md` retained |
| JetBrains Mono variable font | Exact file SHA256 in lock | https://github.com/google/fonts/tree/main/ofl/jetbrainsmono | SIL OFL 1.1; `assets/ui/fonts/OFL.txt` retained |

Godot's latest-stable release endpoint returned 4.7.2. The official Linux archive's SHA512 was verified against the release's `SHA512-SUMS.txt`, and its executable SHA256 matched the installed executable. Other-platform binaries must be verified against their corresponding official checksums when installed.

GUT's generic latest-release endpoint returned 9.6.1, but its compatibility table and `versions.json` identify 9.7.1 as the Godot 4.7 release. The matching tagged archive was selected, hashed, and its entire `addons/gut` directory compared byte-for-byte with the vendored source. No GUT source modifications were made.

The font is vendored by exact content hash, so future changes to its upstream main branch do not affect this build. M1 adds original generated primitive geometry, SVG placeholder icons and 56 original generated PCM tones from `tools/generate_m1_assets.py`. These require no external downloads or third-party audio license. M4 adds two original eight-second PCM radio loops generated from frequency arrays in `data/authoring/m4.json` by `tools/build_progression.py`. There are no purchased assets or external music/SFX.

## Warning policy

All normally enabled first-party GDScript warnings are promoted to errors. Untyped declarations and inferred declarations are also errors, enforcing explicit annotations. Godot 4.7 uses per-warning severity (`2` = error); directory rules do not encode warning severity. The stock `res://addons` warning exclusion is retained for unmodified third-party code. Runtime engine diagnostics are still rejected by the harness even when they originate in an addon.

Dynamic `Variant`/`Dictionary` values are restricted to engine reflection, ConfigFile decoding, GUT APIs and tool entry boundaries. Persisted values are checked against the exported property's expected type before assignment; typed Resources and collections carry application data.

## Updating

Update pins intentionally, verify upstream compatibility and checksums, preserve notices, and run both check scripts on a fresh import. Retain `.gd.uid`, `.import` source metadata and the CSV's generated `.translation` resources. The translations are tracked because project settings reference them before a first editor import. Do not commit `.godot`, tool download archives, or personal settings.

M2 label generation uses the preinstalled **Pillow 13.0.0** Python package (HPND and bundled notices), solely as an offline authoring dependency. It is not shipped inside the game. Shared PNG labels are original generated output using the bundled OFL font. Reproduction environment: Python 3 with `Pillow==13.0.0`; the rest of the Python generators use the standard library.

M3 adds original generated pantry textures, geometry and hum/radio/relay audio from `tools/build_pantry.py` and `data/authoring/m3.json`, using the same Pillow/font toolchain. Cloud graphics verification used an isolated unpack of Debian `mesa-vulkan-drivers` 25.0.7-2+deb13u1 (llvmpipe, LLVM 19.1.7). This temporary driver is not vendored or a game runtime requirement; target users need their normal Vulkan GPU driver.

Headless checks seed only their temporary GUT update cache from the vendored `versions.json`, with a fresh timestamp, to prevent editor import from depending on GitHub availability. Addon source and compatibility validation are retained; engine diagnostics still fail the check. Normal editor sessions keep the upstream update behavior.


## M5 original content and inspection tooling

The 200 bunker placeholder visuals, bilingual labels, 48 robot combinations, 24 lore texts, eight cassette tones, procedural architecture and original offset-cube glTF fixture are authored in this project. Studio icons are actual engine renders of those visuals. No purchased asset pack or new external runtime addon was added. Item Workshop and bunker generators are first-party code. The separately imported example catalog is a workflow fixture, not an additional production item.

Cloud graphics inspection used Debian Mesa 25.0.7-2+deb13u1 / LLVM 19.1.7 with a documented CPU-model interposer to avoid an unsupported AVX512-FP16 instruction. The small source is retained as verification evidence; driver binaries/debugger downloads are excluded in `.tools/`. This host-only workaround is not a game dependency. See M5_REPORT.md for the exact failure and remaining diagnostics.

## M6 menu, font and audio

- The entrance uses original Godot primitives and shaders. Rebuild the serialized set with `python3 tools/build_entrance.py`.
- `assets/ui/fonts/ShelterSymbols.ttf` contains one original five-point star. `tools/build_star_font.py` uses the Python fontTools package only to regenerate it. The JetBrains Mono files remain unchanged.
- `tools/build_bunker_audio.py` synthesizes four original eight-second, 16 kHz mono PCM loops from oscillators, envelopes and seeded noise. The WAV imports enable forward looping. Runtime playback requires only Godot. The station, tape and material placeholders retain their previous provenance.

## Desktop exports

The official [standard 4.7.2 export templates](https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz) are distributed separately by Godot. The SHA-512 from the release manifest is pinned in `tools/dependencies.lock.json`. The desktop installer verifies the complete archive before extracting the four x86_64 templates it needs. Downloaded templates and binaries stay outside Git.

The packaging script generates `Godot-Notices.txt` from the pinned engine's MIT text, copyright data and bundled license texts. It includes `JetBrainsMono-OFL.txt` alongside the executable. The Godot license applies to the engine. The regular desktop build contains no Steam SDK binaries or commercial asset packs. Release signing and a final distribution review remain pending.

## Optional Steam target

[GodotSteam 4.24 GDExtension](https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde) supports Godot 4.4 and newer. The SHA-256 in `tools/dependencies.lock.json` was computed from the upstream archive downloaded for this integration. It pins the reviewed bytes and is not a publisher signature. The local [Steam staging tool](../tools/build_steam.py) extracts only the extension descriptor and Linux and Windows x86_64 runtime directories. The editor updater stays out of the project. Steam exports carry the upstream MIT notice alongside the Godot and font notices. The Steam API redistributables have separate Valve terms. Neither the archive nor its binaries are tracked.
