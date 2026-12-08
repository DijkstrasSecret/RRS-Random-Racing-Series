# Steam store page

*Draft · updated 2026-12-09*

The text and images for the RRS store page on Steam, ready to paste into Steamworks (Store page admin). The owner decides the final wording, price and release date; nothing here is live yet. The images are built by scripts, so they can be redone when the game changes (see [Images](#images)).

Steam's rules that shape this page:
- Capsules may show only game artwork and the game name. No review scores, awards, sale text or calls to action ("Wishlist now").
- Screenshots must show gameplay only: at least 5, 1920 × 1080, 16:9. Mark at least 4 as suitable for all ages.
- The short description is plain text, a few hundred characters, with no dates ("Available now", "Coming March 4").
- The description may not link to other websites or show fake Steam buttons.

## Game name

RRS – Random Racing Series

## Short description

Plain text, 263 characters:

> A retro racer between sim and arcade. Real weight and grip, forgiving at the limit. Race 22 cars on GP circuits and rallycross tracks, morning to night, against seven rivals or a friend in split-screen. Tournaments roll random tracks and power-up cards each time.

## About this game

Paste into the "About This Game" field. Steam's editor uses its own markup; the headings below map to `[h2]` and the bullets to `[list][*]…[/list]`.

> **Feel the weight. Forgive the mistakes.**
>
> RRS is a racing game with a PS1 / PS2 look and a real physics car underneath. Every car has mass, suspension, tyre grip and load transfer, so braking, turning in and catching a slide feel like driving. Three handling modes decide how much help you get: Arcade keeps you on the road, Sport gives you more freedom, Sim takes the assists away.
>
> **22 cars, four classes**
>
> From small family hatchbacks and hot hatches to pick-ups, electric saloons, muscle cars and V12 grand tourers. Each car has its own weight, power, gearing and grip. Paint it, put a livery on it and take it to the track.
>
> **8 tracks, two kinds of racing**
> - 4 GP circuits with long straights, fast sweepers and heavy braking zones.
> - 4 rallycross tracks that mix tarmac and loose gravel, with tight hairpins and a flying jump.
> - Race in the morning, at noon, at sunset or at night, in clear air, haze or fog.
>
> **Tournaments that change every time**
>
> Six races on random tracks. Points from each race buy upgrade cards in the shop between races: more power, better brakes, more grip, nitro, KERS, DRS and risky bets on yourself. Damage and tyre wear carry over, so repairs cost you. Only the last three races count, and the leader starts at the back.
>
> **Race a friend**
>
> Two-player split-screen for single races and tournaments, with keyboard or two gamepads.
>
> **Made for a gamepad**
>
> Every screen works with a controller alone, and the layout fits the Steam Deck. Every key and button can be changed.
>
> **Damage you can see**
>
> Crashes dent the body, break parts off and hurt the engine and steering. Lose a wheel in a tournament and your race is over.

## Features (for the store's feature list)

- Single-player
- Shared/Split Screen PvP (2 players)
- Full controller support
- Steam Deck: every screen works with a pad, layout checked at 1280 × 800 *(Steam's own Deck review decides the badge)*

## Tags (suggested)

Racing, Driving, Automobile Sim, Retro, PS1-style, Arcade, Local Multiplayer, Split Screen, Singleplayer, Controller. Steam lets the developer pick up to 20; players add their own later.

## System requirements

Not yet measured on low-end hardware. These are a first guess from the renderer (Godot Forward+, which needs Vulkan or Direct3D 12) and the build size (about 180 MB):

| | Minimum | Recommended |
|---|---|---|
| OS | Windows 10 64-bit | Windows 10 / 11 64-bit |
| Processor | 4 cores, 2.5 GHz | 6 cores, 3.0 GHz |
| Memory | 4 GB RAM | 8 GB RAM |
| Graphics | Vulkan 1.0 GPU with 2 GB (GTX 950 / RX 460 class) | GTX 1060 / RX 580 class |
| Storage | 500 MB available space | 500 MB available space |

## Languages

English (interface and subtitles). There is no voice acting.

## Images

All images are built from in-game shots by scripts, so they can be redone after the game changes:

1. `tests/screenshot_store.gd` takes chase and TV-camera shots of an AI race with a chosen car, track, time of day and weather (command in its header).
2. `python tools/make_store_art.py` picks the shots, adds the logo and writes every image into `store/` at Steam's exact sizes, plus the banners below.

| Image | Size (px) | Text allowed | File |
|---|---|---|---|
| Header capsule | 920 × 430 | game name only | `store/header_capsule.png` |
| Small capsule | 462 × 174 | game name only, nearly filling it | `store/small_capsule.png` |
| Main capsule | 1232 × 706 | game name only | `store/main_capsule.png` |
| Vertical capsule | 748 × 896 | game name only | `store/vertical_capsule.png` |
| Page background | 1438 × 810 | none | `store/page_background.png` |
| Library capsule | 600 × 900 | logo (required) | `store/library_capsule.png` |
| Library header | 920 × 430 | game name only | `store/library_header.png` |
| Library hero | 3840 × 1240 | none | `store/library_hero.png` |
| Library logo | 1280 wide, transparent | logo only | `store/library_logo.png` |
| Community icon | 184 × 184 JPG | — | `store/community_icon.jpg` |
| Shortcut icon | 256 × 256 PNG | — | `assets/ui/icon.png` |
| Screenshots | 1920 × 1080 | none added | `store/screenshots/*.png` |

### Banners for "About this game"

Text is allowed in description images, so the slogans live here, not on the capsules or screenshots. Each banner is 1232 × 560 px; Steam scales it to the description column. Upload them in the store page editor and place them between the sections of the text above.

| Banner | Slogan | Place it above |
|---|---|---|
| `store/banners/01_ps1_or_ps2.png` | PS1 OR PS2? SWITCH THE LOOK ANY TIME. The same frozen frame of a car seen straight from the front, PS1 on the left of the seam and PS2 on the right. | The first paragraph |
| `store/banners/02_feel_the_weight.png` | FEEL THE WEIGHT. | "Feel the weight. Forgive the mistakes." |
| `store/banners/03_cars_and_tracks.png` | 22 CARS. 8 TRACKS. MORNING TO MIDNIGHT. | "22 cars, four classes" |
| `store/banners/04_tournaments.png` | SIX RACES. RANDOM TRACKS. | "Tournaments that change every time" |

The comparison frames come from `tests/screenshot_store.gd --view=front --compare=1`, which freezes the race, puts the camera straight ahead of the car and saves that frame in both looks. Slogans, shots and the seam position are set at the top of `tools/make_store_art.py`. The slogan font is Arial Black (DejaVu Sans Bold where Arial Black isn't installed).

### Trailer

`python tools/make_trailer.py --godot <Godot_console.exe>` builds `build/trailer/rrs_trailer.mp4`: about 45 s of gameplay at 1920 × 1080, 60 fps, H.264 video and AAC audio, as Steam asks for. Upload it in the store page editor as the first trailer, category "Gameplay".

- `tests/record_trailer.gd` films each shot with Godot's movie maker: an AI race with a scripted camera, no HUD (except the split-screen shot) and no game music. The shots, their tracks, cars, times of day and cameras are listed at its top.
- The tool cuts the shots in order, lays a caption over each in the banner style, ends on the logo, and puts the music under it with the cars' sound quieter underneath. The song is timed so its own ending lands on the logo.

| Shot | Caption |
|---|---|
| Grid start at sunset, trackside camera | FEEL THE WEIGHT. |
| Chase camera in the pack | 22 CARS. |
| Rallycross gravel, trackside camera | 8 TRACKS. TARMAC AND GRAVEL. |
| Night, camera ahead of the car | MORNING TO MIDNIGHT. |
| Fog on dirt, chase camera | SUN, HAZE AND FOG. |
| Front camera switching PS1 / PS2 every 1.5 s | PS1 OR PS2? SWITCH ANY TIME. |
| Split-screen race | RACE A FRIEND. SPLIT-SCREEN. |
| Camera circling a car | SIX RACES. RANDOM TRACKS. |
| Logo, 4 s | — |

The music is "Racing Speed Brass Music" by gr0za (Pixabay Content License, which allows use in a game's trailer). The finished MP4 stays in `build/`, which is git-ignored, because it carries that music; only the scripts are in the repo.
