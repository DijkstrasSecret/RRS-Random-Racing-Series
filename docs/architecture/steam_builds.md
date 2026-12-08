# Steam builds

*Draft · updated 2026-12-09*

How a Windows build gets from this repo to Steam. Nothing here works until the Steamworks account exists and RRS has its own app id and depot id; until then `SteamService.APP_ID` is Valve's test app 480 and the upload tool refuses to run.

## Upload a build

1. Export: `make export`, or in Godot Project > Export > Windows Desktop. This writes `build/RRS/RRS.exe`, with the game data and the music inside the exe.
2. Upload: `python tools/steam_upload.py --app <app id> --depot <depot id> --user <Steam login>` (or `make steam-upload STEAM_APP=… STEAM_DEPOT=… STEAM_USER=…`). SteamCMD asks for the password and the Steam Guard code itself; neither is written anywhere. Add `--preview` for a dry run that checks the files without uploading.
3. Go live: in Steamworks > SteamPipe > Builds, pick the new build and set it live on the `default` branch (or a beta branch to test first). The tool never does this step.

The tool writes the two SteamCMD build files, `build/steam/app_build.vdf` and `depot_build.vdf`, from the ids on the command line, so no ids are stored in the repo. `build/` is git-ignored.

## Steam settings that need no code

Set these in Steamworks; the game needs no changes for them.

| Setting | Value |
|---|---|
| Launch option | Executable `RRS.exe`, OS Windows |
| Steam Auto-Cloud | Root `WinAppDataRoaming`, subdirectory `Godot/app_userdata/RRS - Random Racing Series`, pattern `*.cfg`. This syncs `settings.cfg` and `controls.cfg`. |
| Steam Input | Optional. The game reads Xbox-style pads itself, so it works with Steam Input on or off. |
| Steam Deck | The game runs through Proton. Every screen works with a pad and fits 1280 × 800 (design doc §12). |

## The Steam connection in code

`SteamService` (`scripts/core/steam_service.gd`) is the only code that talks to Steam. It uses the GodotSteam GDExtension when that addon is installed and does nothing otherwise, so the GitHub and Web builds and the tests run without Steam. The addon isn't installed yet. Why GodotSteam, and what installing it involves: [ADR 0003](../decisions/0003-steam-integration-godotsteam.md).
