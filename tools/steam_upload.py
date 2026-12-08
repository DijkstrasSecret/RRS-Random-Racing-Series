"""Uploads the Windows build to Steam with SteamCMD.

Writes the two SteamCMD build files (app and depot) into build/steam/ from
the ids given on the command line, then runs SteamCMD's run_app_build. The
build goes to Steam but is never set live: pick it in Steamworks
(SteamPipe > Builds) when it should go out. Run from the repo root:

    python tools/steam_upload.py --app 1234560 --depot 1234561 --user my_steam_login
    python tools/steam_upload.py --app 1234560 --depot 1234561 --user my_steam_login --preview

Options:
  --app      Steam app id (Steamworks > All Applications).
  --depot    Windows depot id (usually the app id + 1).
  --user     Steam login of an account with upload rights. SteamCMD asks for
             the password and the Steam Guard code itself; neither is stored.
  --content  Folder to upload, default build/RRS (the "Windows Desktop"
             export preset, which includes the music).
  --desc     Build note shown in Steamworks, default "RRS <git commit>".
  --preview  Check the files and write the manifest without uploading.
  --steamcmd Path to steamcmd(.exe), default: found on the PATH.

Export the game first (`make export`, or Godot: Project > Export >
Windows Desktop). Needs SteamCMD:
https://developer.valvesoftware.com/wiki/SteamCMD
"""
import argparse
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "steam")

APP_VDF = """"AppBuild"
{{
    "AppID" "{app}"
    "Desc" "{desc}"
    "Preview" "{preview}"
    "ContentRoot" "{content}"
    "BuildOutput" "{output}"
    "Depots"
    {{
        "{depot}" "depot_build.vdf"
    }}
}}
"""

DEPOT_VDF = """"DepotBuild"
{{
    "DepotID" "{depot}"
    "FileMapping"
    {{
        "LocalPath" "*"
        "DepotPath" "."
        "Recursive" "1"
    }}
    "FileExclusion" "*.pdb"
}}
"""


def _git_commit() -> str:
    try:
        return subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def _vdf_path(path: str) -> str:
    # SteamCMD reads forward slashes on every OS; a trailing slash marks a folder.
    return os.path.abspath(path).replace("\\", "/").rstrip("/") + "/"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--app", type=int, required=True)
    parser.add_argument("--depot", type=int, required=True)
    parser.add_argument("--user", required=True)
    parser.add_argument("--content", default=os.path.join(ROOT, "build", "RRS"))
    parser.add_argument("--desc", default="")
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--steamcmd", default=shutil.which("steamcmd") or "")
    args = parser.parse_args()

    if args.app == 480:
        print("480 is Valve's test app; use RRS's own app id from Steamworks.")
        return 1
    exe = os.path.join(args.content, "RRS.exe")
    if not os.path.isfile(exe):
        print(f"No build at {exe}: export the game first.")
        return 1
    if not args.steamcmd:
        print("steamcmd not found: install SteamCMD or pass --steamcmd <path>.")
        return 1

    os.makedirs(OUT, exist_ok=True)
    desc = (args.desc or f"RRS {_git_commit()}").replace('"', "'")
    with open(os.path.join(OUT, "app_build.vdf"), "w", encoding="utf-8") as f:
        f.write(APP_VDF.format(app=args.app, depot=args.depot, desc=desc, preview=int(args.preview),
                content=_vdf_path(args.content), output=_vdf_path(os.path.join(OUT, "output"))))
    with open(os.path.join(OUT, "depot_build.vdf"), "w", encoding="utf-8") as f:
        f.write(DEPOT_VDF.format(depot=args.depot))
    print(f"wrote build/steam/app_build.vdf and depot_build.vdf ({'preview' if args.preview else 'upload'})", flush=True)

    cmd = [args.steamcmd, "+login", args.user, "+run_app_build", os.path.join(OUT, "app_build.vdf"), "+quit"]
    return subprocess.call(cmd)


if __name__ == "__main__":
    sys.exit(main())
