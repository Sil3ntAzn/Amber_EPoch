"""
Unify Route 1 & Overworld Foliage Art Style to match the Cycad Palm benchmark
(multi-shaded crisp dithering, warm golden-green sunlit highlights, soft 1px dark-green/bark
outlines — zero harsh thick black outlines, zero solid brown oval bases!).

Regenerates:
  1. Prehistoric Araucaria / Monkey-Puzzle Conifers:
     - assets/props/hd2d_foliage/triassic_pine_trunk.png (64x80)
     - assets/props/hd2d_foliage/triassic_pine_canopy_back.png (96x76)
     - assets/props/hd2d_foliage/triassic_pine_canopy_mid.png (96x76)
     - assets/props/hd2d_foliage/triassic_pine_canopy_front.png (96x76)
  2. Lush Prehistoric Broadleaf Canopy (matching Cycad pixel density & soft dark-green outline):
     - assets/props/hd2d_foliage/triassic_broadleaf_canopy_back.png (96x72)
     - assets/props/hd2d_foliage/triassic_broadleaf_canopy_mid.png (96x72)
     - assets/props/hd2d_foliage/triassic_broadleaf_canopy_front.png (96x72)
  3. All 7 Prehistoric Triassic Berry Cycads / Shrubs (64x64, matching Cycad fronds & soft outlines, NO brown ovals!):
     - assets/props/berry_trees/berry_tree_*.png
  4. Seamless High-Res Organic Multi-Tone Meadow Ground Tile (128x128 — zero repeating 3-blade dashes!):
     - assets/tiles/bw2/lush_grass_hd2d.png
  5. Layered Ground Scatter & Winding Packed-Dirt Foot-Trail Decals:
     - assets/props/meadow_scatter/meadow_ferns_a.png
     - assets/props/meadow_scatter/meadow_ferns_b.png
     - assets/props/meadow_scatter/meadow_wildflowers_a.png
     - assets/props/meadow_scatter/meadow_wildflowers_b.png
     - assets/props/meadow_scatter/meadow_pebbles_twigs.png
     - assets/props/meadow_scatter/meadow_dirt_trail_patch.png
"""
import math
import os
import random
from PIL import Image, ImageDraw

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets"
FOLIAGE_DIR = os.path.join(ROOT, "props", "hd2d_foliage")
BERRY_DIR = os.path.join(ROOT, "props", "berry_trees")
HONEY_DIR = os.path.join(ROOT, "props", "honey_trees")
os.makedirs(HONEY_DIR, exist_ok=True)
SCATTER_DIR = os.path.join(ROOT, "props", "meadow_scatter")
TILES_DIR = os.path.join(ROOT, "tiles", "bw2")
for d in (FOLIAGE_DIR, BERRY_DIR, SCATTER_DIR, TILES_DIR):
    os.makedirs(d, exist_ok=True)


def h2(x: int, y: int, seed: int = 0) -> int:
    v = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v ^ (v >> 16)) & 0xFF


def soft_outline(img: Image.Image, outline_rgb=(20, 42, 22)) -> Image.Image:
    """Apply crisp 1px dark-tinted botanical outline (NEVER thick harsh black!)."""
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                hit = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        hit = True
                        break
                if hit:
                    dst[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)
    return out


# Cycad Palm Benchmark Botanical Palette (rich olive-emerald to sunlit yellow-green!)
PAL_DARK   = (24, 56, 26, 255)
PAL_SHADE  = (38, 82, 34, 255)
PAL_MID    = (64, 118, 44, 255)
PAL_LIGHT  = (104, 156, 56, 255)
PAL_SUN    = (148, 190, 74, 255)
PAL_OUT    = (18, 40, 20)

BARK_OUT   = (42, 26, 16)
BARK_DARK  = (78, 46, 26, 255)
BARK_MID   = (114, 70, 38, 255)
BARK_LIGHT = (146, 94, 52, 255)
BARK_HI    = (172, 118, 68, 255)


