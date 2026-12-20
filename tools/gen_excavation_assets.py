#!/usr/bin/env python3
"""Generate crisp pixel-art assets for the Paleo-Excavation Console (res://assets/excavation/).

Assets created (all TEXTURE_FILTER_NEAREST, zero placeholder slashes/X glyphs, crisp 1px dark outlines):
  Strata tiles (16x16):
    - strata_0_slab.png       (Layer 0: Exposed recessed stone slab)
    - strata_1_silt.png       (Layer 1: Loose light-tan silt/sand)
    - strata_2_shale.png      (Layer 2: Cracked warm ochre-brown amber shale)
    - strata_3_basalt.png     (Layer 3: Dense dark charcoal volcanic basalt)
    - strata_4_obsidian.png   (Layer 4: Indestructible obsidian / forged iron vein)
  Buried loot sprites (16px per grid cell matching exact boolean shape masks):
    - item_raptor_claw.png    (32x48, 2x3 L-shape)
    - item_ammonite_coil.png  (48x48, 3x3)
    - item_tyrant_skull.png   (48x64, 3x4)
    - item_amber_mosquito.png (32x32, 2x2)
    - item_amber_shard.png    (16x32, 1x2)
    - item_volcanic_core.png  (32x32, 2x2)
  Tool cursors & icons (16x16):
    - cursor_chisel.png
    - cursor_sledge.png
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "excavation"


def h2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) ^ (x * 1274126177)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def add_outline(img: Image.Image, outline_col=(24, 16, 12, 255)) -> None:
    w, h = img.size
    px = img.load()
    pts = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 20:
                continue
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 20:
                    pts.append((x, y))
                    break
    for x, y in pts:
        px[x, y] = outline_col


def gen_strata_tiles() -> None:
    # Layer 0: Exposed Stone Slab (recessed cavern stone)
    img0 = Image.new("RGBA", (16, 16), (34, 32, 36, 255))
    p0 = img0.load()
    for y in range(16):
        for x in range(16):
            n = h2(x, y, 10)
            if x == 0 or y == 0:
                p0[x, y] = (24, 22, 26, 255)
            elif x == 15 or y == 15:
                p0[x, y] = (46, 42, 46, 255)
            elif n > 0.84:
                p0[x, y] = (48, 44, 48, 255)
            elif n < 0.16:
                p0[x, y] = (28, 26, 30, 255)
            else:
                p0[x, y] = (36, 34, 38, 255)
    # Subtle stone flagstone crack
    for cx, cy in [(4, 5), (5, 6), (6, 6), (11, 10), (12, 11)]:
        p0[cx, cy] = (26, 24, 28, 255)
    img0.save(OUT / "strata_0_slab.png")

    # Layer 1: Loose Silt / Sand (warm light tan, granular & crisp bevel)
    img1 = Image.new("RGBA", (16, 16), (196, 160, 106, 255))
    p1 = img1.load()
    for y in range(16):
        for x in range(16):
            n = h2(x, y, 21)
            if y == 0 or x == 0:
                c = (224, 192, 134, 255) if (x < 15 and y < 15) else (154, 118, 72, 255)
            elif y == 15 or x == 15:
                c = (138, 104, 62, 255)
            elif n > 0.80:
                c = (218, 184, 124, 255)
            elif n < 0.18:
                c = (162, 126, 78, 255)
            elif n < 0.34:
                c = (178, 142, 92, 255)
            else:
                c = (196, 160, 106, 255)
            p1[x, y] = c
    # Small rounded silt pebbles
    for px0, py0 in [(4, 4), (11, 6), (7, 11)]:
        p1[px0, py0] = (232, 204, 148, 255)
        p1[px0 + 1, py0 + 1] = (146, 110, 68, 255)
    img1.save(OUT / "strata_1_silt.png")

    # Layer 2: Cracked Amber Shale (warm ochre/brown sedimentary rock with tiny amber flecks)
    img2 = Image.new("RGBA", (16, 16), (140, 86, 44, 255))
    p2 = img2.load()
    for y in range(16):
        for x in range(16):
            n = h2(x, y, 32)
            band = ((y + int(n * 2.0)) % 5 == 0)
            if y == 0 or x == 0:
                c = (176, 116, 62, 255)
            elif y == 15 or x == 15:
                c = (86, 48, 24, 255)
            elif band:
                c = (112, 66, 32, 255)
            elif n > 0.88:
                c = (172, 110, 56, 255)
            elif n < 0.16:
                c = (102, 58, 28, 255)
            else:
                c = (140, 86, 44, 255)
            p2[x, y] = c
    # Natural jagged geological fracture & warm amber fleck
    for cx, cy in [(3, 3), (4, 4), (5, 4), (6, 5), (10, 9), (11, 10), (12, 11), (11, 11)]:
        p2[cx, cy] = (72, 38, 18, 255)
    p2[12, 4] = (234, 162, 48, 255)
    p2[4, 11] = (218, 144, 42, 255)
    img2.save(OUT / "strata_2_shale.png")

    # Layer 3: Dense Volcanic Basalt (dark charcoal rock with sharp angular facets)
    img3 = Image.new("RGBA", (16, 16), (56, 58, 68, 255))
    p3 = img3.load()
    for y in range(16):
        for x in range(16):
            n = h2(x, y, 43)
            if y == 0 or x == 0:
                c = (88, 92, 106, 255)
            elif y == 15 or x == 15:
                c = (30, 32, 40, 255)
            elif y == 1 or x == 1:
                c = (72, 76, 88, 255)
            elif n > 0.82:
                c = (74, 78, 92, 255)
            elif n < 0.22:
                c = (40, 42, 52, 255)
            else:
                c = (56, 58, 68, 255)
            p3[x, y] = c
    # Angular basalt ridge facets (recessed crevice + specular ridge!)
    for cx, cy in [(2, 7), (3, 7), (4, 6), (5, 6), (6, 7), (7, 8), (8, 8), (9, 9), (10, 9), (11, 8), (12, 8)]:
        p3[cx, cy] = (32, 34, 42, 255)
        if cy > 1:
            p3[cx, cy - 1] = (84, 88, 102, 255)
    img3.save(OUT / "strata_3_basalt.png")

    # Layer 4: Indestructible Obsidian / Iron Vein (glossy volcanic glass block + jagged iron ore seams & diagonal metallic sheen, ZERO 'X'!)
    img4 = Image.new("RGBA", (16, 16), (20, 23, 32, 255))
    p4 = img4.load()
    for y in range(16):
        for x in range(16):
            n = h2(x, y, 54)
            diag_sheen = ((x + y) in (7, 8, 19)) and (2 <= x <= 13 and 2 <= y <= 13)
            if y == 0 or x == 0:
                c = (94, 108, 130, 255)
            elif y == 15 or x == 15:
                c = (10, 12, 18, 255)
            elif y == 1 or x == 1:
                c = (56, 64, 80, 255)
            elif diag_sheen:
                c = (68, 78, 98, 255)
            elif n > 0.80:
                c = (44, 50, 66, 255)
            elif n < 0.24:
                c = (15, 17, 25, 255)
            else:
                c = (24, 28, 38, 255)
            p4[x, y] = c
    # Irregular stepped metallic iron ore veins & bright steel specular nuggets (unmistakably indestructible!)
    vein_spec = (232, 242, 255, 255)
    vein_hi = (188, 204, 226, 255)
    vein_mid = (128, 142, 166, 255)
    vein_dk = (74, 84, 104, 255)
    for vx, vy, vc in [
        (2, 4, vein_mid), (3, 4, vein_hi), (4, 3, vein_spec), (5, 3, vein_hi), (6, 4, vein_dk),
        (3, 5, vein_dk), (4, 4, vein_mid),
        (9, 6, vein_dk), (10, 6, vein_mid), (11, 5, vein_spec), (12, 5, vein_hi), (13, 6, vein_mid), (11, 6, vein_mid),
        (4, 11, vein_mid), (5, 10, vein_spec), (6, 10, vein_hi), (7, 11, vein_mid), (8, 11, vein_dk), (5, 11, vein_dk),
        (11, 12, vein_mid), (12, 11, vein_spec), (13, 12, vein_dk),
    ]:
        p4[vx, vy] = vc
    img4.save(OUT / "strata_4_obsidian.png")


def gen_buried_items() -> None:
    # 1. Raptor Claw Fossil (32x48 — 2x3 L-shape: cells (0,0), (0,1), (0,2), (1,2))
    claw = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    pc = claw.load()
    stone_dk = (92, 66, 44, 255)
    stone_mid = (132, 98, 66, 255)
    bone_hi = (252, 232, 182, 255)
    bone_mid = (224, 186, 120, 255)
    bone_sh = (168, 122, 66, 255)
    # Stone matrix hugging the L-shape cells cleanly
    for y in range(2, 46):
        for x in range(2, 30):
            in_vert = (2 <= x <= 15 and 2 <= y <= 45)
            in_foot = (2 <= x <= 29 and 31 <= y <= 45)
            if in_vert or in_foot:
                dx = (x - 8.5) / 7.2 if y < 32 else (x - 15.5) / 14.0
                dy = (y - 24.0) / 22.0 if y < 32 else (y - 38.0) / 7.5
                if dx * dx + dy * dy < 1.15:
                    pc[x, y] = stone_mid if h2(x, y, 71) > 0.35 else stone_dk
    # Sweeping curved raptor talon inside the L-matrix!
    for step in range(180):
        t = step / 180.0
        # Sweeps from sharp tip at top-left (8, 5) down vertical shaft (8, 28) curving out right to claw base (26, 39)
        if t < 0.55:
            u = t / 0.55
            cx = 8.5 - math.sin(u * math.pi) * 2.5
            cy = 6.0 + u * 26.0
            rad = 1.6 + u * 3.6
        else:
            u = (t - 0.55) / 0.45
            cx = 8.5 + u * 17.5
            cy = 32.0 + math.sin(u * math.pi * 0.5) * 6.5
            rad = 5.2 - u * 1.4
        for dy in range(-6, 7):
            for dx in range(-6, 7):
                if dx * dx + dy * dy <= rad * rad:
                    xx, yy = int(round(cx + dx)), int(round(cy + dy))
                    if 1 <= xx < 31 and 1 <= yy < 47:
                        if dx < -0.5 or dy < -1.0:
                            pc[xx, yy] = bone_hi
                        elif dx > rad * 0.35 or dy > rad * 0.35:
                            pc[xx, yy] = bone_sh
                        else:
                            pc[xx, yy] = bone_mid
    add_outline(claw)
    claw.save(OUT / "item_raptor_claw.png")

    # 2. Ammonite Coil Fossil (48x48 — 3x3 full spiral shell)
    ammo = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    pa = ammo.load()
    cx, cy = 23.5, 23.5
    for y in range(48):
        for x in range(48):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            if r <= 20.5:
                ang = math.atan2(dy, dx)
                # Spiral shell shading + radial chamber ribs!
                rib = math.sin(ang * 14.0 + r * 0.45)
                if r >= 18.2:
                    c = (138, 92, 46, 255)
                elif rib > 0.35:
                    c = (248, 222, 158, 255) if (dx + dy < 4) else (218, 174, 102, 255)
                elif rib < -0.45:
                    c = (146, 98, 50, 255)
                else:
                    c = (212, 166, 96, 255) if (dx < 4) else (178, 128, 68, 255)
                pa[x, y] = c
    # Crisp dark spiral coil groove from center outward
    for step in range(520):
        t = step / 520.0
        th = t * 3.1 * math.pi + 0.4
        sr = 1.6 + 17.5 * (t ** 1.05)
        sx, sy = int(round(cx + math.cos(th) * sr)), int(round(cy + math.sin(th) * sr))
        for ox, oy in ((0, 0), (1, 0), (0, 1)):
            if 1 <= sx + ox < 47 and 1 <= sy + oy < 47:
                pa[sx + ox, sy + oy] = (86, 48, 22, 255)
    # Gleaming golden-amber pearl center
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if dx * dx + dy * dy <= 4:
                pa[int(cx) + dx, int(cy) + dy] = (255, 236, 156, 255)
    add_outline(ammo)
    ammo.save(OUT / "item_ammonite_coil.png")

    # 3. Tyrant Skull Fossil (48x64 — 3x4 sculpted apex T-Rex skull embedded in dark sandstone matrix!)
    skull = Image.new("RGBA", (48, 64), (0, 0, 0, 0))
    ps = skull.load()
    # Fossil slab matrix silhouette matching 3x4 skull mask [[0,1,1],[1,1,1],[1,1,1],[1,1,0]]
    for y in range(2, 62):
        for x in range(2, 46):
            # Exclude top-left corner cell (0,0) & bottom-right corner cell (2,3) cleanly!
            if x < 16 and y < 16:
                continue
            if x >= 32 and y >= 48:
                continue
            # Smooth rounded fossil rock tablet contour
            in_cran = ((x - 28.0) / 16.5) ** 2 + ((y - 21.0) / 18.0) ** 2 <= 1.0
            in_mid = ((x - 22.0) / 19.0) ** 2 + ((y - 34.0) / 17.0) ** 2 <= 1.0
            in_chin = ((x - 16.5) / 13.5) ** 2 + ((y - 50.0) / 10.5) ** 2 <= 1.0
            if in_cran or in_mid or in_chin:
                ps[x, y] = (118, 86, 56, 255) if h2(x, y, 86) > 0.35 else (92, 64, 40, 255)

    # Fierce Tyrannosaur skull profile carved in relief!
    for y in range(5, 59):
        for x in range(5, 43):
            # Cranium dome + brow ridge (upper right)
            cran = ((x - 29.0) / 12.0) ** 2 + ((y - 19.0) / 13.0) ** 2 <= 1.0
            # Heavy curved snout extending down-left
            snout = ((x - 18.5) / 12.5) ** 2 + ((y - 34.0) / 13.5) ** 2 <= 1.0
            # Lower mandible hinged at back
            jaw = ((x - 21.0) / 12.0) ** 2 + ((y - 51.5) / 6.0) ** 2 <= 1.0 and x <= 32
            # Mouth gap between upper snout & lower jaw!
            mouth_gap = (7 <= x <= 26 and 43 <= y <= 49 and y >= 43 + int((x - 7) * 0.14))
            if (cran or snout or jaw) and not mouth_gap:
                # Carve orbital eye cavity & antorbital fenestra cleanly
                eye = ((x - 31.0) / 4.2) ** 2 + ((y - 17.5) / 4.5) ** 2 <= 1.0
                fen = ((x - 18.0) / 3.2) ** 2 + ((y - 28.5) / 3.6) ** 2 <= 1.0
                nostril = ((x - 10.5) / 1.8) ** 2 + ((y - 34.5) / 2.2) ** 2 <= 1.0
                if eye or fen or nostril:
                    ps[x, y] = (46, 30, 20, 255)
                else:
                    # Smooth diagonal directional shading (no vertical seams!)
                    lum = (44.0 - x) * 0.015 + (40.0 - y) * 0.012 + (h2(x, y, 89) - 0.5) * 0.12
                    if lum > 0.52:
                        ps[x, y] = (252, 238, 198, 255)
                    elif lum > 0.24:
                        ps[x, y] = (228, 202, 152, 255)
                    else:
                        ps[x, y] = (182, 148, 102, 255)
    # Razor serrated dinosaur fangs pointing down into the open jaw!
    for fx, fy0 in [(9, 42), (13, 43), (17, 44), (21, 45), (25, 45)]:
        for dy in range(6):
            hw = 1 if dy < 3 else 0
            for dx in range(-hw, hw + 1):
                if 0 <= fx + dx < 48 and 0 <= fy0 + dy < 64:
                    ps[fx + dx, fy0 + dy] = (255, 250, 232, 255) if dx <= 0 else (218, 196, 156, 255)
    add_outline(skull)
    skull.save(OUT / "item_tyrant_skull.png")

    # 4. Amber Mosquito (32x32 — 2x2 glowing faceted amber gem with prehistoric mosquito silhouette!)
    mosq = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    pm = mosq.load()
    for y in range(32):
        for x in range(32):
            dx, dy = (x - 15.5) / 13.0, (y - 15.5) / 13.5
            d = math.hypot(dx, dy)
            if d <= 1.0:
                if d > 0.84:
                    c = (152, 68, 14, 255)
                elif dx + dy < -0.45:
                    c = (255, 240, 172, 255)
                elif d < 0.52:
                    c = (255, 204, 68, 255)
                else:
                    c = (232, 138, 24, 255)
                pm[x, y] = c
    # Delicate prehistoric mosquito silhouette inside the glowing amber!
    bug_c = (52, 24, 10, 255)
    wing_c = (128, 66, 22, 255)
    for bx, by in [
        (15, 13), (16, 13), (15, 14), (16, 14), (16, 15), (17, 16), (18, 17), (19, 18), (20, 19), # body
        (14, 12), (13, 11), (12, 10), # proboscis
        (13, 15), (12, 17), (11, 19), (15, 17), (14, 19), (17, 19), (18, 21), (20, 15), (22, 14), # legs
    ]:
        pm[bx, by] = bug_c
    for wx, wy in [(17, 12), (18, 11), (19, 11), (20, 11), (18, 12), (19, 12), (17, 13), (18, 13)]:
        pm[wx, wy] = wing_c
    # Crisp jewel specular glint
    for gx, gy in [(9, 9), (10, 8), (11, 8), (9, 10)]:
        pm[gx, gy] = (255, 252, 224, 255)
    add_outline(mosq)
    mosq.save(OUT / "item_amber_mosquito.png")

    # 5. Raw Amber Shard (16x32 — 1x2 glowing hexagonal crystal shard)
    shard = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
    psh = shard.load()
    for y in range(2, 30):
        # Taper cleanly at top & bottom points
        if y < 9:
            hw = max(1, int((y - 2) * 0.85))
        elif y > 23:
            hw = max(1, int((29 - y) * 0.85))
        else:
            hw = 5
        for x in range(8 - hw, 8 + hw):
            if x < 7:
                c = (255, 224, 104, 255) if y < 14 else (244, 172, 42, 255)
            elif x == 7:
                c = (255, 248, 196, 255)
            else:
                c = (212, 120, 22, 255) if y < 18 else (164, 78, 16, 255)
            psh[x, y] = c
    add_outline(shard)
    shard.save(OUT / "item_amber_shard.png")

    # 6. Volcanic Core / Evolution Stone (32x32 — 2x2 magma-veined obsidian stone!)
    core = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    pco = core.load()
    for y in range(32):
        for x in range(32):
            dx, dy = (x - 15.5) / 13.0, (y - 15.5) / 13.0
            d = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            poly = 1.0 + 0.08 * math.cos(ang * 6.0)
            if d <= poly:
                # Glowing magma core + glowing lava cracks radiating outward!
                crack = abs(math.sin(ang * 3.0 + d * 2.4)) < 0.16
                if d < 0.42:
                    c = (255, 232, 124, 255) if d < 0.22 else (255, 128, 34, 255)
                elif crack:
                    c = (255, 152, 42, 255) if d < 0.72 else (216, 68, 24, 255)
                elif dx + dy < -0.2:
                    c = (78, 66, 74, 255)
                else:
                    c = (44, 38, 46, 255)
                pco[x, y] = c
    add_outline(core)
    core.save(OUT / "item_volcanic_core.png")


def gen_tool_cursors() -> None:
    # 1. Cyan-Accented Paleo-Pickaxe / Precision Chisel (16x16 — sharp glowing cyan tip top-left for exact click precision!)
    ch = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    pch = ch.load()
    cyan_hi = (194, 252, 255, 255)
    cyan_mid = (66, 232, 255, 255)
    cyan_dk = (28, 146, 186, 255)
    steel_hi = (224, 238, 250, 255)
    steel_mid = (140, 158, 182, 255)
    steel_dk = (76, 90, 112, 255)
    brass_hi = (242, 198, 92, 255)
    wood_hi = (182, 118, 62, 255)
    wood_mid = (138, 82, 38, 255)
    wood_dk = (86, 46, 20, 255)

    # Diagonal wrapped handle from socket (5,5) down-right to pommel (14,14)
    for i in range(5, 14):
        pch[i, i] = wood_mid
        if i + 1 < 15:
            pch[i + 1, i] = wood_hi
            pch[i, i + 1] = wood_dk
    # Brass pommel & socket collar
    pch[14, 14] = brass_hi
    pch[5, 5] = brass_hi
    pch[6, 5] = steel_hi
    pch[5, 6] = steel_dk

    # Curved double-headed Paleo-Pickaxe / Precision Chisel arc across top-left (points toward (1,4) and (10,1))
    pick_pixels = [
        # Precision chisel-pick sharp left tip -> glowing cyan edge!
        (1, 7, cyan_hi), (2, 6, cyan_hi), (2, 7, cyan_mid), (3, 5, cyan_hi), (3, 6, cyan_mid), (3, 7, cyan_dk),
        (4, 4, steel_hi), (4, 5, steel_mid), (4, 6, steel_dk),
        # Central forged pick collar
        (5, 3, steel_hi), (5, 4, steel_mid), (6, 3, steel_hi), (6, 4, steel_mid), (6, 5, steel_dk),
        # Upper chisel blade sweeping right toward (10,2) with cyan resonance bevel!
        (7, 2, cyan_hi), (7, 3, steel_hi), (7, 4, steel_dk),
        (8, 2, cyan_hi), (8, 3, cyan_mid), (9, 2, cyan_mid), (9, 3, cyan_dk), (10, 2, cyan_hi),
        # Tiny sharp chisel point accent at top-left (2,2)-(4,4)
        (2, 2, cyan_hi), (3, 3, cyan_mid),
    ]
    for px, py, col in pick_pixels:
        pch[px, py] = col
    add_outline(ch, (14, 18, 26, 255))
    ch.save(OUT / "cursor_chisel.png")

    # 2. Amber-Bronze Heavy Sledgehammer (16x16 — chunky beveled bronze hammerhead + glowing amber core band!)
    sl = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    psl = sl.load()
    bronze_hi = (232, 182, 98, 255)
    bronze_mid = (168, 114, 54, 255)
    bronze_dk = (92, 58, 30, 255)
    amber_hi = (255, 232, 118, 255)
    amber_mid = (255, 152, 42, 255)
    amber_dk = (212, 86, 24, 255)
    # Sturdy reinforced handle from (6,6) to (14,14)
    for i in range(6, 14):
        psl[i, i] = (158, 96, 46, 255)
        if i + 1 < 15:
            psl[i + 1, i] = (198, 134, 68, 255)
            psl[i, i + 1] = (96, 52, 22, 255)
    psl[14, 14] = bronze_hi
    # Massive angled beveled sledgehammer head (diagonal block around (2..10, 1..9))
    for y in range(1, 10):
        for x in range(1, 11):
            # Angled heavy rectangle in rotated coords u=(x+y), v=(x-y)
            u = x + y
            v = x - y
            if 6 <= u <= 11 and -4 <= v <= 4:
                if u == 6:
                    c = bronze_hi
                elif u == 11:
                    c = bronze_dk
                elif abs(v) == 4:
                    c = amber_hi if u <= 8 else amber_mid # Glowing amber kinetic strike faces!
                elif abs(v) == 3:
                    c = amber_mid if u <= 8 else amber_dk
                elif v == 0 and 7 <= u <= 9:
                    c = amber_hi if u == 7 else amber_mid # Center amber core inlay!
                elif u <= 8:
                    c = bronze_hi if v < 0 else bronze_mid
                else:
                    c = bronze_mid if v < 0 else bronze_dk
                psl[x, y] = c
    add_outline(sl, (20, 14, 12, 255))
    sl.save(OUT / "cursor_sledge.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    gen_strata_tiles()
    gen_buried_items()
    gen_tool_cursors()
    print(f"[EXCAVATION ART] Generated 13 crisp pixel-art assets in {OUT}")
