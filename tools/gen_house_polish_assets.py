#!/usr/bin/env python3
"""
Amber Epoch — Player's House Exterior & Interior Micro-Polish Asset Generator
(tools/gen_house_polish_assets.py).

Generates / refines crisp TEXTURE_FILTER_NEAREST pixel-art assets:
  1. Unifies Triassic Broadleaf & Pine tree canopy/trunk outlines & pixel density to match
     the Cycad Palm benchmark (112x84 fine leaf clusters, crisp 1px dark-green/brown outline
     (30, 62, 30) / (58, 36, 22) — zero thick black border!).
  2. Softens assets/interiors/house_kitchen_tile.png (~24% lower grout & checkerboard contrast,
     zero camera shimmer on the kitchen floor).
  3. Generates assets/interiors/house_lamp_shade_woven.png (32x24) & house_lamp_shade_emissive.png
     (warm woven fabric/linen lamp shade with vertical pleat shading & stitched walnut/brass trim).
  4. Generates two distinct indoor potted plant cutouts (48x48, 1px soft botanical outline):
     - assets/interiors/house_plant_triassic_fern.png (low arching feathery Triassic fern)
     - assets/interiors/house_plant_wildflower.png    (warm amber/coral/cream terracotta wildflowers)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
FOLIAGE_DIR = ROOT / "assets" / "props" / "hd2d_foliage"
INT_DIR = ROOT / "assets" / "interiors"


def h2(x: int, y: int, seed: int = 0) -> int:
    v = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v ^ (v >> 16)) & 0xFF


def apply_crisp_1px_outline(img: Image.Image, outline_rgb: tuple[int, int, int]) -> Image.Image:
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
                    dst[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)
                    break
    return out


# ==============================================================================
# 1. Unified Cycad-Benchmark Pixel-Density Broadleaf & Pine Tree Canopies (1px soft green/brown outline)
# ==============================================================================

def gen_unified_broadleaf_and_pine() -> None:
    """
    Rebuilds triassic_broadleaf_canopy_{back,mid,front}.png (112x84) and refreshes
    outline tint on triassic_pine_{trunk,canopy_*}.png so the foreground broadleaf tree
    matches the Cycad Palm's fine pixel density and soft 1px dark-green/brown outline!
    """
    # Cycad Palm benchmark botanical palette
    pal_dark  = (32, 68, 32, 255)
    pal_shade = (46, 94, 40, 255)
    pal_mid   = (72, 128, 48, 255)
    pal_light = (112, 166, 62, 255)
    pal_sun   = (156, 198, 82, 255)
    soft_green_out = (30, 62, 30)   # Rich botanical dark-green (NEVER thick harsh black!)
    soft_bark_out  = (56, 36, 22)   # Warm dark-brown bark outline

    # 1a. Regenerate high-density 128x100 Triassic Pine / Araucaria canopies & warm-outlined trunk
    #     so the foreground conifer matches the Cycad Palm's exact fine texel density & 1px soft outline!
    tp_path = FOLIAGE_DIR / "triassic_pine_trunk.png"
    if tp_path.is_file():
        im = Image.open(tp_path).convert("RGBA")
        w_t, h_t = im.size
        px_t = im.load()
        for y in range(h_t):
            for x in range(w_t):
                r, g, b, a = px_t[x, y]
                if a < 180:
                    continue
                if r + g + b < 110:
                    px_t[x, y] = (soft_bark_out[0], soft_bark_out[1], soft_bark_out[2], 255)
        im.save(tp_path)
        print(f"[TREE] Softened 1px warm-bark outline on {tp_path.name} ({w_t}x{h_t})")

    pw, ph = 128, 100
    bayer = ((0, 2), (3, 1))
    pine_layers = [
        ("triassic_pine_canopy_back.png",  411, -0.09, [
            # (center_x, center_y, half_width, half_height, droop) — tiered Araucaria boughs
            (64, 15, 18, 9,  2.2),
            (64, 27, 29, 10, 3.2),
            (64, 41, 41, 11, 4.4),
            (64, 57, 51, 12, 5.4),
            (64, 74, 57, 13, 6.2),
        ]),
        ("triassic_pine_canopy_mid.png",   523, 0.02, [
            (64, 16, 15, 8,  2.0),
            (64, 29, 25, 9,  3.0),
            (64, 44, 37, 10, 4.0),
            (64, 60, 47, 11, 5.0),
            (64, 76, 52, 11, 5.5),
        ]),
        ("triassic_pine_canopy_front.png", 631, 0.14, [
            (64, 20, 12, 7,  1.8),
            (64, 34, 21, 8,  2.6),
            (64, 49, 31, 9,  3.5),
            (64, 65, 40, 10, 4.2),
            (64, 79, 43, 9,  4.5),
        ]),
    ]
    for fname, seed, bright_bias, tiers in pine_layers:
        img = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        px = img.load()
        for y in range(3, ph - 3):
            for x in range(3, pw - 3):
                best_d = 999.0
                best_tier = None
                best_nx = 0.0
                best_ny = 0.0
                for tx, ty, rx, ry, droop in tiers:
                    dx = x - tx
                    nx = dx / float(rx)
                    if abs(nx) > 1.18:
                        continue
                    # Graceful Araucaria arc: slightly lifted center, gently drooping feathered tips
                    arc_y = ty + droop * (nx * nx)
                    # Fine serrated conifer needle tufts along each bough edge (matches Cycad Palm detail!)
                    needle_wave = (
                        1.7 * math.sin(dx * 0.58 + seed * 0.25)
                        + 1.1 * math.cos(dx * 1.15 + ty * 0.4)
                    )
                    dy = (y - (arc_y + needle_wave * 0.45)) / float(ry)
                    # Slightly flatter upper edge, scalloped lower needle fringe
                    sc_ry = 1.0 + (0.24 * math.sin(dx * 0.85 + seed) if dy > 0.0 else 0.14 * math.cos(dx * 0.65))
                    d = math.hypot(nx, dy / max(0.55, sc_ry))
                    if d < best_d:
                        best_d = d
                        best_tier = (tx, ty, rx, ry)
                        best_nx = nx
                        best_ny = dy
                if best_d <= 1.0:
                    # Top-left warm sunlit crown + fine Cycad-style 2x2 Bayer leaf stipple
                    sun_v = (-best_nx * 0.28) + (-best_ny * 0.58)
                    global_v = (1.0 - (y / float(ph))) * 0.46 + (1.0 - (x / float(pw))) * 0.18
                    # Subtle radial needle-cluster streaks
                    streak = math.sin((x - 64) * 0.9 + y * 0.35 + seed) * 0.07
                    n = (h2(x, y, seed) / 255.0 - 0.5) * 0.16
                    dith = (bayer[y & 1][x & 1] - 1.5) * 0.075
                    val = global_v * 0.50 + (sun_v + 0.52) * 0.50 + bright_bias + streak + n + dith
                    if best_ny > 0.55:
                        val -= 0.16
                    if val >= 0.78:
                        col = pal_sun
                    elif val >= 0.57:
                        col = pal_light
                    elif val >= 0.37:
                        col = pal_mid
                    elif val >= 0.22:
                        col = pal_shade
                    else:
                        col = pal_dark
                    px[x, y] = col
        # Crisp 1px botanical dark-green outline (NEVER thick black!)
        img = apply_crisp_1px_outline(img, soft_green_out)
        out_p = FOLIAGE_DIR / fname
        img.save(out_p)
        print(f"[TREE] Generated high-density {out_p.name} ({pw}x{ph}, 1px soft botanical green outline)")

    # 1b. Generate fine high-density 112x84 layered Triassic Broadleaf canopies matching Cycad Palm pixel density!
    w, h = 112, 84
    layer_specs = [
        ("triassic_broadleaf_canopy_back.png",  101, -0.10, [
            (56, 44, 34, 24), (30, 50, 22, 18), (82, 50, 22, 18),
            (40, 30, 20, 16), (72, 30, 20, 16), (56, 22, 18, 14),
            (22, 58, 16, 13), (90, 58, 16, 13), (56, 62, 28, 14),
        ]),
        ("triassic_broadleaf_canopy_mid.png",   202, 0.02, [
            (56, 42, 30, 21), (33, 48, 20, 16), (79, 48, 20, 16),
            (44, 28, 18, 14), (68, 28, 18, 14), (56, 20, 15, 12),
            (28, 58, 15, 12), (84, 58, 15, 12), (56, 58, 24, 13),
        ]),
        ("triassic_broadleaf_canopy_front.png", 303, 0.14, [
            (56, 44, 24, 17), (38, 48, 16, 13), (74, 48, 16, 13),
            (48, 32, 15, 12), (66, 34, 15, 12), (56, 56, 20, 11),
        ]),
    ]
    bayer = ((0, 2), (3, 1))
    for fname, seed, bright_bias, lobes in layer_specs:
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        # Draw finely scalloped leafy sub-tufts matching Cycad frond texel detail!
        for y in range(4, h - 4):
            for x in range(4, w - 4):
                best_d = 999.0
                best_lobe = None
                for lx, ly, rx, ry in lobes:
                    dx = (x - lx) / float(rx)
                    dy = (y - ly) / float(ry)
                    ang = math.atan2(dy, dx)
                    # Fine leaf-cluster edge scalloping (higher frequency = fine Cycad-like foliage edge!)
                    scallop = 1.0 + 0.11 * math.sin(ang * 7.0 + seed * 0.3) + 0.06 * math.cos(ang * 13.0 + lx * 0.2)
                    d = math.hypot(dx, dy) / scallop
                    if d < best_d:
                        best_d = d
                        best_lobe = (lx, ly, rx, ry)
                if best_d <= 1.0:
                    lx, ly, rx, ry = best_lobe
                    # Top-left golden sunlight + subtle leaf-cluster interior dither
                    sun_v = (-(x - lx) / float(rx) * 0.34) + (-(y - ly) / float(ry) * 0.52)
                    # Global crown lighting from upper-left
                    global_v = (1.0 - (y / float(h))) * 0.55 + (1.0 - (x / float(w))) * 0.22
                    n = (h2(x, y, seed) / 255.0 - 0.5) * 0.18
                    # Tiny 2x2 leaf vein / dither stipple matching Cycad Palm crispness
                    dith = (bayer[y & 1][x & 1] - 1.5) * 0.08
                    val = global_v * 0.60 + (sun_v + 0.5) * 0.40 + bright_bias + n + dith
                    if best_d > 0.84 and (y > ly):
                        val -= 0.18
                    if val >= 0.78:
                        col = pal_sun
                    elif val >= 0.58:
                        col = pal_light
                    elif val >= 0.39:
                        col = pal_mid
                    elif val >= 0.24:
                        col = pal_shade
                    else:
                        col = pal_dark
                    px[x, y] = col
        # Strictly 1px crisp dark-green botanical outline (ZERO thick black outlines!)
        img = apply_crisp_1px_outline(img, soft_green_out)
        out_p = FOLIAGE_DIR / fname
        img.save(out_p)
        print(f"[TREE] Generated unified high-density {out_p.name} ({w}x{h})")


# ==============================================================================
# 2. Softened Kitchen Floor Tile (~24% softer grid-line & checkerboard contrast)
# ==============================================================================

def gen_soft_kitchen_tile() -> None:
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    # Warm cream & soft sandstone-terracotta tiles with gentle warm mortar (zero harsh dark grid!)
    cream = (224, 212, 192)
    terra = (211, 181, 154)
    grout = (193, 177, 155)
    for y in range(h):
        for x in range(w):
            tx, ty = x // 16, y // 16
            lx, ly = x % 16, y % 16
            if lx == 0 or ly == 0:
                r, g, b = grout
            else:
                base = cream if (tx + ty) % 2 == 0 else terra
                speck = 2 if ((x * 7 + y * 13) % 23 == 0) else (-2 if ((x * 5 + y * 11) % 29 == 0) else 0)
                if lx == 1 or ly == 1:
                    speck += 3
                r = max(0, min(255, base[0] + speck))
                g = max(0, min(255, base[1] + speck))
                b = max(0, min(255, base[2] + speck))
            img.putpixel((x, y), (r, g, b, 255))
    out_p = INT_DIR / "house_kitchen_tile.png"
    out_p.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_p)
    print(f"[ART] Regenerated softened {out_p.name} ({w}x{h})")


# ==============================================================================
# 3. Woven Linen / Fabric Standing Lamp Shade Texture (albedo + selective emissive)
# ==============================================================================

def gen_woven_lamp_shade() -> None:
    w, h = 32, 24
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 255))

    trim_dk = (112, 72, 42, 255)
    trim_hi = (178, 128, 66, 255)
    stitch  = (146, 102, 56, 255)

    linen_hi   = (252, 236, 194, 255)
    linen_mid  = (238, 210, 154, 255)
    linen_warm = (224, 186, 124, 255)
    linen_sh   = (204, 162, 104, 255)

    for y in range(h):
        for x in range(w):
            # Top & bottom stitched trim bands
            if y in (0, h - 1):
                albedo.putpixel((x, y), trim_dk)
                emissive.putpixel((x, y), (20, 14, 8, 255))
            elif y in (1, h - 2):
                albedo.putpixel((x, y), trim_hi if (x % 2 == 0) else stitch)
                emissive.putpixel((x, y), (55, 40, 20, 255))
            else:
                # Subtle vertical woven pleats every 4px + crosshatch linen weave
                pleat_pos = x % 4
                weave = ((x + y) % 2 == 0)
                # Warm inner bulb gradient: brightest in lower-middle (y=11..18), subtly shaded near top/bottom rims
                dist_bulb = abs((y - 14.0) / 9.5)
                if pleat_pos == 0:
                    col = linen_sh if dist_bulb > 0.55 else linen_warm
                    em_v = int(145 - dist_bulb * 55)
                elif pleat_pos == 2 and dist_bulb < 0.65:
                    col = linen_hi if weave else linen_mid
                    em_v = int(230 - dist_bulb * 60)
                else:
                    col = linen_mid if weave else linen_warm
                    em_v = int(195 - dist_bulb * 60)
                if y in (2, h - 3):
                    col = linen_sh
                    em_v = int(em_v * 0.62)
                albedo.putpixel((x, y), col)
                em_r = max(25, min(255, em_v))
                em_g = max(18, min(255, int(em_v * 0.82)))
                em_b = max(10, min(255, int(em_v * 0.44)))
                emissive.putpixel((x, y), (em_r, em_g, em_b, 255))

    albedo.save(INT_DIR / "house_lamp_shade_woven.png")
    emissive.save(INT_DIR / "house_lamp_shade_emissive.png")
    print(f"[ART] Generated house_lamp_shade_woven.png & house_lamp_shade_emissive.png ({w}x{h})")


# ==============================================================================
# 4. Distinct Indoor Potted Greenery Cutouts (Small Triassic Fern + Terracotta Wildflowers)
# ==============================================================================

def gen_indoor_potted_plants() -> None:
    # 4a. Small Arching Feathery Triassic Fern (48x48, lush cascading fronds, soft 1px dark-green outline)
    w, h = 48, 48
    fern = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fpx = fern.load()
    f_dark  = (32, 76, 38, 255)
    f_mid   = (58, 122, 54, 255)
    f_light = (98, 164, 72, 255)
    f_sun   = (142, 196, 92, 255)

    # 7 gracefully arching fern fronds radiating from center base (24, 42)
    fronds = [
        (-18, -10, 0.25, f_mid),
        (-15, -20, 0.40, f_light),
        (-7,  -28, 0.25, f_sun),
        (0,   -30, 0.10, f_light),
        (8,   -27, -0.25, f_sun),
        (16,  -19, -0.40, f_light),
        (19,  -9,  -0.25, f_mid),
    ]
    bx, by = 24.0, 41.0
    for dx_end, dy_end, curve, tip_col in fronds:
        steps = 28
        for s in range(steps + 1):
            t = s / float(steps)
            # Quadratic arch upward then drooping slightly at tip
            cx = bx + dx_end * t
            cy = by + dy_end * (1.0 - (1.0 - t) * (1.0 - t) * 0.45) - math.sin(t * math.pi) * 6.5
            ix, iy = int(round(cx)), int(round(cy))
            # Stem pixel
            if 2 <= ix < w - 2 and 2 <= iy < h - 2:
                fpx[ix, iy] = f_dark if t < 0.25 else f_mid
            # Tiny feathery leaflets perpendicular to frond
            if t > 0.14 and t < 0.96 and (s % 2 == 0):
                leaf_len = int(round((1.0 - abs(t - 0.52) * 1.45) * 4.2))
                for side in (-1, 1):
                    for ll in range(1, max(2, leaf_len + 1)):
                        lx = int(round(cx + side * ll * 0.85))
                        ly = int(round(cy - ll * 0.45 + (1 if side * dx_end > 0 else 0)))
                        if 2 <= lx < w - 2 and 2 <= ly < h - 2:
                            fpx[lx, ly] = tip_col if (ll >= leaf_len and t > 0.45) else (f_light if t > 0.4 else f_mid)
    # Dense leafy crown rosette at the pot base
    for y in range(36, 44):
        for x in range(17, 32):
            if math.hypot((x - 24) / 7.5, (y - 40) / 3.8) <= 1.0:
                fpx[x, y] = f_dark if y >= 41 else (f_mid if (x + y) % 2 == 0 else f_light)
    fern = apply_crisp_1px_outline(fern, (28, 58, 30))
    fern.save(INT_DIR / "house_plant_triassic_fern.png")
    print("[ART] Generated house_plant_triassic_fern.png (48x48)")

    # 4b. Terracotta Wildflower Cluster (48x48 — warm amber, coral-rose & ivory blossoms in lush foliage)
    wf = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    wpx = wf.load()
    leaf_dk = (38, 82, 46, 255)
    leaf_md = (68, 126, 66, 255)
    leaf_hi = (108, 166, 86, 255)
    pet_amber = (248, 194, 64, 255)
    pet_coral = (232, 92, 74, 255)
    pet_cream = (252, 242, 214, 255)
    pet_gold  = (255, 228, 120, 255)
    center_br = (128, 66, 32, 255)

    # Leafy rounded shrub cushion sitting cleanly above the pot rim
    shrub_lobes = [(24, 34, 13, 9), (16, 36, 8, 7), (32, 36, 8, 7), (24, 28, 10, 7)]
    for y in range(18, 44):
        for x in range(6, 42):
            for lx, ly, rx, ry in shrub_lobes:
                d = math.hypot((x - lx) / float(rx), (y - ly) / float(ry))
                if d <= 1.0:
                    n = h2(x, y, 77)
                    if y < ly - 1 or n > 190:
                        wpx[x, y] = leaf_hi
                    elif d > 0.78 or y > ly + 3:
                        wpx[x, y] = leaf_dk
                    else:
                        wpx[x, y] = leaf_md
                    break

    # Rising slender flower stems + crisp 5-petal wildflower clusters
    blooms = [
        (14, 22, pet_coral, pet_gold),
        (21, 16, pet_amber, center_br),
        (29, 18, pet_cream, pet_amber),
        (35, 24, pet_coral, pet_gold),
        (18, 29, pet_cream, pet_amber),
        (26, 26, pet_amber, center_br),
        (31, 31, pet_amber, center_br),
        (12, 31, pet_amber, center_br),
    ]
    for fx, fy, petal, core in blooms:
        # Connect stem gently down into leaf cushion
        for sy in range(fy + 2, min(40, fy + 11)):
            sx = fx + (1 if fx < 24 and sy > fy + 5 else (-1 if fx > 24 and sy > fy + 5 else 0))
            if wpx[sx, sy][3] == 0:
                wpx[sx, sy] = leaf_dk if sy % 2 == 0 else leaf_md
        # 5-pixel blossom cross + diagonal highlight
        for dx, dy in [(-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1), (-1, 0), (1, 0), (0, -1), (0, 1)]:
            nx, ny = fx + dx, fy + dy
            if 2 <= nx < w - 2 and 2 <= ny < h - 2:
                wpx[nx, ny] = petal
        wpx[fx, fy] = core
        if fx - 1 >= 2 and fy - 1 >= 2:
            wpx[fx - 1, fy - 1] = pet_gold if petal == pet_amber else petal

    wf = apply_crisp_1px_outline(wf, (34, 58, 34))
    wf.save(INT_DIR / "house_plant_wildflower.png")
    print("[ART] Generated house_plant_wildflower.png (48x48)")


def main() -> None:
    gen_unified_broadleaf_and_pine()
    gen_soft_kitchen_tile()
    gen_woven_lamp_shade()
    gen_indoor_potted_plants()
    print("[DONE] Player's House exterior & interior polish assets ready!")


if __name__ == "__main__":
    main()
