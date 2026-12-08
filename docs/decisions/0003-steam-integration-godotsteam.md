# 0003. Talk to Steam through GodotSteam, behind one optional wrapper

*Proposed · 2026-12-09*

## Context
RRS is heading for a small Steam release (issue #34). A game can be sold on Steam with no Steam code at all: the overlay, Steam Input and Auto-Cloud saves all work from the Steam client alone. Steam code (the Steamworks SDK) is only needed for achievements, the player's Steam name, rich presence and, later, Steam lobbies for online play (ADR [0002](0002-online-multiplayer-network-model.md)).

The same project also ships as a free GitHub build and a Web build, and runs headless for the tests. None of those have Steam. Godot has no built-in Steam support.

## Options
1. **No Steam code.** Ship the plain exe. Simplest; no achievements or Steam name, ever, without revisiting this.
2. **GodotSteam as a GDExtension** (an addon in `addons/`, from the Godot Asset Library). Works with the stock Godot editor and export templates. Adds the addon and `steam_api64.dll` to Windows exports (a few MB, not yet measured). Has to match the Godot version.
3. **GodotSteam as an engine module** (a custom Godot build). Same API, but every developer and the export templates need the custom build.
4. **Write our own GDExtension** around the SDK. Full control, a lot of C++ to keep up.

## Decision
We will use GodotSteam as a GDExtension (option 2), reached only through `SteamService` (`scripts/core/steam_service.gd`). `SteamService` finds the addon at run time with `Engine.has_singleton("Steam")`, so the game still runs, unchanged, without the addon or without Steam. The addon is installed only when the first feature that needs it is built.

## Consequences
- No other script calls Steam. Features ask `SteamService` (`is_running()`, `player_name()`, `on_steam_deck()`), so the GitHub, Web and test builds never break on a missing Steam.
- The app id is one constant, `SteamService.APP_ID`. It is Valve's test app 480 until RRS has its own.
- Settings and controls live in `user://`, so Steam Auto-Cloud can sync them with no code: root `WinAppDataRoaming`, path `Godot/app_userdata/RRS - Random Racing Series`, files `*.cfg`.
- Installing the addon later means: download GodotSteam GDExtension for Godot 4.7 into a godotsteam folder under `addons/`, commit it, and check the Windows export still runs. The Web export must leave the addon out.
- Follow-up: achievements and Steam lobbies, each with its own issue, once the Steamworks app exists.
