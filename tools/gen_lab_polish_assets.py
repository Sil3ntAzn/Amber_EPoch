#!/usr/bin/env python3
"""Generate crisp TEXTURE_FILTER_NEAREST pixel-art polish assets for Professor Ginkgo's Lab:
  1. assets/interiors/lab_starter_pokeball.png      (48x48)  — Detailed classic Poké Ball with dark-basalt band & glowing button
  2. assets/interiors/lab_aquarium_glass_sheen.png  (128x52) — Subtle diagonal pixel-art glass reflection/sheen overlay
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
INT_DIR = ROOT / "assets" / "interiors"


def gen_starter_pokeball() -> None:
    size = 48
    cx, cy = 23.5, 23.5
    radius = 19.6
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    outline = (20, 21, 26, 255)         # #14151A crisp dark-basalt outline
    red_spec = (255, 174, 152, 255)     # porcelain specular glint
    red_hi = (242, 74, 58, 255)         # bright sunlit crimson
    red_mid = (214, 38, 34, 255)        # classic Poké Ball red
    red_dk = (158, 24, 26, 255)         # curved lower-right shade
    red_deep = (110, 16, 20, 255)       # deep shadow rim

    band_hi = (56, 60, 74, 255)         # 1px basalt band top chamfer
    band_mid = (26, 27, 32, 255)        # #1A1B20 carved dark basalt
    band_dk = (14, 15, 20, 255)         # deep lower band seam

    white_hi = (255, 253, 246, 255)     # lit porcelain white
    white_mid = (238, 234, 224, 255)    # primary warm white
    white_sh = (198, 194, 184, 255)     # lower curve shade
    white_dk = (154, 150, 142, 255)     # deep bottom rim

    collar_hi = (206, 210, 222, 255)    # clasp ring upper highlight
    collar_mid = (138, 142, 156, 255)   # clasp ring mid metallic
    collar_dk = (76, 80, 92, 255)       # clasp ring shadow

    btn_core = (255, 253, 236, 255)     # bright luminous center button
    btn_glow = (255, 232, 156, 255)     # warm glowing button rim

    # Slight downward perspective curvature on the equator band so it reads 3D from the elevated HD-2D camera
    btn_cy = cy + 1.15

    for y in range(size):
        for x in range(size):
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            if r > radius:
                continue

            bayer = ((x & 1) ^ (y & 1))
            eq_y = cy + 1.15 * max(0.0, 1.0 - (dx / (radius - 0.8)) ** 2)
            dy_eq = y - eq_y
            rb = math.hypot(dx, y - btn_cy)

            if r >= radius - 1.35:
                col = outline
            elif rb <= 3.2:
                # Glowing center button (bright warm-white core + soft golden inner glow)
                col = btn_core if rb <= 2.1 else btn_glow
            elif rb <= 4.65:
                # Crisp metallic button bezel
                ld = (-dx * 0.65 - (y - btn_cy) * 0.76) / max(1.0, rb)
                col = collar_hi if ld > 0.25 else (collar_mid if ld > -0.35 else collar_dk)
            elif rb <= 6.25:
                # Recessed dark-basalt clasp socket
                col = band_mid if (y - btn_cy) < 1.2 else band_dk
            elif abs(dy_eq) <= 2.15:
                # Dark-basalt center equator band with crisp 1px top highlight
                if dy_eq < -1.15:
                    col = band_hi
                elif dy_eq > 1.15:
                    col = band_dk
                else:
                    col = band_mid
            elif dy_eq < 0.0:
                # Classic red upper dome with crisp spherical pixel shading
                nx = dx / (radius - 1.2)
                ny = dy / (radius - 1.2)
                nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
                ndotl = nx * (-0.54) + ny * (-0.58) + nz * 0.61
                spec_d = math.hypot(dx + 6.8, dy + 8.0)
                if spec_d <= 2.55:
                    col = red_spec
                elif spec_d <= 4.9 or ndotl > 0.76:
                    col = red_hi
                elif r >= radius - 3.0 and dx > 2.0:
                    col = red_deep
                elif ndotl < 0.26 or (ndotl < 0.33 and bayer == 1 and dx > 1.5):
                    col = red_dk
                else:
                    col = red_mid
            else:
                # Crisp porcelain white lower half with soft shadow curve
                nx = dx / (radius - 1.2)
                ny = dy / (radius - 1.2)
                nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
                ndotl = nx * (-0.48) + ny * (-0.42) + nz * 0.76
                if r >= radius - 3.0 and (dx > 1.5 or dy > 13.0):
                    col = white_dk
                elif ndotl < 0.42 or (ndotl < 0.48 and bayer == 1 and (dx > 2.5 or dy > 10.5)):
                    col = white_sh
                elif ndotl > 0.74 and dx < 1.0 and dy < 10.5:
                    col = white_hi
                else:
                    col = white_mid

            img.putpixel((x, y), col)

    INT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = INT_DIR / "lab_starter_pokeball.png"
    img.save(out_path)
    print(f"[ART] Generated crisp Lab Starter Poké Ball: {out_path}")


def gen_aquarium_glass_sheen() -> None:
    w, h = 128, 52
    img = Image.new("RGBA", (w, h), (138, 232, 248, 16))

    for y in range(h):
        for x in range(w):
            # Subtle cool-cyan glass tint with crisp diagonal pixel-stepped reflection streaks
            diag = x + int(round(y * 1.18))
            r, g, b, a = 142, 234, 248, 14

            # 1. Primary soft broad diagonal reflection band (left-center)
            if 36 <= diag <= 48:
                r, g, b, a = 216, 249, 255, 42
                if 38 <= diag <= 41:
                    r, g, b, a = 240, 254, 255, 62
            # 2. Companion thin crisp specular streak right beside primary band
            elif 52 <= diag <= 55:
                r, g, b, a = 232, 252, 255, 56
            # 3. Secondary subtle diagonal glass highlight on right-center pane
            elif 102 <= diag <= 111:
                r, g, b, a = 212, 248, 255, 34
                if 104 <= diag <= 106:
                    r, g, b, a = 236, 253, 255, 48
            # 4. Delicate far-right slim glint
            elif 144 <= diag <= 147:
                r, g, b, a = 224, 250, 255, 38

            # Crisp 1px top water-surface caustic sheen & inner glass pane rim highlight
            if y == 0:
                r, g, b, a = 224, 252, 255, 78
            elif y == 1:
                r, g, b, a = 198, 245, 255, max(a, 44)
            elif y == h - 1:
                r, g, b, a = 110, 206, 224, max(a, 34)
            elif x == 0 or x == w - 1:
                r, g, b, a = 192, 244, 255, max(a, 48)

            # Softly taper diagonal bands near the bottom gravel rim so fish/fossils stay crisp
            if y > h - 8 and a > 24:
                taper = max(0.35, float(h - y) / 8.0)
                a = int(a * taper)

            img.putpixel((x, y), (r, g, b, a))

    INT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = INT_DIR / "lab_aquarium_glass_sheen.png"
    img.save(out_path)
    print(f"[ART] Generated Lab Aquarium diagonal glass sheen: {out_path}")


def main() -> None:
    gen_starter_pokeball()
    gen_aquarium_glass_sheen()


if __name__ == "__main__":
    main()
