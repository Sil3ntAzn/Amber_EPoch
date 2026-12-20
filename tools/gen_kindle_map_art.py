#!/usr/bin/env python3
"""Generate handcrafted-quality pixel-art Illustrated Mesozoic Basin Island Map backdrop.

Output:
  assets/ui/mesozoic_basin_map_bg.png (240x176, TEXTURE_FILTER_NEAREST)

Style: Pokemon HGSS/BW2 x Octopath Traveler Expedition Cartography:
- Warm deep coastal ocean -> layered turquoise shallows -> pale sea-foam pixel shoreline around
  an organically jagged prehistoric continent + scenic offshore islets.
- Domain-warped organic biome transitions (zero straight diagonal cuts!):
  * Lush emerald western coastline & northern Jurassic rainforest canopies
  * Fertile central river valley with winding crystalline river & southern Ochrebasin delta
  * Eastern rugged amber-ochre canyons, mesas & smoking volcanic ridges (Caldera Flats -> Amberlink)
  * North-Western weathered basalt mountain crags & sovereign Epoch Citadel isle
- Hand-styled multi-ridged mountain ranges, clustered pixel canopy forests, subtle topo contours,
  warm expedition grid lines, and a crisp bronze compass rose in open water.
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "assets" / "ui" / "mesozoic_basin_map_bg.png"


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, v))


def lerp_rgb(a, b, t: float):
    t = clamp(t)
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


def hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ (x * 1274126177)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def smooth_noise(x: float, y: float) -> float:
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
        val += smooth_noise(x * freq, y * freq) * amp
        freq *= 2.06
        amp *= 0.48
    return val


def island_height(u: float, v: float) -> float:
    """Organically warped prehistoric continent silhouette aligned to every WORLD_MAP_NODES position."""
    # Domain warp breaks up circular lobes into craggy natural peninsulas & fjords!
    wu = u + (fbm(u * 6.5 + 1.4, v * 5.8 + 4.2, 3) - 0.5) * 0.11
    wv = v + (fbm(u * 6.2 + 7.3, v * 5.6 + 2.1, 3) - 0.5) * 0.11

    lobes = [
        # (cx, cy, rx, ry, weight)
        (0.17, 0.81, 0.15, 0.12, 0.96),  # Basalt Haven SW coastal headland
        (0.30, 0.83, 0.16, 0.12, 0.94),  # Route 1 coastal strip
        (0.48, 0.81, 0.20, 0.15, 1.04),  # Ochrebasin crossroads + Fernhollow
        (0.64, 0.75, 0.19, 0.15, 1.04),  # Fernhollow -> Caldera highlands
        (0.79, 0.71, 0.16, 0.16, 1.12),  # Caldera Flats volcanic massif (SE)
        (0.82, 0.47, 0.15, 0.21, 1.08),  # Amberlink Hub eastern ridge
        (0.67, 0.24, 0.21, 0.16, 1.00),  # Canopy Basin NE emerald headland
        (0.41, 0.22, 0.20, 0.15, 1.00),  # Stormcrest Highlands northern cliffs
        (0.26, 0.44, 0.16, 0.18, 1.04),  # Drakeperch Summit western cliffs
        (0.51, 0.50, 0.29, 0.25, 0.95),  # Central Mesozoic Basin interior valley
        (0.14, 0.20, 0.095, 0.095, 0.96),  # Epoch Citadel NW summit island
        # Scenic offshore sea stacks (away from bottom-right compass rose!)
        (0.06, 0.56, 0.032, 0.028, 0.64),
        (0.93, 0.18, 0.035, 0.030, 0.65),
        (0.06, 0.91, 0.030, 0.024, 0.62),
    ]
    h = 0.0
    for cx, cy, rx, ry, wgt in lobes:
        dx = (wu - cx) / rx
        dy = (wv - cy) / ry
        d2 = dx * dx + dy * dy
        contrib = math.exp(-d2 * 1.48) * wgt
        h = max(h, contrib) + min(h, contrib) * 0.18

    # Natural western cove & strait separating Epoch Citadel
    bay_sw = math.exp(-(((wu - 0.11) / 0.085) ** 2 + ((wv - 0.64) / 0.095) ** 2) * 1.8)
    strait_nw = math.exp(-(((wu - 0.21) / 0.055) ** 2 + ((wv - 0.29) / 0.065) ** 2) * 2.0)
    h -= bay_sw * 0.28 + strait_nw * 0.30

    # Fine jagged coastline noise
    h += (fbm(u * 15.0 + 2.3, v * 13.0 + 5.7, 4) - 0.50) * 0.18
    return h


def river_strength(u: float, v: float) -> float:
    """Thin winding central river + NE forest tributary flowing down past Ochrebasin."""
    s = 0.0
    # Main valley river from northern springs (0.45, 0.25) -> central valley -> south mouth (0.41, 0.90)
    if 0.24 <= v <= 0.91:
        t = (v - 0.24) / (0.91 - 0.24)
        cu = 0.45 + math.sin(t * math.pi * 1.9 + 0.4) * 0.055 - t * 0.035 + (fbm(u * 10.0, v * 10.0, 2) - 0.5) * 0.018
        width = 0.0065 + (t ** 2.2) * 0.0085  # Gently widens into Ochrebasin bay mouth!
        d = abs(u - cu)
        if d < width:
            s = max(s, 1.0)
        elif d < width + 0.0055:
            s = max(s, 0.55)
    # Eastern-central tributary joining from Canopy Basin hills (0.66, 0.34) -> main river (0.49, 0.52)
    if 0.32 <= v <= 0.54 and 0.46 <= u <= 0.68:
        t2 = (v - 0.32) / (0.54 - 0.32)
        cu2 = 0.65 - t2 * 0.16 + math.sin(t2 * math.pi * 1.4) * 0.025
        d2 = abs(u - cu2)
        if d2 < 0.0050:
            s = max(s, 0.95)
        elif d2 < 0.0095:
            s = max(s, 0.50)
    return s


def draw_craggy_mountain(px, w: int, h: int, cx: int, cy: int, rad: int, hi, mid, sh, ridge_hi=None):
    """Hand-styled craggy pixel mountain with jagged rocky facets & cast shadow face."""
    # Draw small shoulder peak + main peak for natural alpine silhouette
    peaks = [(cx - int(rad * 0.62), cy + 2, max(3, int(rad * 0.65))), (cx, cy, rad), (cx + int(rad * 0.58), cy + 3, max(3, int(rad * 0.58)))]
    for pcx, pcy, prad in peaks:
        for dy in range(-prad, 3):
            prog = (dy + prad) / max(1.0, float(prad + 2))
            half_w = int(round(prog * prad * 0.95))
            y = pcy + dy
            if not (0 <= y < h):
                continue
            for dx in range(-half_w, half_w + 1):
                x = pcx + dx
                if not (0 <= x < w):
                    continue
                ridge_x = int(round(math.sin(dy * 0.65 + pcx * 0.3) * 1.1))
                if abs(dx) == half_w and dy > -prad:
                    px[x, y] = (*sh, 255)
                elif ridge_hi is not None and dy <= -prad + max(2, prad // 3) and dx <= ridge_x:
                    px[x, y] = (*ridge_hi, 255)
                elif dx < ridge_x:
                    px[x, y] = (*hi, 255)
                elif dx == ridge_x:
                    px[x, y] = (*lerp_rgb(hi, mid, 0.4), 255)
                else:
                    mc = sh if dx > half_w - 2 else mid
                    px[x, y] = (*mc, 255)


def draw_forest_cluster(px, w: int, h: int, cx: int, cy: int, hi, mid, sh, seed: int = 0):
    """Cozy multi-canopy pixel-art woodland cluster (Pokemon HGSS / Octopath map style)."""
    offsets = [(0, 0), (-4, 2), (4, 1), (-2, -3), (3, -2)]
    for idx, (ox, oy) in enumerate(offsets):
        if ((seed + idx) % 4 == 0) and idx >= 3:
            continue
        tx, ty = cx + ox, cy + oy
        dots = [
            (0, -2, hi), (-1, -1, hi), (0, -1, hi), (1, -1, mid),
            (-2, 0, mid), (-1, 0, hi), (0, 0, mid), (1, 0, mid), (2, 0, sh),
            (-1, 1, sh), (0, 1, sh), (1, 1, sh),
        ]
        for dx, dy, c in dots:
            xx, yy = tx + dx, ty + dy
            if 0 <= xx < w and 0 <= yy < h:
                px[xx, yy] = (*c, 255)


def generate_map() -> None:
    w, h = 240, 176
    img = Image.new("RGBA", (w, h), (18, 38, 52, 255))
    px = img.load()

    # Cohesive warm coastal cartography palette
    sea_deep = (18, 40, 56)
    sea_mid = (26, 58, 76)
    sea_shallow = (42, 88, 102)
    sea_foam = (126, 184, 180)
    coast_sand = (196, 162, 108)
    coast_sand_sh = (156, 124, 78)

    jungle_dk = (34, 74, 46)
    jungle_mid = (52, 108, 58)
    jungle_hi = (82, 142, 74)

    valley_dk = (56, 102, 56)
    valley_mid = (78, 130, 68)
    valley_hi = (114, 158, 82)

    savanna_mid = (146, 132, 68)
    savanna_hi = (176, 152, 80)

    canyon_dk = (102, 52, 28)
    canyon_mid = (154, 84, 38)
    canyon_hi = (202, 128, 56)
    caldera_amber = (232, 146, 54)

    slate_dk = (56, 66, 78)
    slate_mid = (84, 96, 110)
    slate_hi = (122, 132, 142)

    river_core = (70, 158, 180)
    river_edge = (46, 118, 140)

    bayer = ((0, 2), (3, 1))
    heights = [[0.0] * w for _ in range(h)]
    for y in range(h):
        v = y / float(h - 1)
        for x in range(w):
            u = x / float(w - 1)
            heights[y][x] = island_height(u, v)

    sea_level = 0.44

    for y in range(h):
        v = y / float(h - 1)
        for x in range(w):
            u = x / float(w - 1)
            hv = heights[y][x]
            dith = (bayer[y & 1][x & 1] - 1.5) * 0.025
            hd = hv + dith

            if hv < sea_level:
                if hv > sea_level - 0.024:
                    rgb = sea_foam
                elif hd > sea_level - 0.095:
                    rgb = sea_shallow
                elif hd > sea_level - 0.21:
                    rgb = sea_mid
                else:
                    rgb = sea_deep
                if hv < sea_level - 0.055 and (y % 8 == 0) and ((x + y * 5) % 21 in (0, 1, 2)):
                    rgb = lerp_rgb(rgb, sea_foam, 0.22)
                px[x, y] = (*rgb, 255)
            else:
                # Organic domain-warped biome weights (zero straight razor lines!)
                bn = (fbm(u * 7.5 + 4.1, v * 6.5 + 1.9, 3) - 0.5) * 0.34
                east_canyon = clamp((u - 0.56) * 2.5 + (v - 0.38) * 1.0 + bn)
                nw_highland = clamp((0.44 - u) * 2.3 + (0.49 - v) * 2.0 + bn * 0.85)
                ne_canopy = clamp((u - 0.50) * 2.0 + (0.42 - v) * 2.3 - bn * 0.7)
                elev = clamp((hv - sea_level) / 0.62)

                if hv < sea_level + 0.018:
                    rgb = coast_sand_sh
                elif hv < sea_level + 0.050:
                    rgb = coast_sand
                else:
                    # Smooth stepped biome transitions with Bayer dithering
                    ed = east_canyon + dith * 2.4
                    nd = nw_highland + dith * 2.4
                    cd = ne_canopy + dith * 2.4

                    if ed > 0.58 and cd < 0.50:
                        if elev > 0.72 and u > 0.66 and v > 0.58:
                            rgb = caldera_amber
                        elif elev > 0.44:
                            rgb = canyon_hi if dith > -0.005 else canyon_mid
                        else:
                            rgb = canyon_mid if dith > -0.008 else canyon_dk
                    elif ed > 0.38 and cd < 0.50:
                        # Transitional warm ochre-olive mesa border between lush valley and eastern canyons!
                        rgb = savanna_hi if elev > 0.42 else savanna_mid
                    elif nd > 0.54:
                        rgb = slate_hi if elev > 0.62 else (slate_mid if elev > 0.34 else slate_dk)
                    elif cd > 0.44:
                        rgb = jungle_hi if elev > 0.52 else (jungle_mid if elev > 0.24 else jungle_dk)
                    else:
                        if elev > 0.56:
                            rgb = valley_hi
                        elif elev > 0.28:
                            rgb = valley_mid if (u + bn * 0.45 > 0.35) else jungle_mid
                        else:
                            rgb = valley_dk if (u + bn * 0.45 > 0.35) else jungle_dk

                    # Subtle organic elevation contour line
                    cphase = (hv - sea_level) / 0.20
                    if abs(cphase - round(cphase)) < 0.036 and hv > sea_level + 0.08:
                        rgb = lerp_rgb(rgb, (32, 26, 20), 0.18)

                    # Winding central river & tributary
                    rs = river_strength(u, v)
                    if rs >= 0.9:
                        rgb = river_core
                    elif rs >= 0.45:
                        rgb = river_edge

                px[x, y] = (*rgb, 255)

    # Crisp 1px dark coastline ink
    coast_ink = (26, 42, 52, 255)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if heights[y][x] >= sea_level:
                if (
                    heights[y - 1][x] < sea_level
                    or heights[y + 1][x] < sea_level
                    or heights[y][x - 1] < sea_level
                    or heights[y][x + 1] < sea_level
                ):
                    px[x, y] = coast_ink

    # Hand-styled craggy mountain ranges (positioned cleanly around node hubs!)
    # Eastern amber-ochre canyons & Caldera volcanic ridges
    for mx, my, mr, rhi in [
        (194, 118, 9, (250, 186, 94)),
        (166, 114, 7, (230, 160, 82)),
        (202, 92, 7, (226, 154, 78)),
        (184, 72, 8, (220, 146, 74)),
        (158, 94, 6, None),
    ]:
        draw_craggy_mountain(px, w, h, mx, my, mr, canyon_hi, canyon_mid, canyon_dk, rhi)

    # Northern / NW Cretaceous storm ridges & Epoch Citadel summit
    for mx, my, mr, rhi in [
        (78, 34, 8, (182, 192, 200)),
        (106, 26, 7, (182, 192, 200)),
        (48, 66, 7, (164, 174, 184)),
        (68, 86, 6, None),
        (34, 30, 6, (238, 206, 124)),
    ]:
        draw_craggy_mountain(px, w, h, mx, my, mr, slate_hi, slate_mid, slate_dk, rhi)

    # Clustered pixel jungle & valley canopies (Western coast, Fernhollow, Central valley, NE Canopy Basin!)
    for idx, (tx, ty) in enumerate([
        (26, 134), (48, 142), (76, 132), (118, 126), (138, 120),
        (82, 114), (104, 102), (124, 88), (144, 66), (168, 48),
        (152, 32), (182, 36), (134, 44), (120, 62), (86, 72),
    ]):
        if heights[clamp_i(ty, 0, h - 1)][clamp_i(tx, 0, w - 1)] >= sea_level + 0.04:
            draw_forest_cluster(px, w, h, tx, ty, jungle_hi, jungle_mid, jungle_dk, idx)

    # Subtle warm cartography coordinate grid lines
    for gx in range(24, w, 24):
        for y in range(h):
            r, g, b, _ = px[gx, y]
            px[gx, y] = (*lerp_rgb((r, g, b), (222, 188, 122), 0.085), 255)
    for gy in range(22, h, 22):
        for x in range(w):
            r, g, b, _ = px[x, gy]
            px[x, gy] = (*lerp_rgb((r, g, b), (222, 188, 122), 0.085), 255)

    # Crisp etched bronze compass rose in open deep sea (bottom-right: 222, 156)
    crx, cry = 222, 156
    comp_gold = (224, 182, 98)
    comp_dk = (92, 70, 38)
    for d in range(-9, 10):
        for ox, oy in ((crx + d, cry), (crx, cry + d)):
            if 0 <= ox < w and 0 <= oy < h:
                c = comp_gold if abs(d) <= 7 else comp_dk
                r, g, b, _ = px[ox, oy]
                px[ox, oy] = (*lerp_rgb((r, g, b), c, 0.78), 255)
    for d in range(-5, 6):
        for ox, oy in ((crx + d, cry + d), (crx + d, cry - d)):
            if 0 <= ox < w and 0 <= oy < h:
                r, g, b, _ = px[ox, oy]
                px[ox, oy] = (*lerp_rgb((r, g, b), comp_gold, 0.48), 255)
    for ang_i in range(36):
        ang = (ang_i / 36.0) * math.tau
        ox = int(round(crx + math.cos(ang) * 6.0))
        oy = int(round(cry + math.sin(ang) * 6.0))
        if 0 <= ox < w and 0 <= oy < h:
            r, g, b, _ = px[ox, oy]
            px[ox, oy] = (*lerp_rgb((r, g, b), comp_gold, 0.60), 255)

    # Subtle warm basalt inner edge vignette
    for y in range(h):
        for x in range(w):
            edge_d = min(x, y, w - 1 - x, h - 1 - y)
            if edge_d < 8:
                t = (8 - edge_d) / 8.0 * 0.34
                r, g, b, _ = px[x, y]
                px[x, y] = (*lerp_rgb((r, g, b), (12, 14, 19), t), 255)

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PATH)
    print(f"[MAP ART] Regenerated {OUT_PATH} ({w}x{h})")


def clamp_i(v: int, lo: int, hi: int) -> int:
    return max(lo, min(hi, v))


if __name__ == "__main__":
    generate_map()
