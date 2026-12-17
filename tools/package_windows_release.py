#!/usr/bin/env python3
"""
Amber Epoch — Windows x64 Release Packager (tools/package_windows_release.py)

Creates two clean downloadable release archives in D:/Amber Epoch/release/:
  1. AmberEpoch-v1.0.0-Windows-x64.zip
     - Standalone AmberEpoch.exe (embedded PCK + 565 cries + custom cutouts/tiles/buildings)
     - Sidecar assets/ported_dex/sprites/base/    (all 565 ported Pokemon sprites)
     - Sidecar assets/ported_dex/sprites/triples/ (all 89 Triple Fusion trios)
     - README_HOW_TO_PLAY.txt
  2. AmberEpoch-InfiniteFusion-2Part-SpritePack.zip
     - Sidecar assets/ported_dex/sprites/fusions/ (all 242,217 custom 2-part fusion sprites)
"""

import os
import sys
import time
import zipfile

VERSION = "v1.0.0"
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
WORKSPACE_ROOT = os.path.abspath(os.path.join(PROJECT_ROOT, ".."))
BUILD_EXE = os.path.join(WORKSPACE_ROOT, "build", "AmberEpoch.exe")
SPRITES_ROOT = os.path.join(PROJECT_ROOT, "assets", "ported_dex", "sprites")
RELEASE_DIR = os.path.join(WORKSPACE_ROOT, "release")

README_TEXT = """========================================================================
  AMBER EPOCH (v1.0.0) — Windows x64 Standalone Release
  Gen 5 Paleo-Tech Creature-Catching RPG + Real-Time Arena Combat
========================================================================

HOW TO PLAY
-----------
1. Extract this entire ZIP to a folder on your PC (keep the "assets"
   folder right next to AmberEpoch.exe).
2. Double-click AmberEpoch.exe to launch. No Godot installation needed!

CONTROLS & HOTKEYS
------------------
- Move / Navigate Menus : WASD or Arrow Keys (or Gamepad D-Pad / Stick)
- Interact / Confirm    : E, Enter, or Space (Gamepad A)
- Cancel / Back         : Escape or X (Gamepad B)
- Pause Menu            : Escape
- World Map / Fast-Travel: M
- Speed-Up Toggle (1x/2x): F2
- Battle Move Hotkeys   : 1, 2, 3, 4
- Tactical Slow-Mo Swap : TAB (or bench hotkeys)
- Toggle Sprite Picker  : S (inside Creature Summary)

WHAT IS INCLUDED IN THIS DOWNLOAD
---------------------------------
- Complete 3-Act Mesozoic Basin Campaign (9 connected 2D overworld zones),
  8 Apex Trials, Epoch Citadel Endgame, and Post-Game Fusion Region (7 zones).
- 20 Original Mesozoic creatures + 565 Ported Gen 1-9 Pokemon with all
  565 real Pokemon cries and layered 2-part / 3-part fusion cries.
- Full 2-Part Infinite Fusion + 3-Part Tri-Core Splicing (all 89 custom
  Triple Fusion sprite trios included + procedural Badass/Reference/Tri-Core
  shaders for any pair).
- The Amber Arcade (7 minigames), The Amber Preserve, Hidden Grottos,
  Fossil Revival Matrix, Fossil Nursery & Eggs, Deep-Core Expeditions,
  and Epoch Medals.

OPTIONAL: 242,217 CUSTOM 2-PART FUSION SPRITE PACK
--------------------------------------------------
If you want all 242,217 hand-drawn custom Infinite Fusion 2-part sprites:
1. Download "AmberEpoch-InfiniteFusion-2Part-SpritePack.zip" from the
   GitHub Releases page.
2. Extract it into this exact same folder (so PNGs land inside
   assets\\ported_dex\\sprites\\fusions\\ next to AmberEpoch.exe).
3. Relaunch AmberEpoch.exe — custom fusion sprites load automatically!

SAVE FILE LOCATION
------------------
Saves and settings are stored automatically in:
  %APPDATA%\\Godot\\app_userdata\\Amber Epoch\\
"""


def add_dir_to_zip(zf: zipfile.ZipFile, src_dir: str, arc_prefix: str) -> int:
    count = 0
    if not os.path.isdir(src_dir):
        return 0
    with os.scandir(src_dir) as it:
        for entry in it:
            if entry.is_file() and entry.name.lower().endswith(".png"):
                zf.write(entry.path, f"{arc_prefix}/{entry.name}", compress_type=zipfile.ZIP_STORED)
                count += 1
    return count


def main() -> int:
    if not os.path.isfile(BUILD_EXE):
        print(f"ERROR: Missing exported executable at {BUILD_EXE}")
        return 1

    os.makedirs(RELEASE_DIR, exist_ok=True)
    main_zip_path = os.path.join(RELEASE_DIR, f"AmberEpoch-{VERSION}-Windows-x64.zip")
    fusions_zip_path = os.path.join(RELEASE_DIR, "AmberEpoch-InfiniteFusion-2Part-SpritePack.zip")

    t0 = time.time()
    print(f"Building {main_zip_path} ...")
    with zipfile.ZipFile(main_zip_path, "w", allowZip64=True) as zf:
        zf.write(BUILD_EXE, "AmberEpoch/AmberEpoch.exe", compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
        zf.writestr("AmberEpoch/README_HOW_TO_PLAY.txt", README_TEXT, compress_type=zipfile.ZIP_DEFLATED)
        n_base = add_dir_to_zip(zf, os.path.join(SPRITES_ROOT, "base"), "AmberEpoch/assets/ported_dex/sprites/base")
        n_triples = add_dir_to_zip(zf, os.path.join(SPRITES_ROOT, "triples"), "AmberEpoch/assets/ported_dex/sprites/triples")
    main_mb = os.path.getsize(main_zip_path) / (1024 * 1024)
    print(f"  DONE: {main_zip_path} ({main_mb:.2f} MB | exe + {n_base} base PNGs + {n_triples} triple PNGs) in {time.time() - t0:.1f}s")

    t1 = time.time()
    print(f"Building {fusions_zip_path} ...")
    with zipfile.ZipFile(fusions_zip_path, "w", allowZip64=True) as zf:
        n_fusions = add_dir_to_zip(zf, os.path.join(SPRITES_ROOT, "fusions"), "assets/ported_dex/sprites/fusions")
    fus_mb = os.path.getsize(fusions_zip_path) / (1024 * 1024)
    print(f"  DONE: {fusions_zip_path} ({fus_mb:.2f} MB | {n_fusions} fusion PNGs) in {time.time() - t1:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
