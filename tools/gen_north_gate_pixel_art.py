"""
Generate crisp Gen 5 BW2 x Octopath Traveler HD-2D pixel-art architecture & props
for Basalt Haven's North Route 1 Gatehouse Arch, Mossy Basalt Boulders,
Carved Stone Lanterns, and Wooden Signpost.

All outputs feature:
  - Strictly binary alpha (0 or 255) -> zero semi-transparent white halos on ALPHA_CUT_OPAQUE_PREPASS
  - Crisp 1px dark-tinted silhouette & inner-arch outlines
  - Unified warm Triassic stone / mossy basalt / oak / hammered-amber palette
"""

import math
import os
from PIL import Image

OUT_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\props\hd2d_architecture"
os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFF) / 65535.0


def apply_1px_outline(img: Image.Image, outline_rgba: tuple[int, int, int, int]) -> None:
    w, h = img.size
    px = img.load()
    to_set: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= 128:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 128:
                    to_set.append((x, y))
                    break
    for x, y in to_set:
        px[x, y] = outline_rgba


def lerp_col(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int, int]:
    t = clamp(t)
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
        255,
    )


# Palette (matches BasaltCliffCluster, HD2DTree, and warm golden-hour HD-2D lighting)
STONE_INK = (20, 19, 27, 255)
STONE_DEEP = (38, 38, 48)
STONE_DARK = (56, 56, 68)
STONE_MID = (84, 83, 94)
STONE_LIGHT = (118, 113, 118)
STONE_WARM_HI = (154, 141, 126)
SAND_MID = (138, 122, 102)
SAND_HI = (176, 158, 132)
MORTAR = (34, 33, 42, 255)

MOSS_DARK = (38, 64, 34, 255)
MOSS_MID = (62, 98, 46, 255)
MOSS_LIGHT = (98, 138, 62, 255)
VINE_DARK = (32, 56, 29, 255)
VINE_MID = (56, 94, 44, 255)
VINE_HI = (94, 136, 58, 255)

BRONZE_DK = (68, 46, 24, 255)
BRONZE_MID = (122, 86, 40, 255)
BRONZE_HI = (176, 134, 68, 255)

AMBER_DK = (172, 84, 18, 255)
AMBER_MID = (232, 142, 32, 255)
AMBER_HI = (255, 198, 72, 255)
AMBER_CORE = (255, 236, 148, 255)


