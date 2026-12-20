"""Generate crisp 48x48 HD-2D pixel-art Starter Amber Orb prop for Professor Von Valencius's Lab.

Design:
- Faceted / polished golden-amber sphere matching Kindle Isles Med-Bay & Paleodex aesthetic.
- Embedded translucent spiral ammonite fossil core with a warm inner golden glow.
- Antique hammered-bronze equatorial side clasps & top/bottom micro-pins (original Paleo-Tech relic, zero Poké Ball look).
- Crisp 1px dark-umber outline, zero anti-aliased fringe / zero white halo, ready for TEXTURE_FILTER_NEAREST.
"""

import math
from pathlib import Path
from PIL import Image

OUT_DIR = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\props")
OUT_PNG = OUT_DIR / "starter_amber_orb.png"


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, v))


def lerp_rgb(a, b, t: float):
    t = clamp(t)
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


def generate_amber_orb() -> None:
    size = 48
    cx, cy = 23.5, 24.5
    radius = 17.6

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    # Palette (warm Kindle Isles golden-amber + hammered bronze + fossil core)
    c_outline = (34, 18, 9, 255)
    c_deep_amber = (128, 48, 10)
    c_rich_amber = (198, 92, 16)
    c_honey_gold = (240, 152, 28)
    c_bright_gold = (255, 206, 74)
    c_pale_gleam = (255, 246, 198)
    c_core_glow = (255, 232, 134)
    c_fossil_dk = (92, 36, 11)
    c_fossil_mid = (138, 58, 16)
    c_bronze_dk = (58, 36, 18)
    c_bronze_mid = (126, 86, 40)
    c_bronze_hi = (206, 162, 82)

    # First pass: faceted golden-amber sphere
    mask = [[False] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            dx = x - cx
            dy = y - cy
            # Subtle 12-sided faceted gem contour (very slight polygonal polish while clearly spherical!)
            ang = math.atan2(dy, dx)
            facet_mod = 1.0 + 0.024 * math.cos(ang * 8.0 - 0.35)
            d = math.hypot(dx, dy) / (radius * facet_mod)
            if d <= 1.0:
                mask[y][x] = True
                # Normalized sphere normal (top-left warm lab skylight)
                nx = clamp(dx / radius, -1.0, 1.0)
                ny = clamp(dy / radius, -1.0, 1.0)
                nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))

                # Faceted angular quantization for jewel-cut amber shimmer
                fa = math.atan2(ny, nx)
                facet_band = math.floor((fa + math.pi) / (math.pi / 4.0))
                facet_nudge = ((int(facet_band) % 2) * 2 - 1) * 0.055 * (1.0 - nz * 0.65)

                # Primary directional light from upper-left + warm translucent subsurface glow from center
                ldir = (-0.48, -0.58, 0.66)
                diff = clamp(nx * ldir[0] + ny * ldir[1] + nz * ldir[2] + facet_nudge)

                # Subsurface golden glow strongest near the center & bottom-right bounce
                subsurface = clamp(1.0 - d * 0.82) * 0.42 + clamp(ny * 0.4 + nx * 0.25) * 0.20 * (1.0 - abs(d - 0.72))
                lum = clamp(diff * 0.72 + subsurface * 0.68)

                # Stepped pixel-art color ramp (clean Gen 5 / Octopath banding!)
                if lum < 0.24:
                    rgb = c_deep_amber
                elif lum < 0.44:
                    rgb = c_rich_amber
                elif lum < 0.66:
                    rgb = c_honey_gold
                elif lum < 0.84:
                    rgb = c_bright_gold
                else:
                    rgb = c_pale_gleam

                # Subtle jewel-cut diagonal facet gleam lines on outer ring
                if 0.56 <= d <= 0.88:
                    sector_edge = abs(((fa + math.pi) % (math.pi / 4.0)) - (math.pi / 8.0))
                    if sector_edge > (math.pi / 8.0) - 0.065:
                        rgb = lerp_rgb(rgb, c_bright_gold if ny < 0.15 else c_deep_amber, 0.32)

                # Rim internal warmth (translucent amber catch-light along bottom-right curve)
                if 0.78 <= d <= 0.94 and (nx * 0.55 + ny * 0.82) > 0.35:
                    rgb = lerp_rgb(rgb, c_bright_gold, 0.45)

                px[x, y] = (rgb[0], rgb[1], rgb[2], 255)

    # Second pass: luminous core halo + crisp embedded spiral ammonite fossil motif (matching Med-Bay crest!)
    for y in range(size):
        for x in range(size):
            if not mask[y][x]:
                continue
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            if r < 10.5:
                # Warm golden core back-glow behind the suspended fossil
                core_t = clamp(1.0 - r / 10.5)
                cur = px[x, y][:3]
                glowed = lerp_rgb(cur, c_core_glow, core_t * 0.52)
                px[x, y] = (glowed[0], glowed[1], glowed[2], 255)

    # Trace a crisp logarithmic ammonite spiral right inside the amber core (r = 1.2 -> 9.2px)
    spiral_pts = set()
    outer_rib_pts = set()
    for step in range(420):
        t = step / 420.0
        theta = t * (2.65 * math.pi) + 0.55
        sr = 1.15 + 7.9 * (t ** 1.08)
        sx = int(round(cx + math.cos(theta) * sr))
        sy = int(round(cy + math.sin(theta) * sr))
        if 0 <= sx < size and 0 <= sy < size and mask[sy][sx]:
            spiral_pts.add((sx, sy))
            # Slightly thicker outer whorl for unmistakable readability at 384x240!
            if t > 0.42:
                sx2 = int(round(cx + math.cos(theta) * (sr - 0.85)))
                sy2 = int(round(cy + math.sin(theta) * (sr - 0.85)))
                if 0 <= sx2 < size and 0 <= sy2 < size and mask[sy2][sx2]:
                    spiral_pts.add((sx2, sy2))
            # Subtle chamber rib notches along outer whorl
            if t > 0.35 and (step % 34 == 0):
                for rr in (0.6, 1.3):
                    rx = int(round(cx + math.cos(theta) * (sr - rr)))
                    ry = int(round(cy + math.sin(theta) * (sr - rr)))
                    if 0 <= rx < size and 0 <= ry < size and mask[ry][rx]:
                        outer_rib_pts.add((rx, ry))

    for (rx, ry) in outer_rib_pts:
        px[rx, ry] = (*c_fossil_mid, 255)
    for (sx, sy) in spiral_pts:
        # Highlight inner edge softly so fossil looks suspended IN glass/amber
        d_c = math.hypot(sx - cx, sy - cy)
        fcol = c_fossil_dk if d_c > 3.2 else c_fossil_mid
        px[sx, sy] = (*fcol, 255)

    # Tiny bright golden seed-spark right at the spiral center
    for (ox, oy, col) in [
        (0, 0, c_pale_gleam),
        (-1, 0, c_core_glow),
        (0, -1, c_core_glow),
    ]:
        ix, iy = int(round(cx)) + ox, int(round(cy)) + oy
        px[ix, iy] = (*col, 255)

    # Third pass: crisp faceted upper-left jewel specular reflection (curved translucent gem glint!)
    spec_pixels = [
        (16, 13, c_pale_gleam), (17, 12, c_pale_gleam), (18, 12, c_pale_gleam), (19, 12, c_bright_gold),
        (15, 14, c_pale_gleam), (16, 14, c_pale_gleam), (17, 13, c_pale_gleam), (18, 13, c_core_glow),
        (14, 15, c_pale_gleam), (15, 15, c_core_glow), (14, 16, c_core_glow),
        (13, 18, c_pale_gleam), (14, 18, c_core_glow),  # secondary glint dot
        (29, 34, c_core_glow), (30, 33, c_core_glow), (31, 32, c_bright_gold),  # bottom-right caustic gleam
    ]
    for sx, sy, scol in spec_pixels:
        if 0 <= sx < size and 0 <= sy < size and mask[sy][sx]:
            px[sx, sy] = (*scol, 255)

    # Fourth pass: antique hammered-bronze relic clasps (left/right equatorial mounts + crown cap + base seat)
    # Gives unmistakable Paleo-Tech craftsmanship without looking like a Poké Ball center stripe!
    def draw_clasp_rect(x0, y0, x1, y1):
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                if 0 <= xx < size and 0 <= yy < size:
                    mask[yy][xx] = True
                    if yy == y0 or xx == x0:
                        px[xx, yy] = (*c_bronze_hi, 255)
                    elif yy == y1 or xx == x1:
                        px[xx, yy] = (*c_bronze_dk, 255)
                    else:
                        px[xx, yy] = (*c_bronze_mid, 255)

    # Top tiny bronze crown ring & bottom brass seating collar
    draw_clasp_rect(20, 6, 27, 8)
    draw_clasp_rect(18, 40, 29, 43)
    # Left & right hammered-bronze side brackets cradling the amber sphere
    draw_clasp_rect(5, 22, 8, 26)
    draw_clasp_rect(39, 22, 42, 26)
    # Tiny golden rivets on the brackets
    px[6, 24] = (*c_pale_gleam, 255)
    px[40, 24] = (*c_pale_gleam, 255)
    px[23, 7] = (*c_pale_gleam, 255)
    px[24, 7] = (*c_pale_gleam, 255)

    # Fifth pass: crisp 1px dark-umber outline around the entire silhouette (zero white halos!)
    outline_pts = []
    for y in range(size):
        for x in range(size):
            if mask[y][x]:
                continue
            for nx_o, ny_o in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                xx, yy = x + nx_o, y + ny_o
                if 0 <= xx < size and 0 <= yy < size and mask[yy][xx]:
                    outline_pts.append((x, y))
                    break
    for x, y in outline_pts:
        px[x, y] = c_outline

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    img.save(OUT_PNG)
    print(f"Generated {OUT_PNG} ({size}x{size})")


if __name__ == "__main__":
    generate_amber_orb()
