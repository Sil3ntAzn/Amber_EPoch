#!/usr/bin/env python3
"""Generate crisp Gen 5 (BW2 / HGSS) pixel-art Kindle Isles 5-Island World Map base texture.

Output:
  res://assets/ui/kindle_isles_map_base.png (452x344 RGBA, TEXTURE_FILTER_NEAREST)

100% coordinate-aligned to data/world_map_graph.json (452x344 canvas) and WorldMapUI.ZONE_COORDS:
  - Central Main Isle: Triassic Basin, winding rivers, Frosthearth Alps, Worldhearth Volcano,
    Amber Canopy forests, Tideglass beaches, basalt cliffs & southern ferry harbor
  - North Atoll (Storm Crest): Craggy glacier cliffs, jagged snow peaks, drifting sea-ice floes
  - East Crags (Cinder Crag Chain): Stepped terracotta/obsidian mesas, lava vents & volcanic cones
  - South Cay (Fernhollow Cay): Golden coral beaches, lush prehistoric palm/fern jungle hills
  - West Reach (Obsidian Reach): Jagged dark obsidian ridges & glowing amethyst crystal spires
  - West Basalt Sea-Bridge & East Cinder Causeway at exact land_bridges waypoints
  - Subtle nautical chart grid, pixel ocean wave crests, and aged-bronze compass rose
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
GRAPH_PATH = ROOT / "data" / "world_map_graph.json"
OUT_PATH = ROOT / "assets" / "ui" / "kindle_isles_map_base.png"

W = 452
H = 344

BAYER_2X2 = ((0, 2), (3, 1))


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ (x * 1274126177)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise(x: float, y: float) -> float:
    ix = int(math.floor(x))
    iy = int(math.floor(y))
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    a = hash2(ix, iy)
    b = hash2(ix + 1, iy)
    c = hash2(ix, iy + 1)
    d = hash2(ix + 1, iy + 1)
    return (a * (1.0 - ux) + b * ux) * (1.0 - uy) + (c * (1.0 - ux) + d * ux) * uy


def fbm(x: float, y: float, octaves: int = 4) -> float:
    val = 0.0
    amp = 0.52
    freq = 1.0
    for _ in range(octaves):
        val += value_noise(x * freq, y * freq) * amp
        freq *= 2.04
        amp *= 0.48
    return val


def pick_dithered(palette: list[tuple[int, int, int]], t: float, x: int, y: int) -> tuple[int, int, int]:
    t = clamp(t, 0.0, 1.0)
    scaled = t * (len(palette) - 1)
    idx = int(math.floor(scaled))
    if idx >= len(palette) - 1:
        return palette[-1]
    frac = scaled - idx
    thresh = (BAYER_2X2[y & 1][x & 1] + 0.5) / 4.0
    return palette[idx + (1 if frac > thresh else 0)]


def eval_lobes(wx: float, wy: float, lobes: list[tuple[float, float, float, float, float]]) -> float:
    h = 0.0
    for cx, cy, rx, ry, wgt in lobes:
        dx = (wx - cx) / rx
        dy = (wy - cy) / ry
        d2 = dx * dx + dy * dy
        if d2 > 6.0:
            continue
        c = math.exp(-d2 * 1.45) * wgt
        h = max(h, c) + min(h, c) * 0.22
    return h


def build_region_fields():
    # Node-anchored organic lobe clusters for each of the 5 regions (452x344 world pixels)
    main_lobes = [
        (146, 218, 34, 24, 1.02),  # basalt_haven
        (144, 236, 22, 16, 0.88),  # basalt_haven harbor peninsula
        (212, 232, 34, 22, 1.00),  # fernhollow
        (178, 218, 32, 22, 1.02),  # ochrebasin / basalt_titans
        (132, 186, 26, 22, 0.96),  # fuse_crucible
        (136, 156, 26, 24, 0.98),  # sparkcrag
        (178, 154, 34, 26, 1.04),  # ashcradle
        (164, 122, 32, 22, 0.98),  # bogstilt
        (216, 108, 38, 22, 1.05),  # frosthearth alps
        (268, 110, 36, 22, 1.00),  # kindle_museum
        (312, 128, 30, 22, 0.98),  # tideglass_cove
        (316, 170, 28, 28, 1.00),  # cycad_spire
        (310, 218, 30, 26, 1.00),  # drakeperch / colosseum
        (264, 216, 36, 26, 1.02),  # rimwatch / proving_pit
        (228, 168, 84, 56, 0.98),  # continuous central continental plateau
        (226, 166, 54, 42, 1.06),  # central worldhearth volcanic massif
        (178, 178, 42, 34, 0.96),  # interior basin valley fill
        (274, 182, 42, 34, 0.96),  # eastern canopy interior fill
        (276, 154, 38, 30, 1.02),  # worldhearth_observatory
        # Tiny scenic sea stacks near main coast
        (340, 212, 9, 8, 0.66),
        (120, 114, 10, 8, 0.64),
    ]

    north_lobes = [
        (152, 54, 30, 17, 1.00),   # storm_crest_dock
        (192, 46, 34, 19, 1.04),
        (228, 44, 38, 20, 1.08),   # shrine_sparkcrag_birds
        (268, 48, 34, 18, 1.04),
        (298, 54, 28, 17, 1.00),   # shrine_frosthearth_kyurem
        # Outer glacial sea-ice islets
        (114, 36, 13, 9, 0.78),
        (338, 34, 13, 9, 0.78),
    ]

    east_lobes = [
        (376, 232, 24, 24, 1.00),  # cinder_crag_dock
        (404, 202, 26, 28, 1.04),  # shrine_ashcradle_beasts
        (386, 166, 28, 30, 1.06),  # cinder causeway / central crag
        (388, 138, 28, 26, 1.04),  # shrine_worldhearth_groudon
        (408, 108, 24, 24, 1.00),  # shrine_cycad_mythicals
        # Offshore volcanic cinder stack
        (434, 148, 11, 13, 0.80),
    ]

    south_lobes = [
        (162, 298, 30, 16, 1.00),  # fernhollow_cay_dock
        (202, 304, 34, 17, 1.04),
        (232, 304, 34, 17, 1.06),  # fernhollow_accord_overlook
        (268, 300, 32, 16, 1.02),
        (294, 296, 26, 15, 0.98),  # fernhollow_clearing
        # Tiny coral cays
        (124, 316, 12, 8, 0.76),
        (332, 314, 12, 8, 0.76),
    ]

    west_lobes = [
        (76, 232, 24, 24, 1.00),   # obsidian_reach_dock
        (62, 212, 24, 24, 0.96),   # connecting ridge to ossuary
        (48, 194, 26, 28, 1.04),   # obsidian_ossuary
        (68, 158, 28, 30, 1.06),   # sanctuary_distortion_spire
        (58, 134, 24, 24, 0.96),   # connecting ridge to north shrine
        (52, 114, 26, 26, 1.02),   # shrine_mewdeosect
        # Offshore obsidian spire stack
        (20, 156, 11, 14, 0.80),
    ]

    return {
        "main": main_lobes,
        "north": north_lobes,
        "east": east_lobes,
        "south": south_lobes,
        "west": west_lobes,
    }


def draw_mountain_peak(px, cx: int, cy: int, half_w: int, h: int, lit: tuple, mid: tuple, shd: tuple, snow: tuple | None, outline: tuple):
    """Draw a hand-crafted Gen 5 pixel mountain peak (NW lit slope, SE shadow slope, optional snow cap)."""
    for dy in range(h):
        frac = dy / float(max(1, h - 1))
        span = int(round(frac * half_w))
        ridge_x = cx + int(round(math.sin(frac * 2.2) * (half_w * 0.14)))
        y = cy - h + dy
        if y < 1 or y >= H - 1:
            continue
        for dx in range(-span, span + 1):
            x = cx + dx
            if x < 1 or x >= W - 1:
                continue
            if abs(dx) == span and dy > 0:
                px[x, y] = outline
            elif snow is not None and dy < int(h * 0.44 + math.sin(dx * 0.9) * 1.4):
                px[x, y] = snow if x <= ridge_x else (
                    int(snow[0] * 0.74), int(snow[1] * 0.84), int(snow[2] * 0.96)
                )
            elif x < ridge_x:
                px[x, y] = lit
            elif x == ridge_x:
                px[x, y] = mid
            else:
                px[x, y] = shd


def draw_tree_cluster(px, cx: int, cy: int, kind: str = "pine"):
    """Draw a crisp 5x5 / 7x6 pixel-art tree or prehistoric fern cluster."""
    if kind == "pine":
        rows = [
            "..3..",
            ".321.",
            ".221.",
            "32210",
            "..0..",
        ]
        pal = {
            "0": (22, 46, 30),
            "1": (36, 78, 42),
            "2": (56, 114, 52),
            "3": (106, 168, 68),
        }
    elif kind == "palm":
        rows = [
            "3.3.3",
            ".232.",
            "..1..",
            "..0..",
        ]
        pal = {
            "0": (96, 68, 40),
            "1": (128, 92, 52),
            "2": (46, 116, 48),
            "3": (118, 192, 74),
        }
    elif kind == "crystal":
        rows = [
            "..3..",
            ".321.",
            "32210",
            ".100.",
        ]
        pal = {
            "0": (44, 24, 72),
            "1": (96, 48, 148),
            "2": (166, 94, 232),
            "3": (236, 204, 255),
        }
    else:  # volcanic vent / crag
        rows = [
            ".32.",
            "2110",
            "1000",
        ]
        pal = {
            "0": (54, 24, 20),
            "1": (110, 44, 24),
            "2": (206, 92, 34),
            "3": (255, 196, 78),
        }
    oh = len(rows) // 2
    ow = len(rows[0]) // 2
    for ry, line in enumerate(rows):
        y = cy - oh + ry
        if y < 1 or y >= H - 1:
            continue
        for rx, ch in enumerate(line):
            if ch == ".":
                continue
            x = cx - ow + rx
            if 1 <= x < W - 1:
                px[x, y] = pal[ch]


def draw_pixel_bridge(img: Image.Image, waypoints: list[list[int]], style: str = "basalt"):
    """Draw a handcrafted carved-basalt & timber sea-bridge with stone piers and surf."""
    px = img.load()
    pts: list[tuple[float, float]] = []
    for i in range(len(waypoints) - 1):
        x0, y0 = waypoints[i]
        x1, y1 = waypoints[i + 1]
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
        for s in range(steps + 1):
            t = s / float(steps)
            pts.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))

    rail_dark = (34, 28, 38)
    rail_hi = (146, 114, 78) if style == "bronze" else (112, 102, 116)
    plank_a = (128, 86, 48) if style == "bronze" else (106, 78, 56)
    plank_b = (96, 62, 34) if style == "bronze" else (78, 56, 42)
    shadow = (10, 24, 42)
    foam = (126, 212, 224)

    for idx, (fx, fy) in enumerate(pts):
        ix, iy = int(round(fx)), int(round(fy))
        # Water shadow underneath bridge
        for ox in range(-1, 2):
            sy = iy + 3
            if 0 <= ix + ox < W and 0 <= sy < H:
                px[ix + ox, sy] = shadow
        # Bridge deck & parapets
        if 1 <= ix < W - 1 and 2 <= iy < H - 3:
            px[ix, iy - 2] = rail_dark
            px[ix, iy - 1] = rail_hi
            px[ix, iy] = plank_a if (idx % 4 < 2) else plank_b
            px[ix, iy + 1] = plank_b if (idx % 4 < 2) else plank_a
            px[ix, iy + 2] = rail_dark
        # Stone pier pilings every ~14 steps
        if idx % 14 == 7 and 2 <= ix < W - 2 and iy + 4 < H:
            px[ix, iy + 3] = (54, 48, 58)
            px[ix - 1, iy + 4] = foam
            px[ix + 1, iy + 4] = foam


def draw_compass_rose(img: Image.Image, cx: int, cy: int):
    """Draw a compact, crisp aged-bronze pixel compass rose in open ocean."""
    px = img.load()
    dark = (16, 24, 34)
    bronze = (164, 122, 66)
    gold = (232, 192, 104)
    hi = (255, 240, 186)

    # Outer ring (r=11)
    for dy in range(-12, 13):
        for dx in range(-12, 13):
            r = math.hypot(dx, dy)
            x, y = cx + dx, cy + dy
            if not (0 <= x < W and 0 <= y < H):
                continue
            if 9.6 <= r <= 10.8:
                px[x, y] = bronze
            elif 10.8 < r <= 11.7:
                px[x, y] = dark

    # Diagonal minor needles
    for s in range(1, 8):
        for sx in (-1, 1):
            for sy in (-1, 1):
                px[cx + sx * s, cy + sy * s] = bronze if s < 6 else dark

    # Cardinal 4-point star needles
    for s in range(1, 14):
        w = 2 if s <= 4 else (1 if s <= 9 else 0)
        for o in range(-w, w + 1):
            # North (gold highlight)
            if cy - s >= 0:
                px[cx + o, cy - s] = hi if (o == 0 and s <= 11) else (gold if o < 0 else bronze)
            # South
            if cy + s < H:
                px[cx + o, cy + s] = gold if o <= 0 else bronze
            # East
            if cx + s < W:
                px[cx + s, cy + o] = gold if o <= 0 else bronze
            # West
            if cx - s >= 0:
                px[cx - s, cy + o] = gold if o <= 0 else bronze
    # Center jewel
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            px[cx + dx, cy + dy] = hi if (dx == 0 and dy == 0) else dark

    # Crisp 3x5 pixel 'N' above north point
    n_glyph = [
        "1..1",
        "11.1",
        "1.11",
        "1..1",
    ]
    nx0, ny0 = cx - 2, cy - 19
    for gy, row in enumerate(n_glyph):
        for gx, ch in enumerate(row):
            if ch == "1" and 0 <= nx0 + gx < W and 0 <= ny0 + gy < H:
                px[nx0 + gx, ny0 + gy] = hi


def main() -> None:
    graph = json.loads(GRAPH_PATH.read_text(encoding="utf-8"))
    fields = build_region_fields()

    # Precompute region heightmaps with fractal domain warping for organic coastlines
    reg_names = ["main", "north", "east", "south", "west"]
    height_grid = [[0.0] * W for _ in range(H)]
    owner_grid = [[""] * W for _ in range(H)]

    # Sea-channel carving between islands so straits stay cleanly open for ferry routes
    for y in range(H):
        for x in range(W):
            # Organic fractal coastline warp
            wx = x + (fbm(x * 0.042 + 1.3, y * 0.042 + 4.1, 3) - 0.5) * 18.0
            wy = y + (fbm(x * 0.042 + 7.9, y * 0.042 + 2.4, 3) - 0.5) * 16.0
            fine = (fbm(x * 0.13 + 3.1, y * 0.13 + 8.7, 3) - 0.5) * 0.18

            best_h = 0.0
            best_r = ""
            for rn in reg_names:
                val = eval_lobes(wx, wy, fields[rn]) + fine
                if val > best_h:
                    best_h = val
                    best_r = rn

            # Gently carve the Basalt Haven southern cove and eastern Tideglass bay
            cove_s = math.exp(-(((wx - 178) / 18.0) ** 2 + ((wy - 252) / 14.0) ** 2) * 1.6) * 0.22
            cove_ne = math.exp(-(((wx - 294) / 16.0) ** 2 + ((wy - 96) / 14.0) ** 2) * 1.5) * 0.18
            best_h -= (cove_s + cove_ne)

            height_grid[y][x] = best_h
            owner_grid[y][x] = best_r

    # Guarantee every graph node sits solidly on dry land (safety floor)
    node_coords: list[tuple[int, int, str]] = []
    for n in graph.get("nodes", []):
        mx, my = int(n["map_pos"][0]), int(n["map_pos"][1])
        rid = str(n.get("region_id", "central_main_isle"))
        rshort = {
            "central_main_isle": "main",
            "storm_crest_atoll": "north",
            "cinder_crag_chain": "east",
            "fernhollow_cay": "south",
            "obsidian_reach": "west",
        }.get(rid, "main")
        node_coords.append((mx, my, rshort))
        for dy in range(-12, 13):
            yy = my + dy
            if not (0 <= yy < H):
                continue
            for dx in range(-12, 13):
                xx = mx + dx
                if not (0 <= xx < W):
                    continue
                d = math.hypot(dx, dy)
                if d <= 10.5:
                    boost = (1.0 - d / 11.5) * 0.72
                    if height_grid[yy][xx] < boost:
                        height_grid[yy][xx] = boost
                        owner_grid[yy][xx] = rshort

    LAND_TH = 0.47
    BEACH_TH = 0.525
    SHALLOW_1 = 0.36
    SHALLOW_2 = 0.26
    SHELF_TH = 0.16

    # Palettes (rich Gen 5 HGSS / BW2 cartographic tones)
    ocean_deep = (13, 33, 58)
    ocean_mid = (17, 45, 76)
    ocean_shelf = (22, 62, 98)
    ocean_shoal = (34, 96, 126)
    ocean_reef = (58, 144, 166)
    ocean_foam = (158, 228, 236)
    ocean_grid = (20, 50, 82)

    main_grass = [(42, 96, 46), (56, 122, 54), (78, 146, 62), (104, 166, 74)]
    main_highland = [(98, 114, 62), (132, 120, 74), (156, 124, 78)]
    main_volcano = [(52, 40, 44), (78, 52, 46), (118, 62, 42), (186, 82, 34), (242, 148, 42)]
    main_sand = [(186, 152, 96), (218, 186, 124), (236, 212, 154)]

    north_snow = [(116, 154, 192), (160, 196, 224), (206, 230, 246), (242, 250, 255)]
    east_crag = [(76, 36, 30), (124, 54, 34), (174, 84, 38), (222, 126, 46), (246, 174, 76)]
    south_cay = [(44, 110, 54), (66, 142, 62), (96, 172, 74), (138, 198, 92)]
    west_obs = [(38, 28, 56), (62, 44, 92), (96, 64, 138), (138, 92, 184), (182, 136, 220)]

    img = Image.new("RGBA", (W, H), (*ocean_deep, 255))
    px = img.load()

    # Pass 1: Ocean bathymetry, grid, organic land fill, rivers, volcano caldera & shoreline relief
    for y in range(H):
        for x in range(W):
            h = height_grid[y][x]
            reg = owner_grid[y][x]

            if h < LAND_TH:
                # Layered ocean bathymetry with Bayer dither transitions
                if h >= SHALLOW_1:
                    col = ocean_reef if ((h - SHALLOW_1) / (LAND_TH - SHALLOW_1) > (BAYER_2X2[y & 1][x & 1] + 0.5) / 4.0) else ocean_shoal
                elif h >= SHALLOW_2:
                    col = ocean_shoal if ((h - SHALLOW_2) / (SHALLOW_1 - SHALLOW_2) > (BAYER_2X2[y & 1][x & 1] + 0.5) / 4.0) else ocean_shelf
                elif h >= SHELF_TH:
                    col = ocean_shelf if ((h - SHELF_TH) / (SHALLOW_2 - SHELF_TH) > (BAYER_2X2[y & 1][x & 1] + 0.5) / 4.0) else ocean_mid
                else:
                    # Subtle deep ocean depth band + nautical chart grid
                    d_t = clamp(fbm(x * 0.025, y * 0.025, 2), 0.0, 1.0)
                    col = ocean_mid if d_t > 0.52 + (BAYER_2X2[y & 1][x & 1] - 1.5) * 0.08 else ocean_deep
                    if (x % 28 == 0 or y % 28 == 0) and ((x + y) % 2 == 0):
                        col = ocean_grid
                px[x, y] = (*col, 255)
                continue

            # Land pixel! Compute directional NW-lit hillshade slope from heightmap
            hx = height_grid[y][min(W - 1, x + 1)] - height_grid[y][max(0, x - 1)]
            hy = height_grid[min(H - 1, y + 1)][x] - height_grid[max(0, y - 1)][x]
            shade = clamp(0.50 - (hx + hy) * 2.2, 0.0, 1.0)
            elev = clamp((h - LAND_TH) / 0.58, 0.0, 1.0)
            tex_n = (fbm(x * 0.16 + 5.2, y * 0.16 + 1.9, 3) - 0.5) * 0.24
            t_val = clamp(elev * 0.72 + shade * 0.34 + tex_n, 0.0, 1.0)

            if reg == "north":
                col = pick_dithered(north_snow, t_val, x, y)
                if h < LAND_TH + 0.045:
                    col = (74, 102, 134)
            elif reg == "east":
                col = pick_dithered(east_crag, t_val, x, y)
                # Glowing volcanic lava cracks near East Crags interior
                cr_d = math.hypot((x - 394) / 22.0, (y - 166) / 42.0)
                if cr_d < 0.85 and abs(fbm(x * 0.18 + 2.0, y * 0.18, 2) - 0.50) < 0.022:
                    col = (255, 166, 56)
            elif reg == "south":
                if h < BEACH_TH + 0.015:
                    col = pick_dithered(main_sand, shade, x, y)
                else:
                    col = pick_dithered(south_cay, t_val, x, y)
            elif reg == "west":
                col = pick_dithered(west_obs, t_val, x, y)
                # Eerie violet rift veins across West Reach
                if elev > 0.22 and abs(fbm(x * 0.17 + 9.0, y * 0.17 + 3.0, 2) - 0.50) < 0.020:
                    col = (206, 138, 255)
            else:
                # Central Main Isle — organically warped multi-biome prehistoric continent!
                bwx = x + (fbm(x * 0.055 + 4.2, y * 0.055 + 1.1, 3) - 0.5) * 24.0
                bwy = y + (fbm(x * 0.055 + 9.4, y * 0.055 + 6.3, 3) - 0.5) * 22.0
                # 1. Worldhearth Central Volcanic Caldera ([226, 166]) — warped jagged basalt flanks
                vd_raw = math.hypot((x - 226) / 34.0, (y - 166) / 26.0)
                vd = math.hypot((bwx - 226) / 34.0, (bwy - 166) / 26.0)
                # 2. Frosthearth Northern Snow Alps ([216, 108]) — jagged snowline
                sd = math.hypot((bwx - 222) / 46.0, (bwy - 108) / 19.0)
                # 3. Western Badlands / Ashcradle rocky foothills ([152, 164])
                bd = math.hypot((bwx - 150) / 32.0, (bwy - 166) / 26.0)

                if vd_raw < 0.36 or vd < 0.98:
                    # Volcanic caldera cone with ragged dark basalt rim & molten core
                    if vd_raw < 0.23:
                        col = (255, 242, 156) if vd_raw < 0.11 else (255, 142, 34)
                    elif vd_raw < 0.34:
                        col = (196, 62, 22)
                    else:
                        vt = clamp((1.0 - vd) * 0.68 + shade * 0.36 + tex_n, 0.0, 1.0)
                        col = pick_dithered(main_volcano, vt * 0.70, x, y)
                        ang = math.atan2(y - 166, x - 226)
                        if vd_raw < 0.72 and abs(math.sin(ang * 5.0 + vd_raw * 5.0)) < 0.065:
                            col = (242, 108, 32)
                elif sd < 0.96 and y < 130:
                    col = pick_dithered(north_snow, clamp(t_val + 0.10, 0.0, 1.0), x, y)
                elif h < BEACH_TH and (y > 214 or x > 294 or (x < 156 and y > 208)):
                    col = pick_dithered(main_sand, shade, x, y)
                elif bd < 0.86:
                    # Smoothly blend highland terracotta/moss into surrounding meadows
                    blend = clamp((0.86 - bd) / 0.24, 0.0, 1.0)
                    col = pick_dithered(main_highland, t_val, x, y) if blend > (BAYER_2X2[y & 1][x & 1] + 0.5) / 4.0 else pick_dithered(main_grass, t_val, x, y)
                else:
                    col = pick_dithered(main_grass, t_val, x, y)

            px[x, y] = (*col, 255)

    # Pass 2: Winding rivers on Central Main Isle (Frosthearth -> Ochrebasin -> south delta + east stream)
    river_core = (48, 136, 184)
    river_hi = (106, 194, 226)
    river_bank = (30, 74, 46)
    for step in range(136):
        t = step / 135.0
        ry = int(round(118 + t * 124))
        rx = int(round(196 - math.sin(t * 4.4) * 13.0 - t * 10.0))
        if 1 <= rx < W - 1 and 1 <= ry < H - 1 and height_grid[ry][rx] >= LAND_TH:
            for ox in (-2, -1, 0, 1, 2):
                xx = rx + ox
                if 0 <= xx < W and height_grid[ry][xx] >= LAND_TH:
                    if abs(ox) <= 1:
                        px[xx, ry] = (*(river_hi if ox == -1 else river_core), 255)
                    else:
                        px[xx, ry] = (*river_bank, 255)
    # Eastern jungle stream -> Tideglass Cove
    for step in range(58):
        t = step / 57.0
        rx = int(round(258 + t * 52))
        ry = int(round(142 - math.sin(t * 3.1) * 7.0 - t * 14.0))
        if 1 <= rx < W - 1 and 1 <= ry < H - 1 and height_grid[ry][rx] >= LAND_TH:
            px[rx, ry] = (*river_core, 255)
            if ry - 1 >= 0 and height_grid[ry - 1][rx] >= LAND_TH:
                px[rx, ry - 1] = (*river_hi, 255)

    # Pass 3: Crisp 1px coastline outline, southern 2px cliff-shadow relief & pale sea-foam surf!
    cliff_dark = (22, 26, 36)
    cliff_rock = (58, 48, 52)
    is_land = [[height_grid[y][x] >= LAND_TH for x in range(W)] for y in range(H)]
    for y in range(1, H - 2):
        for x in range(1, W - 1):
            if is_land[y][x]:
                # Check if coastline border
                if not (is_land[y - 1][x] and is_land[y + 1][x] and is_land[y][x - 1] and is_land[y][x + 1]):
                    px[x, y] = (*cliff_dark, 255)
            else:
                # Directly south of land -> dark cliff edge + pale surf foam below!
                if is_land[y - 1][x]:
                    px[x, y] = (*cliff_rock, 255)
                    if y + 1 < H and not is_land[y + 1][x]:
                        px[x, y + 1] = (*ocean_foam, 255)
                elif is_land[y + 1][x] or is_land[y][x - 1] or is_land[y][x + 1]:
                    if (x + y) % 2 == 0 or is_land[y][x - 1] or is_land[y][x + 1]:
                        px[x, y] = (*ocean_foam, 255)

    # Pass 4: Hand-crafted Pixel Mountain Ranges, Volcanic Peaks & Canopy Clusters
    # North Atoll glacial mountains
    for mx, my, hw, mh in [(184, 48, 9, 10), (222, 42, 13, 14), (242, 46, 10, 11), (274, 50, 9, 10)]:
        draw_mountain_peak(px, mx, my, hw, mh, (176, 212, 238), (112, 152, 192), (66, 98, 138), (244, 252, 255), (34, 52, 78))

    # Central Isle Frosthearth Alps
    for mx, my, hw, mh in [(200, 114, 9, 10), (228, 110, 12, 13), (248, 114, 9, 10)]:
        draw_mountain_peak(px, mx, my, hw, mh, (176, 212, 238), (112, 152, 192), (66, 98, 138), (244, 252, 255), (34, 52, 78))

    # Central Isle Worldhearth Volcano sculpted caldera crown + ridge foothills
    for mx, my, hw, mh in [(214, 162, 11, 10), (238, 162, 11, 10), (206, 176, 10, 9), (246, 176, 10, 9), (226, 154, 12, 11)]:
        draw_mountain_peak(px, mx, my, hw, mh, (124, 82, 68), (82, 52, 48), (46, 30, 34), None, (26, 16, 22))
    # Re-stamp bright molten caldera crater rim on top of center volcano
    for dy in range(-6, 7):
        for dx in range(-8, 9):
            d = math.hypot(dx / 7.5, dy / 5.5)
            if d < 0.42:
                px[226 + dx, 166 + dy] = (255, 244, 164, 255)
            elif d < 0.74:
                px[226 + dx, 166 + dy] = (255, 136, 32, 255)
            elif d < 0.98:
                px[226 + dx, 166 + dy] = (176, 48, 20, 255)
    # Subtle drifting volcanic smoke puffs NE of caldera
    for sx, sy in [(229, 155), (232, 152), (235, 149), (234, 151), (239, 147), (242, 145)]:
        px[sx, sy] = (186, 178, 184, 255)

    # East Crags volcanic peaks & mesas
    for mx, my, hw, mh in [(384, 134, 10, 11), (402, 178, 11, 12), (392, 214, 9, 10)]:
        draw_mountain_peak(px, mx, my, hw, mh, (226, 126, 52), (168, 76, 34), (96, 40, 26), None, (46, 18, 16))

    # West Reach jagged obsidian spires
    for mx, my, hw, mh in [(56, 136, 9, 12), (72, 176, 10, 13), (58, 212, 9, 11)]:
        draw_mountain_peak(px, mx, my, hw, mh, (144, 98, 192), (96, 60, 140), (48, 32, 76), (222, 184, 255), (26, 16, 42))

    # Scattered handcrafted miniature pixel forests, crystal clusters & volcanic vents (avoiding node centers!)
    def far_from_nodes(tx: int, ty: int, min_d: float = 11.0) -> bool:
        for nx, ny, _ in node_coords:
            if math.hypot(tx - nx, ty - ny) < min_d:
                return False
        return True

    # Rich natural woodland groves across Central Main Isle & South Cay (avoiding volcano, snow & node centers!)
    for gy in range(118, 244, 9):
        for gx in range(122, 332, 10):
            tx = gx + int((hash2(gx, gy) - 0.5) * 6)
            ty = gy + int((hash2(gx + 13, gy + 29) - 0.5) * 6)
            if not (4 <= tx < W - 4 and 4 <= ty < H - 4):
                continue
            if owner_grid[ty][tx] != "main" or height_grid[ty][tx] < BEACH_TH + 0.04:
                continue
            # Skip volcano cone, snow alps, river channel, and node plazas
            if math.hypot((tx - 226) / 38.0, (ty - 166) / 30.0) < 1.02:
                continue
            if math.hypot((tx - 222) / 48.0, (ty - 108) / 22.0) < 1.02:
                continue
            if not far_from_nodes(tx, ty, 10.0):
                continue
            # Forest density clumping via fbm so woods form real groves with grassy clearings
            if fbm(tx * 0.055 + 2.0, ty * 0.055 + 5.0, 2) > 0.44:
                draw_tree_cluster(px, tx, ty, "pine")

    # South Cay tropical prehistoric palms/ferns
    for gy in range(286, 316, 8):
        for gx in range(152, 306, 11):
            tx = gx + int((hash2(gx + 3, gy) - 0.5) * 5)
            ty = gy + int((hash2(gx, gy + 11) - 0.5) * 4)
            if 4 <= tx < W - 4 and 4 <= ty < H - 4 and owner_grid[ty][tx] == "south" and height_grid[ty][tx] >= BEACH_TH + 0.04:
                if far_from_nodes(tx, ty, 10.0):
                    draw_tree_cluster(px, tx, ty, "palm")

    # West Reach glowing amethyst crystals
    for tx, ty in [(38, 144), (78, 126), (62, 186), (38, 216), (76, 198), (58, 162)]:
        if is_land[ty][tx] and far_from_nodes(tx, ty, 9.0):
            draw_tree_cluster(px, tx, ty, "crystal")

    # East Crags glowing magma vents
    for tx, ty in [(396, 124), (414, 158), (374, 190), (416, 216), (380, 118)]:
        if is_land[ty][tx] and far_from_nodes(tx, ty, 9.0):
            draw_tree_cluster(px, tx, ty, "vent")

    # Pass 5: Crisp ocean wave-crest pixel dashes strictly in open deep ocean
    wave_col = (34, 78, 116)
    wave_hi = (68, 126, 164)
    for gy in range(14, H - 14, 16):
        for gx in range(14, W - 14, 22):
            ox = gx + int((hash2(gx, gy) - 0.5) * 10)
            oy = gy + int((hash2(gx + 19, gy + 7) - 0.5) * 8)
            if not (8 <= ox < W - 10 and 8 <= oy < H - 8):
                continue
            if height_grid[oy][ox] < SHELF_TH and math.hypot(ox - 420, oy - 314) > 28:
                px[ox, oy] = (*wave_col, 255)
                px[ox + 1, oy] = (*wave_hi, 255)
                px[ox + 2, oy] = (*wave_hi, 255)
                px[ox + 3, oy] = (*wave_col, 255)

    # Pass 6: Hand-crafted Pixel Bridges at exact land_bridges waypoints
    for br in graph.get("land_bridges", []):
        style = "bronze" if "cinder" in str(br.get("bridge_id", "")).lower() else "basalt"
        draw_pixel_bridge(img, br["waypoints"], style)

    # Pass 7: Crisp Aged-Bronze Nautical Compass Rose in open bottom-right ocean
    draw_compass_rose(img, 420, 314)

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PATH)
    print(f"Generated {OUT_PATH} ({img.size[0]}x{img.size[1]}, {OUT_PATH.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
