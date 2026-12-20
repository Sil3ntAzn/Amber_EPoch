"""Generate high-detail Octopath Traveler x Pokemon BW2 HD-2D pixel-art assets and
Route 1 transition fanfare audio for the Route 1 Gate / Entrance Overhaul:
  1. assets/props/hd2d_architecture/north_gate_arch_front.png    (200x144 weathered varied masonry, ivy, bronze spiral medallions, raised faceted Amber Crest)
  2. assets/props/hd2d_architecture/north_gate_arch_back.png     (200x144 rear masonry thickness & vines)
  3. assets/props/hd2d_architecture/north_gate_arch_emissive.png (200x144 glowing faceted amber crest & bronze-amber inlays)
  4. assets/props/hd2d_architecture/gate_perched_pterosaur.png   (40x34 perched Triassic baby pterosaur)
  5. assets/props/hd2d_architecture/carved_stone_lantern_body.png & _glow.png (44x68 mossy carved stone lantern tower)
  6. assets/props/hd2d_architecture/wooden_signpost_route_1.png  (64x48 weathered wood post, bold pixel ROUTE 1, carved bronze spiral badge)
  7. assets/props/hd2d_architecture/route1_gate_winding_trail.png (128x192 dithered cobble-to-winding-dirt trail)
  8. assets/props/hd2d_architecture/gate_mossy_ground_patch.png  (64x64 multi-tonal moss/clover/twigs/pebbles)
  9. assets/props/hd2d_architecture/gate_triassic_fern.png       (36x30 lush multi-frond Triassic fern)
 10. assets/props/hd2d_architecture/gate_wildflower_cluster.png  (32x24 yellow & warm-orange wildflower cluster)
 11. assets/props/hd2d_architecture/gate_split_rail_fence.png    (76x32 rustic low split-rail wooden fence)
 12. assets/props/hd2d_architecture/gate_cliff_roots_vines.png   (48x56 hanging cliff roots & ivy)
 13. assets/audio/sfx/route_fanfare.wav                          (1.10s upbeat warm harp/celesta landmark fanfare)
"""

from __future__ import annotations

import math
import os
import struct
import wave
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
ARCH_DIR = ROOT / "assets" / "props" / "hd2d_architecture"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
ARCH_DIR.mkdir(parents=True, exist_ok=True)
SFX_DIR.mkdir(parents=True, exist_ok=True)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFF) / 65535.0


def lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int, int]:
    t = clamp(t)
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
        255,
    )


def apply_1px_outline(img: Image.Image, outline_rgba: tuple[int, int, int, int], alpha_thr: int = 128) -> None:
    w, h = img.size
    px = img.load()
    to_set: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= alpha_thr:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= alpha_thr:
                    to_set.append((x, y))
                    break
    for x, y in to_set:
        px[x, y] = outline_rgba


# Warm Triassic Weathered Basalt, Sandstone, Moss & Hammered-Bronze Palette
INK_STONE = (24, 21, 28, 255)
INK_WOOD = (28, 18, 14, 255)
INK_LEAF = (22, 38, 20, 255)

BASALT_DEEP = (40, 37, 45)
BASALT_DARK = (58, 54, 62)
BASALT_MID = (86, 80, 86)
BASALT_WARM = (118, 108, 104)
BASALT_SUN = (156, 140, 122)
SAND_DARK = (114, 98, 82)
SAND_MID = (150, 132, 106)
SAND_SUN = (188, 168, 134)
MORTAR_DARK = (32, 29, 36, 255)

MOSS_DEEP = (34, 58, 28, 255)
MOSS_MID = (58, 94, 42, 255)
MOSS_LIT = (98, 138, 56, 255)
MOSS_SUN = (138, 174, 76, 255)

BRONZE_DEEP = (62, 40, 20, 255)
BRONZE_MID = (122, 84, 36, 255)
BRONZE_LIT = (182, 136, 62, 255)
BRONZE_HI = (232, 194, 108, 255)

AMBER_DEEP = (142, 54, 12, 255)
AMBER_MID = (212, 108, 20, 255)
AMBER_LIT = (248, 168, 42, 255)
AMBER_HI = (255, 222, 118, 255)
AMBER_CORE = (255, 242, 182, 255)


def _draw_leaf_cluster(px, w: int, h: int, cx: int, cy: int, rad: float, seed: int) -> None:
    """Paint a rich multi-shaded pixel-art ivy leaf rosette."""
    r_int = int(math.ceil(rad)) + 1
    for dy in range(-r_int, r_int + 1):
        for dx in range(-r_int, r_int + 1):
            nx, ny = cx + dx, cy + dy
            if not (0 <= nx < w and 0 <= ny < h):
                continue
            d = math.hypot(dx * 0.9, dy * 1.05)
            n = hash2(nx, ny, seed)
            if d <= rad + (n - 0.5) * 0.7:
                # Upper-left sunlit highlight matching directional morning sun!
                lit = -(dx + dy) * 0.25 + (n - 0.5) * 0.65
                if lit > 0.55:
                    px[nx, ny] = MOSS_SUN
                elif lit > 0.12:
                    px[nx, ny] = MOSS_LIT
                elif lit > -0.30:
                    px[nx, ny] = MOSS_MID
                else:
                    px[nx, ny] = MOSS_DEEP


