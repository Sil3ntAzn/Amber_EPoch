#!/usr/bin/env python3
"""
Generate high-definition, dark-outlined 16-bit/32-bit Gen 5 HD-2D seamless pixel textures,
fossil specimen silhouettes, and grounded shadow decals for Amber Epoch.

All textures are constructed on exact integer pixel grids with crisp dark outlines,
rich pixel-art shading/dithering, and seamless edge wrapping (no blurry interpolation).
"""

import math
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TILES_DIR = os.path.join(ROOT, "assets", "tiles", "bw2")
PROPS_DIR = os.path.join(ROOT, "assets", "props")
os.makedirs(TILES_DIR, exist_ok=True)
os.makedirs(PROPS_DIR, exist_ok=True)


def clamp(v: int, lo: int = 0, hi: int = 255) -> int:
    return max(lo, min(hi, int(v)))


def shade(col, delta):
    return (clamp(col[0] + delta), clamp(col[1] + delta), clamp(col[2] + delta), col[3] if len(col) > 3 else 255)


def make_mossy_cobble_hd2d(path: str) -> None:
    """64x64 seamless cracked mossy cobblestone / basalt flagstone path with dark pixel outlines."""
    W = H = 64
    rng = random.Random(4201)
    img = Image.new("RGBA", (W, H), (24, 28, 34, 255))
    px = img.load()

    # Subtle warm earth mortar base with pixel noise
    for y in range(H):
        for x in range(W):
            n = rng.randint(-5, 5)
            px[x, y] = (36 + n, 38 + n, 42 + n, 255)

    # Organic staggered flagstone layout wrapping cleanly modulo 64
    rows = [
        (0, 16, [(0, 20), (21, 38), (39, 63)]),
        (16, 32, [(0, 14), (15, 34), (35, 50), (51, 63)]),
        (32, 48, [(0, 24), (25, 44), (45, 63)]),
        (48, 64, [(0, 17), (18, 36), (37, 54), (55, 63)]),
    ]
    stone_palettes = [
        (114, 110, 104),
        (102, 100, 98),
        (124, 118, 108),
        (96, 98, 104),
        (118, 112, 102),
    ]

    for r_idx, (y0, y1, spans) in enumerate(rows):
        for s_idx, (x0, x1) in enumerate(spans):
            base = stone_palettes[(r_idx * 3 + s_idx * 2) % len(stone_palettes)]
            # Rounded cobblestone footprint inside cell
            for y in range(y0 + 1, y1 - 1):
                for x in range(x0 + 1, x1):
                    # Chamfer 1px corners so stones feel organic, not boxy
                    is_corner = (x in (x0 + 1, x1 - 1)) and (y in (y0 + 1, y1 - 2))
                    if is_corner:
                        continue
                    is_outline = (
                        x == x0 + 1
                        or x == x1 - 1
                        or y == y0 + 1
                        or y == y1 - 2
                    )
                    if is_outline:
                        px[x % W, y % H] = (24, 26, 32, 255)
                        continue
                    # Top-left bright bevel, bottom-right shaded lip
                    d = 0
                    if y == y0 + 2 or x == x0 + 2:
                        d += 24
                    elif y == y1 - 3 or x == x1 - 2:
                        d -= 22
                    # Subtle stone grain speckle
                    n = rng.randint(-7, 7)
                    px[x % W, y % H] = (clamp(base[0] + d + n), clamp(base[1] + d + n), clamp(base[2] + d + n), 255)

            # Organic jagged crack on select stones (varied directions so tile never looks repetitive)
            if (r_idx * 5 + s_idx * 3) % 3 == 0 and (x1 - x0) > 12:
                cx = x0 + 4 + rng.randint(1, max(2, (x1 - x0) - 9))
                cy = y0 + 4 + rng.randint(0, 5)
                dx_dir = 1 if (r_idx % 2 == 0) else -1
                for step in range(5):
                    px[(cx + step * dx_dir) % W, (cy + (step // 2)) % H] = (38, 40, 46, 255)
                    if step == 2:
                        px[(cx + step * dx_dir) % W, (cy + (step // 2) + 1) % H] = (46, 48, 54, 255)

    # Organic creeping moss patches hugging stone mortar seams (varied irregular shapes)
    moss_seams = [(20, 15, 4, 2), (39, 16, 3, 2), (14, 31, 5, 2), (51, 32, 3, 3), (24, 47, 4, 2), (45, 48, 5, 2), (17, 63, 4, 2)]
    for mx, my, mw, mh in moss_seams:
        for dy in range(-mh, mh + 1):
            for dx in range(-mw, mw + 1):
                if (dx * dx) / float(mw * mw + 0.5) + (dy * dy) / float(mh * mh + 0.5) <= 1.0 and rng.random() < 0.72:
                    dist_edge = max(abs(dx) / float(mw), abs(dy) / float(mh))
                    col = (26, 74, 34, 255) if dist_edge > 0.7 else ((54, 134, 48, 255) if dist_edge > 0.35 else (88, 174, 62, 255))
                    px[(mx + dx) % W, (my + dy) % H] = col

    img.save(path)


def make_ancient_basalt_arena(path: str) -> None:
    """64x64 seamless cracked dark volcanic basalt arena flagstones with dark outlines & mineral flecks."""
    W = H = 64
    rng = random.Random(7702)
    img = Image.new("RGBA", (W, H), (22, 24, 30, 255))
    px = img.load()

    # Deep volcanic seam base
    for y in range(H):
        for x in range(W):
            n = rng.randint(-3, 3)
            px[x, y] = (24 + n, 26 + n, 34 + n, 255)

    # Large chiseled volcanic basalt slabs (32x16 / 24x16 offset grid)
    slabs = [
        (0, 16, [(0, 31), (32, 63)]),
        (16, 32, [(0, 19), (20, 47), (48, 63)]),
        (32, 48, [(0, 27), (28, 63)]),
        (48, 64, [(0, 15), (16, 43), (44, 63)]),
    ]
    basalt_tones = [
        (68, 72, 84),
        (60, 64, 76),
        (76, 78, 88),
        (64, 66, 78),
    ]

    for r_idx, (y0, y1, spans) in enumerate(slabs):
        for s_idx, (x0, x1) in enumerate(spans):
            base = basalt_tones[(r_idx + s_idx * 2) % len(basalt_tones)]
            for y in range(y0 + 1, y1):
                for x in range(x0 + 1, x1):
                    # Crisp 1px obsidian outline
                    if x == x0 + 1 or x == x1 - 1 or y == y0 + 1 or y == y1 - 1:
                        px[x % W, y % H] = (20, 22, 28, 255)
                        continue
                    d = 0
                    if y == y0 + 2 or x == x0 + 2:
                        d += 18
                    elif y == y1 - 2 or x == x1 - 2:
                        d -= 16
                    # Subtle diagonal slate texture & warm mineral flecks
                    grain = ((x * 3 + y * 5) % 7) - 3
                    n = rng.randint(-4, 4) + grain
                    r = clamp(base[0] + d + n)
                    g = clamp(base[1] + d + n)
                    b = clamp(base[2] + d + n + 3)
                    px[x % W, y % H] = (r, g, b, 255)

            # Branching volcanic stone crack with occasional subtle amber-mineral glint
            if (r_idx * 3 + s_idx) % 3 == 1:
                cx = x0 + 4 + rng.randint(0, max(1, (x1 - x0) - 12))
                cy = y0 + 3 + rng.randint(0, 4)
                for step in range(min(7, max(3, (x1 - x0) - 8))):
                    jx = cx + step
                    jy = cy + (step // 2) + (1 if step == 4 else 0)
                    px[jx % W, jy % H] = (24, 26, 34, 255)
                    if step == 3:
                        px[jx % W, (jy - 1) % H] = (28, 30, 38, 255)
                        px[(jx + 1) % W, (jy - 2) % H] = (34, 36, 46, 255)
                    if step == 5 and (r_idx == 1):
                        px[jx % W, (jy + 1) % H] = (158, 102, 42, 255)

    img.save(path)


def make_lava_fissure_hd2d(path: str) -> None:
    """64x64 cracked dark basalt rim with glowing warm lava/amber fissures."""
    W = H = 64
    rng = random.Random(9099)
    img = Image.new("RGBA", (W, H), (30, 28, 34, 255))
    px = img.load()

    for y in range(H):
        for x in range(W):
            n = rng.randint(-6, 6)
            px[x, y] = (40 + n, 38 + n, 46 + n, 255)

    # Winding magma fissure vein across the horizontal midline
    for x in range(W):
        cy = int(round(32.0 + math.sin(x * math.tau / W * 2.0) * 6.0 + math.cos(x * math.tau / W) * 3.0))
        for dy in range(-4, 5):
            yy = (cy + dy) % H
            ad = abs(dy)
            if ad == 0:
                px[x, yy] = (255, 224, 110, 255)
            elif ad == 1:
                px[x, yy] = (248, 128, 28, 255)
            elif ad == 2:
                px[x, yy] = (176, 54, 18, 255)
            elif ad == 3:
                px[x, yy] = (54, 28, 24, 255)
            else:
                px[x, yy] = (22, 20, 26, 255)

    img.save(path)


def make_terracotta_roof_hd2d(path: str) -> None:
    """64x64 seamless Gen 5 overlapping curved terracotta/crimson roof shingles with dark pixel outlines."""
    W = H = 64
    rng = random.Random(3105)
    img = Image.new("RGBA", (W, H), (44, 18, 20, 255))
    px = img.load()

    tile_w = 16
    tile_h = 16
    for row in range(4):
        y0 = row * tile_h
        x_off = (tile_w // 2) if (row % 2 == 1) else 0
        for col_i in range(4):
            x0 = (col_i * tile_w + x_off) % W
            # Warm terracotta-crimson variation per shingle
            base = (196 + rng.randint(-8, 8), 64 + rng.randint(-6, 6), 46 + rng.randint(-4, 4))
            for dy in range(tile_h):
                for dx in range(tile_w):
                    wx = (x0 + dx) % W
                    wy = (y0 + dy) % H
                    # Scalloped curved bottom lip on each roof tile
                    curve_drop = 0 if (3 <= dx <= 12) else (1 if (dx in (1, 2, 13, 14)) else 2)
                    eff_h = tile_h - curve_drop
                    if dy >= eff_h:
                        continue
                    # Crisp dark shingle outline
                    if dx == 0 or dx == tile_w - 1 or dy == 0 or dy == eff_h - 1:
                        px[wx, wy] = (46, 18, 20, 255)
                        continue
                    d = 0
                    if dy == 1 or dy == 2:
                        d += 28 # sunlit top lip
                    elif dy == eff_h - 2:
                        d -= 26 # deep underside overhang
                    if dx in (2, 3):
                        d += 14 # curved ridge highlight
                    elif dx in (tile_w - 3, tile_w - 2):
                        d -= 14
                    n = rng.randint(-4, 4)
                    px[wx, wy] = (clamp(base[0] + d + n), clamp(base[1] + d + n), clamp(base[2] + d + n), 255)

    img.save(path)


def make_carved_masonry_hd2d(path: str) -> None:
    """64x64 seamless warm sandstone/limestone carved masonry wall blocks with crisp dark mortar outlines."""
    W = H = 64
    rng = random.Random(5512)
    img = Image.new("RGBA", (W, H), (44, 40, 38, 255))
    px = img.load()

    block_h = 16
    for row in range(4):
        y0 = row * block_h
        offset = 16 if (row % 2 == 1) else 0
        for col_i in range(2):
            x0 = (col_i * 32 + offset) % W
            tone = (176 + rng.randint(-7, 7), 166 + rng.randint(-7, 7), 148 + rng.randint(-6, 6))
            for dy in range(block_h):
                for dx in range(32):
                    wx = (x0 + dx) % W
                    wy = (y0 + dy) % H
                    if dy == 0 or dx == 0:
                        px[wx, wy] = (48, 44, 42, 255) # crisp dark mortar line
                        continue
                    d = 0
                    if dy == 1 or dx == 1:
                        d += 18
                    elif dy == block_h - 1 or dx == 31:
                        d -= 20
                    n = rng.randint(-5, 5)
                    px[wx, wy] = (clamp(tone[0] + d + n), clamp(tone[1] + d + n), clamp(tone[2] + d + n), 255)

    img.save(path)


def make_lab_obsidian_deck(path: str) -> None:
    """64x64 seamless dark volcanic obsidian + brushed titanium Paleo-Tech lab floor/console panels."""
    W = H = 64
    rng = random.Random(8841)
    img = Image.new("RGBA", (W, H), (16, 20, 28, 255))
    px = img.load()

    for py in range(2):
        for px_i in range(2):
            x0 = px_i * 32
            y0 = py * 32
            for dy in range(32):
                for dx in range(32):
                    wx = x0 + dx
                    wy = y0 + dy
                    if dx == 0 or dy == 0 or dx == 31 or dy == 31:
                        px[wx, wy] = (14, 18, 26, 255)
                        continue
                    d = 0
                    if dx == 1 or dy == 1:
                        d += 14
                    elif dx == 30 or dy == 30:
                        d -= 10
                    # Subtle diagonal brushed slate sheen
                    brushed = 4 if ((dx + dy) % 8 == 0) else 0
                    n = rng.randint(-2, 2)
                    px[wx, wy] = (clamp(38 + d + brushed + n), clamp(46 + d + brushed + n), clamp(60 + d + brushed + n), 255)

            # Corner titanium rivets & subtle dark-cyan etched trim
            for rx, ry in [(3, 3), (28, 3), (3, 28), (28, 28)]:
                px[x0 + rx, y0 + ry] = (86, 102, 122, 255)
            for k in range(8, 24):
                px[x0 + k, y0 + 15] = (24, 58, 74, 255)
                px[x0 + 15, y0 + k] = (24, 58, 74, 255)

    img.save(path)


def make_lush_grass_hd2d(path: str) -> None:
    """64x64 seamless Gen 5 emerald meadow turf with dark-outlined grass blades & clover."""
    W = H = 64
    rng = random.Random(2291)
    img = Image.new("RGBA", (W, H), (54, 146, 56, 255))
    px = img.load()

    # Organic undulating emerald & sunlit lime turf base
    for y in range(H):
        for x in range(W):
            wave = math.sin(x * math.tau / W) * 0.5 + math.cos(y * math.tau / H) * 0.5
            d = int(wave * 10) + rng.randint(-5, 5)
            px[x, y] = (clamp(56 + d), clamp(148 + d), clamp(56 + d // 2), 255)

    # Crisp dark-outlined pixel grass blade tufts scattered seamlessly
    tufts = [
        (6, 10), (22, 6), (40, 12), (56, 8),
        (14, 26), (32, 24), (48, 28), (4, 40),
        (20, 44), (38, 42), (54, 46), (10, 58),
        (28, 56), (46, 60),
    ]
    for tx, ty in tufts:
        # Dark root shadow
        for dx in range(-2, 3):
            px[(tx + dx) % W, (ty + 1) % H] = (26, 78, 32, 255)
        # Three crisp blades with sunlit tips
        for dx, h in [(-2, 3), (0, 4), (2, 3)]:
            for step in range(h):
                col = (34, 104, 38, 255) if step == 0 else ((84, 184, 62, 255) if step < h - 1 else (132, 214, 80, 255))
                px[(tx + dx) % W, (ty - step) % H] = col

    # A couple tiny golden/cream meadow flower flecks
    for fx, fy, fcol in [(16, 18, (246, 232, 134, 255)), (50, 38, (244, 246, 236, 255)), (28, 50, (246, 206, 104, 255))]:
        px[fx % W, fy % H] = fcol
        px[(fx + 1) % W, fy % H] = (34, 96, 38, 255)

    img.save(path)


def make_ground_shadow_decal(path: str) -> None:
    """32x32 pixel-stepped soft elliptical shadow decal for Sprite3D fighters, NPCs, and props."""
    W = H = 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    cx = cy = 15.5
    for y in range(H):
        for x in range(W):
            nx = (x - cx) / 14.0
            ny = (y - cy) / 11.0
            d = math.sqrt(nx * nx + ny * ny)
            if d < 0.58:
                a = 150
            elif d < 0.78:
                a = 104
            elif d < 0.94:
                a = 52
            else:
                a = 0
            if a > 0:
                px[x, y] = (10, 14, 24, a)
    img.save(path)


def draw_outlined_pixel_silhouette(img: Image.Image, outline_col=(18, 28, 42, 255)) -> Image.Image:
    """Add crisp 1px dark outline around non-transparent pixels."""
    W, H = img.size
    out = img.copy()
    src = img.load()
    dst = out.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3] == 0:
                has_nb = False
                for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and src[nx, ny][3] > 20:
                        has_nb = True
                        break
                if has_nb:
                    dst[x, y] = outline_col
    return out


def make_fossil_silhouettes() -> None:
    """Generate 4 crisp 48x48 pixel-art prehistoric fossil specimens for Von Valencius's lab tanks."""
    bone = (232, 224, 198, 255)
    bone_hi = (250, 246, 232, 255)
    bone_sh = (158, 148, 126, 255)
    amber = (242, 168, 56, 255)
    amber_hi = (255, 218, 118, 255)

    # 1. Spiral Ammonite Fossil
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    px = img.load()
    for deg in range(0, 760, 2):
        t = deg / 760.0
        ang = math.radians(deg)
        r = 3.0 + t * 14.5
        thick = 1.6 + t * 3.8
        cx = 24.0 + math.cos(ang) * r
        cy = 24.0 + math.sin(ang) * r
        is_rib = (deg % 28) < 6
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                if dx * dx + dy * dy <= thick * thick:
                    x, y = int(round(cx + dx)), int(round(cy + dy))
                    if 2 <= x < 46 and 2 <= y < 46:
                        px[x, y] = bone_sh if is_rib else (bone_hi if dy < 0 else bone)
    draw_outlined_pixel_silhouette(img).save(os.path.join(PROPS_DIR, "fossil_ammonite_px.png"))

    # 2. Tyrannosaur Fossil Skull
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    # Upper cranium + snout
    dr.polygon([(8, 22), (14, 12), (34, 11), (41, 18), (40, 25), (18, 25)], fill=bone)
    dr.polygon([(14, 12), (34, 11), (36, 15), (15, 16)], fill=bone_hi)
    # Lower jaw
    dr.polygon([(13, 28), (37, 29), (35, 34), (15, 34)], fill=bone_sh)
    # Eye socket & fenestra cutouts
    dr.rectangle([16, 15, 22, 20], fill=(22, 48, 66, 255))
    dr.rectangle([27, 16, 33, 21], fill=(22, 48, 66, 255))
    # Crisp triangular teeth
    for tx in [22, 26, 30, 34, 37]:
        dr.polygon([(tx, 25), (tx + 2, 25), (tx + 1, 29)], fill=bone_hi)
    draw_outlined_pixel_silhouette(img).save(os.path.join(PROPS_DIR, "fossil_rex_skull_px.png"))

    # 3. Amber-Encased Raptor Claw Fossil
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    px = img.load()
    # Hexagonal glowing amber matrix crystal behind the claw
    dr = ImageDraw.Draw(img)
    dr.polygon([(24, 5), (38, 14), (38, 34), (24, 43), (10, 34), (10, 14)], fill=(198, 114, 28, 215))
    dr.polygon([(24, 7), (35, 15), (24, 24), (13, 15)], fill=amber)
    # Curved razor raptor sickle claw inside the amber
    for i in range(44):
        t = i / 43.0
        ang = math.radians(-140 + t * 155)
        r = 11.5
        cx = 25.0 + math.cos(ang) * r
        cy = 26.0 + math.sin(ang) * r
        rad = max(0.8, (1.0 - t) * 4.4)
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                if dx * dx + dy * dy <= rad * rad:
                    x, y = int(round(cx + dx)), int(round(cy + dy))
                    if 3 <= x < 45 and 3 <= y < 45:
                        px[x, y] = bone_hi if dx < 0 else bone_sh
    draw_outlined_pixel_silhouette(img).save(os.path.join(PROPS_DIR, "fossil_raptor_claw_px.png"))

    # 4. Segmented Prehistoric Trilobite Fossil
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    # Cephalon head shield
    dr.pieslice([10, 8, 38, 26], 180, 360, fill=bone_hi)
    dr.rectangle([16, 13, 19, 16], fill=(22, 48, 66, 255))
    dr.rectangle([29, 13, 32, 16], fill=(22, 48, 66, 255))
    # Segmented thorax ribs
    for s in range(6):
        y = 18 + s * 4
        shrink = s * 1
        dr.rectangle([11 + shrink, y, 37 - shrink, y + 2], fill=bone if s % 2 == 0 else bone_sh)
        dr.rectangle([20, y, 28, y + 2], fill=amber_hi if s % 2 == 0 else bone_hi)
    draw_outlined_pixel_silhouette(img).save(os.path.join(PROPS_DIR, "fossil_trilobite_px.png"))


def main() -> None:
    make_mossy_cobble_hd2d(os.path.join(TILES_DIR, "mossy_cobble_hd2d.png"))
    make_ancient_basalt_arena(os.path.join(TILES_DIR, "ancient_basalt_arena.png"))
    make_lava_fissure_hd2d(os.path.join(TILES_DIR, "lava_fissure_hd2d.png"))
    make_terracotta_roof_hd2d(os.path.join(TILES_DIR, "terracotta_roof_hd2d.png"))
    make_carved_masonry_hd2d(os.path.join(TILES_DIR, "carved_masonry_hd2d.png"))
    make_lab_obsidian_deck(os.path.join(TILES_DIR, "lab_obsidian_deck.png"))
    make_lush_grass_hd2d(os.path.join(TILES_DIR, "lush_grass_hd2d.png"))
    make_ground_shadow_decal(os.path.join(PROPS_DIR, "ground_shadow_decal.png"))
    make_fossil_silhouettes()
    print("[HD2D TEXTURES] Generated 7 seamless pixel tiles + 4 fossil silhouettes + ground shadow decal.")


if __name__ == "__main__":
    main()
