#!/usr/bin/env python3
"""
Amber Epoch — Professor's Lab & Battle Dojo Micro-Polish Asset Generator
(tools/gen_lab_dojo_polish_assets.py).

Generates crisp TEXTURE_FILTER_NEAREST HD-2D pixel-art interior textures & props:
  1. assets/interiors/lab_center_stone_tile.png  (48x48) — Softened warm limestone/travertine dais tile
     (~24% lower grout/grid contrast than carved_masonry_hd2d.png, zero floor shimmer under starter table).
  2. assets/interiors/dojo_soft_wood_floor.png   (64x64) — Softened warm cypress/hinoki Dojo wood planks
     (~25% lower horizontal seam contrast than house_soft_oak_floor.png).
  3. assets/interiors/lab_amber_specimen_case.png (48x48) — Glowing amber-encased prehistoric ammonite
     fossil specimen on a brushed-brass cradle for the low waist-height Lab glass display case.
  4. assets/interiors/dojo_equipment_rack.png    (48x56) — Oak bo-staff & martial training equipment rack
     for the right side of the Battle Dojo.
  5. assets/interiors/dojo_water_barrel.png      (48x52) — Cedar & brass hydration water-barrel with
     wooden ladle & hanging folded white/crimson towels to balance the left punching-bag stand.
  6. assets/interiors/dojo_training_scroll.png   (40x56) — Hanging parchment & crimson-silk Dojo
     calligraphy discipline scroll mounted cleanly on the right wall.
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
INT_DIR = ROOT / "assets" / "interiors"


def h2(x: int, y: int, seed: int = 0) -> int:
    v = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v ^ (v >> 16)) & 0xFF


def apply_1px_outline(img: Image.Image, rgb: tuple[int, int, int]) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 180:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    dst[x, y] = (rgb[0], rgb[1], rgb[2], 255)
                    break
    return out


def gen_lab_center_stone_tile() -> None:
    """
    48x48 seamless warm travertine/limestone tile texture for the Lab's central Starter Dais.
    Soft ~24% lower grout contrast so the 3 starter orbs, Professor & Rival Vex pop cleanly!
    """
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    tile_h = 16
    tile_w = 24
    grout = (176, 166, 148)
    for y in range(h):
        row = y // tile_h
        ly = y % tile_h
        x_off = (tile_w // 2) if (row % 2 == 1) else 0
        for x in range(w):
            sx = (x + x_off) % w
            col = sx // tile_w
            lx = sx % tile_w
            if ly == 0 or lx == 0:
                n = (h2(x, y, 17) % 7) - 3
                px[x, y] = (grout[0] + n, grout[1] + n, grout[2] + n, 255)
            else:
                # Subtle warm sandstone flagstone variation across individual tiles
                tv = (h2(col, row, 41) % 11) - 5
                gn = (h2(x, y, 73) % 9) - 4
                # Very soft bevel along upper/left edge
                bev = 4 if (ly == 1 or lx == 1) else (-3 if (ly == tile_h - 1 or lx == tile_w - 1) else 0)
                r = max(0, min(255, 206 + tv + gn + bev))
                g = max(0, min(255, 196 + tv + gn + bev))
                b = max(0, min(255, 176 + tv + gn + bev))
                px[x, y] = (r, g, b, 255)
    out = INT_DIR / "lab_center_stone_tile.png"
    img.save(out)
    print(f"[ART] Generated softened {out.name} ({w}x{h})")


def gen_dojo_soft_wood_floor() -> None:
    """
    64x64 seamless warm cypress/hinoki light-wood planks for the Battle Dojo floor.
    Softens horizontal plank seam lines by ~25% compared to house_soft_oak_floor.png!
    """
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    plank_h = 16
    seam = (176, 142, 102)
    joint = (182, 148, 108)
    for y in range(h):
        row = y // plank_h
        ly = y % plank_h
        joint_x = ((row * 29 + 11) % w)
        for x in range(w):
            if ly == 0:
                n = (h2(x, y, 11) % 5) - 2
                px[x, y] = (seam[0] + n, seam[1] + n, seam[2] + n, 255)
            elif x == joint_x:
                n = (h2(x, y, 13) % 5) - 2
                px[x, y] = (joint[0] + n, joint[1] + n, joint[2] + n, 255)
            else:
                seg = 0 if x < joint_x else 1
                pv = (h2(row, seg, 31) % 9) - 4
                # Gentle horizontal wood grain ripple
                grain = int(round(math.sin((x + row * 7) * 0.22 + math.sin(y * 0.45) * 1.4) * 3.0))
                fine = (h2(x, y, 59) % 5) - 2
                edge_hl = 3 if ly == 1 else (-2 if ly == plank_h - 1 else 0)
                r = max(0, min(255, 206 + pv + grain + fine + edge_hl))
                g = max(0, min(255, 170 + pv + grain + fine + edge_hl))
                b = max(0, min(255, 126 + pv + grain + fine + edge_hl))
                px[x, y] = (r, g, b, 255)
    out = INT_DIR / "dojo_soft_wood_floor.png"
    img.save(out)
    print(f"[ART] Generated softened {out.name} ({w}x{h})")


def gen_lab_amber_specimen_case() -> None:
    """
    48x48 crisp pixel-art glowing Amber-Encased Spiral Ammonite specimen resting on a
    brushed-brass museum cradle — displayed cleanly inside the Lab's low glass fossil case!
    """
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    # Brushed brass cradle base (y = 35..43)
    for y in range(36, 43):
        for x in range(13, 35):
            if y == 36 and (x < 15 or x > 32):
                continue
            sh = 14 if x < 21 else (-12 if x > 29 else 0)
            px[x, y] = (min(255, 188 + sh), min(255, 146 + sh), max(0, 62 + sh), 255)
    # Two brass support prongs cradling the amber matrix
    for px_c in (17, 30):
        for y in range(31, 37):
            px[px_c, y] = (206, 162, 74, 255)
            px[px_c + 1, y] = (158, 118, 48, 255)

    # Faceted golden-amber resin nugget enclosing a spiral prehistoric ammonite (cx=24, cy=22)
    cx, cy = 24.0, 22.0
    for y in range(6, 37):
        for x in range(10, 38):
            dx = (x - cx) / 12.2
            dy = (y - cy) / 13.8
            ang = math.atan2(dy, dx)
            facet = 1.0 + 0.08 * math.cos(ang * 5.0 + 0.4) + 0.04 * math.sin(ang * 8.0)
            d = math.hypot(dx, dy) / facet
            if d <= 1.0:
                # Warm glowing honey-amber core -> rich burnt-amber rim
                if d < 0.42:
                    col = (252, 206, 92, 255)
                elif d < 0.72:
                    col = (236, 158, 44, 255)
                elif d < 0.90:
                    col = (198, 108, 28, 255)
                else:
                    col = (146, 68, 20, 255)
                # Upper-left crystal specular glint
                if -0.68 < dx < -0.22 and -0.72 < dy < -0.24 and d < 0.80:
                    col = (255, 242, 184, 255)
                px[x, y] = col

    # Spiral cream-bone ammonite silhouette suspended inside the amber!
    for i in range(140):
        t = i / 140.0
        theta = t * math.pi * 4.4 + 0.35
        rad = 1.2 + t * 6.8
        sx = int(round(cx + math.cos(theta) * rad))
        sy = int(round(cy + math.sin(theta) * rad))
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                if abs(ox) + abs(oy) <= 1:
                    nx, ny = sx + ox, sy + oy
                    if 0 <= nx < w and 0 <= ny < h:
                        px[nx, ny] = (118, 56, 20, 255) if (ox == 1 or oy == 1) else (255, 234, 168, 255)

    img = apply_1px_outline(img, (54, 34, 20))
    out = INT_DIR / "lab_amber_specimen_case.png"
    img.save(out)
    print(f"[ART] Generated {out.name} ({w}x{h})")


def gen_dojo_equipment_rack() -> None:
    """
    48x56 oak Bo-Staff & Martial Training Equipment Rack (bamboo/cedar bo-staves,
    weighted wooden training clubs, crimson sash cord, crisp 1px dark-wood outline).
    """
    w, h = 48, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    def rect(x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int]) -> None:
        for yy in range(max(0, y0), min(h, y1)):
            for xx in range(max(0, x0), min(w, x1)):
                n = (h2(xx, yy, 29) % 7) - 3
                px[xx, yy] = (max(0, min(255, c[0] + n)), max(0, min(255, c[1] + n)), max(0, min(255, c[2] + n)), 255)

    walnut = (88, 54, 32)
    cedar = (146, 98, 56)
    oak_hi = (176, 126, 76)
    bamboo = (212, 182, 114)
    bamboo_sh = (168, 138, 76)
    crimson = (172, 48, 42)
    brass = (214, 172, 76)

    # Back stand uprights & base feet
    rect(7, 46, 41, 52, walnut)
    rect(8, 45, 40, 47, cedar)
    rect(9, 14, 13, 47, walnut)
    rect(35, 14, 39, 47, walnut)
    rect(10, 15, 12, 46, cedar)
    rect(36, 15, 38, 46, cedar)
    # Crossbars with notches holding staves
    rect(8, 17, 40, 21, walnut)
    rect(9, 18, 39, 20, oak_hi)
    rect(8, 34, 40, 38, walnut)
    rect(9, 35, 39, 37, oak_hi)

    # 3 Tall Polished Bo-Staves + 1 Weighted Oak Training Club standing neatly in rack!
    for sx, col_l, col_r, top_y in [
        (15, bamboo, bamboo_sh, 4),
        (21, oak_hi, cedar, 6),
        (27, bamboo, bamboo_sh, 5),
    ]:
        rect(sx, top_y, sx + 2, 46, col_l)
        rect(sx + 2, top_y, sx + 3, 46, col_r)
        # Bamboo segment rings / crimson grip wrap
        for ry in (12, 24, 38):
            rect(sx, ry, sx + 3, ry + 1, walnut)
        rect(sx, 26, sx + 3, 31, crimson)

    # Weighted martial oak training club on right slot (x=31..34)
    rect(31, 12, 34, 24, oak_hi)
    rect(32, 24, 34, 46, cedar)
    rect(31, 14, 34, 16, brass)
    rect(31, 21, 34, 23, brass)

    # Brass decorative finials on top of uprights
    rect(9, 12, 13, 15, brass)
    rect(35, 12, 39, 15, brass)

    img = apply_1px_outline(img, (46, 30, 18))
    out = INT_DIR / "dojo_equipment_rack.png"
    img.save(out)
    print(f"[ART] Generated {out.name} ({w}x{h})")


def gen_dojo_water_barrel() -> None:
    """
    48x52 Cedar & Brass Hydration Water-Barrel with resting wooden bamboo ladle +
    attached side walnut towel rail holding neatly draped white & crimson Dojo towels!
    """
    w, h = 48, 52
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    walnut = (88, 54, 32)
    cedar = (154, 102, 56)
    cedar_hi = (188, 132, 78)
    cedar_sh = (114, 72, 38)
    brass = (204, 162, 72)
    brass_hi = (236, 198, 108)
    water = (92, 174, 206)
    water_hi = (156, 222, 238)
    towel_w = (238, 232, 216)
    towel_ws = (198, 190, 172)
    towel_r = (184, 58, 48)
    towel_rs = (138, 38, 32)

    # Side walnut towel rack post on right (x=32..44, y=14..48)
    for y in range(14, 49):
        for x in range(36, 39):
            px[x, y] = walnut
        for x in range(42, 44):
            px[x, y] = cedar_sh
    for y in range(16, 19):
        for x in range(28, 45):
            px[x, y] = cedar if y == 17 else walnut
    # Folded white & crimson cotton towels hanging over the bar!
    for y in range(18, 36):
        for x in range(33, 39):
            px[x, y] = towel_w if (x < 37 and y < 34) else towel_ws
        if y == 32:
            for x in range(33, 39):
                px[x, y] = towel_r
    for y in range(18, 33):
        for x in range(39, 44):
            px[x, y] = towel_r if (x < 42 and y < 31) else towel_rs

    # Curved cedar water barrel (center x=18, y=14..48)
    bcx = 18.0
    for y in range(15, 49):
        t = (y - 15.0) / 33.0
        bulge = 1.0 + 0.14 * math.sin(t * math.pi)
        half_w = int(round(10.5 * bulge))
        for x in range(int(bcx) - half_w, int(bcx) + half_w + 1):
            nx = (x - bcx) / max(1.0, float(half_w))
            stave_seam = (abs(x - 12) == 0 or abs(x - 18) == 0 or abs(x - 24) == 0)
            if y in (22, 23, 24, 39, 40, 41):
                # Hammered brass barrel hoops
                c = brass_hi if (nx < -0.15 and y in (22, 39)) else brass
                if nx > 0.45:
                    c = (154, 118, 48)
            else:
                if stave_seam:
                    c = walnut
                elif nx < -0.25:
                    c = cedar_hi
                elif nx > 0.35:
                    c = cedar_sh
                else:
                    c = cedar
            px[x, y] = (c[0], c[1], c[2], 255)

    # Open rim & cool spring water oval on top (cx=18, cy=15)
    for y in range(10, 20):
        for x in range(7, 30):
            dx = (x - bcx) / 10.5
            dy = (y - 15.0) / 4.2
            d = math.hypot(dx, dy)
            if d <= 1.0:
                if d > 0.78:
                    px[x, y] = (cedar_hi[0], cedar_hi[1], cedar_hi[2], 255) if dy < 0 else (walnut[0], walnut[1], walnut[2], 255)
                else:
                    c = water_hi if (dx < -0.15 and dy < 0.15) else water
                    px[x, y] = (c[0], c[1], c[2], 255)

    # Wooden bamboo dipper ladle resting across the rim!
    for i in range(18):
        lx = int(round(12 + i * 0.95))
        ly = int(round(13 - i * 0.38))
        for oy in (0, 1):
            if 0 <= lx < w and 0 <= ly + oy < h:
                px[lx, ly + oy] = (212, 178, 108, 255) if oy == 0 else (154, 118, 62, 255)
    # Ladle cup
    for y in range(11, 16):
        for x in range(10, 15):
            px[x, y] = (196, 154, 86, 255) if y < 14 else (142, 98, 48, 255)

    img = apply_1px_outline(img, (46, 30, 18))
    out = INT_DIR / "dojo_water_barrel.png"
    img.save(out)
    print(f"[ART] Generated {out.name} ({w}x{h})")


def gen_dojo_training_scroll() -> None:
    """
    40x56 Hanging Parchment & Crimson-Silk Dojo Discipline Calligraphy Scroll
    with walnut wooden dowels & brass caps for the right plaster wall.
    """
    w, h = 40, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    walnut = (82, 48, 28, 255)
    brass = (214, 172, 74, 255)
    silk = (148, 42, 36, 255)
    silk_trim = (206, 162, 68, 255)
    parch = (236, 224, 194, 255)
    parch_sh = (216, 200, 166, 255)
    ink = (42, 34, 30, 255)
    seal = (186, 44, 36, 255)

    # Hanging cord at top
    for i in range(6):
        px[20 - i, 2 + i] = silk_trim
        px[20 + i, 2 + i] = silk_trim
    px[20, 2] = brass

    # Top & bottom wooden scroll dowels + brass end caps
    for dy in (7, 49):
        for y in range(dy, dy + 4):
            for x in range(4, 36):
                px[x, y] = brass if (x < 7 or x >= 33) else walnut

    # Crimson silk border & aged parchment center
    for y in range(11, 49):
        for x in range(7, 33):
            if x in (7, 8, 31, 32) or y in (11, 12, 47, 48):
                px[x, y] = silk
            elif x in (9, 30) or y in (13, 46):
                px[x, y] = silk_trim
            else:
                n = (h2(x, y, 89) % 5) - 2
                c = parch_sh if (x > 27 or y > 43) else parch
                px[x, y] = (max(0, min(255, c[0] + n)), max(0, min(255, c[1] + n)), max(0, min(255, c[2] + n)), 255)

    # Bold stylized vertical brush-calligraphy glyphs ("FOCUS • GUARD • STRIKE")
    strokes = [
        # Top glyph (ember crest / spirit)
        (16, 17, 24, 18), (19, 15, 21, 24), (15, 21, 25, 22), (17, 24, 23, 25),
        # Middle glyph (shield / balance)
        (15, 28, 25, 29), (16, 29, 18, 35), (22, 29, 24, 35), (17, 32, 23, 33), (15, 35, 25, 36),
        # Bottom glyph (strike / swiftness)
        (17, 39, 23, 40), (19, 38, 21, 44), (16, 42, 24, 43),
    ]
    for x0, y0, x1, y1 in strokes:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = ink

    # Red Master Kenji hankō stamp seal at bottom-left of parchment
    for y in range(41, 45):
        for x in range(11, 15):
            px[x, y] = seal

    out = INT_DIR / "dojo_training_scroll.png"
    img.save(out)
    print(f"[ART] Generated {out.name} ({w}x{h})")


if __name__ == "__main__":
    INT_DIR.mkdir(parents=True, exist_ok=True)
    gen_lab_center_stone_tile()
    gen_dojo_soft_wood_floor()
    gen_lab_amber_specimen_case()
    gen_dojo_equipment_rack()
    gen_dojo_water_barrel()
    gen_dojo_training_scroll()
    print("[DONE] Lab & Battle Dojo micro-polish assets ready!")