def generate_north_gate_arch() -> None:
    """
    200x144 pixel-art Fossil-Stone & Amber Gatehouse Arch.
    Spans 6.4m wide x 4.6m tall when rendered at pixel_size = 4.6 / 144 (~0.03194 m/px).
    Pillars sit cleanly around x = 14..46 and x = 154..186 (~ +/- 2.6m from center).
    Central arch opening spans x = 47..153 (~3.4m clear width) and y = 52..143 (~2.9m clear height).
    """
    w, h = 200, 144
    cx = 100.0
    arch_cy = 88.0
    inner_rx = 52.0
    inner_ry = 48.0
    outer_rx = 74.0
    outer_ry = 68.0

    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fpx = front.load()
    bpx = back.load()
    epx = emissive.load()

    def is_in_arch_body(x: int, y: int) -> str:
        """Returns region tag or '' if empty sky/opening."""
        # Stepped crowning cornice & parapet across top of gatehouse (y = 14..32)
        if 14 <= y <= 24 and 18 <= x <= 181:
            # Subtle crenellated ancient stone battlements
            if y < 18:
                if (x < 26) or (x > 173) or (40 <= x <= 58) or (141 <= x <= 159) or (80 <= x <= 119):
                    return "crown"
                return ""
            return "crown"

        # Upper gatehouse spandrel masonry wall (y = 24..64)
        if 24 <= y <= 66 and 20 <= x <= 179:
            # Carve out the open arch vault
            dx = (x - cx) / inner_rx
            dy = (y - arch_cy) / inner_ry
            if dy <= 0.0 and (dx * dx + dy * dy) < 1.0:
                return ""
            return "spandrel"

        # Left & Right heavy carved gate pillars (y = 64..141)
        for side in (-1, 1):
            px_c = 31 if side < 0 else 168
            # Capital flare (y = 62..72)
            if 62 <= y <= 72 and abs(x - px_c) <= 19:
                return "capital"
            # Main pillar shaft (y = 72..124)
            if 72 <= y <= 124 and abs(x - px_c) <= 15:
                return "pillar"
            # Stepped heavy base plinth (y = 124..141)
            if 124 <= y <= 133 and abs(x - px_c) <= 18:
                return "plinth"
            if 133 <= y <= 141 and abs(x - px_c) <= 21:
                # Subtle chamfered bottom corners
                if y >= 139 and abs(x - px_c) >= 20:
                    return ""
                return "plinth"
        return ""

    # 1. Paint Front Carved Masonry + Back Depth Masonry
    for y in range(h):
        for x in range(w):
            reg = is_in_arch_body(x, y)
            if not reg:
                continue

            # Check if inside the radial stone voussoir ring around the arch opening
            dx = x - cx
            dy = y - arch_cy
            ell_in = (dx / inner_rx) ** 2 + (dy / inner_ry) ** 2
            ell_out = (dx / (inner_rx + 15.0)) ** 2 + (dy / (inner_ry + 15.0)) ** 2
            is_voussoir = (dy <= 6.0 and ell_in >= 1.0 and ell_out <= 1.0 and y >= 22)

            # Directional top-left sunlit shading + weathered pixel grain
            grain = hash2(x, y, 7)
            brick_seed = hash2(x // 10, y // 7, 13)
            sun_bias = clamp(0.65 - (x / float(w)) * 0.34 - (y / float(h)) * 0.22)

            if is_voussoir:
                ang = math.atan2(-dy, dx)  # 0..pi across arch
                seg = int(ang / (math.pi / 13.0))
                seg_frac = (ang % (math.pi / 13.0)) / (math.pi / 13.0)
                is_joint = (seg_frac < 0.09) or (abs(math.sqrt(ell_in) - 1.03) < 0.025) or (abs(math.sqrt(ell_out) - 0.98) < 0.025)
                if is_joint:
                    col = MORTAR
                else:
                    # Alternating warm sandstone & weathered basalt voussoirs!
                    if seg % 2 == 0:
                        col = lerp_col(SAND_MID, SAND_HI, clamp(sun_bias + (grain - 0.5) * 0.25))
                    else:
                        col = lerp_col(STONE_MID, STONE_WARM_HI, clamp(sun_bias + (grain - 0.5) * 0.25))
            else:
                # Ashlar stone block courses with staggered horizontal & vertical mortar lines
                row_h = 8 if reg in ("pillar", "plinth") else 7
                row_idx = y // row_h
                x_off = (row_idx % 2) * 8
                block_w = 16 if reg in ("crown", "spandrel") else 14
                bx = (x + x_off) % block_w
                by = y % row_h

                if by == 0 or bx == 0:
                    col = MORTAR
                elif by == 1:
                    # Top sunlit bevel highlight on each carved stone block
                    col = lerp_col(STONE_LIGHT, STONE_WARM_HI, clamp(sun_bias + 0.18))
                elif by == row_h - 1:
                    col = lerp_col(STONE_DEEP, STONE_DARK, sun_bias)
                else:
                    # Weathered block face with subtle per-block hue variation & pitting
                    tone = clamp(sun_bias + (brick_seed - 0.5) * 0.26 + (grain - 0.5) * 0.16)
                    if reg in ("crown", "capital"):
                        col = lerp_col(STONE_MID, SAND_HI, tone)
                    elif reg == "plinth":
                        col = lerp_col(STONE_DEEP, STONE_MID, tone * 0.85)
                    else:
                        col = lerp_col(STONE_DARK, STONE_LIGHT, tone)
                    # Occasional dark weathered stone crack
                    if hash2(x // 2, y // 2, 99) > 0.965:
                        col = MORTAR

            fpx[x, y] = col

            # Back thickness layer (slightly darker cool stone shadow for 3D depth)
            back_col = (
                max(18, int(col[0] * 0.64)),
                max(18, int(col[1] * 0.64)),
                max(24, int(col[2] * 0.70)),
                255,
            )
            bpx[x, y] = back_col

    # 2. Carved Inlaid Golden-Amber Vertical Rune Channels + Spiral Ammonite Reliefs on Pillars
    for side in (-1, 1):
        px_c = 31 if side < 0 else 168
        # Carved Ammonite Fossil Medallion on upper pillar shaft (y = 75..92)
        mc_x, mc_y = float(px_c), 83.5
        for y in range(74, 94):
            for x in range(px_c - 9, px_c + 10):
                dx, dy = x - mc_x, y - mc_y
                r = math.hypot(dx, dy)
                if r <= 8.5:
                    if r >= 7.2:
                        fpx[x, y] = BRONZE_DK
                    elif r >= 6.0:
                        fpx[x, y] = BRONZE_HI if (dx + dy < 0) else BRONZE_MID
                    else:
                        ang = math.atan2(dy, dx)
                        spiral = abs(((r * 0.92 - ang * 0.72) % 3.1) - 1.55)
                        if spiral < 0.48:
                            fpx[x, y] = (176, 154, 118, 255)
                        else:
                            fpx[x, y] = (72, 62, 54, 255)

        # Inlaid vertical golden-amber rune channel below medallion (y = 97..121)
        for y in range(96, 123):
            for dx in range(-4, 5):
                x = px_c + dx
                if abs(dx) == 4 or y == 96 or y == 122:
                    fpx[x, y] = BRONZE_DK
                elif abs(dx) == 3:
                    fpx[x, y] = BRONZE_MID
                else:
                    # Rhythmic glowing fossil-tech rune notches
                    is_glyph = ((y - 97) % 6 != 0) and (abs(dx) <= 1 or ((y - 97) % 6 in (2, 3)))
                    if is_glyph:
                        fpx[x, y] = AMBER_HI if abs(dx) == 0 else AMBER_MID
                        epx[x, y] = AMBER_CORE if abs(dx) == 0 else AMBER_HI
                    else:
                        fpx[x, y] = (46, 34, 22, 255)

    # 3. Sculpted Carved Amber Keystone Crest at Arch Apex (x = 84..116, y = 12..46)
    kc_x, kc_y = 100.0, 29.0
    for y in range(10, 48):
        for x in range(82, 119):
            dx = abs(x - kc_x)
            dy = y - kc_y
            # Faceted hexagonal-shield keystone frame
            in_shield = (dx <= 15.0 - max(0.0, dy - 6.0) * 0.55) and (-16.0 <= dy <= 17.0) and (dx + max(0.0, -dy - 6.0) * 0.8 <= 15.0)
            if not in_shield:
                continue
            edge_dist = min(15.0 - max(0.0, dy - 6.0) * 0.55 - dx, 17.0 - dy, dy + 16.0)
            if edge_dist < 2.2:
                fpx[x, y] = BRONZE_HI if (x < kc_x and dy < 2.0) else BRONZE_DK
            elif edge_dist < 4.4:
                fpx[x, y] = BRONZE_MID if dy < 4.0 else BRONZE_DK
            else:
                # Faceted glowing amber crystal crest inlaid in the keystone!
                r_c = math.hypot((x - kc_x) / 9.5, (y - kc_y) / 11.0)
                if r_c <= 1.0:
                    if r_c < 0.36:
                        fpx[x, y] = AMBER_CORE
                        epx[x, y] = AMBER_CORE
                    elif r_c < 0.72:
                        fpx[x, y] = AMBER_HI if (x <= kc_x) else AMBER_MID
                        epx[x, y] = AMBER_HI
                    else:
                        fpx[x, y] = AMBER_MID if (dy < 2.0) else AMBER_DK
                        epx[x, y] = AMBER_MID
                    # Subtle diagonal carved fossil rib across amber gem
                    if abs((x - kc_x) * 0.6 + (y - kc_y) * 0.35) < 1.0 and r_c < 0.65:
                        fpx[x, y] = AMBER_CORE
                        epx[x, y] = AMBER_CORE
                else:
                    fpx[x, y] = (48, 42, 46, 255)

    # 4. Organic Moss Blankets on Upper Ledges & Plinths + Draping Emerald Ivy Vines!
    for y in range(13, h - 1):
        for x in range(1, w - 1):
            if fpx[x, y][3] < 128:
                continue
            # Top-edge moss cushions along crown, pillar capitals, and plinth steps
            above_empty = (fpx[x, y - 1][3] < 128) or (y in (24, 62, 124, 133))
            if above_empty and hash2(x // 2, y // 3, 51) > 0.38:
                depth = 2 + int(hash2(x, y, 52) * 4)
                for my in range(y, min(h - 1, y + depth)):
                    if fpx[x, my][3] >= 128 and not (84 <= x <= 116 and 12 <= my <= 46):
                        fpx[x, my] = MOSS_LIGHT if my == y else (MOSS_MID if my <= y + 1 else MOSS_DARK)

    # Draped hanging prehistoric ivy vines cascading naturally down the arch shoulders
    vine_anchors = [
        (24, 24, 28), (38, 24, 22), (55, 25, 19), (66, 30, 16),
        (134, 30, 18), (146, 25, 21), (163, 24, 26), (175, 24, 20),
        (45, 72, 18), (154, 72, 20),
    ]
    for vx0, vy0, vlen in vine_anchors:
        for step in range(vlen):
            vy = vy0 + step
            vx = int(round(vx0 + math.sin(step * 0.36 + vx0) * 2.2))
            if 2 <= vx < w - 2 and 2 <= vy < h - 2:
                fpx[vx, vy] = VINE_DARK
                if step % 3 != 0:
                    leaf_dx = 1 if (step % 2 == 0) else -1
                    fpx[vx + leaf_dx, vy] = VINE_HI if step < vlen * 0.55 else VINE_MID
                    if step % 4 == 1:
                        fpx[vx - leaf_dx, vy] = VINE_MID

    # Crisp 1px dark basalt outline around front & back layers (zero halos!)
    apply_1px_outline(front, STONE_INK)
    apply_1px_outline(back, STONE_INK)

    front.save(os.path.join(OUT_DIR, "north_gate_arch_front.png"))
    back.save(os.path.join(OUT_DIR, "north_gate_arch_back.png"))
    emissive.save(os.path.join(OUT_DIR, "north_gate_arch_emissive.png"))
    print("Generated north_gate_arch_{front,back,emissive}.png (200x144)")


def generate_mossy_basalt_boulders() -> None:
    """Two handcrafted 64x48 pixel-art mossy volcanic basalt boulder clusters (zero CylinderMesh / yellow spikes)."""
    for variant, fname in ((0, "mossy_basalt_boulder_a.png"), (1, "mossy_basalt_boulder_b.png")):
        w, h = 64, 48
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()

        # Layered overlapping volcanic boulders (back tall boulder + front wide shoulder + side pebble stones)
        if variant == 0:
            blobs = [
                (28.0, 26.0, 17.5, 16.5, 0.0),
                (44.0, 31.0, 13.5, 11.5, 1.4),
                (14.0, 33.5, 10.5, 9.0, 2.3),
                (34.0, 37.0, 14.0, 7.2, 0.7),
            ]
        else:
            blobs = [
                (35.0, 25.0, 18.0, 17.0, 0.9),
                (18.0, 30.5, 13.0, 12.0, 2.1),
                (49.0, 34.0, 10.0, 8.5, 0.3),
                (29.0, 37.5, 14.5, 7.0, 1.8),
            ]

        for bi, (bx, by, rx, ry, ph) in enumerate(blobs):
            for y in range(3, h - 2):
                for x in range(3, w - 3):
                    nx = (x - bx) / rx
                    ny = (y - by) / ry
                    # Angular volcanic basalt rock faceting (not smooth round blobs!)
                    ang = math.atan2(ny, nx)
                    facet = 0.11 * math.cos(ang * 5.0 + ph) + 0.06 * math.sin(ang * 3.0 - ph)
                    # Flat grounded bottom
                    if y > 43:
                        continue
                    dist2 = nx * nx + ny * ny
                    if dist2 <= 1.0 + facet:
                        g = hash2(x, y, 200 + variant * 17 + bi)
                        # Directional basalt facets (lit top-left, cool shadowed right/bottom)
                        shade = clamp(0.56 - nx * 0.32 - ny * 0.36 + (g - 0.5) * 0.16)
                        if shade > 0.74:
                            col = lerp_col(STONE_LIGHT, STONE_WARM_HI, (shade - 0.74) / 0.26)
                        elif shade > 0.42:
                            col = lerp_col(STONE_DARK, STONE_MID, (shade - 0.42) / 0.32)
                        else:
                            col = lerp_col(STONE_DEEP, STONE_DARK, shade / 0.42)

                        # Chiseled horizontal rock strata / hairline crevices
                        if int(y + math.sin(x * 0.25 + bi) * 1.4) % 9 == 0 and g > 0.35:
                            col = MORTAR

                        # Lush draped moss blankets hugging the upper boulder shelves
                        moss_wave = math.sin(x * 0.32 + bi * 2.1 + variant) * 0.14
                        if -0.95 < ny < (-0.18 + moss_wave) and abs(nx + 0.08) < 0.76:
                            if ny < -0.52 + moss_wave:
                                col = MOSS_LIGHT if g > 0.38 else MOSS_MID
                            else:
                                col = MOSS_MID if g > 0.42 else MOSS_DARK
                        # Subtle pale-sage rock lichen flecks
                        elif g > 0.975 and ny < 0.25:
                            col = (146, 152, 126, 255)

                        px[x, y] = col

        # Tiny grounded grass blades hugging boulder base
        for gx in range(8, w - 8, 5):
            if hash2(gx, 43, 300 + variant) > 0.42 and px[gx, 42][3] >= 128:
                px[gx, 43] = MOSS_DARK
                px[gx, 42] = MOSS_MID
                if hash2(gx, 41, 301 + variant) > 0.5:
                    px[gx, 41] = MOSS_LIGHT

        apply_1px_outline(img, STONE_INK)
        img.save(os.path.join(OUT_DIR, fname))
        print(f"Generated {fname} (64x48)")


def generate_carved_stone_lantern() -> None:
    """44x68 pixel-art Carved Basalt & Warm Amber Stone Lantern (body + emissive glow overlay)."""
    w, h = 44, 68
    cx = 22
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = body.load()
    gpx = glow.load()

    def fill_rect(x0: int, y0: int, x1: int, y1: int, c_lo, c_hi, moss_top: bool = False) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if not (1 <= x < w - 1 and 1 <= y < h - 1):
                    continue
                t = clamp(0.65 - (x - x0) / max(1.0, float(x1 - x0)) * 0.58 + (hash2(x, y, 71) - 0.5) * 0.18)
                col = lerp_col(c_lo, c_hi, t)
                if y == y0 and moss_top and hash2(x, y, 77) > 0.42:
                    col = MOSS_LIGHT if x < cx else MOSS_MID
                elif y == y0 + 1 and moss_top and hash2(x, y, 78) > 0.62:
                    col = MOSS_DARK
                px[x, y] = col

    # 1. Stepped mossy basalt plinth (y = 54..64)
    fill_rect(cx - 12, 60, cx + 12, 64, STONE_DEEP, STONE_MID, moss_top=True)
    fill_rect(cx - 9, 55, cx + 9, 59, STONE_DARK, STONE_LIGHT, moss_top=True)

    # 2. Carved tapered stone pillar shaft with subtle inlaid bronze ring & amber stud (y = 33..54)
    fill_rect(cx - 5, 34, cx + 5, 54, STONE_DARK, STONE_LIGHT, moss_top=False)
    for y in (40, 48):
        for x in range(cx - 5, cx + 6):
            px[x, y] = MORTAR
    # Tiny inlaid amber rune stud on shaft front
    px[cx, 43] = AMBER_HI
    px[cx, 44] = AMBER_MID
    px[cx - 1, 44] = BRONZE_MID
    px[cx + 1, 44] = BRONZE_DK
    gpx[cx, 43] = AMBER_HI

    # 3. Flared stone lantern tray platform (y = 30..34)
    fill_rect(cx - 10, 30, cx + 10, 33, STONE_MID, SAND_HI, moss_top=True)

    # 4. Carved lantern firebox with open lattice window showing warm amber crystal flame (y = 17..29)
    fill_rect(cx - 8, 17, cx + 8, 29, STONE_DARK, STONE_LIGHT, moss_top=False)
    # Recessed glowing amber crystal window (x = cx-5..cx+5, y = 19..28)
    for y in range(19, 29):
        for x in range(cx - 5, cx + 6):
            # Center stone mullion bar? Keep a crisp arched frame with glowing warm core!
            if abs(x - cx) == 5 or y == 19 or y == 28:
                px[x, y] = BRONZE_DK
            else:
                d = math.hypot((x - cx) / 4.2, (y - 23.5) / 4.2)
                if d < 0.45:
                    col = AMBER_CORE
                elif d < 0.85:
                    col = AMBER_HI
                else:
                    col = AMBER_MID
                px[x, y] = col
                gpx[x, y] = col
    # Subtle lattice crossbars framing the warm lantern window
    for x in range(cx - 5, cx + 6):
        px[x, 26] = BRONZE_DK

    # 5. Tiered carved pagoda-style Paleo-Tech basalt eaves & capstone finial (y = 5..17)
    for row, (hw, y_row) in enumerate([(14, 16), (14, 15), (12, 14), (10, 13), (9, 12), (7, 11), (6, 10), (4, 9), (3, 8), (2, 7), (2, 6), (1, 5)]):
        fill_rect(cx - hw, y_row, cx + hw, y_row, STONE_DARK if row < 3 else STONE_MID, STONE_WARM_HI if row % 2 == 0 else SAND_HI, moss_top=(row in (1, 4, 6)))
    # Finial bronze-amber orb tip
    px[cx, 5] = BRONZE_HI
    px[cx, 6] = BRONZE_MID

    apply_1px_outline(body, STONE_INK)
    body.save(os.path.join(OUT_DIR, "carved_stone_lantern_body.png"))
    glow.save(os.path.join(OUT_DIR, "carved_stone_lantern_glow.png"))
    print("Generated carved_stone_lantern_{body,glow}.png (44x68)")


def generate_wooden_signpost() -> None:
    """56x64 handcrafted pixel-art wooden Route Signpost (replaces stretched BoxMesh signposts!)."""
    w, h = 56, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    WOOD_INK = (26, 16, 10, 255)
    WALNUT_DK = (62, 38, 22)
    WALNUT_MID = (92, 58, 34)
    WALNUT_HI = (122, 80, 46)
    OAK_DK = (118, 78, 42)
    OAK_MID = (154, 106, 58)
    OAK_HI = (188, 138, 80)
    IRON_DK = (48, 50, 58, 255)
    IRON_HI = (112, 116, 128, 255)

    cx = 28

    # 1. Sturdy mortised walnut timber post (y = 8..60)
    for y in range(8, 60):
        for x in range(cx - 4, cx + 5):
            grain = hash2(x, y // 3, 401)
            t = clamp(0.72 - (x - (cx - 4)) / 8.0 * 0.65 + (grain - 0.5) * 0.22)
            px[x, y] = lerp_col(WALNUT_DK, WALNUT_HI, t)
    # Beveled post cap at top (y = 6..8)
    for x in range(cx - 3, cx + 4):
        px[x, 7] = lerp_col(WALNUT_MID, WALNUT_HI, 0.8)
    for x in range(cx - 2, cx + 3):
        px[x, 6] = lerp_col(WALNUT_MID, WALNUT_HI, 0.95)

    # 2. Grounded mossy stone collar + foot grass tufts at post base (y = 54..61)
    for y in range(55, 62):
        for x in range(cx - 9, cx + 10):
            nx = (x - cx) / 8.8
            ny = (y - 59.0) / 3.4
            if nx * nx + ny * ny <= 1.0:
                g = hash2(x, y, 408)
                col = lerp_col(STONE_DARK, STONE_LIGHT, clamp(0.55 - nx * 0.3 + (g - 0.5) * 0.2))
                if y <= 57 and g > 0.46:
                    col = MOSS_MID if g > 0.65 else MOSS_DARK
                px[x, y] = col

    # 3. Wide hand-carved wooden sign plaque (x = 4..51, y = 11..38)
    for y in range(11, 39):
        for x in range(4, 52):
            # Subtle hand-hewn notch corners
            if (x in (4, 51) and y in (11, 38)):
                continue
            is_frame = (x <= 6 or x >= 49 or y <= 13 or y >= 36)
            g = hash2(x // 2, y, 420)
            if is_frame:
                # Chamfered dark walnut frame with warm top-left highlight
                t = 0.82 if (y <= 12 or x <= 5) else (0.18 if (y >= 37 or x >= 50) else 0.45)
                px[x, y] = lerp_col(WALNUT_DK, WALNUT_HI, clamp(t + (g - 0.5) * 0.14))
            else:
                # Horizontal hand-planed oak planks inside the frame (3 clear boards)
                plank_seam = (y in (20, 29))
                if plank_seam:
                    px[x, y] = (82, 52, 28, 255)
                else:
                    plank_id = 0 if y < 20 else (1 if y < 29 else 2)
                    base_t = 0.62 if plank_id == 0 else (0.50 if plank_id == 1 else 0.38)
                    wood_grain = 0.12 * math.sin(x * 0.45 + plank_id * 2.1) + (g - 0.5) * 0.14
                    px[x, y] = lerp_col(OAK_DK, OAK_HI, clamp(base_t + wood_grain))

    # 4. Wrought-iron corner bolts & tiny moss accent on upper-right corner eaves
    for rx, ry in ((8, 15), (47, 15), (8, 34), (47, 34)):
        px[rx, ry] = IRON_HI
        px[rx + 1, ry] = IRON_DK
        px[rx, ry + 1] = IRON_DK
    for mx in range(42, 50):
        if hash2(mx, 11, 450) > 0.35:
            px[mx, 11] = MOSS_LIGHT
            px[mx, 12] = MOSS_MID

    apply_1px_outline(img, WOOD_INK)
    img.save(os.path.join(OUT_DIR, "wooden_signpost_hd2d.png"))
    print("Generated wooden_signpost_hd2d.png (56x64)")


if __name__ == "__main__":
    generate_north_gate_arch()
    generate_mossy_basalt_boulders()
    generate_carved_stone_lantern()
    generate_wooden_signpost()
    print("All HD-2D North Gate architecture & props generated successfully!")
