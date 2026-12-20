#!/usr/bin/env python3
"""
Amber Epoch — Crisp Pixel-Art Paneled & Dithered Med-Bay Roof Dome Generator
(tools/gen_medbay_dome_textures.py).

Generates TEXTURE_FILTER_NEAREST textures replacing the untextured smooth cream sphere
on AmberCoreMedBayExterior's roof dome:
  1. assets/props/medbay_dome_paneled.png   (64x32) — Paneled amber-cream dome with bronze
     meridian ribs, curved horizontal pixel seams, and warm Bayer-dithered amber glass panes
     matching the red pixel-art terracotta roof tiles beneath it.
  2. assets/props/medbay_dome_emissive.png  (64x32) — Selective emissive mask so ONLY the
     amber-cream glass panels glow softly while the hammered-bronze ribs stay grounded & crisp.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PROPS_DIR = ROOT / "assets" / "props"


def gen_medbay_dome_textures() -> None:
    w, h = 64, 32
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 255))

    # Palette harmonized with terracotta_roof_hd2d.png + warm sandstone/bronze Med-Bay exterior
    bronze_dark = (68, 44, 28, 255)
    bronze_mid = (108, 74, 44, 255)
    bronze_hi = (154, 112, 66, 255)

    # Paneled amber-cream glass gradient steps (warm sunlit apex -> rich amber base)
    cream_hi = (252, 232, 182, 255)
    cream_mid = (238, 198, 132, 255)
    amber_mid = (218, 158, 86, 255)
    amber_low = (188, 116, 58, 255)
    terracotta_lip = (164, 72, 50, 255)

    bayer = ((0, 2), (3, 1))

    # 8 meridian bays across 64px (each bay = 8px wide) + 4 horizontal courses across 32px
    for y in range(h):
        for x in range(w):
            bay_x = x % 8
            is_meridian_rib = (bay_x == 0)
            is_meridian_hi = (bay_x == 1)
            is_horiz_seam = (y in (0, 1, 9, 18, 26, 30, 31))
            is_horiz_hi = (y in (2, 10, 19, 27))

            if y >= 29:
                # Terracotta & bronze collar rim tying the dome straight into the red pixel roof tiles!
                col = bronze_dark if y == 31 else (terracotta_lip if bay_x != 0 else bronze_mid)
                em = (0, 0, 0, 255)
            elif is_meridian_rib or is_horiz_seam:
                col = bronze_dark if (y in (0, 9, 18, 26) or bay_x == 0) else bronze_mid
                em = (0, 0, 0, 255)
            elif is_meridian_hi and y < 29:
                col = bronze_hi if is_horiz_hi else cream_mid
                em = (95, 72, 36, 255) if not is_horiz_hi else (35, 26, 14, 255)
            else:
                # Bayer-dithered amber-cream paneled dome glass with crisp pixel-art shading
                t = y / 28.0
                dith = (bayer[y & 1][x & 1] - 1.5) * 0.08
                u = max(0.0, min(1.0, t + dith))
                # Subtle arched specular catchlight on left-upper side of each panel bay
                if bay_x in (2, 3) and y in (3, 4, 11, 12, 20, 21):
                    col = cream_hi
                    em = (220, 180, 96, 255)
                elif u < 0.30:
                    col = cream_hi
                    em = (195, 152, 78, 255)
                elif u < 0.58:
                    col = cream_mid
                    em = (170, 126, 62, 255)
                elif u < 0.84:
                    col = amber_mid
                    em = (140, 96, 44, 255)
                else:
                    col = amber_low
                    em = (105, 68, 30, 255)

            albedo.putpixel((x, y), col)
            emissive.putpixel((x, y), em)

    PROPS_DIR.mkdir(parents=True, exist_ok=True)
    out_albedo = PROPS_DIR / "medbay_dome_paneled.png"
    out_emissive = PROPS_DIR / "medbay_dome_emissive.png"
    albedo.save(out_albedo)
    emissive.save(out_emissive)
    print(f"[ART] Generated {out_albedo} ({w}x{h}) & {out_emissive} ({w}x{h})")


if __name__ == "__main__":
    gen_medbay_dome_textures()
