#!/usr/bin/env python3
"""
Amber Epoch — High-Craft 32x32 Pixel-Art Antiquarian Relic Sprite Generator.
Generates detailed 32x32 TEXTURE_FILTER_NEAREST PNGs for:
  - Legendary Orbs: red_orb (Omega), blue_orb (Alpha), jade_orb (Delta + ozone wisps)
  - Origin Relics: adamant_crystal, lustrous_globe, griseous_core (faceted + antimatter ring)
  - All 17 Arceus Multitype Plates (carved beveled stone tablets + unique embossed symbols + corner rivets)
  - Apex Relics: mewtwonite_x, mewtwonite_y, ultranecrozium_relic, suppressor_armor, shadow_core
Also exports a 4x-scaled contact sheet to _visual_check/antiquarian_relics_sheet.png for visual QA.
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path
from typing import Callable, Dict, List, Tuple

RGBA = Tuple[int, int, int, int]
Grid = List[List[RGBA]]

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ICONS_DIR = PROJECT_ROOT / "assets" / "ui" / "icons"
VISUAL_DIR = PROJECT_ROOT / "_visual_check"

BAYER2 = (
    (0.0, 0.5),
    (0.75, 0.25),
)


def hex_rgba(h: str, a: int = 255) -> RGBA:
    s = h.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def lerp_col(c1: RGBA, c2: RGBA, t: float) -> RGBA:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        int(round(c1[3] + (c2[3] - c1[3]) * t)),
    )


def blend_over(dst: RGBA, src: RGBA) -> RGBA:
    if src[3] <= 0:
        return dst
    if src[3] >= 255 or dst[3] <= 0:
        return src
    sa = src[3] / 255.0
    da = dst[3] / 255.0
    oa = sa + da * (1.0 - sa)
    if oa <= 1e-6:
        return (0, 0, 0, 0)
    r = int(round((src[0] * sa + dst[0] * da * (1.0 - sa)) / oa))
    g = int(round((src[1] * sa + dst[1] * da * (1.0 - sa)) / oa))
    b = int(round((src[2] * sa + dst[2] * da * (1.0 - sa)) / oa))
    return (min(255, r), min(255, g), min(255, b), min(255, int(round(oa * 255.0))))


def new_grid(w: int = 32, h: int = 32) -> Grid:
    return [[(0, 0, 0, 0) for _ in range(w)] for _ in range(h)]


def put(g: Grid, x: int, y: int, col: RGBA) -> None:
    if 0 <= y < len(g) and 0 <= x < len(g[0]):
        g[y][x] = blend_over(g[y][x], col)


def set_px(g: Grid, x: int, y: int, col: RGBA) -> None:
    if 0 <= y < len(g) and 0 <= x < len(g[0]):
        g[y][x] = col


def write_png(path: Path, grid: Grid) -> None:
    h = len(grid)
    w = len(grid[0])
    raw = bytearray()
    for row in grid:
        raw.append(0)
        for r, g, b, a in row:
            raw.extend((r, g, b, a))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def add_tinted_outline(g: Grid, outline_col: RGBA) -> Grid:
    h, w = len(g), len(g[0])
    out = [row[:] for row in g]
    for y in range(h):
        for x in range(w):
            if g[y][x][3] > 20:
                continue
            has_solid = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and g[ny][nx][3] > 20:
                    has_solid = True
                    break
            if has_solid:
                out[y][x] = outline_col
    return out


def stamp_bitmap(g: Grid, ox: int, oy: int, rows: List[str], palette: Dict[str, RGBA]) -> None:
    for r_idx, line in enumerate(rows):
        for c_idx, ch in enumerate(line):
            col = palette.get(ch)
            if col is not None:
                put(g, ox + c_idx, oy + r_idx, col)


def draw_polished_orb(
    outline: RGBA,
    bands: Tuple[RGBA, RGBA, RGBA, RGBA],  # darkest -> mid-dark -> mid-bright -> brightest
    rim_col: RGBA,
    rune_rows: List[str],
    rune_glow: RGBA,
    rune_core: RGBA,
    radius: float = 11.4,
    cx: float = 15.5,
    cy: float = 15.5,
    extra_fn: Callable[[Grid], None] | None = None,
) -> Grid:
    """Renders a 32x32 4-step dithered gemstone orb with rim-light, 2px white glint, and glowing inner rune."""
    g = new_grid(32, 32)
    b0, b1, b2, b3 = bands
    lx, ly = cx - 4.0, cy - 4.5

    # 1. Volumetric 4-band shaded glass sphere with subtle Bayer 2x2 band dithering
    for y in range(32):
        for x in range(32):
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            if r > radius:
                continue
            # Depth-curved sphere illumination
            nz = math.sqrt(max(0.0, 1.0 - (r / radius) ** 2))
            nx = dx / radius
            ny = dy / radius
            # Primary key light from upper-left
            dot_key = max(0.0, min(1.0, -nx * 0.56 - ny * 0.62 + nz * 0.68))
            # Secondary radial lift near center core for inner luminescence
            core_glow = max(0.0, 1.0 - (r / (radius * 0.85))) * 0.22
            val = max(0.0, min(0.999, dot_key * 0.86 + core_glow))
            # Ordered 2x2 Bayer dither across 4 shading bands
            dith = (BAYER2[y % 2][x % 2] - 0.375) * 0.14
            v = max(0.0, min(0.999, val + dith))
            if v < 0.28:
                col = b0
            elif v < 0.54:
                col = b1
            elif v < 0.78:
                col = b2
            else:
                col = b3

            # Bright curved rim-light arc along the bottom-right crescent
            if r >= radius - 2.3 and r <= radius - 0.65:
                ang = math.atan2(dy, dx)
                if 0.22 <= ang <= 1.48:
                    col = lerp_col(col, rim_col, 0.78)
                elif -2.65 <= ang <= -1.25 and r >= radius - 1.55:
                    col = lerp_col(col, b3, 0.45)

            set_px(g, x, y, col)

    # 2. Inner translucent depth darken ring just inside edge for glass thickness
    for y in range(32):
        for x in range(32):
            r = math.hypot(x - cx, y - cy)
            if radius - 1.15 <= r <= radius:
                dx, dy = x - cx, y - cy
                ang = math.atan2(dy, dx)
                if not (0.25 <= ang <= 1.45):
                    g[y][x] = lerp_col(g[y][x], b0, 0.55)

    # 3. Suspended canon rune with soft 1px colored halo glow
    if rune_rows:
        rh = len(rune_rows)
        rw = len(rune_rows[0])
        ox = int(round(cx - rw * 0.5 + 0.5))
        oy = int(round(cy - rh * 0.5 + 0.5))
        # Glow halo pass
        for ry in range(rh):
            for rx in range(rw):
                if rune_rows[ry][rx] != ".":
                    for ddx, ddy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        put(g, ox + rx + ddx, oy + ry + ddy, (rune_glow[0], rune_glow[1], rune_glow[2], 145))
        # Crisp bright rune core pass
        stamp_bitmap(g, ox, oy, rune_rows, {"#": rune_core, "+": rune_glow})

    # 4. Crisp 2px white specular glint on upper-left glass dome + soft reflection pixel
    glint_x, glint_y = int(round(cx - 5.5)), int(round(cy - 6.0))
    put(g, glint_x - 1, glint_y + 1, (255, 255, 255, 115))
    put(g, glint_x + 2, glint_y - 1, (255, 255, 255, 130))
    put(g, glint_x + 1, glint_y + 2, (255, 255, 255, 95))
    set_px(g, glint_x, glint_y, (255, 255, 255, 255))
    set_px(g, glint_x + 1, glint_y, (255, 255, 255, 255))
    set_px(g, glint_x, glint_y + 1, (255, 255, 255, 255))
    set_px(g, glint_x + 1, glint_y + 1, lerp_col((255, 255, 255, 255), b3, 0.25))
    # Tiny secondary glint dot
    set_px(g, glint_x - 2, glint_y + 3, (255, 255, 255, 210))

    # 5. Crisp 1px dark-tinted outline around the sphere
    g = add_tinted_outline(g, outline)

    # 6. Optional exterior effects (e.g., Jade Orb swirling ozone wisps)
    if extra_fn is not None:
        extra_fn(g)

    return g


def make_red_orb() -> Grid:
    # Unmistakable Omega (Ω) rune suspended in molten magma-red sphere
    omega = [
        "...#####...",
        "..##+++##..",
        ".##.....##.",
        ".##.....##.",
        ".##.....##.",
        "..##...##..",
        "...##.##...",
        ".####.####.",
        ".###...###.",
    ]
    return draw_polished_orb(
        outline=hex_rgba("#38080C"),
        bands=(hex_rgba("#761016"), hex_rgba("#BD1C22"), hex_rgba("#EE4026"), hex_rgba("#FF8C36")),
        rim_col=hex_rgba("#FFD26E"),
        rune_rows=omega,
        rune_glow=hex_rgba("#FFBA3C"),
        rune_core=hex_rgba("#FFFCE0"),
    )


def make_blue_orb() -> Grid:
    # Unmistakable Alpha (α) rune suspended in deep sapphire ocean sphere
    alpha = [
        "..####...##",
        ".##++##.##.",
        "##....###..",
        "##.....##..",
        "##.....##..",
        "##....###..",
        ".##++##.##.",
        "..####...##",
    ]
    return draw_polished_orb(
        outline=hex_rgba("#08163A"),
        bands=(hex_rgba("#0E3074"), hex_rgba("#1A5EC2"), hex_rgba("#34A2FA"), hex_rgba("#8AE2FF")),
        rim_col=hex_rgba("#C2F8FF"),
        rune_rows=alpha,
        rune_glow=hex_rgba("#52DCFF"),
        rune_core=hex_rgba("#F2FFFF"),
    )


def make_jade_orb() -> Grid:
    # Unmistakable Delta (Δ) rune + swirling emerald ozone wisps curling outside the rim!
    delta = [
        ".....#.....",
        "....###....",
        "...##+##...",
        "...##.##...",
        "..##...##..",
        "..##...##..",
        ".##.....##.",
        ".#########.",
        ".#########.",
    ]

    def add_ozone_wisps(g: Grid) -> None:
        wisp_hi = hex_rgba("#D4FFE8", 235)
        wisp_mid = hex_rgba("#4AF2A0", 210)
        wisp_dim = hex_rgba("#168E5A", 180)
        # Upper-left curling ozone ribbon
        for x, y, c in [
            (2, 12, wisp_dim), (2, 11, wisp_mid), (3, 10, wisp_hi), (4, 8, wisp_hi),
            (5, 6, wisp_mid), (7, 4, wisp_hi), (9, 3, wisp_mid), (11, 2, wisp_dim),
            (3, 13, wisp_dim), (6, 5, wisp_dim),
            # Lower-right curling ozone ribbon
            (29, 19, wisp_dim), (29, 20, wisp_mid), (28, 21, wisp_hi), (27, 23, wisp_hi),
            (26, 25, wisp_mid), (24, 27, wisp_hi), (22, 28, wisp_mid), (20, 29, wisp_dim),
            (28, 18, wisp_dim), (25, 26, wisp_dim),
            # Floating emerald sparkle motes
            (26, 6, wisp_hi), (27, 7, wisp_mid), (5, 25, wisp_hi), (4, 24, wisp_mid),
        ]:
            put(g, x, y, c)

    return draw_polished_orb(
        outline=hex_rgba("#062A1B"),
        bands=(hex_rgba("#0D5A3B"), hex_rgba("#1B965E"), hex_rgba("#3CE088"), hex_rgba("#9EFFC6")),
        rim_col=hex_rgba("#C8FFE0"),
        rune_rows=delta,
        rune_glow=hex_rgba("#5CFFAC"),
        rune_core=hex_rgba("#F2FFF8"),
        radius=10.6,
        extra_fn=add_ozone_wisps,
    )


def make_adamant_crystal() -> Grid:
    """Tall multi-faceted diamond crystal with internal cyan-white refraction lines & steel mounts."""
    g = new_grid(32, 32)
    outline = hex_rgba("#091936")
    c_deep = hex_rgba("#12366E")
    c_mid = hex_rgba("#226CC8")
    c_bright = hex_rgba("#4EC8FF")
    c_hi = hex_rgba("#B4F4FF")
    c_white = hex_rgba("#F4FFFF")
    steel_dk = hex_rgba("#384862")
    steel_lt = hex_rgba("#A2B8D4")

    # Elongated octagonal diamond silhouette centered at x=15.5, y=15.5
    for y in range(3, 29):
        # Asymmetric diamond height profile (tapered crown, wider shoulder, sharp bottom point)
        if y < 12:
            half_w = (y - 2.5) * 1.05
        elif y <= 19:
            half_w = 10.0 - abs(y - 14.5) * 0.25
        else:
            half_w = (29.0 - y) * 0.96
        for x in range(32):
            dx = x - 15.5
            if abs(dx) > half_w:
                continue
            # Determine which crystal facet plane (x, y) lies on
            dy = y - 15.5
            inner_diamond = (abs(dx) / 5.4 + abs(dy) / 8.8) <= 1.0
            if inner_diamond:
                # Central prism table facet with diagonal sheen
                t = (-dx * 0.55 - dy * 0.45 + 6.5) / 13.0
                dith = (BAYER2[y % 2][x % 2] - 0.375) * 0.14
                v = t + dith
                col = c_hi if v > 0.62 else (c_bright if v > 0.36 else c_mid)
            else:
                # 4 beveled outer side facets (upper-left brightest, lower-right deepest!)
                if dx < 0 and dy < 0:
                    col = c_hi if (dx + dy) < -8.0 else c_bright
                elif dx >= 0 and dy < 0:
                    col = c_bright if (y % 2 == 0 and dx < 5.0) else c_mid
                elif dx < 0 and dy >= 0:
                    col = c_mid if (x + y) % 2 == 0 else c_deep
                else:
                    col = c_deep

            # Crisp internal light refraction lines along facet ridges!
            ridge_d = abs(abs(dx) / 5.4 + abs(dy) / 8.8 - 1.0)
            if ridge_d < 0.11:
                col = c_white if (dx <= 0 and dy <= 2) else lerp_col(col, c_hi, 0.70)
            elif abs(dx) < 0.7 and y >= 4 and y <= 26:
                # Subtle central vertical light spine
                col = lerp_col(col, c_white, 0.55 if y < 16 else 0.30)
            elif abs(dy + 1.5) < 0.65 and abs(dx) <= half_w - 1.0:
                col = lerp_col(col, c_hi, 0.50)

            set_px(g, x, y, col)

    # Dialga steel chevron collar clasp near the lower waist
    for x in range(9, 23):
        dy_c = abs(x - 15.5) * 0.35
        yy = int(round(20.5 + dy_c))
        if g[yy][x][3] > 0:
            set_px(g, x, yy, steel_lt if x < 16 else steel_dk)
            if yy + 1 < 30 and g[yy + 1][x][3] > 0:
                set_px(g, x, yy + 1, steel_dk)

    # Crisp 2px specular glint on upper-left crown facet + crown tip star
    set_px(g, 13, 8, c_white)
    set_px(g, 14, 8, c_white)
    set_px(g, 13, 9, c_white)
    set_px(g, 14, 9, c_hi)
    set_px(g, 15, 5, c_white)
    set_px(g, 16, 5, c_white)

    g = add_tinted_outline(g, outline)
    # Subtle outer crystal sparkle motes
    put(g, 6, 7, hex_rgba("#D8FAFF", 220))
    put(g, 25, 11, hex_rgba("#7CE2FF", 200))
    return g


def make_lustrous_globe() -> Grid:
    """Multi-faceted iridescent pearl-magenta celestial orb with internal facet lines & gold equatorial band."""
    g = new_grid(32, 32)
    outline = hex_rgba("#300A30")
    p_dk = hex_rgba("#5A146C")
    p_mid = hex_rgba("#A232A8")
    p_rose = hex_rgba("#E468D0")
    p_hi = hex_rgba("#FAB8EE")
    p_white = hex_rgba("#FFF8FF")
    gold_hi = hex_rgba("#FFF0A6")
    gold_mid = hex_rgba("#E8A438")
    gold_dk = hex_rgba("#8C5418")

    cx, cy, rad = 15.5, 15.5, 11.2
    for y in range(32):
        for x in range(32):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            if r > rad:
                continue
            nz = math.sqrt(max(0.0, 1.0 - (r / rad) ** 2))
            dot = max(0.0, min(1.0, -(dx / rad) * 0.56 - (dy / rad) * 0.60 + nz * 0.66))
            dith = (BAYER2[y % 2][x % 2] - 0.375) * 0.14
            v = dot + dith
            if v < 0.28:
                col = p_dk
            elif v < 0.54:
                col = p_mid
            elif v < 0.78:
                col = p_rose
            else:
                col = p_hi

            # Internal diamond-cut refraction lines (faceted pearl prism!)
            d_oct = max(abs(dx), abs(dy), (abs(dx) + abs(dy)) * 0.72)
            if abs(d_oct - 6.6) < 0.65:
                col = lerp_col(col, p_white, 0.58)
            elif abs(abs(dx) - abs(dy)) < 0.55 and r < 8.6:
                col = lerp_col(col, p_hi, 0.45)

            # Rim-light crescent
            ang = math.atan2(dy, dx)
            if rad - 2.2 <= r <= rad - 0.65 and 0.20 <= ang <= 1.50:
                col = lerp_col(col, p_hi, 0.75)

            # Diagonal golden celestial band curving across the globe
            band_y = cy + dx * 0.26 + 1.2 * math.cos(dx / 6.0)
            if abs(y - band_y) < 1.15:
                col = gold_hi if dx < -2 else (gold_mid if dx < 5 else gold_dk)

            set_px(g, x, y, col)

    # Central glowing pearl star clasp on the equatorial band
    for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
        set_px(g, 15 + dx, 16 + dy, p_white if (dx == 0 and dy == 0) else gold_hi)

    # Crisp 2px specular glint top-left
    set_px(g, 10, 9, p_white)
    set_px(g, 11, 9, p_white)
    set_px(g, 10, 10, p_white)
    set_px(g, 11, 10, p_hi)
    set_px(g, 8, 12, p_white)

    g = add_tinted_outline(g, outline)
    put(g, 26, 6, hex_rgba("#FFD8FA", 210))
    put(g, 5, 25, hex_rgba("#F67CE2", 190))
    return g


def make_griseous_core() -> Grid:
    """Faceted dark-obsidian & crimson-amethyst diamond core with a floating tilted antimatter halo ring!"""
    g = new_grid(32, 32)
    outline = hex_rgba("#160824")
    c_void = hex_rgba("#241438")
    c_plum = hex_rgba("#52206C")
    c_ruby = hex_rgba("#C82854")
    c_glow = hex_rgba("#FF6488")
    c_core = hex_rgba("#FFE2EC")
    ring_hi = hex_rgba("#FFE278")
    ring_mid = hex_rgba("#D88A2C")
    ring_vio = hex_rgba("#C852FF")

    cx, cy = 15.5, 15.5

    def ring_point(t_deg: float) -> Tuple[float, float, float]:
        rad = math.radians(t_deg)
        # Tilted 3D ellipse around the core
        rx = math.cos(rad) * 13.0
        ry = math.sin(rad) * 4.4
        tilt = math.radians(-26.0)
        px = cx + rx * math.cos(tilt) - ry * math.sin(tilt)
        py = cy + rx * math.sin(tilt) + ry * math.cos(tilt)
        z = math.sin(rad)  # < 0 behind crystal, >= 0 in front
        return px, py, z

    # 1. Back half of the floating antimatter ring (z < 0)
    for deg in range(0, 360, 2):
        px, py, z = ring_point(float(deg))
        if z < 0.0:
            ix, iy = int(round(px)), int(round(py))
            put(g, ix, iy, ring_vio)
            put(g, ix, iy - 1, (ring_vio[0], ring_vio[1], ring_vio[2], 140))

    # 2. Multi-faceted obsidian-ruby crystal core
    crystal = new_grid(32, 32)
    for y in range(4, 28):
        if y < 14:
            half_w = (y - 3.5) * 0.85
        elif y <= 18:
            half_w = 8.8
        else:
            half_w = (28.0 - y) * 0.88
        for x in range(32):
            dx = x - cx
            if abs(dx) > half_w:
                continue
            dy = y - cy
            inner = (abs(dx) / 4.2 + abs(dy) / 7.4) <= 1.0
            if inner:
                t = (-dx * 0.5 - dy * 0.4 + 4.5) / 9.0
                col = c_glow if t > 0.65 else (c_ruby if t > 0.35 else c_plum)
            else:
                if dx < 0 and dy < 0:
                    col = c_ruby if (dx + dy) > -7.5 else c_plum
                elif dx >= 0 and dy < 0:
                    col = c_plum
                else:
                    col = c_void
            # Internal crimson refraction lines
            ridge = abs(abs(dx) / 4.2 + abs(dy) / 7.4 - 1.0)
            if ridge < 0.12:
                col = c_core if (dx <= 0 and dy <= 0) else c_glow
            elif abs(dx) < 0.65 and 6 <= y <= 25:
                col = lerp_col(col, c_glow, 0.55)
            set_px(crystal, x, y, col)

    # Crisp 2px specular glint on core
    set_px(crystal, 13, 10, c_core)
    set_px(crystal, 14, 10, c_core)
    set_px(crystal, 13, 11, c_glow)
    crystal = add_tinted_outline(crystal, outline)

    for y in range(32):
        for x in range(32):
            if crystal[y][x][3] > 0:
                g[y][x] = crystal[y][x]

    # 3. Front half of the floating antimatter ring (z >= 0) crossing cleanly in front!
    for deg in range(0, 360, 2):
        px, py, z = ring_point(float(deg))
        if z >= 0.0:
            ix, iy = int(round(px)), int(round(py))
            put(g, ix, iy + 1, outline)
            put(g, ix, iy, ring_hi if (deg % 24 < 12) else ring_mid)
            if z > 0.6:
                put(g, ix, iy - 1, (ring_vio[0], ring_vio[1], ring_vio[2], 180))

    # Antimatter corner sparks
    put(g, 5, 22, ring_hi)
    put(g, 26, 9, ring_vio)
    return g


# --- ALL 17 ARCEUS MULTITYPE PLATES (Carved Beveled Stone Tablets + Unique Embossed Symbols) ---
PLATE_SPECS: Dict[str, Tuple[str, str, str, str, List[str]]] = {
    # id: (outline, dark_stone, mid_stone, bright_bevel, 11x11 symbol bitmap)
    "flame_plate": ("#381008", "#7E2414", "#C84220", "#FF9A48", [
        ".....#.....",
        "....###....",
        "...##.##...",
        "..##..###..",
        ".##.###.##.",
        ".##.#.#.##.",
        ".##.#.#.##.",
        "..##...##..",
        "...#####...",
        "....###....",
    ]),
    "splash_plate": ("#081E3E", "#164A8A", "#2C82DA", "#8AE2FF", [
        ".....#.....",
        "....###....",
        "...##.##...",
        "..##...##..",
        ".##..#..##.",
        ".##.###.##.",
        ".##.###.##.",
        ".###...###.",
        "..#######..",
        "...#####...",
    ]),
    "zap_plate": ("#382806", "#886410", "#D8A820", "#FFF278", [
        "......####.",
        ".....####..",
        "....###....",
        "...###.....",
        "..#######..",
        "..#######..",
        ".....###...",
        "....###....",
        "...###.....",
        "..##.......",
    ]),
    "meadow_plate": ("#0B2C16", "#1C6630", "#38A84C", "#9EF898", [
        "......####.",
        "....######.",
        "...###.###.",
        "..###.#.##.",
        ".###.#.##..",
        ".##.#.###..",
        ".##.###....",
        ".#####.....",
        ".##........",
        "#..........",
    ]),
    "icicle_plate": ("#0A2638", "#206484", "#54B8DC", "#D8FAFF", [
        ".....#.....",
        "..#..#..#..",
        "...#.###...",
        ".#.#####.#.",
        "..###.###..",
        "#####.#####",
        "..###.###..",
        ".#.#####.#.",
        "...###.#...",
        "..#..#..#..",
    ]),
    "fist_plate": ("#340E0C", "#76221C", "#B84030", "#F69878", [
        "...#####...",
        "..#######..",
        ".##.#.#.##.",
        ".##.#.#.##.",
        ".#########.",
        ".#########.",
        "..#######..",
        "...#####...",
        "...#####...",
        "....###....",
    ]),
    "toxic_plate": ("#240A34", "#581C7A", "#963CC2", "#E294FF", [
        "...#####...",
        "..#######..",
        ".##.###.##.",
        ".##.###.##.",
        ".#########.",
        "..#######..",
        "....###....",
        "..##...##..",
        ".###...###.",
        "..#.....#..",
    ]),
    "earth_plate": ("#2C1C0C", "#6A4824", "#B2823E", "#F4D288", [
        ".....#.....",
        "....###....",
        "...#####...",
        "..###.###..",
        ".###...###.",
        ".##.###.##.",
        "##.#####.##",
        "###########",
        "###########",
        "...........",
    ]),
    "sky_plate": ("#142042", "#3A5498", "#7494E8", "#D0E2FF", [
        "........###",
        "......#####",
        "....#######",
        "..#####.##.",
        ".####.###..",
        "###.###....",
        "##.###.....",
        ".####......",
        "..##.......",
        "...........",
    ]),
    "mind_plate": ("#360C24", "#862258", "#DC488C", "#FFA6D2", [
        "...#####...",
        ".###...###.",
        "##..###..##",
        "#..##.##..#",
        "#..#####..#",
        "#..##.##..#",
        "##..###..##",
        ".###...###.",
        "...#####...",
        "...........",
    ]),
    "insect_plate": ("#202C0A", "#546E16", "#8CB426", "#D8F478", [
        "..#.....#..",
        "...#...#...",
        "..#######..",
        ".##.###.##.",
        "###.###.###",
        "###.###.###",
        ".##.###.##.",
        "..#######..",
        "...##.##...",
        "..#.....#..",
    ]),
    "stone_plate": ("#2A2212", "#685430", "#A68C50", "#EAD6A2", [
        "....###....",
        "..#######..",
        ".####.####.",
        "###..#..###",
        "##..###..##",
        "###..#..###",
        ".####.####.",
        "..#######..",
        "....###....",
        "...........",
    ]),
    "spooky_plate": ("#160E2A", "#3A2864", "#684EA4", "#BCA8F8", [
        "...#####...",
        "..#######..",
        ".#########.",
        ".##.###.##.",
        ".#########.",
        ".#########.",
        ".#########.",
        ".##.###.##.",
        ".#...#...#.",
        "...........",
    ]),
    "draco_plate": ("#160E3C", "#36268E", "#624EE8", "#B6AEFF", [
        ".##.....##.",
        ".###...###.",
        "..#######..",
        "..##.#.##..",
        "...#####...",
        "...##.##...",
        "..###.###..",
        "..##...##..",
        "...##.##...",
        "....###....",
    ]),
    "dread_plate": ("#100D16", "#2E2638", "#544864", "#A498B8", [
        "....#####..",
        "..#######..",
        ".#####.....",
        ".####......",
        ".####......",
        ".####......",
        ".#####.....",
        "..#######..",
        "....#####..",
        "...........",
    ]),
    "iron_plate": ("#1C222C", "#4E5A6C", "#8898AE", "#DDE6F2", [
        "...#####...",
        "..#######..",
        ".##.....##.",
        "##..###..##",
        "##.##.##.##",
        "##..###..##",
        ".##.....##.",
        "..#######..",
        "...#####...",
        "...........",
    ]),
    "pixie_plate": ("#3A142C", "#963E74", "#E67CC0", "#FFD4F2", [
        ".....#.....",
        ".....#.....",
        "....###....",
        "...#####...",
        "#####.#####",
        "...#####...",
        "....###....",
        ".....#.....",
        ".....#.....",
        "...........",
    ]),
}


def make_arceus_plate(spec: Tuple[str, str, str, str, List[str]]) -> Grid:
    """Renders a 32x32 carved beveled stone Arceus Plate with 4 metallic corner rivets & embossed symbol."""
    outline_h, dk_h, mid_h, hi_h, sym_rows = spec
    outline = hex_rgba(outline_h)
    dk = hex_rgba(dk_h)
    mid = hex_rgba(mid_h)
    hi = hex_rgba(hi_h)
    glow = lerp_col(hi, (255, 255, 255, 255), 0.58)
    rivet_hi = hex_rgba("#FFF2B8")
    rivet_mid = hex_rgba("#C8903C")
    rivet_dk = hex_rgba("#4A3012")

    g = new_grid(32, 32)
    # Chamfered stone tablet (x=5..26, y=3..28)
    for y in range(3, 29):
        for x in range(5, 27):
            # Chamfer the 4 outer corners by 2px
            corner_d = min(x - 5, 26 - x) + min(y - 3, 28 - y)
            if corner_d < 2:
                continue
            # Outer 2px carved 3D stone bevel
            is_top_left_bevel = (y <= 4 or x <= 6) and not (y >= 27 or x >= 25)
            is_bot_right_bevel = (y >= 27 or x >= 25)
            if is_top_left_bevel:
                col = hi if (y == 3 or x == 5) else lerp_col(mid, hi, 0.55)
            elif is_bot_right_bevel:
                col = dk if (y == 28 or x == 26) else lerp_col(dk, mid, 0.40)
            elif y == 5 or x == 7:
                # Recessed inner groove shadow
                col = dk
            elif y == 26 or x == 24:
                # Recessed inner groove catch-light
                col = lerp_col(mid, hi, 0.45)
            else:
                # Main tablet face with subtle stone-strata dither
                dith = BAYER2[y % 2][x % 2]
                grad = 1.0 - ((x - 7) * 0.018 + (y - 5) * 0.022)
                if grad + (dith - 0.375) * 0.12 > 0.72:
                    col = lerp_col(mid, hi, 0.30)
                elif grad + (dith - 0.375) * 0.12 < 0.36:
                    col = lerp_col(dk, mid, 0.52)
                else:
                    col = mid
            set_px(g, x, y, col)

    # 4 metallic aged-bronze corner rivets (2x2 studs)
    for rx, ry in ((7, 5), (23, 5), (7, 25), (23, 25)):
        set_px(g, rx, ry, rivet_hi)
        set_px(g, rx + 1, ry, rivet_mid)
        set_px(g, rx, ry + 1, rivet_mid)
        set_px(g, rx + 1, ry + 1, rivet_dk)

    # Embossed elemental symbol centered on tablet face (1px dark carve shadow + bright highlight!)
    sh = len(sym_rows)
    sw = len(sym_rows[0])
    ox = (32 - sw) // 2
    oy = (32 - sh) // 2
    # Shadow offset (+1, +1)
    stamp_bitmap(g, ox + 1, oy + 1, sym_rows, {"#": outline})
    # Main luminous embossed glyph
    stamp_bitmap(g, ox, oy, sym_rows, {"#": glow})
    # Subtle top-edge highlight rim inside glyph
    for r_idx in range(sh):
        for c_idx in range(sw):
            if sym_rows[r_idx][c_idx] == "#":
                if r_idx + 1 < sh and sym_rows[r_idx + 1][c_idx] == "#":
                    set_px(g, ox + c_idx, oy + r_idx, glow)
                else:
                    set_px(g, ox + c_idx, oy + r_idx, hi)

    return add_tinted_outline(g, outline)


def make_mewtwonite(variant: str) -> Grid:
    """Polished 32x32 glass Mega Stone with glowing DNA double-helix swirl inside."""
    if variant == "x":
        outline = hex_rgba("#121642")
        bands = (hex_rgba("#243284"), hex_rgba("#3868C8"), hex_rgba("#58B4FF"), hex_rgba("#C2EEFF"))
        rim = hex_rgba("#88F4FF")
        swirl_a = hex_rgba("#44FFEA")
        swirl_b = hex_rgba("#C468FF")
    else:
        outline = hex_rgba("#380C32")
        bands = (hex_rgba("#6E1A5C"), hex_rgba("#B4348E"), hex_rgba("#F266C2"), hex_rgba("#FFC4EE"))
        rim = hex_rgba("#FFD0F4")
        swirl_a = hex_rgba("#FFF4B8")
        swirl_b = hex_rgba("#E048FF")

    helix = [
        "..##...##..",
        ".##+...+##.",
        ".##++#++##.",
        "..##+#+##..",
        "....###....",
        "..##+#+##..",
        ".##++#++##.",
        ".##+...+##.",
        "..##...##..",
    ]
    return draw_polished_orb(
        outline=outline,
        bands=bands,
        rim_col=rim,
        rune_rows=helix,
        rune_glow=swirl_b,
        rune_core=swirl_a,
    )


def make_ultranecrozium_relic() -> Grid:
    """Multi-faceted blazing prismatic gold Z-crystal with radiant white-gold light star & refraction rays."""
    g = new_grid(32, 32)
    outline = hex_rgba("#3A1E04")
    g_dk = hex_rgba("#94500E")
    g_mid = hex_rgba("#DE941C")
    g_hi = hex_rgba("#FFE254")
    g_core = hex_rgba("#FFFCE4")
    prism_c = hex_rgba("#76F2FF")
    prism_m = hex_rgba("#FF8CE8")

    cx, cy = 15.5, 15.5
    for y in range(3, 29):
        for x in range(3, 29):
            dx, dy = abs(x - cx), abs(y - cy)
            # Crisp faceted diamond silhouette
            if dx + dy > 12.6:
                continue
            inner = (dx + dy) <= 6.8
            if inner:
                col = g_core if (dx + dy) < 3.4 else g_hi
            else:
                if x < cx and y < cy:
                    col = g_hi
                elif x >= cx and y < cy:
                    col = lerp_col(g_mid, g_hi, 0.55)
                elif x < cx and y >= cy:
                    col = g_mid
                else:
                    col = g_dk
            # Internal light-prism refraction lines
            if abs((dx + dy) - 6.8) < 0.7:
                col = g_core if (x < cx or y < cy) else g_hi
            elif dx < 0.7 or dy < 0.7:
                col = lerp_col(col, g_core, 0.65)
            # Subtle prismatic rainbow edge glints
            if 9.5 <= dx + dy <= 11.5:
                if x < cx and y > cy and (x + y) % 3 == 0:
                    col = lerp_col(col, prism_c, 0.65)
                elif x > cx and y < cy and (x + y) % 3 == 0:
                    col = lerp_col(col, prism_m, 0.55)
            set_px(g, x, y, col)

    # Radiant central Necrozma star emblem
    star = [
        "...#...",
        "...#...",
        "..###..",
        "###.###",
        "..###..",
        "...#...",
        "...#...",
    ]
    stamp_bitmap(g, 12, 12, star, {"#": g_core})
    set_px(g, 15, 15, g_core)
    set_px(g, 16, 15, g_core)
    set_px(g, 15, 16, g_core)
    set_px(g, 16, 16, g_core)
    g = add_tinted_outline(g, outline)
    put(g, 5, 5, g_core)
    put(g, 26, 26, g_hi)
    return g


def make_suppressor_armor() -> Grid:
    """Carved gunmetal-steel armored psychic crest with glowing cyan optic visor & bronze rivets."""
    g = new_grid(32, 32)
    outline = hex_rgba("#121826")
    st_dk = hex_rgba("#38465C")
    st_mid = hex_rgba("#6A7E9C")
    st_hi = hex_rgba("#B4C8E2")
    visor_c = hex_rgba("#62F2FF")
    visor_w = hex_rgba("#E8FFFF")
    gold = hex_rgba("#E6AA44")

    for y in range(4, 28):
        for x in range(5, 27):
            dx = abs(x - 15.5)
            # Shield-crest silhouette narrowing toward bottom chin
            max_w = 10.2 if y < 18 else max(1.0, 10.2 - (y - 17) * 0.92)
            if dx > max_w:
                continue
            if y == 4 or y == 5:
                col = st_hi
            elif x < 15.5:
                col = st_hi if dx > max_w - 2.2 else st_mid
            else:
                col = st_dk if dx > max_w - 2.4 else lerp_col(st_dk, st_mid, 0.55)
            # Glowing cyan psychic optic visor band across y=11..14
            if 11 <= y <= 14 and dx <= max_w - 2.0:
                col = visor_w if (y == 12 and dx < 5.0) else visor_c
            # Vertical nose ridge
            if dx < 1.1 and y >= 6 and y <= 25:
                col = st_hi if y < 15 else st_mid
            set_px(g, x, y, col)

    for rx, ry in ((8, 7), (22, 7), (10, 21), (20, 21)):
        set_px(g, rx, ry, gold)
        set_px(g, rx + 1, ry, gold)
    return add_tinted_outline(g, outline)


def make_shadow_core() -> Grid:
    """Swirling abyssal-violet & crimson distortion orb wrapped in a jagged dark-aura halo."""
    vortex = [
        "...####...",
        ".###++##..",
        "##.....##.",
        "##..##..##",
        "##.####.##",
        "##..##..##",
        ".##.....##",
        "..##++###.",
        "...####...",
    ]

    def add_dark_flares(g: Grid) -> None:
        v_hi = hex_rgba("#E468FF", 230)
        v_dk = hex_rgba("#5A1688", 205)
        for x, y, c in [
            (3, 9, v_dk), (4, 8, v_hi), (6, 5, v_hi), (8, 3, v_dk),
            (28, 22, v_dk), (27, 23, v_hi), (25, 26, v_hi), (23, 28, v_dk),
            (27, 7, v_hi), (28, 8, v_dk), (4, 24, v_hi), (3, 23, v_dk),
        ]:
            put(g, x, y, c)

    return draw_polished_orb(
        outline=hex_rgba("#160626"),
        bands=(hex_rgba("#220A38"), hex_rgba("#4E1678"), hex_rgba("#9028C8"), hex_rgba("#D868FF")),
        rim_col=hex_rgba("#FF6496"),
        rune_rows=vortex,
        rune_glow=hex_rgba("#FF3E78"),
        rune_core=hex_rgba("#FFE8F4"),
        radius=10.6,
        extra_fn=add_dark_flares,
    )


def write_import_sidecar(png_path: Path) -> None:
    imp_path = png_path.with_suffix(png_path.suffix + ".import")
    if imp_path.exists():
        # Preserve existing uid/dest_files if Godot already imported it; ensure lossless & no mipmaps
        txt = imp_path.read_text(encoding="utf-8", errors="ignore")
        if "mipmaps/generate=true" in txt:
            txt = txt.replace("mipmaps/generate=true", "mipmaps/generate=false")
            imp_path.write_text(txt, encoding="utf-8")


def build_contact_sheet(sprites: List[Tuple[str, Grid]], out_path: Path, scale: int = 4) -> None:
    cols = 7
    rows = math.ceil(len(sprites) / cols)
    cell = 32 * scale + 12
    W = cols * cell + 12
    H = rows * cell + 12
    sheet = [[(20, 22, 30, 255) for _ in range(W)] for _ in range(H)]
    for idx, (_name, grid) in enumerate(sprites):
        r = idx // cols
        c = idx % cols
        ox = 12 + c * cell
        oy = 12 + r * cell
        for gy in range(32):
            for gx in range(32):
                px = grid[gy][gx]
                if px[3] <= 0:
                    continue
                for sy in range(scale):
                    for sx in range(scale):
                        sheet[oy + gy * scale + sy][ox + gx * scale + sx] = blend_over(
                            sheet[oy + gy * scale + sy][ox + gx * scale + sx], px
                        )
    write_png(out_path, sheet)


def main() -> None:
    generated: List[Tuple[str, Grid]] = [
        ("red_orb", make_red_orb()),
        ("blue_orb", make_blue_orb()),
        ("jade_orb", make_jade_orb()),
        ("adamant_crystal", make_adamant_crystal()),
        ("lustrous_globe", make_lustrous_globe()),
        ("griseous_core", make_griseous_core()),
        ("mewtwonite_x", make_mewtwonite("x")),
        ("mewtwonite_y", make_mewtwonite("y")),
        ("ultranecrozium_relic", make_ultranecrozium_relic()),
        ("suppressor_armor", make_suppressor_armor()),
        ("shadow_core", make_shadow_core()),
    ]
    for plate_id, spec in PLATE_SPECS.items():
        generated.append((plate_id, make_arceus_plate(spec)))

    for name, grid in generated:
        out_p = ICONS_DIR / f"{name}.png"
        write_png(out_p, grid)
        write_import_sidecar(out_p)

    sheet_path = VISUAL_DIR / "antiquarian_relics_sheet.png"
    build_contact_sheet(generated, sheet_path, scale=4)
    print(f"Generated {len(generated)} 32x32 Antiquarian relic sprites -> {ICONS_DIR}")
    print(f"Contact sheet -> {sheet_path}")


if __name__ == "__main__":
    main()
