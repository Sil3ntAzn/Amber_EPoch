"""Generate handcrafted HD-2D pixel-art assets for the Title Screen 100% Polish Pass:
1. assets/props/grounded_amber_crystal_cluster.png  (52x56 basalt-nestled faceted honey-amber crystals)
2. assets/props/starter_contact_shadow.png          (40x24 grounded soft-feathered contact shadow)
3. assets/ui/title_capture_orb_empty.png            (14x14 dimmed Capture-Orb emblem for empty party slots)
4. assets/ui/title_cursor_triangle.png              (8x9 crisp golden pixel-art menu cursor triangle)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
OUT_CRYSTAL = ROOT / "assets" / "props" / "grounded_amber_crystal_cluster.png"
OUT_SHADOW = ROOT / "assets" / "props" / "starter_contact_shadow.png"
OUT_EMPTY_ORB = ROOT / "assets" / "ui" / "title_capture_orb_empty.png"
OUT_CURSOR = ROOT / "assets" / "ui" / "title_cursor_triangle.png"


def _add_dark_outline(img: Image.Image, outline_rgba: tuple[int, int, int, int]) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 180:
                continue
            touch = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    touch = True
                    break
            if touch:
                dst[x, y] = outline_rgba
    return out


def _draw_crystal_prism(
    img: Image.Image,
    base_cx: float,
    base_y: float,
    tip_cx: float,
    tip_y: float,
    half_w: float,
    tip_drop: float,
) -> None:
    """Draw a crisp faceted hexagonal amber crystal prism with straight chisel planes."""
    w, h = img.size
    px = img.load()

    # Colors: rich translucent honey-amber (zero blown-out white fire look!)
    col_outline = (58, 24, 12, 255)
    col_dark = (124, 48, 16, 255)       # Right/shadow facet
    col_deep = (176, 74, 18, 255)       # Lower/inner depth
    col_mid = (224, 122, 26, 255)       # Center honey-amber face
    col_lit = (244, 174, 46, 255)       # Sunlit left-front facet
    col_bevel = (255, 224, 134, 255)    # Warm cream-gold top ridge edge

    # Compute key vertices of the slanted hexagonal crystal prism
    dx = tip_cx - base_cx
    dy = tip_y - base_y
    length = max(1.0, math.hypot(dx, dy))
    # Unit normal pointing right
    nx = -dy / length
    ny = dx / length

    # Shoulder sits tip_drop pixels below tip along axis
    t_sh = max(0.18, 1.0 - (tip_drop / length))
    sh_cx = base_cx + dx * t_sh
    sh_cy = base_y + dy * t_sh

    # Polygon: base_left -> sh_left -> tip -> sh_right -> base_right
    poly = [
        (base_cx - nx * half_w * 1.05, base_y - ny * half_w * 1.05),
        (sh_cx - nx * half_w, sh_cy - ny * half_w),
        (tip_cx, tip_y),
        (sh_cx + nx * half_w, sh_cy + ny * half_w),
        (base_cx + nx * half_w * 1.05, base_y + ny * half_w * 1.05),
    ]

    # Rasterize prism mask cleanly on a scratch buffer
    mask_img = Image.new("L", (w, h), 0)
    mdraw = ImageDraw.Draw(mask_img)
    mdraw.polygon(poly, fill=255)
    mpx = mask_img.load()

    # Fill faceted shading inside the crystal prism
    for y in range(h):
        for x in range(w):
            if mpx[x, y] < 128:
                continue
            # Project (x, y) onto axis (u: 0 at base -> 1 at tip) and lateral (v: -1 left -> +1 right)
            rx = x - base_cx
            ry = y - base_y
            u = (rx * dx + ry * dy) / (length * length)
            v = (rx * nx + ry * ny) / max(1.0, half_w)

            # 3 crisp longitudinal facets + sunlit angled chisel tip!
            if u >= t_sh:
                # Chisel tip pyramid: left face catches warm gold sunset light, right face darker honey
                if v < -0.10:
                    c = col_bevel if (u > t_sh + 0.08 and v > -0.65) else col_lit
                elif v < 0.28:
                    c = col_lit if u > t_sh + 0.12 else col_mid
                else:
                    c = col_deep
            else:
                # Shaft facets: left facet lit, center facet translucent honey, right facet deep amber
                if v < -0.34:
                    c = col_lit if u > 0.25 else col_mid
                    # Delicate 1px ridge highlight right along the left-center crease
                    if -0.44 < v < -0.26 and u > 0.35:
                        c = col_bevel
                elif v < 0.36:
                    # Center facet smoothly deepens toward the basalt socket
                    if u > 0.65:
                        c = col_lit if ((x + y) % 3 == 0) else col_mid
                    elif u > 0.28:
                        c = col_mid
                    else:
                        c = col_deep
                    # Subtle internal crystalline fracture glint
                    if abs(u - 0.56) < 0.04 and abs(v - 0.05) < 0.22:
                        c = col_bevel
                else:
                    c = col_deep if u > 0.45 else col_dark

            px[x, y] = c

    # Crisp 1px dark-amber outline around this prism so overlapping prisms separate cleanly!
    for y in range(h):
        for x in range(w):
            if mpx[x, y] >= 128:
                continue
            adj = False
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ax, ay = x + ox, y + oy
                if 0 <= ax < w and 0 <= ay < h and mpx[ax, ay] >= 128:
                    adj = True
                    break
            if adj:
                px[x, y] = col_outline


def build_grounded_amber_crystal_cluster() -> None:
    w, h = 52, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 1. Back basalt rock shelf (dark grounded stone framing rear of crystal nest)
    back_rocks = [
        [(6, 46), (9, 36), (17, 33), (24, 38), (22, 49), (8, 50)],
        [(28, 37), (37, 32), (45, 37), (47, 47), (39, 51), (27, 48)],
    ]
    for poly in back_rocks:
        draw.polygon(poly, fill=(52, 46, 58, 255))
    # Rim highlights on rear stones
    draw.line([(10, 36), (17, 34), (22, 37)], fill=(96, 84, 92, 255))
    draw.line([(30, 36), (37, 33), (43, 36)], fill=(104, 88, 92, 255))

    # 2. Faceted honey-amber crystal prisms emerging from the rock nest (back -> front)
    # Left angled prism
    _draw_crystal_prism(img, base_cx=18.5, base_y=43.0, tip_cx=11.0, tip_y=18.0, half_w=4.3, tip_drop=7.0)
    # Right angled prism
    _draw_crystal_prism(img, base_cx=34.0, base_y=43.0, tip_cx=41.5, tip_y=17.0, half_w=4.5, tip_drop=7.5)
    # Tall central hero hexagonal prism (slight natural lean)
    _draw_crystal_prism(img, base_cx=25.5, base_y=44.5, tip_cx=26.5, tip_y=8.5, half_w=5.6, tip_drop=9.0)
    # Foreground smaller left crystal tooth
    _draw_crystal_prism(img, base_cx=20.0, base_y=46.0, tip_cx=16.5, tip_y=29.0, half_w=3.2, tip_drop=5.0)
    # Foreground smaller right crystal tooth
    _draw_crystal_prism(img, base_cx=31.5, base_y=46.5, tip_cx=35.5, tip_y=28.0, half_w=3.4, tip_drop=5.5)

    # 3. Grounded foreground stepped basalt rock cradle wrapping firmly around crystal bases!
    col_rock_dark = (38, 34, 44, 255)
    col_rock_mid = (62, 56, 68, 255)
    col_rock_lit = (98, 86, 94, 255)
    col_rock_warm = (138, 102, 72, 255)  # Warm amber bounce-light reflected onto stone cradle!
    col_moss_dark = (52, 78, 36, 255)
    col_moss_lit = (92, 128, 52, 255)

    # Left foreground basalt boulder
    draw.polygon([(4, 48), (8, 41), (16, 39), (22, 44), (20, 52), (9, 53), (4, 51)], fill=col_rock_mid)
    draw.polygon([(4, 48), (9, 53), (20, 52), (22, 44), (16, 47), (8, 47)], fill=col_rock_dark)
    draw.line([(9, 41), (16, 40), (20, 43)], fill=col_rock_lit)
    draw.point([(18, 42), (19, 43), (17, 41)], fill=col_rock_warm)

    # Center low cradle stone
    draw.polygon([(18, 51), (21, 44), (31, 43), (35, 48), (33, 53), (20, 53)], fill=col_rock_mid)
    draw.polygon([(18, 51), (20, 53), (33, 53), (35, 48), (28, 49), (21, 49)], fill=col_rock_dark)
    draw.line([(22, 44), (30, 44)], fill=col_rock_warm)
    draw.line([(23, 45), (29, 45)], fill=col_rock_lit)

    # Right foreground basalt boulder
    draw.polygon([(32, 52), (34, 43), (42, 40), (48, 45), (47, 51), (41, 53)], fill=col_rock_mid)
    draw.polygon([(32, 52), (41, 53), (47, 51), (48, 45), (42, 48), (35, 48)], fill=col_rock_dark)
    draw.line([(35, 43), (42, 41), (46, 44)], fill=col_rock_lit)
    draw.point([(34, 44), (35, 44), (36, 43)], fill=col_rock_warm)

    # Moss & tiny grass blades anchoring rock base into the grass ridge
    for mx, my in [(7, 45), (8, 44), (9, 45), (10, 46), (41, 46), (42, 45), (43, 46), (44, 47)]:
        draw.point((mx, my), fill=col_moss_dark)
    for mx, my in [(8, 43), (9, 44), (42, 44), (43, 45)]:
        draw.point((mx, my), fill=col_moss_lit)

    # Tiny pebble chips on the grass floor left & right
    draw.rectangle([2, 50, 4, 52], fill=col_rock_dark)
    draw.point((3, 50), fill=col_rock_lit)
    draw.rectangle([48, 50, 50, 52], fill=col_rock_dark)
    draw.point((49, 50), fill=col_rock_lit)

    # Subtle overall 1px dark basalt outline around entire outer silhouette
    img = _add_dark_outline(img, (28, 22, 32, 255))

    OUT_CRYSTAL.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_CRYSTAL)
    print(f"Saved {OUT_CRYSTAL} ({img.size})")


def build_starter_contact_shadow() -> None:
    """Rich, soft-feathered dark contact shadow ellipse for grounding HD-2D cliff creatures."""
    w, h = 40, 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    rx = w * 0.44
    ry = h * 0.40

    for y in range(h):
        for x in range(w):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            d = math.hypot(dx, dy)
            if d >= 1.0:
                continue
            # Stepped pixel-art-friendly soft radial falloff (deep dark forest-obsidian tint)
            if d < 0.50:
                alpha = 236
            elif d < 0.72:
                alpha = 184
            elif d < 0.88:
                alpha = 114
            else:
                # Subtle outer checkerboard dither for crisp HD-2D transition
                alpha = 56 if ((x + y) % 2 == 0) else 28
            px[x, y] = (6, 10, 14, alpha)

    OUT_SHADOW.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_SHADOW)
    print(f"Saved {OUT_SHADOW} ({img.size})")


def build_empty_capture_orb_icon() -> None:
    """Crisp 14x14 muted hammered-gold / obsidian Capture-Orb emblem for empty Continue card slots."""
    s = 14
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = img.load()
    cx = 6.5
    cy = 6.5

    col_outline = (24, 26, 36, 235)
    col_top = (116, 98, 66, 190)       # Subtle muted antique bronze-gold upper dome
    col_top_hi = (158, 134, 88, 210)   # Tiny top-left glint
    col_bottom = (64, 68, 84, 175)     # Muted slate-ivory lower dome
    col_band = (26, 28, 38, 235)       # Center seam band
    col_clasp = (168, 140, 86, 220)    # Center release ring
    col_center = (42, 44, 58, 230)

    for y in range(s):
        for x in range(s):
            d = math.hypot(x - cx, y - cy)
            if d > 6.15:
                continue
            if d > 5.05:
                px[x, y] = col_outline
                continue
            # Center clasp
            if d <= 1.25:
                px[x, y] = col_center
            elif d <= 2.35:
                px[x, y] = col_clasp
            elif abs(y - cy) <= 0.75:
                px[x, y] = col_band
            elif y < cy:
                px[x, y] = col_top
            else:
                px[x, y] = col_bottom

    # Crisp 2px specular highlight on upper-left dome
    px[4, 3] = col_top_hi
    px[3, 4] = col_top_hi

    OUT_EMPTY_ORB.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_EMPTY_ORB)
    print(f"Saved {OUT_EMPTY_ORB} ({img.size})")


def build_cursor_triangle_icon() -> None:
    """Crisp 8x9 pixel-art beveled golden triangle pointer for the active Main Menu choice."""
    w, h = 8, 9
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    col_out = (20, 14, 10, 255)
    col_hi = (255, 236, 152, 255)
    col_mid = (248, 182, 54, 255)
    col_lo = (196, 118, 26, 255)

    # Horizontal span per row for a crisp centered right-pointing triangle
    spans = {
        1: (1, 2),
        2: (1, 3),
        3: (1, 5),
        4: (1, 6),
        5: (1, 5),
        6: (1, 3),
        7: (1, 2),
    }
    for y, (x0, x1) in spans.items():
        for x in range(x0, x1 + 1):
            if y <= 2 or (y == 3 and x <= 3):
                px[x, y] = col_hi
            elif y >= 6 or (y == 5 and x >= 4):
                px[x, y] = col_lo
            else:
                px[x, y] = col_mid

    img = _add_dark_outline(img, col_out)
    OUT_CURSOR.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_CURSOR)
    print(f"Saved {OUT_CURSOR} ({img.size})")


if __name__ == "__main__":
    build_grounded_amber_crystal_cluster()
    build_starter_contact_shadow()
    build_empty_capture_orb_icon()
    build_cursor_triangle_icon()
