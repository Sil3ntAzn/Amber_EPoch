#!/usr/bin/env python3
"""
Handcrafted HD-2D Pixel-Art Foliage, Tree, Vine & Shoreline Asset Generator
for Amber Epoch (Octopath Traveler x Pokemon BW2 aesthetic).
Produces crisp nearest-neighbor RGBA PNGs with 1px dark-tinted outlines,
multi-tone emerald/olive/warm-amber shading, and zero white halos.
"""

import math
import os
import random
from PIL import Image, ImageDraw

OUT_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\props\hd2d_foliage"
os.makedirs(OUT_DIR, exist_ok=True)


def add_dark_outline(img: Image.Image, outline_rgba=(22, 30, 24, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            touch = False
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 128:
                    touch = True
                    break
            if touch:
                dst[x, y] = outline_rgba
    return out


def shade_leaf_cluster(img: Image.Image, palette, seed=1, dither=True):
    """Apply directional top-left sunlight + pixel leaf dither onto an alpha mask."""
    rng = random.Random(seed)
    w, h = img.size
    px = img.load()
    # Find bounding box of opaque pixels
    min_x, max_x, min_y, max_y = w, 0, h, 0
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 128:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    span_x = max(1, max_x - min_x)
    span_y = max(1, max_y - min_y)

    c_deep, c_dark, c_mid, c_hi, c_rim = palette
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a <= 128:
                continue
            # Use encoded brightness channel (r/255) combined with global top-left sun
            local_h = r / 255.0
            nx = (x - min_x) / span_x
            ny = (y - min_y) / span_y
            sun = (1.0 - ny) * 0.56 + (1.0 - nx) * 0.24 + local_h * 0.42
            if dither:
                checker = 0.045 if ((x + y) % 2 == 0) else -0.045
                sun += checker + rng.uniform(-0.055, 0.055)
            if sun >= 0.88:
                col = c_rim
            elif sun >= 0.70:
                col = c_hi
            elif sun >= 0.50:
                col = c_mid
            elif sun >= 0.34:
                col = c_dark
            else:
                col = c_deep
            px[x, y] = col


def draw_soft_tuft(draw: ImageDraw.ImageDraw, cx, cy, rx, ry, val=160):
    draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(val, val, val, 255))


def make_cycad_trunk() -> Image.Image:
    w, h = 48, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    # Slightly curved stout prehistoric cycad trunk with flared roots & diamond bark scales
    bark_deep = (58, 36, 22, 255)
    bark_dark = (88, 56, 34, 255)
    bark_mid = (124, 82, 48, 255)
    bark_hi = (158, 110, 66, 255)
    moss = (66, 108, 48, 255)
    moss_hi = (98, 146, 62, 255)

    for y in range(18, 61):
        t = (y - 18) / 42.0  # 0 top -> 1 base
        cx = 24.0 + math.sin(t * 2.1) * 2.2
        half_w = 5.4 + t * 3.4 + (3.2 * (t ** 4))
        for x in range(int(cx - half_w - 1), int(cx + half_w + 2)):
            if x < 1 or x >= w - 1:
                continue
            dx = (x - cx) / max(1.0, half_w)
            if abs(dx) > 1.0:
                continue
            # Diamond cycad leaf-scar pattern
            row = (y // 4)
            shift = 2 if (row % 2 == 0) else 0
            diamond = ((x + shift) % 5 == 0) or (y % 4 == 0)
            light = -dx * 0.65 + (0.18 if not diamond else -0.26)
            if y > 55 and ((x + y) % 3 == 0):
                px[x, y] = moss_hi if dx < 0.0 else moss
            elif light > 0.35:
                px[x, y] = bark_hi
            elif light > 0.02:
                px[x, y] = bark_mid
            elif light > -0.30:
                px[x, y] = bark_dark
            else:
                px[x, y] = bark_deep

    # Subtle flared root toes at bottom
    d = ImageDraw.Draw(img)
    d.ellipse((12, 55, 22, 62), fill=bark_mid)
    d.ellipse((26, 56, 36, 62), fill=bark_dark)
    d.ellipse((15, 57, 32, 62), fill=bark_dark)
    # Moss tufts around base
    for mx, my in ((14, 57), (15, 56), (17, 58), (30, 58), (31, 57)):
        px[mx, my] = moss_hi

    # Warm golden-amber prehistoric cycad seed cone nested in the crown
    cone_pal = [
        (134, 72, 18, 255),
        (184, 112, 26, 255),
        (228, 158, 42, 255),
        (252, 208, 92, 255),
    ]
    for y in range(11, 22):
        for x in range(19, 30):
            dx = (x - 24.0) / 4.8
            dy = (y - 16.5) / 5.2
            if dx * dx + dy * dy <= 1.0:
                scale_band = ((x + y) % 2 == 0)
                s = -dx * 0.5 - dy * 0.35 + (0.18 if scale_band else -0.15)
                if s > 0.30:
                    px[x, y] = cone_pal[3]
                elif s > 0.02:
                    px[x, y] = cone_pal[2]
                elif s > -0.25:
                    px[x, y] = cone_pal[1]
                else:
                    px[x, y] = cone_pal[0]

    return add_dark_outline(img, (28, 20, 14, 255))


def draw_pinnate_frond(img: Image.Image, sx, sy, angle_deg, length, curve, leaflets, pal):
    """Draw a feathery, arching prehistoric cycad palm frond with individual pixel leaflets."""
    px = img.load()
    w, h = img.size
    ang = math.radians(angle_deg)
    c_deep, c_dark, c_mid, c_hi, c_stem = pal
    steps = int(length * 2.2)
    for i in range(steps + 1):
        t = i / max(1, steps)
        # Arching spine curve
        a = ang + curve * (t ** 1.35)
        bx = sx + math.cos(a) * (length * t)
        by = sy + math.sin(a) * (length * t) + (t * t) * 8.0
        ix, iy = int(round(bx)), int(round(by))
        if 1 <= ix < w - 1 and 1 <= iy < h - 1:
            px[ix, iy] = c_stem

        # Feathery leaflets radiating off both sides of the spine
        if i >= 4 and (i % max(1, int(steps / leaflets)) == 0):
            envelope = math.sin(t * math.pi) ** 0.72
            lf_len = max(2.0, envelope * 9.5)
            perp_a = a + math.pi * 0.44
            perp_b = a - math.pi * 0.44
            for side, pa in ((1, perp_a), (-1, perp_b)):
                lsteps = int(lf_len * 1.8)
                for j in range(1, lsteps + 1):
                    lt = j / max(1, lsteps)
                    lx = int(round(bx + math.cos(pa) * (lf_len * lt)))
                    ly = int(round(by + math.sin(pa) * (lf_len * lt) + lt * 1.4))
                    if 1 <= lx < w - 1 and 1 <= ly < h - 1:
                        if lt > 0.72 and side < 0:
                            col = c_hi
                        elif lt < 0.35:
                            col = c_dark if side > 0 else c_mid
                        else:
                            col = c_mid if side > 0 else c_hi
                        if t > 0.75:
                            col = c_dark if side > 0 else c_mid
                        px[lx, ly] = col
                        if ly + 1 < h - 1 and j < lsteps:
                            px[lx, ly + 1] = c_deep if side > 0 else c_dark


def make_cycad_fronds_layer(layer_kind: str) -> Image.Image:
    if layer_kind == "back":
        w, h = 84, 54
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = (
            (24, 52, 34, 255),
            (36, 78, 46, 255),
            (54, 108, 56, 255),
            (78, 134, 68, 255),
            (94, 128, 62, 255),
        )
        cx, cy = 42, 32
        for ang, ln, crv in (
            (-168, 35, -0.30), (-142, 32, -0.22), (-112, 28, -0.10),
            (-68, 28, 0.10), (-38, 32, 0.22), (-12, 35, 0.30),
        ):
            draw_pinnate_frond(img, cx, cy, ang, ln, crv, 11, pal)
        return add_dark_outline(img, (18, 34, 22, 255))

    if layer_kind == "front":
        w, h = 86, 56
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = (
            (34, 72, 38, 255),
            (54, 108, 48, 255),
            (86, 146, 58, 255),
            (132, 184, 76, 255),
            (156, 192, 84, 255),
        )
        cx, cy = 43, 30
        for ang, ln, crv in (
            (176, 34, -0.28), (-154, 33, -0.25), (-126, 28, -0.15),
            (-54, 28, 0.15), (-26, 33, 0.25), (4, 34, 0.28),
            (152, 25, -0.18), (28, 25, 0.18),
        ):
            draw_pinnate_frond(img, cx, cy, ang, ln, crv, 12, pal)
        return add_dark_outline(img, (20, 38, 22, 255))

    # Top sunlit crown burst + golden-amber seed tip glow
    w, h = 68, 44
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pal = (
        (46, 94, 44, 255),
        (76, 134, 54, 255),
        (114, 174, 68, 255),
        (164, 208, 92, 255),
        (194, 218, 104, 255),
    )
    cx, cy = 34, 28
    for ang, ln, crv in (
        (-160, 25, -0.22), (-132, 24, -0.16), (-98, 21, -0.05),
        (-82, 21, 0.05), (-48, 24, 0.16), (-20, 25, 0.22),
    ):
        draw_pinnate_frond(img, cx, cy, ang, ln, crv, 9, pal)
    return add_dark_outline(img, (24, 44, 24, 255))


def make_pine_trunk() -> Image.Image:
    w, h = 48, 72
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c_deep = (46, 30, 20, 255)
    c_dark = (74, 48, 30, 255)
    c_mid = (104, 68, 42, 255)
    c_hi = (134, 92, 56, 255)
    moss = (72, 114, 48, 255)
    for y in range(26, 68):
        t = (y - 26) / 41.0
        cx = 24.0 + math.sin(t * 1.4) * 1.0
        hw = 4.2 + t * 2.8 + 4.4 * (t ** 4.5)
        for x in range(int(cx - hw - 1), int(cx + hw + 2)):
            if x < 1 or x >= w - 1:
                continue
            dx = (x - cx) / max(1.0, hw)
            if abs(dx) > 1.0:
                continue
            ridge = ((x + (y // 5)) % 3 == 0)
            l = -dx * 0.7 + (0.14 if ridge else -0.14)
            if y > 62 and (x + y) % 3 == 0:
                px[x, y] = moss
            elif l > 0.32:
                px[x, y] = c_hi
            elif l > 0.02:
                px[x, y] = c_mid
            elif l > -0.32:
                px[x, y] = c_dark
            else:
                px[x, y] = c_deep
    return add_dark_outline(img, (24, 18, 12, 255))


def draw_leaf_tuft_cluster(img: Image.Image, cx, cy, rx, ry, pal, seed=1, jagged=False):
    """Draw a handcrafted pixel-art bough/foliage cluster with dark undersides and serrated leaf tips."""
    rng = random.Random(seed)
    px = img.load()
    w, h = img.size
    c_deep, c_dark, c_mid, c_hi, c_rim = pal
    for y in range(max(2, int(cy - ry - 3)), min(h - 2, int(cy + ry + 4))):
        for x in range(max(2, int(cx - rx - 3)), min(w - 2, int(cx + rx + 4))):
            dx = (x - cx) / max(1.0, rx)
            dy = (y - cy) / max(1.0, ry)
            ang = math.atan2(dy, dx)
            # Organic leaf-edge serration (pine needles vs scalloped broadleaf clusters)
            if jagged:
                edge = 1.0 + 0.16 * math.sin(ang * 9.0 + seed) + (0.14 if dy > 0.25 else 0.0) * math.cos(x * 1.1)
                if dy < -0.1:
                    edge -= abs(dx) * 0.22 # Tapered conifer crown silhouette
            else:
                edge = 1.0 + 0.12 * math.sin(ang * 7.0 + seed) + 0.06 * math.cos(ang * 13.0)
            dist = dx * dx + dy * dy
            if dist > edge * edge:
                continue
            # Rich Gen 5 leaf-ball lighting: bright sunlit top-left crown, deep shadowed bottom crescent
            sun = -dy * 0.62 - dx * 0.28 + (1.0 - math.sqrt(min(1.0, dist))) * 0.28
            dither = 0.055 if ((x + y) % 2 == 0) else -0.055
            sun += dither + rng.uniform(-0.06, 0.06)
            if sun >= 0.72:
                col = c_rim
            elif sun >= 0.44:
                col = c_hi
            elif sun >= 0.10:
                col = c_mid
            elif sun >= -0.22:
                col = c_dark
            else:
                col = c_deep
            px[x, y] = col


def make_pine_canopy(layer_kind: str) -> Image.Image:
    if layer_kind == "back":
        w, h = 92, 78
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = [
            (20, 42, 32, 255),
            (30, 62, 42, 255),
            (46, 86, 52, 255),
            (66, 112, 62, 255),
            (92, 138, 72, 255),
        ]
        # Draw bottom-to-top so upper boughs naturally overlap lower dark pockets!
        boughs = [
            (20, 60, 16, 11, 1), (46, 61, 22, 12, 2), (72, 60, 16, 11, 3),
            (26, 46, 17, 11, 4), (66, 46, 17, 11, 5), (46, 44, 21, 12, 6),
            (32, 31, 15, 10, 7), (60, 31, 15, 10, 8), (46, 29, 17, 11, 9),
            (46, 15, 14, 11, 10),
        ]
        for cx, cy, rx, ry, sd in boughs:
            draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=10 + sd, jagged=True)
        return add_dark_outline(img, (16, 28, 22, 255))

    if layer_kind == "mid":
        w, h = 88, 72
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = [
            (26, 54, 36, 255),
            (42, 82, 46, 255),
            (68, 118, 56, 255),
            (102, 154, 68, 255),
            (142, 188, 86, 255),
        ]
        boughs = [
            (21, 55, 15, 10, 1), (44, 56, 20, 11, 2), (67, 55, 15, 10, 3),
            (26, 42, 15, 10, 4), (62, 42, 15, 10, 5), (44, 40, 19, 11, 6),
            (32, 28, 14, 9, 7), (56, 28, 14, 9, 8), (44, 26, 15, 10, 9),
            (44, 13, 12, 10, 10),
        ]
        for cx, cy, rx, ry, sd in boughs:
            draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=30 + sd, jagged=True)
        return add_dark_outline(img, (18, 34, 22, 255))

    w, h = 78, 62
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pal = [
        (36, 72, 40, 255),
        (58, 106, 50, 255),
        (92, 148, 62, 255),
        (134, 184, 78, 255),
        (178, 214, 104, 255),
    ]
    boughs = [
        (24, 47, 13, 8, 1), (54, 47, 13, 8, 2), (39, 46, 15, 9, 3),
        (27, 35, 13, 8, 4), (51, 35, 13, 8, 5), (39, 33, 15, 9, 6),
        (39, 21, 13, 8, 7), (39, 11, 10, 8, 8),
    ]
    for cx, cy, rx, ry, sd in boughs:
        draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=50 + sd, jagged=True)
    return add_dark_outline(img, (20, 38, 22, 255))


def make_broadleaf_canopy(layer_kind: str) -> Image.Image:
    if layer_kind == "back":
        w, h = 92, 70
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = [
            (24, 48, 32, 255),
            (38, 74, 44, 255),
            (58, 104, 52, 255),
            (86, 136, 62, 255),
            (118, 166, 76, 255),
        ]
        blobs = [
            (22, 46, 16, 13, 1), (46, 48, 21, 14, 2), (70, 46, 16, 13, 3),
            (26, 30, 17, 14, 4), (66, 30, 17, 14, 5), (46, 26, 20, 15, 6),
            (46, 16, 16, 11, 7),
        ]
        for cx, cy, rx, ry, sd in blobs:
            draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=70 + sd, jagged=False)
        return add_dark_outline(img, (18, 32, 22, 255))

    if layer_kind == "mid":
        w, h = 88, 66
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        pal = [
            (34, 66, 38, 255),
            (56, 100, 48, 255),
            (86, 140, 58, 255),
            (128, 176, 72, 255),
            (174, 208, 96, 255),
        ]
        blobs = [
            (24, 43, 15, 12, 1), (44, 45, 19, 13, 2), (64, 43, 15, 12, 3),
            (27, 28, 15, 12, 4), (61, 28, 15, 12, 5), (44, 24, 18, 13, 6),
            (44, 15, 15, 10, 7),
        ]
        for cx, cy, rx, ry, sd in blobs:
            draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=90 + sd, jagged=False)
        return add_dark_outline(img, (20, 36, 22, 255))

    w, h = 76, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pal = [
        (46, 84, 42, 255),
        (76, 124, 52, 255),
        (116, 166, 66, 255),
        (160, 200, 86, 255),
        (210, 228, 118, 255),
    ]
    blobs = [
        (23, 36, 13, 10, 1), (53, 36, 13, 10, 2), (38, 35, 16, 11, 3),
        (28, 23, 13, 10, 4), (48, 23, 13, 10, 5), (38, 18, 14, 10, 6),
    ]
    for cx, cy, rx, ry, sd in blobs:
        draw_leaf_tuft_cluster(img, cx, cy, rx, ry, pal, seed=110 + sd, jagged=False)
    return add_dark_outline(img, (22, 40, 22, 255))