def make_araucaria_trunk():
    """64x80 prehistoric Araucaria / Monkey-Puzzle scaled bark trunk with flared moss-tufted roots."""
    w, h = 64, 80
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w // 2
    for y in range(10, 76):
        t = (y - 10) / 65.0
        # Flared ancient buttress roots at bottom, slender scaly column up top
        half_w = 5.2 + t * 3.8 + (max(0.0, (t - 0.72) / 0.28) ** 1.7) * 7.5
        for x in range(w):
            dx = x - cx
            if abs(dx) <= half_w:
                # Bark scale rings matching Cycad trunk texture richness!
                nx = dx / max(1.0, half_w)
                scale_band = ((y // 4) + (x // 5)) % 2
                n = h2(x, y, 17)
                if nx < -0.35:
                    col = BARK_HI if (scale_band == 0 and n > 95) else BARK_LIGHT
                elif nx < 0.25:
                    col = BARK_LIGHT if (scale_band == 0 and n > 140) else BARK_MID
                else:
                    col = BARK_DARK if (nx > 0.52 or n < 120) else BARK_MID
                if y % 5 == 0 and n < 165:
                    col = BARK_DARK
                # Soft mossy green root tufts blending into grass at base (y=68..75)
                if y >= 69 and (abs(dx) > half_w * 0.45 or n > 145):
                    col = PAL_MID if (n % 2 == 0) else PAL_SHADE
                px[x, y] = col
    img = soft_outline(img, BARK_OUT)
    img.save(os.path.join(FOLIAGE_DIR, "triassic_pine_trunk.png"))


def draw_araucaria_bough(px, w, h, x0, y0, x1, y1, thickness, seed, brightness=0.0):
    """Draw a sweeping spiky prehistoric Araucaria / Monkey-Puzzle branch with dithered needle tufts."""
    steps = max(12, int(math.hypot(x1 - x0, y1 - y0) * 1.6))
    for i in range(steps + 1):
        u = i / float(steps)
        # Subtle upward scoop at branch tips (iconic Monkey-Puzzle conifer curve!)
        bx = x0 + (x1 - x0) * u
        by = y0 + (y1 - y0) * u - math.sin(u * math.pi) * 2.2 - (u * u) * 3.2
        rad = thickness * (1.0 - 0.42 * u)
        for dy in range(-int(rad) - 3, int(rad) + 3):
            for dx in range(-int(rad) - 2, int(rad) + 3):
                ix, iy = int(round(bx + dx)), int(round(by + dy))
                if ix < 2 or ix >= w - 2 or iy < 2 or iy >= h - 2:
                    continue
                # Spiky upward-pointing scale-needle silhouette!
                spike = 1.6 if ((ix + seed) % 3 == 0 and dy < 0) else 0.0
                dist = math.hypot(dx * 0.85, (dy + 0.4) * 1.08)
                if dist <= rad + spike:
                    n = h2(ix, iy, seed + 5)
                    # Ordered checkerboard dither matching Cycad Palm needle crispness!
                    checker = 0.14 if ((ix + iy) % 2 == 0) else -0.14
                    shade_val = -dy / max(1.5, rad) + (0.28 - u * 0.15) + brightness + checker + (n / 255.0 - 0.5) * 0.25
                    if shade_val > 0.72:
                        col = PAL_SUN
                    elif shade_val > 0.30:
                        col = PAL_LIGHT
                    elif shade_val > -0.18:
                        col = PAL_MID
                    elif shade_val > -0.62:
                        col = PAL_SHADE
                    else:
                        col = PAL_DARK
                    px[ix, iy] = col


def make_araucaria_canopies():
    """Generate 3 depth-staggered 96x76 Araucaria/Monkey-Puzzle conifer canopy layers."""
    specs = [
        ("triassic_pine_canopy_back.png", 101, -0.16, 1.06),
        ("triassic_pine_canopy_mid.png",  202,  0.02, 0.98),
        ("triassic_pine_canopy_front.png", 303, 0.16, 0.88),
    ]
    for fname, seed, bright, span_s in specs:
        w, h = 96, 76
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        cx = w // 2
        # 4 organic terraced horizontal Araucaria whorls (sweeping upturned umbrella boughs — NOT a flat triangle!)
        tiers = [
            (60, int(38 * span_s), 5.6),
            (46, int(33 * span_s), 5.2),
            (32, int(25 * span_s), 4.8),
            (19, int(16 * span_s), 4.4),
        ]
        for ti, (ty, span, thick) in enumerate(tiers):
            # Central woody whorl hub
            draw_araucaria_bough(px, w, h, cx - span * 0.28, ty, cx + span * 0.28, ty, thick * 0.95, seed + ti * 13, bright)
            # Left & right sweeping upturned boughs
            draw_araucaria_bough(px, w, h, cx - 2, ty + 1, cx - span, ty - 2, thick, seed + ti * 29 + 3, bright + 0.04)
            draw_araucaria_bough(px, w, h, cx + 2, ty + 1, cx + span, ty - 2, thick, seed + ti * 31 + 7, bright - 0.04)
            # Mid-layer angled sub-boughs for lush 3D volume
            draw_araucaria_bough(px, w, h, cx, ty - 2, cx - int(span * 0.58), ty - 6, thick * 0.85, seed + ti * 41, bright + 0.10)
            draw_araucaria_bough(px, w, h, cx, ty - 2, cx + int(span * 0.58), ty - 6, thick * 0.85, seed + ti * 43, bright + 0.06)
        # Crown dome cluster
        draw_araucaria_bough(px, w, h, cx - 9, 12, cx + 9, 12, 5.0, seed + 99, bright + 0.22)
        draw_araucaria_bough(px, w, h, cx, 13, cx, 6, 4.4, seed + 109, bright + 0.26)
        img = soft_outline(img, PAL_OUT)
        img.save(os.path.join(FOLIAGE_DIR, fname))


def make_broadleaf_canopies():
    """Upgrade all 3 96x72 Triassic Broadleaf canopy layers to Cycad-benchmark leaf dithering & soft 1px outline."""
    specs = [
        ("triassic_broadleaf_canopy_back.png", 401, -0.15, 1.05),
        ("triassic_broadleaf_canopy_mid.png",  502,  0.02, 0.98),
        ("triassic_broadleaf_canopy_front.png", 603, 0.16, 0.88),
    ]
    for fname, seed, bright, sc in specs:
        w, h = 96, 72
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        cx, cy = w // 2, 42
        # Lush overlapping frond-leaf bough puffs (organic multi-lobed prehistoric canopy!)
        lobes = [
            (-26 * sc, 10 * sc, 14 * sc, -0.05),
            ( 26 * sc, 10 * sc, 14 * sc, -0.10),
            (-16 * sc, 14 * sc, 15 * sc, -0.14),
            ( 16 * sc, 14 * sc, 15 * sc, -0.16),
            (  0 * sc, 15 * sc, 16 * sc, -0.10),
            (-24 * sc, -2 * sc, 15 * sc,  0.06),
            ( 24 * sc, -2 * sc, 15 * sc,  0.00),
            (-11 * sc, -12 * sc, 16 * sc, 0.14),
            ( 12 * sc, -11 * sc, 15 * sc, 0.08),
            (  0 * sc, -18 * sc, 15 * sc, 0.22),
            (  0 * sc,   1 * sc, 16 * sc, 0.04),
        ]
        for li, (ox, oy, rad, lb) in enumerate(lobes):
            lx, ly = cx + ox, cy + oy
            for dy in range(-int(rad) - 3, int(rad) + 3):
                for dx in range(-int(rad) - 3, int(rad) + 3):
                    ix, iy = int(round(lx + dx)), int(round(ly + dy))
                    if ix < 2 or ix >= w - 2 or iy < 2 or iy >= h - 2:
                        continue
                    ang = math.atan2(dy, dx)
                    serration = math.sin(ang * 9.0 + li) * 1.45
                    d = math.hypot(dx * 0.92, dy * 1.06)
                    if d <= rad + serration:
                        n = h2(ix, iy, seed + li * 7)
                        # Individual leaf-cluster dithering + sunlit top-left illumination!
                        leaf_rib = 0.16 if ((ix + iy * 2) % 4 == 0) else (-0.10 if ((ix * 2 - iy) % 5 == 0) else 0.0)
                        s = (-dy / max(2.0, rad)) * 0.65 + (-dx / max(2.0, rad)) * 0.25 + bright + lb + leaf_rib + (n / 255.0 - 0.5) * 0.26
                        if s > 0.64:
                            col = PAL_SUN
                        elif s > 0.26:
                            col = PAL_LIGHT
                        elif s > -0.16:
                            col = PAL_MID
                        elif s > -0.54:
                            col = PAL_SHADE
                        else:
                            col = PAL_DARK
                        px[ix, iy] = col
        img = soft_outline(img, PAL_OUT)
        img.save(os.path.join(FOLIAGE_DIR, fname))


def make_prehistoric_berry_cycads():
    """
    Replace ALL 7 tiny cartoonish berry trees with lush 64x64 Prehistoric Triassic Berry Cycads/Shrubs
    matching the Cycad Palm benchmark (pinnate dithered fern fronds, warm bark base with grass tufts,
    ZERO sharp solid brown dirt ovals, and richly shaded dangling berries!).
    """
    berries = {
        "berry_tree_oran_sap_berry.png":    ((44, 118, 214), (112, 186, 252), (24, 58, 122)),
        "berry_tree_amber_sitrus_berry.png":((232, 162, 34), (255, 224, 112), (128, 72, 16)),
        "berry_tree_cinder_pecha_berry.png":((218, 86, 118), (252, 164, 184), (118, 34, 56)),
        "berry_tree_frost_cheri_berry.png": ((212, 58, 48),  (252, 134, 114), (112, 24, 22)),
        "berry_tree_lum_amber_berry.png":   ((88, 188, 124), (178, 242, 184), (36, 94, 56)),
        "berry_tree_swift_salac_berry.png": ((76, 174, 166), (168, 240, 224), (28, 84, 82)),
        "berry_tree_harvested.png":         None,
    }
    for fname, b_cols in berries.items():
        w, h = 64, 64
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        cx = 32
        # 1. Grounded woody cycad stem with soft green grass tufts at root base (NO sharp solid brown oval!)
        for y in range(36, 61):
            t = (y - 36) / 24.0
            hw = 4.2 + t * 2.8
            for x in range(cx - 10, cx + 11):
                dx = x - cx
                if abs(dx) <= hw:
                    band = ((y // 3) + (x // 4)) % 2
                    col = BARK_LIGHT if (dx < -1 and band == 0) else (BARK_DARK if dx > 2 else BARK_MID)
                    if y % 4 == 0:
                        col = BARK_DARK
                    px[x, y] = col
        # Small grassy root tufts hugging trunk base (soft blend into meadow!)
        for tx_o, ty_o, th in ((-8, 60, 6), (-5, 61, 8), (5, 61, 8), (8, 60, 6), (0, 61, 5)):
            for k in range(th):
                gx = cx + tx_o + (1 if (tx_o > 0 and k > 3) else (-1 if (tx_o < 0 and k > 3) else 0))
                gy = ty_o - k
                if 0 <= gx < w and 0 <= gy < h:
                    px[gx, gy] = PAL_LIGHT if k >= th - 2 else (PAL_MID if k >= 2 else PAL_SHADE)

        # 2. Lush arching Cycad-style pinnate fern fronds forming a dense domed prehistoric shrub crown!
        frond_angles = [-142, -118, -94, -68, -42, -18, 0, 18, 42, 68, 94, 118, 142]
        for fi, deg in enumerate(frond_angles):
            rad_a = math.radians(deg)
            length = 22.0 if abs(deg) > 65 else (23.0 if abs(deg) <= 22 else 25.0)
            is_front = (fi % 2 == 1)
            for s in range(2, int(length * 2)):
                u = s / (length * 2.0)
                fx = cx + math.sin(rad_a) * (u * length)
                # Arch smoothly upward into a rounded dome & droop gently at tips like our Cycad Palm!
                fy = 36.0 - math.cos(rad_a) * (u * length * 0.96) + (u * u) * 5.8
                # Pinnae width tapers nicely at base and tip
                pw = math.sin(u * math.pi) * 5.0 + 1.1
                # Central sunlit yellow-green frond midrib
                ix0, iy0 = int(round(fx)), int(round(fy))
                if 2 <= ix0 < w - 2 and 2 <= iy0 < h - 2:
                    px[ix0, iy0] = PAL_SUN if (u < 0.78 and is_front) else PAL_LIGHT
                # Pinnate side leaflets along perpendicular
                nx, ny = math.cos(rad_a), math.sin(rad_a)
                for side in (-1.0, 1.0):
                    for k in range(1, int(pw) + 1):
                        lx = int(round(fx + nx * side * k))
                        ly = int(round(fy + ny * side * k + (0.6 if k > 2 else 0.0)))
                        if 2 <= lx < w - 2 and 2 <= ly < h - 2:
                            if (s % 2 == 0) or k <= 2:
                                n = h2(lx, ly, fi * 13 + k)
                                if ly < 24 and is_front and k <= 2:
                                    col = PAL_LIGHT if n > 90 else PAL_MID
                                elif ly < 35:
                                    col = PAL_MID if (is_front or n > 110) else PAL_SHADE
                                else:
                                    col = PAL_SHADE if n > 85 else PAL_DARK
                                px[lx, ly] = col

        # 3. Soft botanical dark-green outline on foliage BEFORE placing ripe glowing berries!
        img = soft_outline(img, PAL_OUT)
        px = img.load()

        # 4. Richly shaded hanging prehistoric berry clusters nested inside the lush fronds!
        if b_cols is not None:
            b_mid, b_hi, b_dk = b_cols
            clusters = [(21, 29), (32, 24), (43, 29), (25, 38), (39, 38), (32, 34)]
            for bx, by in clusters:
                # Tiny dark-green stem & berry shadow under fruit
                for dy in range(-3, 4):
                    for dx in range(-3, 4):
                        ix, iy = bx + dx, by + dy
                        r = math.hypot(dx, dy)
                        if r <= 3.15:
                            if r > 2.35:
                                px[ix, iy] = (b_dk[0], b_dk[1], b_dk[2], 255)
                            elif dx <= -1 and dy <= -1:
                                px[ix, iy] = (b_hi[0], b_hi[1], b_hi[2], 255)
                            elif dx >= 1 and dy >= 1:
                                px[ix, iy] = (b_dk[0], b_dk[1], b_dk[2], 255)
                            else:
                                px[ix, iy] = (b_mid[0], b_mid[1], b_mid[2], 255)
                # Tiny specular pinpoint + green calyx leaf at top of berry
                px[bx - 1, by - 1] = (252, 248, 232, 255)
                px[bx, by - 3] = PAL_LIGHT

        img.save(os.path.join(BERRY_DIR, fname))


def make_organic_meadow_tile():
    """
    Replace the repeating 3-blade crown dash grass tile (`lush_grass_hd2d.png`) with a rich,
    seamless 128x128 organic pixel-art meadow tile (soft sunlit & mossy grass pockets, fine
    blade grain, tiny subtle clover specks — ZERO repeating dash-grid!).
    """
    w, h = 128, 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            # Seamless periodic multi-octave organic meadow variation!
            ax = (x / float(w)) * math.tau
            ay = (y / float(h)) * math.tau
            macro = (
                math.sin(ax) * math.cos(ay) * 0.42
                + math.sin(ax * 2.0 + ay + 0.8) * 0.28
                + math.cos(ax * 3.0 - ay * 2.0 + 1.4) * 0.18
            )
            n = (h2(x, y, 77) / 255.0) - 0.5
            blade = 0.08 if ((x + (y // 2)) % 3 == 0 and h2(x, y, 19) > 150) else 0.0
            v = macro + n * 0.28 + blade
            if v > 0.34:
                col = (118, 152, 74, 255)   # warm sunlit meadow patch
            elif v > 0.08:
                col = (102, 138, 66, 255)   # rich warm olive-emerald
            elif v > -0.18:
                col = (88, 124, 58, 255)    # grounded mid meadow
            elif v > -0.40:
                col = (76, 110, 52, 255)    # deeper mossy pocket
            else:
                col = (66, 98, 46, 255)     # shaded moss undertone
            px[x, y] = col

    # Sprinkle a handful of tiny non-repeating soft grass-blade hints & clover specks
    rng = random.Random(202612)
    for _ in range(38):
        gx, gy = rng.randint(2, w - 3), rng.randint(2, h - 3)
        px[gx, gy] = (128, 162, 82, 255)
        px[gx, gy + 1] = (72, 106, 48, 255)
        if rng.random() < 0.45:
            px[gx + 1, gy] = (112, 148, 72, 255)
    for _ in range(9):
        fx, fy = rng.randint(3, w - 4), rng.randint(3, h - 4)
        px[fx, fy] = (232, 224, 154, 255) if rng.random() < 0.6 else (238, 238, 224, 255)
        px[fx, fy + 1] = (74, 110, 50, 255)

    img.save(os.path.join(TILES_DIR, "lush_grass_hd2d.png"))


def make_meadow_scatter_props():
    """Generate crisp non-colliding micro-detail meadow scatter & dithered dirt foot-trail decals."""
    # 1. Prehistoric small ground fern cluster A & B (32x24)
    for idx, fname in ((0, "meadow_ferns_a.png"), (1, "meadow_ferns_b.png")):
        w, h = 32, 24
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        cx, cy = 16, 21
        angs = [-68, -32, 4, 38, 72] if idx == 0 else [-74, -40, -8, 28, 62]
        for ai, deg in enumerate(angs):
            ra = math.radians(deg)
            flen = 12.5 + (ai % 2) * 3.0
            for s in range(1, int(flen * 2)):
                u = s / (flen * 2.0)
                fx = cx + math.sin(ra) * u * flen
                fy = cy - math.cos(ra) * u * flen * 0.85 + (u * u) * 3.2
                ix, iy = int(round(fx)), int(round(fy))
                if 1 <= ix < w - 1 and 1 <= iy < h - 1:
                    px[ix, iy] = PAL_SUN if u > 0.55 else PAL_LIGHT
                    if s % 2 == 0 and u > 0.18:
                        for ox in (-1, 1):
                            if 1 <= ix + ox < w - 1:
                                px[ix + ox, iy] = PAL_MID if u > 0.4 else PAL_SHADE
        img = soft_outline(img, PAL_OUT)
        img.save(os.path.join(SCATTER_DIR, fname))

    # 2. Tiny yellow/white wildflowers & clover tufts A & B (28x20)
    for idx, fname in ((0, "meadow_wildflowers_a.png"), (1, "meadow_wildflowers_b.png")):
        w, h = 28, 20
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        stems = [(7, 17, 6, True), (13, 18, 9, False), (20, 17, 7, True), (16, 18, 5, False)] if idx == 0 else [
            (6, 17, 7, False), (12, 18, 8, True), (18, 17, 10, False), (22, 18, 6, True)
        ]
        for sx, sy, sh, is_yellow in stems:
            for k in range(sh):
                px[sx, sy - k] = PAL_MID if k > 2 else PAL_SHADE
                if k == 2:
                    px[max(1, sx - 1), sy - k] = PAL_LIGHT
                    px[min(w - 2, sx + 1), sy - k] = PAL_MID
            by = sy - sh
            petal = (248, 214, 88, 255) if is_yellow else (246, 244, 232, 255)
            core = (224, 134, 42, 255) if is_yellow else (242, 204, 78, 255)
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                if 1 <= sx + dx < w - 1 and 1 <= by + dy < h - 1:
                    px[sx + dx, by + dy] = petal
            px[sx, by] = core
        img = soft_outline(img, PAL_OUT)
        img.save(os.path.join(SCATTER_DIR, fname))

    # 3. Flat weathered basalt pebbles & fallen twigs horizontal decal (32x32)
    w, h = 32, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Fallen warm bark twigs
    d.line([(5, 11), (15, 16)], fill=(104, 68, 38, 240), width=2)
    d.line([(12, 14), (17, 11)], fill=(132, 88, 50, 230), width=1)
    d.line([(19, 23), (27, 19)], fill=(96, 62, 34, 235), width=2)
    # Flat mossy basalt pebbles
    for cx, cy, rx, ry, col in (
        (9, 22, 4, 3, (124, 118, 104, 240)),
        (22, 11, 3, 2, (136, 128, 112, 240)),
        (16, 26, 2, 2, (108, 104, 94, 230)),
        (25, 25, 3, 2, (118, 112, 98, 235)),
    ):
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col, outline=(66, 62, 54, 240))
        d.point((cx - 1, cy - 1), fill=(168, 162, 146, 245))
    img.save(os.path.join(SCATTER_DIR, "meadow_pebbles_twigs.png"))

    # 4. Soft dithered packed-dirt foot-trail decal (48x48 — blends seamlessly into meadow grass!)
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            dx = (x - 23.5) / 21.5
            dy = (y - 23.5) / 21.5
            ang = math.atan2(dy, dx)
            r = math.hypot(dx, dy) + 0.08 * math.sin(ang * 4.0 + 0.5) + 0.05 * math.cos(ang * 7.0)
            if r > 0.98:
                continue
            n = h2(x, y, 313)
            # Soft dithered alpha edge instead of a hard oval!
            if r > 0.62:
                edge_p = (0.98 - r) / 0.36
                if (n / 255.0) > edge_p:
                    continue
            if r > 0.72 and n > 140:
                # Grass-blended sandy edge pixels
                px[x, y] = (122, 124, 72, 235)
            else:
                if n > 210:
                    px[x, y] = (176, 148, 106, 245)  # sunlit sandy grain
                elif n > 125:
                    px[x, y] = (152, 124, 86, 245)   # warm packed loam
                elif n > 55:
                    px[x, y] = (134, 108, 74, 245)   # mid earth
                else:
                    px[x, y] = (114, 90, 62, 245)    # tiny pebble speck
    img.save(os.path.join(SCATTER_DIR, "meadow_dirt_trail_patch.png"))


def make_prehistoric_honey_trees():
    """
    Replace the old procedural flat triangular pine Honey Tree with lush, Cycad/Araucaria-benchmark
    64x84 Golden-Bark Amber-Honey Prehistoric Trees (honey_tree_dry.png, honey_tree_slathered.png,
    honey_tree_spiced.png) — layered golden-tipped boughs, warm amber bark, grass-blended roots,
    and soft 1px dark-green/bark outline!
    """
    gold_sun = (242, 206, 84, 255)
    gold_hi = (212, 178, 66, 255)
    gold_mid = (168, 146, 56, 255)
    abark_hi = (224, 168, 72, 255)
    abark_mid = (182, 124, 46, 255)
    abark_dk = (126, 78, 28, 255)
    abark_sh = (82, 48, 18, 255)

    variants = [
        ("honey_tree_dry.png", 0, False),
        ("honey_tree_slathered.png", 1, False),
        ("honey_tree_spiced.png", 1, True),
    ]
    for fname, state, is_spiced in variants:
        w, h = 64, 84
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()

        # 1. Warm golden-amber scaly prehistoric trunk with flared roots (y = 44..79)
        for y in range(44, 79):
            t = (y - 44) / 34.0
            hw = 5.0 + (t * t) * 5.2
            cx = 32.0 + math.sin(y * 0.14) * 0.6
            for x in range(int(cx - hw - 1), int(cx + hw + 2)):
                if not (2 <= x < w - 2):
                    continue
                d = (x - cx) / max(1.0, hw)
                if abs(d) > 1.0:
                    continue
                scale_v = ((x // 3) + (y // 3)) % 2
                n = h2(x, y, 509)
                if d < -0.52:
                    col = abark_sh if n < 130 else abark_dk
                elif d < 0.08:
                    col = abark_dk if scale_v == 0 else abark_mid
                elif d < 0.56:
                    col = abark_mid if scale_v == 0 else abark_hi
                else:
                    col = abark_hi if n > 90 else abark_mid
                px[x, y] = col

        # Warm amber sap veins glinting naturally in bark crevices
        for sx, sy in ((30, 56), (34, 60), (31, 66), (35, 70)):
            px[sx, sy] = (248, 206, 98, 255)
            px[sx, sy + 1] = (224, 158, 48, 255)

        # 2. Lush sweeping prehistoric Ginkgo-Araucaria layered canopy (golden-olive & emerald!)
        # (y_center, x_half_span, num_clusters, tier_brightness)
        tiers = [
            (50, 23, 7, 0.78),
            (41, 21, 7, 0.90),
            (31, 18, 6, 1.00),
            (21, 14, 5, 1.08),
            (12, 9,  4, 1.15),
        ]
        for ti, (cy, span, n_cl, bright) in enumerate(tiers):
            for ci in range(n_cl):
                u = (ci / max(1, n_cl - 1)) * 2.0 - 1.0
                bx = 32.0 + u * span
                # Subtle upturned bough tips matching Araucaria conifer silhouette!
                by = cy + (1.0 - abs(u)) * 3.5 - abs(u) * 1.8
                rx = 7.4 - abs(u) * 1.2 + (0.6 if ti < 2 else 0.0)
                ry = 4.9 - abs(u) * 0.5
                for y in range(int(by - ry - 2), int(by + ry + 3)):
                    for x in range(int(bx - rx - 2), int(bx + rx + 3)):
                        if not (2 <= x < w - 2 and 2 <= y < 60):
                            continue
                        dx = (x - bx) / max(1.0, rx)
                        dy = (y - by) / max(1.0, ry)
                        ang = math.atan2(dy, dx)
                        r = math.hypot(dx, dy) + 0.14 * math.sin(ang * 5.0 + ci * 1.7)
                        if r > 0.98:
                            continue
                        n = h2(x, y, 610 + ti * 23 + ci)
                        sun_bias = (-dy * 0.60) + (dx * 0.25) + (bright - 0.92) * 0.95 + ((n / 255.0) - 0.5) * 0.40
                        # Warm golden-amber sunlit needle tips blended with lush emerald shadows!
                        if sun_bias > 0.54:
                            col = gold_sun if n > 110 else PAL_SUN
                        elif sun_bias > 0.24:
                            col = gold_hi if (n > 145 or ti >= 3) else PAL_LIGHT
                        elif sun_bias > -0.08:
                            col = gold_mid if n > 190 else PAL_MID
                        elif sun_bias > -0.36:
                            col = PAL_SHADE
                        else:
                            col = PAL_DARK
                        px[x, y] = col

        # 3. Slathered / Spiced glistening dripping amber honey coat on trunk!
        if state >= 1:
            h_hi = (255, 212, 110, 255) if is_spiced else (255, 246, 162, 255)
            h_mid = (242, 118, 42, 255) if is_spiced else (252, 194, 48, 255)
            h_dk = (182, 64, 24, 255) if is_spiced else (206, 132, 24, 255)
            for x in range(27, 38):
                drip_end = 71 if x in (29, 34) else (69 if x in (31, 35) else 66)
                for y in range(56, drip_end + 1):
                    if y == drip_end or x in (27, 37):
                        px[x, y] = h_dk
                    elif x in (30, 33, 34) or y <= 58:
                        px[x, y] = h_hi
                    else:
                        px[x, y] = h_mid
            # Glossy hanging sap droplets
            for dx, dy in ((29, 72), (29, 73), (34, 72), (34, 73), (34, 74)):
                px[dx, dy] = h_hi if dy == 72 else h_mid

        # 4. Soft grass tufts hugging the flared golden roots (zero harsh dark base!)
        for tx, ty, th in ((21, 78, 5), (24, 79, 6), (27, 79, 5), (36, 79, 6), (39, 78, 5), (42, 78, 4)):
            for k in range(th):
                px[tx, ty - k] = PAL_LIGHT if k >= th - 2 else PAL_MID
                if tx + 1 < w - 2 and k < th - 1:
                    px[tx + 1, ty - k] = PAL_SHADE

        img = soft_outline(img, PAL_OUT)
        img.save(os.path.join(HONEY_DIR, fname))


if __name__ == "__main__":
    make_araucaria_trunk()
    make_araucaria_canopies()
    make_broadleaf_canopies()
    make_prehistoric_berry_cycads()
    make_prehistoric_honey_trees()
    make_organic_meadow_tile()
    make_meadow_scatter_props()
    print("[GEN ROUTE 1 FOLIAGE POLISH] Generated unified Araucaria conifers, broadleaf canopies, 7 Berry Cycads, 3 Amber-Honey Trees, organic meadow tile & 6 scatter decals!")