def generate_north_gate_arch() -> None:
    """
    200x144 Ancient Triassic Stone Archway:
      - Varied weathered basalt ashlar masonry with irregular block widths, bevels & cracks
      - Lush clinging ivy blankets & drooping leafy vines hanging over soffit & battlements
      - Carved ammonite stone spiral medallions with bronze-gold rims on middle pillars
      - Ornate raised faceted Amber Crest medallion at top-center keystone
      - Keeps exact walkable opening x=47..153 (~3.4m wide) and pillar footprint x=14..46 / 154..186
    """
    w, h = 200, 144
    cx = 100.0
    arch_cy = 89.0
    inner_r = 53.0
    voussoir_r = 66.0

    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fpx = front.load()
    bpx = back.load()
    epx = emissive.load()

    # Varied irregular masonry row heights (authentic ancient hand-cut stonework!)
    row_breaks = [14, 21, 29, 36, 45, 53, 62, 70, 79, 89, 98, 108, 117, 126, 134, 144]

    def row_info(y: int) -> tuple[int, int, int]:
        for idx in range(len(row_breaks) - 1):
            y0, y1 = row_breaks[idx], row_breaks[idx + 1]
            if y0 <= y < y1:
                return idx, y0, y1
        return len(row_breaks) - 1, 134, 144

    # 1. Silhouette & varied basalt masonry body
    for y in range(11, h):
        ridx, y0, y1 = row_info(y)
        for x in range(8, w - 8):
            in_body = False
            is_ledge = False
            # Battlemented upper crown (y = 14..57)
            if 14 <= y <= 57 and 17 <= x <= 182:
                if y < 19:
                    # Weathered stepped battlements (left, mid-left, center plinth, mid-right, right)
                    in_body = (
                        (18 <= x <= 38)
                        or (48 <= x <= 68)
                        or (84 <= x <= 116)
                        or (132 <= x <= 152)
                        or (162 <= x <= 181)
                    )
                else:
                    in_body = True
                if y in (19, 20, 21) and (15 <= x <= 184):
                    in_body = True
                    is_ledge = True
            # Stepped shoulder cornice (y = 58..66)
            if 58 <= y <= 66 and (12 <= x <= 52 or 148 <= x <= 188):
                in_body = True
                if y <= 62:
                    is_ledge = True
            # Sturdy pillars (y = 67..128)
            if 67 <= y <= 128 and (16 <= x <= 48 or 152 <= x <= 184):
                in_body = True
            # Wide stepped weathered plinth bases (y = 129..142)
            if 129 <= y <= 135 and (13 <= x <= 50 or 150 <= x <= 187):
                in_body = True
                if y == 129:
                    is_ledge = True
            if 136 <= y <= 142 and (10 <= x <= 52 or 148 <= x <= 190):
                in_body = True
                if y == 136:
                    is_ledge = True

            # Carve open semicircular tunnel arch + subtle chamfered edges
            dx = x - cx
            dy = y - arch_cy
            dist = math.hypot(dx, dy)
            if y >= arch_cy and abs(dx) < inner_r:
                in_body = False
            elif y < arch_cy and dist < inner_r:
                in_body = False

            if not in_body:
                continue

            # Check arch voussoir ring (alternating weathered sandstone & warm basalt keystones!)
            in_voussoir = False
            if y <= arch_cy + 3 and inner_r <= dist <= voussoir_r:
                in_voussoir = True
            elif arch_cy < y <= arch_cy + 14 and inner_r <= abs(dx) <= inner_r + 12:
                in_voussoir = True

            # Compute varied block boundaries per row
            if in_voussoir:
                ang = math.atan2(arch_cy - y, dx)
                seg_f = ang / (math.pi / 13.0)
                seg_i = int(math.floor(seg_f))
                seg_frac = seg_f - seg_i
                is_mortar = (
                    seg_frac < 0.08
                    or abs(dist - inner_r) < 1.25
                    or abs(dist - voussoir_r) < 1.15
                )
                if is_mortar:
                    col = MORTAR_DARK
                else:
                    stone_n = hash2(x, y, 301)
                    b_seed = hash2(seg_i, 9, 302)
                    # Alternating warm dressed sandstone & weathered basalt voussoirs!
                    if seg_i % 2 == 0:
                        base_c = SAND_MID if b_seed > 0.35 else SAND_DARK
                        hi_c = SAND_SUN
                    else:
                        base_c = BASALT_MID if b_seed > 0.4 else BASALT_DARK
                        hi_c = BASALT_WARM
                    # Upper-left directional bevel lighting
                    sun_t = clamp(0.45 - (dx / 120.0) * 0.25 + (0.24 if seg_frac < 0.22 else 0.0) + (stone_n - 0.5) * 0.24)
                    col = lerp_rgb(base_c, hi_c, sun_t)
                    # Darken inner arch underside shadow
                    if dist < inner_r + 3.2:
                        col = lerp_rgb(BASALT_DEEP, (col[0], col[1], col[2]), 0.55)
            else:
                # Irregular ashlar stone block pattern (variable widths 11..22 px!)
                row_off = int(hash2(ridx, 7, 101) * 19.0)
                col_step = 13 + (ridx * 5) % 9
                bx_raw = x + row_off
                b_col = bx_raw // col_step
                # Per-block jitter on vertical joint
                joint_jit = int((hash2(b_col, ridx, 105) - 0.5) * 3.0)
                local_x = (bx_raw + joint_jit) % col_step
                local_y = y - y0
                is_h_joint = (local_y == 0)
                is_v_joint = (local_x == 0)

                if is_h_joint or is_v_joint:
                    col = MORTAR_DARK
                else:
                    b_tone = hash2(b_col, ridx, 117)
                    grain = hash2(x, y, 129)
                    # Directional sun from upper-left: top & left edges of each stone catch warm sunlight!
                    bevel_sun = 0.0
                    if local_y == 1 or is_ledge:
                        bevel_sun += 0.34
                    elif local_y >= (y1 - y0) - 1:
                        bevel_sun -= 0.28
                    if local_x == 1:
                        bevel_sun += 0.16
                    elif local_x >= col_step - 1:
                        bevel_sun -= 0.18
                    # Slight weathering darkening near ground plinth
                    ground_ao = clamp((y - 118.0) / 26.0) * 0.22
                    # Warm sandstone blocks occasionally mixed into basalt masonry for ancient charm
                    if b_tone > 0.78:
                        c0, c1 = BASALT_DARK, SAND_MID
                    elif b_tone < 0.24:
                        c0, c1 = BASALT_DEEP, BASALT_MID
                    else:
                        c0, c1 = BASALT_DARK, BASALT_WARM
                    shade = clamp(0.42 + bevel_sun + (b_tone - 0.5) * 0.28 + (grain - 0.5) * 0.20 - ground_ao)
                    col = lerp_rgb(c0, c1, shade)
                    if is_ledge and local_y <= 1:
                        col = lerp_rgb((col[0], col[1], col[2]), BASALT_SUN, 0.45)
                    # Occasional dark weathered crack inside larger blocks
                    if b_tone > 0.62 and abs(local_x - col_step // 2) <= 1 and local_y == (y1 - y0) // 2 and grain > 0.72:
                        col = MORTAR_DARK

            fpx[x, y] = col
            # Back layer: darker shaded masonry thickness
            bpx[x, y] = lerp_rgb(BASALT_DEEP, (col[0], col[1], col[2]), 0.56)

    # 2. Carved Stone Spiral Medallions on middle pillar blocks (with warm bronze-gold rims!)
    for side_sign, med_cx in ((-1, 32), (1, 168)):
        med_cy = 88
        for dy in range(-12, 13):
            for dx in range(-12, 13):
                nx, ny = med_cx + dx, med_cy + dy
                d = math.hypot(dx, dy)
                if d > 11.4:
                    continue
                if d > 10.2:
                    fpx[nx, ny] = INK_STONE
                elif d > 8.4:
                    # Sculpted hammered bronze-gold outer bezel ring with top-left glint
                    lit = -(dx + dy) * 0.08
                    if lit > 0.45:
                        fpx[nx, ny] = BRONZE_HI
                    elif lit > 0.0:
                        fpx[nx, ny] = BRONZE_LIT
                    elif lit > -0.45:
                        fpx[nx, ny] = BRONZE_MID
                    else:
                        fpx[nx, ny] = BRONZE_DEEP
                else:
                    # Deeply carved stone disc + raised golden-bronze ammonite spiral
                    ang = math.atan2(dy, dx * side_sign)
                    spiral = abs(((d * 0.92 - (ang + math.pi) * 0.52) % 3.15) - 1.55)
                    if spiral < 0.48 and d > 1.2:
                        fpx[nx, ny] = BRONZE_HI if (dx + dy < 0) else BRONZE_LIT
                    elif spiral < 0.78 and d > 1.2:
                        fpx[nx, ny] = BRONZE_DEEP
                    else:
                        fpx[nx, ny] = lerp_rgb(BASALT_DEEP, SAND_DARK, clamp(0.55 - (dx + dy) * 0.04))

        # Subtle vertical recessed bronze-amber accent channel beneath each medallion
        for ry in range(104, 125):
            for rx in range(med_cx - 4, med_cx + 5):
                if rx in (med_cx - 4, med_cx + 4) or ry in (104, 124):
                    fpx[rx, ry] = BRONZE_DEEP
                elif rx in (med_cx - 3, med_cx + 3):
                    fpx[rx, ry] = BRONZE_MID if rx < med_cx else BRONZE_LIT
                else:
                    # 3 faceted amber nodes separated by bronze bars
                    if ry in (110, 111, 117, 118):
                        fpx[rx, ry] = BRONZE_MID
                    else:
                        node_c = AMBER_LIT if abs(rx - med_cx) <= 1 else AMBER_MID
                        if rx == med_cx and (ry % 7 in (2, 3)):
                            node_c = AMBER_HI
                        fpx[rx, ry] = node_c
                        epx[rx, ry] = (node_c[0], node_c[1], node_c[2], 215)

    # 3. Ornate Raised Amber Crest / Medallion at Top Center Keystone (cx=100, cy=28)
    crest_cx, crest_cy = 100, 27
    # Sculpted octagonal hammered-bronze surround & dark stone mount
    for dy in range(-18, 20):
        for dx in range(-16, 17):
            nx, ny = crest_cx + dx, crest_cy + dy
            if not (0 <= nx < w and 0 <= ny < h):
                continue
            # Shield/crest silhouette (tapered bottom, crowned top)
            ex = abs(dx) / (15.5 - max(0.0, dy) * 0.14)
            ey = abs(dy) / 17.5
            oct_d = max(ex, ey, (ex + ey) * 0.72)
            if oct_d > 1.04:
                continue
            if oct_d > 0.94:
                fpx[nx, ny] = INK_STONE
            elif oct_d > 0.76:
                # Ornate stepped hammered-bronze crest frame with sunlit bevel
                bevel = -(dx + dy) * 0.055
                if abs(dx) <= 2 and dy < -12:
                    fpx[nx, ny] = BRONZE_HI
                elif bevel > 0.35:
                    fpx[nx, ny] = BRONZE_HI
                elif bevel > -0.05:
                    fpx[nx, ny] = BRONZE_LIT
                elif bevel > -0.45:
                    fpx[nx, ny] = BRONZE_MID
                else:
                    fpx[nx, ny] = BRONZE_DEEP
            else:
                # Raised faceted translucent honey-amber gemstone inside the medallion!
                gx = dx / 10.8
                gy = dy / 12.2
                gd = math.hypot(gx, gy)
                if gd > 0.96:
                    fpx[nx, ny] = BRONZE_DEEP
                else:
                    # Faceted gem planes (chiseled diamond table + radial beveled facets!)
                    table_d = max(abs(gx), abs(gy), (abs(gx) + abs(gy)) * 0.72)
                    if table_d < 0.44:
                        # Central bright translucent amber table with warm upper-left specular sparkle
                        if dx <= -1 and dy <= -2 and gd < 0.45:
                            col = AMBER_CORE
                        elif dx + dy < 2:
                            col = AMBER_HI
                        else:
                            col = AMBER_LIT
                    else:
                        # Angled outer crystal facets catching morning sun
                        ang = math.atan2(dy, dx)
                        facet_idx = int(math.floor((ang + math.pi) / (math.pi / 4.0)))
                        if facet_idx in (1, 2):
                            col = AMBER_HI
                        elif facet_idx in (0, 3):
                            col = AMBER_LIT
                        elif facet_idx in (4, 7):
                            col = AMBER_MID
                        else:
                            col = AMBER_DEEP
                        # Subtle diagonal facet highlight seam
                        if abs(abs(dx) - abs(dy)) <= 0 and gd > 0.44 and gd < 0.88:
                            col = AMBER_HI if (dx < 0 or dy < 0) else AMBER_DEEP
                    fpx[nx, ny] = col
                    # Soft emissive glow concentrated cleanly on the inner amber gem facets
                    if gd < 0.86:
                        e_alpha = 235 if table_d < 0.46 else 145
                        epx[nx, ny] = (col[0], col[1], col[2], e_alpha)

    # Corner bronze rivets on the crest bezel
    for rx, ry in ((crest_cx - 11, crest_cy - 10), (crest_cx + 11, crest_cy - 10), (crest_cx - 9, crest_cy + 11), (crest_cx + 9, crest_cy + 11)):
        fpx[rx, ry] = BRONZE_HI
        fpx[rx + 1, ry + 1] = BRONZE_DEEP

    # 4. Clinging Ivy Mats & Lush Drooping Leafy Vines (battlements, pillars & hanging into the arch opening!)
    # Top battlement moss blankets
    moss_patches = [
        (23, 16, 4.2), (32, 17, 3.6), (54, 16, 4.4), (63, 18, 3.8),
        (74, 21, 3.5), (126, 21, 3.6), (138, 16, 4.2), (147, 18, 3.5),
        (168, 16, 4.5), (176, 18, 3.6),
        # Shoulder cornice moss cushions
        (17, 59, 4.2), (26, 60, 3.6), (38, 60, 3.5), (160, 60, 3.8), (173, 59, 4.2), (183, 60, 3.5),
        # Pillar base moss anchoring firmly into grass
        (15, 134, 3.4), (24, 139, 3.0), (45, 138, 3.2), (154, 138, 3.2), (176, 139, 3.0), (185, 134, 3.4),
    ]
    for idx, (mx, my, mr) in enumerate(moss_patches):
        _draw_leaf_cluster(fpx, w, h, mx, my, mr, 700 + idx)

    # Trailing leafy vines draping organically down the masonry AND dangling from the arch underside!
    vine_strands = [
        # (start_x, start_y, length, sway_amp, sway_freq, seed, hang_inside_arch)
        (24, 18, 36, 2.2, 0.22, 801, False),
        (37, 20, 28, 1.8, 0.25, 802, False),
        (58, 19, 34, 2.4, 0.20, 803, True),   # Dangles gracefully over upper-left arch curve!
        (72, 23, 24, 1.6, 0.26, 804, True),   # Drooping leafy vine inside left arch soffit!
        (128, 22, 26, 1.8, 0.24, 805, True),  # Drooping leafy vine inside right arch soffit!
        (143, 19, 36, 2.3, 0.21, 806, True),
        (166, 18, 32, 2.0, 0.23, 807, False),
        (177, 20, 26, 1.7, 0.27, 808, False),
        # Pillar-hugging vines
        (44, 61, 32, 1.9, 0.24, 809, True),
        (156, 61, 34, 2.0, 0.22, 810, True),
        (19, 63, 24, 1.5, 0.28, 811, False),
        (181, 63, 26, 1.6, 0.26, 812, False),
    ]
    for sx, sy, vlen, amp, freq, seed, _hang in vine_strands:
        for step in range(vlen):
            vy = sy + step
            vx = int(round(sx + math.sin(step * freq + seed) * amp))
            if not (2 <= vx < w - 2 and 2 <= vy < h - 2):
                continue
            fpx[vx, vy] = MOSS_DEEP
            if step % 4 == 0:
                rad = 2.6 if step < vlen * 0.65 else 1.8
                _draw_leaf_cluster(fpx, w, h, vx + (1 if (step // 4) % 2 == 0 else -1), vy, rad, seed + step)
            elif step % 2 == 0:
                fpx[vx + 1, vy] = MOSS_LIT if (step % 6 == 0) else MOSS_MID
            # Also add subtle vine silhouette on back layer for hanging tendrils
            if step > vlen * 0.55:
                bpx[vx, vy] = MOSS_DEEP

    # 5. Crisp 1px dark stone outline around outer silhouette & inner arch opening
    apply_1px_outline(front, INK_STONE)
    apply_1px_outline(back, INK_STONE)

    front.save(ARCH_DIR / "north_gate_arch_front.png")
    back.save(ARCH_DIR / "north_gate_arch_back.png")
    emissive.save(ARCH_DIR / "north_gate_arch_emissive.png")
    print("Saved upgraded north_gate_arch front/back/emissive (200x144)")


def generate_perched_pterosaur() -> None:
    """
    40x34 crisp pixel-art Triassic baby Pterosaur perched atop the upper-right arch battlement.
    Facing left (looking gently down toward the passing traveler) with warm terracotta head crest,
    folded tan-ochre leathery wings, alert golden eye, and clutching talons.
    """
    w, h = 40, 34
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    col_crest_hi = (224, 114, 54, 255)
    col_crest_mid = (182, 78, 36, 255)
    col_crest_dk = (128, 48, 24, 255)
    col_body_hi = (218, 172, 108, 255)
    col_body_mid = (178, 128, 72, 255)
    col_body_dk = (124, 82, 46, 255)
    col_belly = (242, 218, 168, 255)
    col_wing_hi = (168, 116, 68, 255)
    col_wing_mid = (132, 84, 48, 255)
    col_wing_dk = (88, 52, 32, 255)
    col_beak_hi = (244, 198, 92, 255)
    col_beak_dk = (186, 134, 48, 255)
    col_foot = (146, 98, 46, 255)

    # Back folded wing peak rising behind shoulder
    draw.polygon([(20, 15), (27, 8), (33, 14), (31, 24), (22, 24)], fill=col_wing_dk)
    draw.polygon([(21, 15), (27, 9), (31, 14), (27, 21)], fill=col_wing_mid)

    # Plump perched torso & neck
    draw.polygon([(14, 13), (20, 13), (26, 20), (24, 27), (15, 27), (12, 21)], fill=col_body_mid)
    draw.polygon([(13, 18), (17, 16), (19, 25), (14, 25)], fill=col_belly)
    draw.polygon([(18, 15), (23, 18), (22, 25), (18, 25)], fill=col_body_hi)

    # Front folded wing draped neatly across right flank
    draw.polygon([(19, 17), (28, 11), (35, 19), (30, 27), (21, 26)], fill=col_wing_mid)
    draw.polygon([(21, 17), (28, 12), (32, 18), (26, 22)], fill=col_wing_hi)
    draw.line([(23, 25), (30, 26), (34, 20)], fill=col_wing_dk, width=2)
    # Wing bone ridge highlight
    draw.line([(20, 17), (28, 12), (33, 18)], fill=col_body_hi)

    # Head + iconic swept-back Triassic cranial crest!
    draw.polygon([(12, 9), (19, 8), (26, 4), (24, 11), (18, 14), (12, 14)], fill=col_crest_mid)
    draw.polygon([(14, 9), (25, 5), (23, 9), (16, 11)], fill=col_crest_hi)
    draw.line([(18, 12), (24, 10)], fill=col_crest_dk)

    # Long pointed prehistoric beak facing left
    draw.polygon([(4, 12), (12, 9), (13, 13), (6, 13)], fill=col_beak_hi)
    draw.line([(5, 13), (12, 13)], fill=col_beak_dk)

    # Alert dark eye with tiny amber sparkle
    px = img.load()
    px[14, 10] = (24, 18, 20, 255)
    px[15, 10] = (24, 18, 20, 255)
    px[14, 11] = (24, 18, 20, 255)
    px[15, 11] = (255, 224, 112, 255)

    # Short tapered tail & tiny perched claws gripping the stone battlement
    draw.polygon([(26, 26), (34, 29), (30, 29), (24, 27)], fill=col_body_dk)
    for fx in (16, 21):
        draw.line([(fx, 27), (fx, 30)], fill=col_foot, width=2)
        draw.line([(fx - 2, 31), (fx + 2, 31)], fill=col_foot)

    apply_1px_outline(img, (26, 18, 16, 255))
    img.save(ARCH_DIR / "gate_perched_pterosaur.png")
    print("Saved gate_perched_pterosaur.png (40x34)")


def generate_carved_stone_lantern() -> None:
    """
    44x68 Ornate mossy carved stone lantern tower with pagoda cap, lattice firebox,
    warm amber interior glow, and clinging moss cushions.
    """
    w, h = 44, 68
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bpx = body.load()
    gpx = glow.load()
    cx = 22.0

    for y in range(4, h - 2):
        for x in range(3, w - 3):
            dx = x - cx
            adx = abs(dx)
            in_stone = False
            is_ledge = False
            # Finial lotus bud (y=4..9)
            if 4 <= y <= 9 and adx <= (y - 3) * 0.58:
                in_stone = True
            # Swept stone pagoda roof eaves (y=10..20)
            elif 10 <= y <= 20:
                roof_hw = 3.0 + (y - 9) * 1.48
                if y >= 18:
                    roof_hw += (y - 17) * 0.9
                if adx <= min(18.5, roof_hw):
                    in_stone = True
                    if y in (10, 18):
                        is_ledge = True
            # Lantern firebox housing (y=21..34)
            elif 21 <= y <= 34 and adx <= 10.2:
                in_stone = True
            # Carved overhanging tray pedestal (y=35..39)
            elif 35 <= y <= 39 and adx <= (13.2 if y <= 37 else 11.2):
                in_stone = True
                if y == 35:
                    is_ledge = True
            # Fluted weathered basalt pillar shaft (y=40..56)
            elif 40 <= y <= 56 and adx <= 6.4:
                in_stone = True
            # Stepped heavy base plinth (y=57..65)
            elif 57 <= y <= 60 and adx <= 11.2:
                in_stone = True
                if y == 57:
                    is_ledge = True
            elif 61 <= y <= 65 and adx <= 14.5:
                in_stone = True
                if y == 61:
                    is_ledge = True

            if not in_stone:
                continue

            # Open firebox window (y=23..32, adx<=6.2)
            if 23 <= y <= 32 and adx <= 6.2:
                if abs(dx) < 0.8 or y in (23, 32) or adx > 5.3:
                    # Bronze-wood lattice frame bars
                    bpx[x, y] = BRONZE_DEEP if (y == 32 or dx > 4) else BRONZE_MID
                else:
                    # Warm golden-amber glowing lantern paper/glass!
                    fd = math.hypot(dx / 5.2, (y - 28.0) / 4.2)
                    if fd < 0.42:
                        gc = AMBER_CORE
                    elif fd < 0.72:
                        gc = AMBER_HI
                    else:
                        gc = AMBER_LIT
                    bpx[x, y] = gc
                    gpx[x, y] = (gc[0], gc[1], gc[2], 245)
                continue

            # Stone shading with upper-left warm sunlight & subtle block lines
            n = hash2(x, y, 409)
            sun = clamp(0.48 - (dx / 24.0) * 0.36 + (0.24 if is_ledge else 0.0) + (n - 0.5) * 0.22)
            if y in (45, 51) and adx <= 6.4:
                col = MORTAR_DARK
            elif y <= 7 and adx <= 2.2:
                col = BRONZE_LIT if dx < 0 else BRONZE_MID
            else:
                col = lerp_rgb(BASALT_DARK, BASALT_SUN if is_ledge else BASALT_WARM, sun)
                # Warm golden light spill reflecting onto the lantern tray & roof underside!
                if y in (20, 35, 36) and adx <= 8.5:
                    col = lerp_rgb((col[0], col[1], col[2]), (246, 186, 82), 0.32)
            bpx[x, y] = col

    # Moss cushions on roof, tray ledge, and stepped base
    for idx, (mx, my, mr) in enumerate([(13, 15, 2.8), (29, 16, 2.5), (12, 36, 2.4), (31, 36, 2.2), (11, 61, 2.8), (32, 62, 2.5)]):
        _draw_leaf_cluster(bpx, w, h, mx, my, mr, 920 + idx)

    apply_1px_outline(body, INK_STONE)
    body.save(ARCH_DIR / "carved_stone_lantern_body.png")
    glow.save(ARCH_DIR / "carved_stone_lantern_glow.png")
    print("Saved upgraded carved_stone_lantern body & glow (44x68)")


def generate_route1_signpost() -> None:
    """
    64x48 Weather-worn pixel-art cedar wooden signpost with crisp 'ROUTE 1' lettering
    and a carved bronze spiral ammonite emblem badge crowning the board.
    """
    w, h = 64, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    wood_deep = (58, 36, 22)
    wood_dark = (88, 56, 32)
    wood_mid = (128, 86, 48)
    wood_lit = (164, 114, 64)
    wood_hi = (196, 148, 88)

    # Sturdy tapered wooden post (x=27..36, y=28..45)
    for y in range(28, 46):
        for x in range(27, 37):
            grain = hash2(x // 2, y, 511)
            t = clamp(0.55 - (x - 31.5) * 0.09 + (grain - 0.5) * 0.22 - max(0.0, (y - 38) * 0.04))
            px[x, y] = lerp_rgb(wood_deep, wood_lit, t)

    # Weather-worn horizontal sign board (x=6..57, y=10..30) with notched rustic edges
    for y in range(10, 31):
        for x in range(6, 58):
            # Subtle weathered notch on right side
            if x == 57 and y in (10, 30):
                continue
            if x == 6 and y in (10, 30):
                continue
            is_plank_seam = (y == 20)
            is_top_bevel = (y == 11)
            is_bot_shadow = (y == 29)
            is_frame = (y in (10, 30) or x in (6, 57))
            grain = hash2(x, y // 2, 523)
            if is_frame:
                col = lerp_rgb(wood_deep, wood_dark, 0.5 if y < 20 else 0.15)
            elif is_plank_seam:
                col = (52, 32, 20, 255)
            else:
                base_t = 0.48 + (0.28 if is_top_bevel else 0.0) - (0.26 if is_bot_shadow else 0.0) + (grain - 0.5) * 0.22
                col = lerp_rgb(wood_dark, wood_hi if is_top_bevel else wood_lit, clamp(base_t))
            px[x, y] = col

    # Iron/bronze corner nail rivets
    for nx, ny in ((9, 13), (54, 13), (9, 27), (54, 27)):
        px[nx, ny] = BRONZE_HI
        px[nx + 1, ny + 1] = BRONZE_DEEP

    # Carved bronze spiral ammonite emblem badge mounted at top-center (cx=32, cy=8)
    bcx, bcy = 32, 8
    for dy in range(-6, 7):
        for dx in range(-6, 7):
            d = math.hypot(dx, dy)
            if d > 5.8:
                continue
            nx, ny = bcx + dx, bcy + dy
            if d > 4.6:
                px[nx, ny] = BRONZE_DEEP
            elif d > 3.6:
                px[nx, ny] = BRONZE_HI if (dx + dy < 0) else BRONZE_LIT
            else:
                ang = math.atan2(dy, dx)
                sp = abs(((d * 1.15 - (ang + math.pi) * 0.45) % 2.4) - 1.2)
                px[nx, ny] = BRONZE_HI if sp < 0.48 else BRONZE_DEEP

    # Crisp 5x7 pixel-art lettering: "ROUTE 1"
    glyphs: dict[str, list[str]] = {
        "R": [
            "11110",
            "10001",
            "10001",
            "11110",
            "10100",
            "10010",
            "10001",
        ],
        "O": [
            "01110",
            "10001",
            "10001",
            "10001",
            "10001",
            "10001",
            "01110",
        ],
        "U": [
            "10001",
            "10001",
            "10001",
            "10001",
            "10001",
            "10001",
            "01110",
        ],
        "T": [
            "11111",
            "00100",
            "00100",
            "00100",
            "00100",
            "00100",
            "00100",
        ],
        "E": [
            "11111",
            "10000",
            "10000",
            "11110",
            "10000",
            "10000",
            "11111",
        ],
        " ": [
            "000",
            "000",
            "000",
            "000",
            "000",
            "000",
            "000",
        ],
        "1": [
            "00100",
            "01100",
            "00100",
            "00100",
            "00100",
            "00100",
            "01110",
        ],
    }
    text = "ROUTE 1"
    total_w = sum(len(glyphs[ch][0]) + 1 for ch in text) - 1
    cur_x = (w - total_w) // 2
    base_y = 17
    col_letter = (250, 240, 212, 255)
    col_letter_sh = (46, 28, 16, 255)
    for ch in text:
        rows = glyphs[ch]
        for gy, row_s in enumerate(rows):
            for gx, bit in enumerate(row_s):
                if bit == "1":
                    px[cur_x + gx + 1, base_y + gy + 1] = col_letter_sh
        for gy, row_s in enumerate(rows):
            for gx, bit in enumerate(row_s):
                if bit == "1":
                    px[cur_x + gx, base_y + gy] = col_letter
        cur_x += len(rows[0]) + 1

    # Small tuft of moss & tiny wildflower hugging the post base
    _draw_leaf_cluster(px, w, h, 26, 44, 2.4, 541)
    _draw_leaf_cluster(px, w, h, 38, 44, 2.4, 542)
    px[25, 43] = (252, 216, 74, 255)
    px[39, 43] = (248, 164, 48, 255)

    apply_1px_outline(img, INK_WOOD)
    img.save(ARCH_DIR / "wooden_signpost_route_1.png")
    print("Saved upgraded wooden_signpost_route_1.png (64x48)")


def generate_winding_trail_and_ground_props() -> None:
    """
    Generate organic dithered-edge trail, mossy ground patches, Triassic ferns,
    yellow/orange wildflowers, rustic split-rail fence, and hanging cliff roots/vines.
    """
    # 1. Winding Cobble-to-Dirt Trail (128x192, RGBA with organic dithered edges!)
    tw, th = 128, 192
    trail = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    tpx = trail.load()

    dirt_dark = (122, 92, 58)
    dirt_mid = (162, 126, 82)
    dirt_lit = (196, 158, 106)
    stone_d = (86, 82, 76)
    stone_l = (146, 136, 118)

    for y in range(th):
        # v = 0 at north far end, v = 1 at south arch threshold
        v = y / float(th - 1)
        # Gentle organic winding S-curve entering Route 1!
        curve_cx = tw * 0.5 + math.sin((1.0 - v) * 3.1) * 14.0 * (1.0 - v * 0.72)
        half_w = 24.0 + v * 16.0 + math.sin(y * 0.14) * 2.5

        for x in range(tw):
            dx = abs(x - curve_cx)
            n = hash2(x, y, 601)
            n_coarse = hash2(x // 3, y // 3, 602)
            edge_dist = (dx / half_w) + (n_coarse - 0.5) * 0.22 + (n - 0.5) * 0.12

            # Smooth taper off at far north tip
            north_fade = clamp(y / 14.0)
            if edge_dist > 1.04 or north_fade < 0.15:
                continue

            # Dithered organic alpha transition (zero hard rectangular edge!)
            if edge_dist > 0.86:
                if ((x + y) % 2 == 0 and n > 0.42) or (edge_dist > 0.96 and n < 0.75):
                    continue
                alpha = 185 if edge_dist < 0.94 else 120
            else:
                alpha = int(255 * north_fade)

            # Cobblestones dense near the arch threshold (v > 0.70), tapering into scattered stepping stones along dirt trail!
            is_stone = False
            if v > 0.68:
                # Weathered irregular flagstones transitioning out of archway cobbles
                cell_x = (x + ((y // 9) % 2) * 6) % 13
                cell_y = y % 9
                stone_chance = clamp((v - 0.66) * 2.8)
                cell_h = hash2((x + ((y // 9) % 2) * 6) // 13, y // 9, 615)
                if cell_h < stone_chance and cell_x > 1 and cell_y > 1:
                    is_stone = True
            else:
                # Scattered mossy stepping stones along the winding Route 1 dirt trail
                sc_x = x // 16
                sc_y = y // 18
                sh = hash2(sc_x, sc_y, 625)
                if sh > 0.72 and edge_dist < 0.68:
                    lx = (x % 16) - 8
                    ly = (y % 18) - 9
                    if math.hypot(lx * 0.85, ly * 1.15) < 4.5 + (n - 0.5):
                        is_stone = True

            if is_stone:
                st_t = clamp(0.45 + (n - 0.5) * 0.35 + (0.2 if (y % 9 <= 3) else -0.1))
                c = lerp_rgb(stone_d, stone_l, st_t)
                tpx[x, y] = (c[0], c[1], c[2], alpha)
            else:
                # Rich warm sandy-loam dirt with subtle sun-dapple & pebbles
                dt = clamp(0.48 + (n_coarse - 0.5) * 0.36 + (n - 0.5) * 0.22 - edge_dist * 0.24)
                if n > 0.955 and edge_dist < 0.80:
                    # Tiny pale trail pebble
                    c = lerp_rgb(stone_d, stone_l, 0.75)
                elif edge_dist > 0.76 and n_coarse > 0.52:
                    # Mossy dirt-to-grass border blend
                    c = (78, 102, 54, 255)
                else:
                    c = lerp_rgb(dirt_dark, dirt_lit, dt)
                tpx[x, y] = (c[0], c[1], c[2], alpha)

    trail.save(ARCH_DIR / "route1_gate_winding_trail.png")

    # 2. Multi-tonal Mossy Ground / Clover / Pebbles / Fallen Twigs Patch (64x64)
    pw, ph = 64, 64
    patch = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    ppx = patch.load()
    for y in range(ph):
        for x in range(pw):
            d = math.hypot((x - 31.5) / 29.0, (y - 31.5) / 29.0)
            n = hash2(x, y, 640)
            nc = hash2(x // 4, y // 4, 641)
            if d + (nc - 0.5) * 0.30 > 0.96:
                continue
            if d > 0.78 and ((x + y) % 2 == 0 or n > 0.55):
                continue
            alpha = 185 if d < 0.65 else 115
            if nc > 0.65:
                # Warm golden sunlit meadow moss
                c = lerp_rgb((82, 122, 46), (138, 174, 72), n)
            elif nc < 0.34:
                # Deep lush shaded moss
                c = lerp_rgb((42, 74, 34), (72, 108, 46), n)
            else:
                # Earthy olive moss transition
                c = lerp_rgb((66, 98, 42), (104, 134, 58), n)
            ppx[x, y] = (c[0], c[1], c[2], alpha)
    # Scatter tiny fallen twigs & pebbles inside patch
    pdraw = ImageDraw.Draw(patch)
    pdraw.line([(16, 22), (24, 25)], fill=(96, 68, 42, 210))
    pdraw.line([(38, 42), (45, 39)], fill=(86, 58, 36, 210))
    for px_i, py_i in ((28, 34), (41, 24), (20, 40), (35, 29)):
        pdraw.rectangle([px_i, py_i, px_i + 2, py_i + 1], fill=(122, 114, 102, 220))
        ppx[px_i, py_i] = (164, 154, 136, 230)
    patch.save(ARCH_DIR / "gate_mossy_ground_patch.png")

    # 3. Lush Multi-Frond Triassic Fern Cluster (36x30) matching Cycad Palm benchmark
    fw, fh = 36, 30
    fern = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    fpx = fern.load()
    fronds = [
        (-13, -11, 13, 0.35),
        (-9, -18, 16, 0.22),
        (0, -21, 18, 0.0),
        (9, -18, 16, -0.22),
        (13, -11, 13, -0.35),
        (-6, -12, 11, 0.15),
        (6, -12, 11, -0.15),
    ]
    base_x, base_y = 18.0, 27.0
    for fidx, (tx, ty, steps, droop) in enumerate(fronds):
        for s in range(steps + 1):
            t = s / float(steps)
            fx = base_x + tx * t
            fy = base_y + ty * t + (t * t) * 4.5 * abs(droop)
            # Perpendicular leaf pinnae width tapers smoothly to tip
            lw = max(1.0, math.sin(t * math.pi) * 3.4)
            nx = -ty / max(1.0, math.hypot(tx, ty))
            ny = tx / max(1.0, math.hypot(tx, ty))
            for k in range(-int(lw), int(lw) + 1):
                px_x = int(round(fx + nx * k))
                px_y = int(round(fy + ny * k))
                if not (1 <= px_x < fw - 1 and 1 <= px_y < fh - 1):
                    continue
                if t > 0.62 and (k <= 0 or fidx <= 2):
                    col = MOSS_SUN
                elif t > 0.30:
                    col = MOSS_LIT
                elif t > 0.12:
                    col = MOSS_MID
                else:
                    col = MOSS_DEEP
                fpx[px_x, px_y] = col
    apply_1px_outline(fern, INK_LEAF)
    fern.save(ARCH_DIR / "gate_triassic_fern.png")

    # 4. Yellow & Warm-Orange Triassic Wildflower Cluster (32x24)
    flw, flh = 32, 24
    fl = Image.new("RGBA", (flw, flh), (0, 0, 0, 0))
    flpx = fl.load()
    # Leafy base cushion
    for idx, (lx, ly, lr) in enumerate([(10, 18, 4.5), (16, 17, 5.2), (22, 18, 4.4)]):
        _draw_leaf_cluster(flpx, flw, flh, lx, ly, lr, 660 + idx)
    # Bright golden-yellow & warm sunset-orange blossoms
    blossoms = [
        (8, 12, (255, 224, 72, 255), (218, 124, 24, 255)),
        (14, 9, (255, 198, 56, 255), (186, 86, 18, 255)),
        (19, 13, (255, 232, 92, 255), (214, 132, 26, 255)),
        (24, 11, (248, 162, 46, 255), (168, 68, 16, 255)),
        (12, 16, (255, 214, 68, 255), (196, 104, 20, 255)),
    ]
    for bx, by, pet_col, ctr_col in blossoms:
        # Tiny stem down into foliage
        for sy in range(by + 1, min(flh - 2, by + 6)):
            flpx[bx, sy] = MOSS_MID
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1)):
            if 1 <= bx + dx < flw - 1 and 1 <= by + dy < flh - 1:
                flpx[bx + dx, by + dy] = pet_col
        flpx[bx, by] = ctr_col
    apply_1px_outline(fl, INK_LEAF)
    fl.save(ARCH_DIR / "gate_wildflower_cluster.png")

    # 5. Rustic Low Split-Rail Wooden Fence (76x32) for Left Foreground Hillside
    rw, rh = 76, 32
    rail = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    rpx = rail.load()
    cedar_dk = (74, 48, 28)
    cedar_md = (118, 78, 44)
    cedar_lt = (158, 112, 66)
    cedar_hi = (190, 146, 92)

    # Two rustic horizontal split timber rails (slight hand-hewn curve!)
    for rail_y in (11, 20):
        for x in range(4, rw - 4):
            wobble = int(round(math.sin(x * 0.09 + rail_y) * 0.7))
            for dy in range(4):
                y = rail_y + dy + wobble
                n = hash2(x, y, 675 + rail_y)
                t = clamp((0.85 if dy == 0 else (0.52 if dy == 1 else (0.28 if dy == 2 else 0.08))) + (n - 0.5) * 0.18)
                rpx[x, y] = lerp_rgb(cedar_dk, cedar_hi if dy == 0 else cedar_lt, t)

    # Three rugged upright timber fence posts (x=7..13, 35..41, 63..69)
    for post_cx in (10, 38, 66):
        top_y = 5 + (post_cx % 3)
        for y in range(top_y, 30):
            for x in range(post_cx - 3, post_cx + 4):
                n = hash2(x, y, 680 + post_cx)
                sun = clamp(0.60 - (x - post_cx) * 0.14 + (0.28 if y == top_y else 0.0) + (n - 0.5) * 0.18)
                rpx[x, y] = lerp_rgb(cedar_dk, cedar_hi if y == top_y else cedar_lt, sun)
        # Moss fleck at post foot
        _draw_leaf_cluster(rpx, rw, rh, post_cx - 2, 28, 2.2, 690 + post_cx)
    apply_1px_outline(rail, INK_WOOD)
    rail.save(ARCH_DIR / "gate_split_rail_fence.png")

    # 6. Hanging Cliff Roots & Leafy Ivy Drape (48x56)
    vw, vh = 48, 56
    vines = Image.new("RGBA", (vw, vh), (0, 0, 0, 0))
    vpx = vines.load()
    # Exposed gnarly brown roots gripping top rock lip
    for r_x, r_len, r_dir in ((10, 28, -1), (20, 36, 1), (34, 30, -1)):
        for s in range(r_len):
            rx = int(round(r_x + math.sin(s * 0.20) * 3.0 + r_dir * (s * 0.08)))
            ry = 2 + s
            if 2 <= rx < vw - 2 and 2 <= ry < vh - 2:
                vpx[rx, ry] = (104, 72, 42, 255)
                vpx[rx + 1, ry] = (72, 48, 28, 255)
    # Cascading leafy ivy garlands
    for idx, (sx, slen) in enumerate([(8, 42), (16, 48), (26, 44), (36, 38), (41, 30)]):
        _draw_leaf_cluster(vpx, vw, vh, sx, 5, 4.2, 740 + idx)
        for s in range(4, slen):
            vx = int(round(sx + math.sin(s * 0.24 + idx) * 2.2))
            vy = 3 + s
            if 2 <= vx < vw - 2 and 2 <= vy < vh - 2:
                vpx[vx, vy] = MOSS_DEEP
                if s % 5 == 0:
                    _draw_leaf_cluster(vpx, vw, vh, vx, vy, 2.8 if s < slen * 0.65 else 2.0, 760 + idx * 17 + s)
    apply_1px_outline(vines, INK_LEAF)
    vines.save(ARCH_DIR / "gate_cliff_roots_vines.png")
    print("Saved winding trail, mossy patch, ferns, wildflowers, split-rail fence & cliff vines")


def generate_route_fanfare_wav() -> None:
    """
    Synthesize a gentle, upbeat Pokemon-style warm celesta/harp Route 1 transition fanfare
    (1.10s, 44.1kHz stereo 16-bit PCM): ascending D major 9th adventure landmark chime.
    """
    sr = 44100
    dur = 1.15
    n_samples = int(sr * dur)
    left = [0.0] * n_samples
    right = [0.0] * n_samples

    # Upbeat, warm Pokemon-inspired adventure cadence: D5 -> E5 -> F#5 -> A5 -> D6 (+ warm D4/A4 harp chord)
    notes = [
        # (start_sec, freq_hz, amp, decay_sec, pan)
        (0.00, 293.66, 0.16, 0.60, -0.25),  # D4 warm harp root
        (0.00, 587.33, 0.24, 0.34, -0.15),  # D5
        (0.11, 659.25, 0.22, 0.34, 0.05),   # E5
        (0.22, 739.99, 0.25, 0.38, -0.10),  # F#5
        (0.34, 880.00, 0.28, 0.48, 0.15),   # A5
        (0.46, 440.00, 0.15, 0.62, -0.20),  # A4 warm support
        (0.46, 1174.66, 0.30, 0.66, 0.08),  # D6 bright landmark sparkle!
        (0.50, 1479.98, 0.12, 0.56, 0.25),  # F#6 soft celesta shimmer
    ]

    for start_s, freq, amp, decay_s, pan in notes:
        i0 = int(start_s * sr)
        length = min(n_samples - i0, int((decay_s * 3.2) * sr))
        pan_l = math.cos((pan + 1.0) * math.pi * 0.25)
        pan_r = math.sin((pan + 1.0) * math.pi * 0.25)
        for k in range(length):
            t = k / float(sr)
            attack = min(1.0, t / 0.008)
            env = attack * math.exp(-t / decay_s)
            # Warm bell/harp tone: fundamental + soft 2nd harmonic + crystalline 3rd harmonic sparkle
            val = (
                math.sin(2.0 * math.pi * freq * t) * 0.72
                + math.sin(2.0 * math.pi * (freq * 2.0) * t) * 0.20 * math.exp(-t * 6.0)
                + math.sin(2.0 * math.pi * (freq * 3.0) * t) * 0.08 * math.exp(-t * 11.0)
            )
            s_val = val * env * amp
            left[i0 + k] += s_val * pan_l
            right[i0 + k] += s_val * pan_r

    out_path = SFX_DIR / "route_fanfare.wav"
    with wave.open(str(out_path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for i in range(n_samples):
            l_i = int(clamp(left[i], -0.95, 0.95) * 32767.0)
            r_i = int(clamp(right[i], -0.95, 0.95) * 32767.0)
            frames += struct.pack("<hh", l_i, r_i)
        wf.writeframes(bytes(frames))
    print(f"Saved {out_path} ({dur:.2f}s stereo 44.1kHz)")


if __name__ == "__main__":
    generate_north_gate_arch()
    generate_perched_pterosaur()
    generate_carved_stone_lantern()
    generate_route1_signpost()
    generate_winding_trail_and_ground_props()
    generate_route_fanfare_wav()