def make_hanging_vines(variant: int) -> Image.Image:
    w, h = 36, 52 if variant == 0 else 60
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(101 + variant * 17)
    c_dark = (32, 66, 36, 255)
    c_mid = (58, 106, 48, 255)
    c_hi = (98, 148, 62, 255)
    c_bud = (224, 168, 56, 255)

    strands = [(7, h - 10), (15, h - 4), (22, h - 14), (29, h - 8)] if variant == 0 else [(6, h - 14), (13, h - 6), (21, h - 4), (28, h - 16)]
    for sx, slen in strands:
        for y in range(2, slen):
            ox = int(round(math.sin(y * 0.22 + sx) * 1.4))
            vx = max(2, min(w - 3, sx + ox))
            px[vx, y] = c_dark if (y % 2 == 0) else c_mid
            if y % 4 == 0:
                side = -1 if ((y // 4 + sx) % 2 == 0) else 1
                lx = max(1, min(w - 2, vx + side))
                lx2 = max(1, min(w - 2, vx + side * 2))
                px[lx, y] = c_hi if side < 0 else c_mid
                px[lx, min(h - 2, y + 1)] = c_mid
                px[lx2, min(h - 2, y + 1)] = c_hi if side < 0 else c_dark
                if rng.random() < 0.16 and y > 10:
                    px[lx2, y] = c_bud
    # Top leafy overhang header
    d = ImageDraw.Draw(img)
    for hx in range(4, w - 4, 5):
        d.ellipse((hx - 3, 1, hx + 3, 7), fill=c_mid)
        px[hx, 2] = c_hi
    return add_dark_outline(img, (18, 32, 20, 255))


def make_cliff_moss_lip() -> Image.Image:
    w, h = 64, 18
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(211)
    c_deep = (34, 66, 36, 255)
    c_mid = (62, 108, 48, 255)
    c_hi = (98, 148, 62, 255)
    c_rim = (138, 180, 78, 255)
    for x in range(1, w - 1):
        drop = 5 + int(round((math.sin(x * 0.35) * 0.5 + 0.5) * 6.0)) + rng.randint(0, 3)
        drop = min(h - 2, drop)
        for y in range(1, drop):
            if y <= 2:
                col = c_rim if (x % 2 == 0) else c_hi
            elif y < drop - 2:
                col = c_hi if ((x + y) % 3 == 0) else c_mid
            else:
                col = c_deep
            px[x, y] = col
    return add_dark_outline(img, (20, 34, 22, 255))


def make_reeds_cattails(variant: int) -> Image.Image:
    w, h = 40, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c_dark = (34, 72, 42, 255)
    c_mid = (62, 114, 54, 255)
    c_hi = (106, 158, 70, 255)
    cat_dk = (84, 48, 28, 255)
    cat_md = (122, 72, 40, 255)
    cat_hi = (154, 98, 58, 255)

    blades = [
        (10, 45, -0.18, 26, False),
        (15, 45, -0.08, 36, True),
        (20, 45, 0.02, 32, False),
        (25, 45, 0.09, 38, True),
        (30, 45, 0.20, 24, False),
        (18, 45, -0.14, 22, False),
        (27, 45, 0.16, 28, False),
    ] if variant == 0 else [
        (9, 45, -0.22, 28, False),
        (14, 45, -0.10, 38, True),
        (21, 45, 0.04, 34, True),
        (28, 45, 0.14, 30, False),
        (32, 45, 0.24, 22, False),
        (17, 45, -0.02, 25, False),
    ]

    for sx, sy, lean, length, has_cat in blades:
        for i in range(length):
            t = i / max(1, length - 1)
            x = int(round(sx + lean * (i ** 1.12)))
            y = sy - i
            if 2 <= x < w - 2 and 2 <= y < h - 1:
                col = c_hi if t > 0.65 else (c_mid if t > 0.28 else c_dark)
                px[x, y] = col
                if t < 0.55 and x + 1 < w - 2:
                    px[x + 1, y] = c_dark
        if has_cat:
            cx = int(round(sx + lean * ((length - 7) ** 1.12)))
            cy = sy - (length - 7)
            for dy in range(-5, 4):
                for dx in range(-1, 2):
                    tx, ty = cx + dx, cy + dy
                    if 1 <= tx < w - 1 and 1 <= ty < h - 1:
                        px[tx, ty] = cat_hi if dx < 0 else (cat_md if dx == 0 else cat_dk)
            # Tiny spike tip above cattail
            for dy in range(-8, -5):
                if 1 <= cy + dy < h - 1:
                    px[cx, cy + dy] = c_hi

    return add_dark_outline(img, (18, 34, 24, 255))


def make_lily_pad(with_blossom: bool) -> Image.Image:
    w, h = 28, 22
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 14.0, 12.0
    c_dk = (38, 86, 46, 255)
    c_md = (68, 128, 60, 255)
    c_hi = (108, 166, 78, 255)
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            dx = (x - cx) / 10.5
            dy = (y - cy) / 7.2
            if dx * dx + dy * dy <= 1.0:
                # Classic V-notch slice on right side
                if dx > 0.15 and abs(dy) < dx * 0.42:
                    continue
                s = -dx * 0.45 - dy * 0.45
                if s > 0.25:
                    px[x, y] = c_hi
                elif s > -0.15:
                    px[x, y] = c_md
                else:
                    px[x, y] = c_dk
    if with_blossom:
        # Delicate cream & coral-pink Mesozoic water lily blossom
        b_dk = (212, 134, 142, 255)
        b_md = (242, 184, 186, 255)
        b_hi = (254, 244, 228, 255)
        b_gold = (248, 198, 68, 255)
        for ox, oy, col in (
            (-3, -2, b_dk), (-2, -3, b_md), (0, -4, b_hi), (2, -3, b_md), (3, -2, b_dk),
            (-2, -1, b_md), (-1, -2, b_hi), (0, -2, b_gold), (1, -2, b_hi), (2, -1, b_md),
            (-1, -1, b_hi), (0, -1, b_gold), (1, -1, b_md),
        ):
            px[13 + ox, 11 + oy] = col
    return add_dark_outline(img, (18, 42, 28, 255))


def make_mossy_stone() -> Image.Image:
    w, h = 34, 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c_deep = (58, 62, 68, 255)
    c_dark = (88, 92, 98, 255)
    c_mid = (122, 126, 130, 255)
    c_hi = (158, 160, 160, 255)
    m_dk = (52, 94, 44, 255)
    m_hi = (98, 146, 62, 255)
    for y in range(4, 22):
        for x in range(3, 31):
            dx = (x - 17.0) / 13.0
            dy = (y - 14.0) / 7.8
            if dx * dx + dy * dy + 0.12 * math.sin(x * 0.5) <= 1.0:
                l = -dx * 0.4 - dy * 0.65
                if dy < -0.25 and dx < 0.35 and ((x + y) % 2 == 0 or dy < -0.45):
                    px[x, y] = m_hi if l > 0.25 else m_dk
                elif l > 0.32:
                    px[x, y] = c_hi
                elif l > 0.0:
                    px[x, y] = c_mid
                elif l > -0.32:
                    px[x, y] = c_dark
                else:
                    px[x, y] = c_deep
    return add_dark_outline(img, (24, 28, 30, 255))


def main():
    assets = {
        "cycad_trunk.png": make_cycad_trunk(),
        "cycad_fronds_back.png": make_cycad_fronds_layer("back"),
        "cycad_fronds_front.png": make_cycad_fronds_layer("front"),
        "cycad_fronds_top.png": make_cycad_fronds_layer("top"),
        "triassic_pine_trunk.png": make_pine_trunk(),
        "triassic_pine_canopy_back.png": make_pine_canopy("back"),
        "triassic_pine_canopy_mid.png": make_pine_canopy("mid"),
        "triassic_pine_canopy_front.png": make_pine_canopy("front"),
        "triassic_broadleaf_canopy_back.png": make_broadleaf_canopy("back"),
        "triassic_broadleaf_canopy_mid.png": make_broadleaf_canopy("mid"),
        "triassic_broadleaf_canopy_front.png": make_broadleaf_canopy("front"),
        "hanging_vines_a.png": make_hanging_vines(0),
        "hanging_vines_b.png": make_hanging_vines(1),
        "cliff_moss_lip.png": make_cliff_moss_lip(),
        "reeds_cattails_a.png": make_reeds_cattails(0),
        "reeds_cattails_b.png": make_reeds_cattails(1),
        "lily_pad_plain.png": make_lily_pad(False),
        "lily_pad_blossom.png": make_lily_pad(True),
        "mossy_stone_sprite.png": make_mossy_stone(),
    }
    for fname, im in assets.items():
        path = os.path.join(OUT_DIR, fname)
        im.save(path)
        print(f"SAVED {fname} ({im.size[0]}x{im.size[1]})")


if __name__ == "__main__":
    main()
