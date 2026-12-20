#!/usr/bin/env python3
"""Generate crisp, subtly desaturated TEXTURE_FILTER_NEAREST pixel-art ground scatter
sprites for Fernhollow (grass tufts, small prehistoric clover-grass, and mossy pebbles).

Outputs under res://assets/props/meadow_scatter/:
  - meadow_grass_tuft_a.png  (24x16) — 5-blade soft sage/olive meadow grass tuft
  - meadow_grass_tuft_b.png  (24x16) — asymmetric 4-blade grass & clover cluster
  - meadow_mossy_pebbles.png (24x24) — flat weathered basalt pebbles with moss accents
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "props" / "meadow_scatter"


def _draw_pixels(img: Image.Image, rows: list[str], palette: dict[str, tuple[int, int, int, int]]) -> None:
    w, h = img.size
    for y, row in enumerate(rows):
        if y >= h:
            break
        for x, ch in enumerate(row):
            if x >= w:
                break
            col = palette.get(ch)
            if col is not None:
                img.putpixel((x, y), col)


def gen_grass_tuft_a() -> None:
    # Subtle, slightly desaturated olive/sage palette (low-contrast moss outline, zero harsh black!)
    pal = {
        ".": (0, 0, 0, 0),
        "o": (46, 68, 36, 255),     # soft dark moss base outline
        "d": (68, 98, 48, 255),     # deep meadow olive
        "m": (96, 132, 64, 255),    # mid sage grass
        "l": (128, 162, 82, 255),   # sunlit blade tip
    }
    rows = [
        "........................",
        "........................",
        "........................",
        "...........l............",
        "..........lm............",
        "....l.....md.....l......",
        "....ml....md....ml......",
        ".....md...md...md.......",
        "..l..md..lmd..md...l....",
        "..ml..md.mdd..md..ml....",
        "...md.mddmdd.mdd.md.....",
        "....ddmmddddmddmdd......",
        "....odddmddddmdddo......",
        ".....ooooddddoooo.......",
        ".......oooooooo.........",
        "........................",
    ]
    img = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    _draw_pixels(img, rows, pal)
    img.save(OUT_DIR / "meadow_grass_tuft_a.png")


def gen_grass_tuft_b() -> None:
    pal = {
        ".": (0, 0, 0, 0),
        "o": (44, 65, 35, 255),     # soft moss base
        "d": (65, 95, 47, 255),     # deep olive
        "m": (92, 128, 63, 255),    # mid grass
        "l": (124, 158, 80, 255),   # light blade tip
        "c": (146, 174, 98, 255),   # pale clover leaf accent
    }
    rows = [
        "........................",
        "........................",
        "........................",
        "........................",
        ".......l................",
        "......lm........l.......",
        "......md...l...ml.......",
        "...l..md..lm...md.......",
        "...ml.md..md..md..cc....",
        "....mdmdd.md.md..cmco...",
        "....ddmddmddmdd..odo....",
        ".....ddmmddddmdd.oo.....",
        ".....odddmdddddo........",
        "......ooooddooo.........",
        ".......ooooooo..........",
        "........................",
    ]
    img = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    _draw_pixels(img, rows, pal)
    img.save(OUT_DIR / "meadow_grass_tuft_b.png")


def gen_mossy_pebbles() -> None:
    # Weathered warm-basalt pebbles with subtle sage moss caps (flat ground decal)
    pal = {
        ".": (0, 0, 0, 0),
        "o": (56, 56, 52, 220),     # soft stone rim shadow
        "s": (86, 84, 78, 255),     # shaded basalt stone
        "m": (118, 115, 106, 255),  # mid weathered stone
        "h": (148, 144, 132, 255),  # sunlit stone highlight
        "g": (88, 114, 64, 255),    # sage moss speck
        "G": (114, 142, 78, 255),   # bright moss tuft
    }
    rows = [
        "........................",
        "........................",
        "...............oooo.....",
        "..............oGgmmo....",
        ".............oghmmsso...",
        ".............osmmssso...",
        "..............oossoo....",
        "........................",
        "........................",
        "....ooooo...............",
        "...oGghhmo..............",
        "..oghmmmmso.............",
        "..ogmmmmssso.....ooo....",
        "..osmmssssso....ohmmo...",
        "...osssssso.....omssso..",
        "....oooooo.......oooo...",
        "........................",
        ".........ooo............",
        "........oGmmo...........",
        "........omssso..........",
        ".........oooo...........",
        "........................",
        "........................",
        "........................",
    ]
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    _draw_pixels(img, rows, pal)
    img.save(OUT_DIR / "meadow_mossy_pebbles.png")


def gen_clover_patch() -> None:
    # Low-contrast wild clover ground patch with 2-3 tiny soft cream clover buds (flat ground decal)
    pal = {
        ".": (0, 0, 0, 0),
        "o": (52, 76, 38, 210),     # soft muted moss edge
        "d": (72, 104, 48, 255),    # deep meadow clover
        "m": (96, 134, 62, 255),    # mid clover leaf
        "l": (122, 160, 78, 255),   # sunlit clover lobe
        "w": (208, 218, 186, 255),  # tiny low-contrast cream wild clover bud
    }
    rows = [
        "........................",
        "........................",
        "..........oo............",
        ".........olmo...oo......",
        "........odmmdo.ommo.....",
        ".........oddd.odmmdo....",
        "....oo....oo..odwmdo....",
        "...olmo........oooo.....",
        "..odmmdo..oo............",
        "..odwmdo.olmo.....oo....",
        "...oooo..odmdo...olmo...",
        "..........oodo..odmmdo..",
        ".....oo.........oddddo..",
        "....olmo...oo....oooo...",
        "...odmmdo.olmo..........",
        "...oddddo.ommdo...oo....",
        "....oooo..odmdo..ommo...",
        "...........ooo..odwmdo..",
        "........oo......oddddo..",
        ".......olmo......oooo...",
        "......odmmdo............",
        ".......oooo.............",
        "........................",
        "........................",
    ]
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    _draw_pixels(img, rows, pal)
    img.save(OUT_DIR / "meadow_clover_patch.png")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    gen_grass_tuft_a()
    gen_grass_tuft_b()
    gen_mossy_pebbles()
    gen_clover_patch()
    print(f"[ART] Generated meadow ground scatter textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
