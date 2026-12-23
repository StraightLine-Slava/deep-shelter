# Steam builds for Deep Shelter

The standard desktop game works independently of Steam. The optional exports use GodotSteam 4.24 with the standard Godot 4.7.2 editor and templates. Local saves remain authoritative. This integration does not read or write Steam Cloud files.

## Prepare a private test build

Use a Linux x86_64 checkout with Git, Python 3 and the [desktop export templates](../DESKTOP_BUILDS.md). Obtain the [pinned GodotSteam archive](../../tools/dependencies.lock.json) from the upstream release. Review the Steamworks SDK terms for your app before distributing a build. The extension ZIP includes Valve libraries.

```sh
mkdir -p .tools/steam
curl -fL https://codeberg.org/godotsteam/godotsteam/releases/download/v4.24-gde/godotsteam-4.24-gdextension-plugin-4.4.zip \
  -o .tools/steam/godotsteam-4.24.zip
python3 tools/build_steam.py .tools/steam/godotsteam-4.24.zip
```

With no App ID the native extension loads, but the game never calls Steam initialization. The command checks the ZIP digest before extraction. It stages tracked project inputs from the working tree in a disposable directory, disables editor plugins and exports both x86_64 targets with the `steam` feature. Only the GodotSteam runtime is included from the addon. The tool audits the packs, writes the license notices, runs the Linux startup check and prints the output directory under `.artifacts/steam-builds`. Keep each platform's whole directory together. Use `--target Linux` or `--target Windows` for one platform. The Windows target requires its own runtime check.

To build for the game's actual Steamworks application, supply its decimal App ID in the environment variable used by this command.

```sh
python3 tools/build_steam.py .tools/steam/godotsteam-4.24.zip --app-id "${DEEP_SHELTER_APP_ID:?Set the game App ID}"
```

The command only prepares local files. No Steam password, Web API key or publisher credential is needed. The regular editor, desktop builds, `--smoke-test` and `--verify-bunker` bypass Steam initialization. The Steam smoke check requires both `STEAM_EXTENSION_READY` and `FOUNDATION_READY`. Missing configuration, failed initialization, or mismatched app identity leaves local play available.

## Steamworks setup

* [Achievement reference](achievements.csv) lists the 20 API names, English and Russian titles, metrics and thresholds from [the production catalog](../../data/bunker/progression.tres). Preserve the API names across translations. The CSV is a configuration reference. Steamworks also requires descriptions, artwork and app-side publication for online testing.
* [English presence](presence_english.vdf) and [Russian presence](presence_russian.vdf) contain the proposed `steam_display` localization tokens. The game sends a neutral status in the menu and an organizing status inside a selected bunker. No slot number, save content or player identifier appears in the status.
* Achievement checks use the committed progression state, including state reconstructed when loading a valid slot. Standalone training scenes, automation scenes without slots, and runs with test stars cannot generate Steam unlocks. New unlocks are batched on the main thread. The game waits for the matching app's success callback and retries failed or unanswered writes after 30 seconds. An account change stops the session. Pending work is held in memory only. Reloading a saved run reconciles its earned achievements. Unsaved progress lost in a crash cannot be reconstructed.

## Live acceptance still required

Use an authorized test account with the game's configured App ID. Check the Steam overlay and presence in each language, place the first supply, and confirm the achievement in the client. Reopen the slot and verify the reward is not posted again. Test offline play, reconnect, shutdown during a pending store and switching accounts. Verify that previously earned achievements reconcile and no pending batch follows an account change. Repeat on native Windows and Steam Deck. Cloud conflicts and cross-device save recovery require a separate implementation and test pass.
