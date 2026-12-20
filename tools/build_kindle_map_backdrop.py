#!/usr/bin/env python3
"""Build crisp HD-2D Mesozoic Basin cartographic map backdrop for Kindle Map.

Inputs:
  assets/ui/mesozoic_basin_map_source.jpg  (1152x864 handcrafted HD-2D island artwork)

Output:
  assets/ui/mesozoic_basin_map_bg.png      (630x550 RGBA, aligned 1:1 with CartographicMapStage @ 1152x720)

Enhancements over previous crop:
  1. Preserves 100% of the handcrafted HD-2D island (smooth coastlines, layered snow peaks,
     central river & delta, lush jungle wetlands, terracotta desert canyons & smoking craters).
  2. Seamlessly pads open ocean vertically/horizontally to exact CartographicMapStage aspect
     ratio so the continent is never squished AND the bottom-right bronze compass rose has
     generous breathing room with ZERO edge clipping!
  3. Overlays subtle warm cartographic lat/long grid lines & delicate coastal wave dashes
     strictly over deep/mid ocean (smoothly masked away from land & shallow reef surf).
  4. Renders a crisp, ornate bronze-gold compass rose with subtle cardinal N accent cleanly
     in the bottom-right deep ocean corner.
  5. Adds a gentle warm basalt edge vignette matching the carved-basalt map bezel.
"""

from __future__ import annotations

import math
import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC_ARTIFACT = Path(
    r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\amber_epoch_world_map_refined_1797601533311.jpg"
)
SRC_LOCAL = ROOT / "assets" / "ui" / "mesozoic_basin_map_source.jpg"
OUT_PATH = ROOT / "assets" / "ui" / "mesozoic_basin_map_bg.png"

OUT_W = 630
OUT_H = 550


def ensure_source() -> Path:
    if not SRC_LOCAL.exists():
        if SRC_ARTIFACT.exists():
            SRC_LOCAL.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(SRC_ARTIFACT, SRC_LOCAL)
        else:
            raise FileNotFoundError(f"Missing map source artwork: {SRC_LOCAL} and {SRC_ARTIFACT}")
    return SRC_LOCAL


def build_ocean_background(src: Image.Image, out_w: int, out_h: int) -> Image.Image:
    """Create a seamless deep-ocean canvas matching the source border ocean tones."""
    sw, sh = src.size
    # Sample average deep ocean colors along the 4 outer edges of the source image
    # (excluding the bottom-right compass rose corner)
    top_row = [src.getpixel((x, 6)) for x in range(20, sw - 20, 8)]
    bot_row = [src.getpixel((x, sh - 8)) for x in range(20, int(sw * 0.72), 8)]

    def avg_rgb(cols):
        n = max(1, len(cols))
        return (
            sum(c[0] for c in cols) / n,
            sum(c[1] for c in cols) / n,
            sum(c[2] for c in cols) / n,
        )

    c_top = avg_rgb(top_row)
    c_bot = avg_rgb(bot_row)

    bg = Image.new("RGB", (out_w, out_h))
    px = bg.load()
    for y in range(out_h):
        ty = y / float(out_h - 1)
        br = c_top[0] * (1.0 - ty) + c_bot[0] * ty
        bg_g = c_top[1] * (1.0 - ty) + c_bot[1] * ty
        bb = c_top[2] * (1.0 - ty) + c_bot[2] * ty
        for x in range(out_w):
            # Subtle radial ocean depth variation so padded bands blend invisibly
            nx = (x / float(out_w - 1) - 0.5) * 2.0
            ny = (ty - 0.5) * 2.0
            rad = math.sqrt(nx * nx + ny * ny)
            shade = 1.0 - max(0.0, rad - 0.65) * 0.16
            px[x, y] = (
                int(max(0, min(255, round(br * shade)))),
                int(max(0, min(255, round(bg_g * shade)))),
                int(max(0, min(255, round(bb * shade)))),
            )
    return bg


def is_deep_ocean_pixel(r: int, g: int, b: int) -> float:
    """Returns 0.0..1.0 ocean mask (1.0 = deep open ocean, 0.0 = land/shallow bright surf)."""
    # Deep ocean in amber_epoch_world_map_refined is dark teal-blue: R~15..38, G~46..86, B~68..112
    # Land has higher red or green than blue, or bright warm sand/green/snow/orange.
    if r > 62 or g > 112:
        return 0.0
    if b < r + 22:
        return 0.0
    # Smoothly fade out near turquoise coastal shallows (where g approaches b)
    teal_depth = (b - g) / 28.0  # deep water has b - g ~ 22..36, shallows have b - g ~ 5..14
    darkness = 1.0 - max(0.0, (g - 55) / 55.0)
    return max(0.0, min(1.0, teal_depth * 0.75 + darkness * 0.35))


def draw_crisp_compass_rose(img: Image.Image, cx: int, cy: int, outer_r: int = 34) -> None:
    """Draw a detailed, unclipped aged-bronze & amber-gold compass rose on RGBA canvas."""
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)

    # Soft dark ocean drop-shadow halo behind compass rose for crisp contrast
    for r in range(outer_r + 6, outer_r - 4, -1):
        a = int(34 * (1.0 - abs(r - outer_r) / 8.0))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(6, 16, 26, max(0, a)))

    # Concentric etched bronze rings
    ring_outer = int(outer_r * 0.72)
    ring_inner = int(outer_r * 0.56)
    d.ellipse(
        [cx - ring_outer, cy - ring_outer, cx + ring_outer, cy + ring_outer],
        outline=(184, 144, 82, 215),
        width=2,
    )
    d.ellipse(
        [cx - ring_inner, cy - ring_inner, cx + ring_inner, cy + ring_inner],
        outline=(132, 98, 52, 195),
        width=1,
    )

    # Degree tick marks around outer ring (every 30 deg)
    for deg in range(0, 360, 30):
        if deg % 90 == 0:
            continue
        ang = math.radians(deg)
        p0 = (cx + math.cos(ang) * (ring_inner + 1), cy + math.sin(ang) * (ring_inner + 1))
        p1 = (cx + math.cos(ang) * (ring_outer - 1), cy + math.sin(ang) * (ring_outer - 1))
        d.line([p0, p1], fill=(214, 174, 102, 170), width=1)

    col_gold_hi = (242, 206, 126, 245)
    col_bronze_mid = (192, 146, 78, 240)
    col_bronze_sh = (104, 74, 38, 245)
    col_outline = (36, 26, 16, 235)

    def draw_star_points(angles_deg, length, half_base, hi_c, sh_c):
        for deg in angles_deg:
            ang = math.radians(deg)
            tip = (cx + math.cos(ang) * length, cy + math.sin(ang) * length)
            perp_l = (cx + math.cos(ang - math.pi / 2) * half_base, cy + math.sin(ang - math.pi / 2) * half_base)
            perp_r = (cx + math.cos(ang + math.pi / 2) * half_base, cy + math.sin(ang + math.pi / 2) * half_base)
            # Light bevel half + dark bevel half (classic engraved nautical compass rose)
            d.polygon([(cx, cy), perp_l, tip], fill=hi_c, outline=col_outline)
            d.polygon([(cx, cy), tip, perp_r], fill=sh_c, outline=col_outline)

    # Secondary intercardinal points (NE, SE, SW, NW)
    draw_star_points([45, 135, 225, 315], outer_r * 0.72, 4.4, col_bronze_mid, col_bronze_sh)
    # Primary cardinal points (N, E, S, W) — North slightly longer & brighter
    draw_star_points([0, 90, 180], outer_r * 0.96, 5.8, col_gold_hi, col_bronze_sh)
    draw_star_points([270], outer_r * 1.06, 6.2, (255, 226, 142, 252), col_bronze_sh)

    # Center amber jewel boss
    d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(92, 64, 30, 250), outline=col_outline, width=1)
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(244, 180, 66, 255))
    d.point((cx - 1, cy - 1), fill=(255, 244, 196, 255))

    # Subtle crisp 'N' pixel glyph cleanly above the North spire
    nx, ny = cx - 3, cy - int(outer_r * 1.06) - 10
    n_glyph = [
        "10001",
        "11001",
        "10101",
        "10011",
        "10001",
    ]
    for gy, row in enumerate(n_glyph):
        for gx, ch in enumerate(row):
            if ch == "1":
                d.point((nx + gx + 1, ny + gy + 1), fill=(18, 22, 30, 210))
                d.point((nx + gx, ny + gy), fill=(248, 218, 144, 245))

    img.alpha_composite(overlay)


def build_backdrop() -> None:
    src_path = ensure_source()
    src = Image.open(src_path).convert("RGB")
    sw, sh = src.size

    # Step 1: Erase the source image's right-corner compass rose cleanly by filling its corner
    # with an elliptically feathered deep-ocean gradient (zero rectangular box seam!).
    src_clean = src.copy()
    # Sample clean deep ocean from the top-right and bottom-center deep sea
    deep_samples = [src.getpixel((x, sh - 18)) for x in range(int(sw * 0.42), int(sw * 0.70), 6)]
    tr_samples = [src.getpixel((sw - 22, y)) for y in range(int(sh * 0.50), int(sh * 0.68), 6)]
    all_samples = deep_samples + tr_samples
    avg_r = sum(c[0] for c in all_samples) / len(all_samples)
    avg_g = sum(c[1] for c in all_samples) / len(all_samples)
    avg_b = sum(c[2] for c in all_samples) / len(all_samples)

    spx = src_clean.load()
    # In the 1152x864 source, the compass rose is centered around (1062, 772) with radius ~86px.
    cr_x, cr_y = 1062.0, 774.0
    for y in range(660, sh):
        for x in range(940, sw):
            dist = math.hypot((x - cr_x) / 96.0, (y - cr_y) / 92.0)
            if dist < 1.25:
                # Smooth cosine falloff from 1.0 inside radius 0.85 to 0.0 at 1.25
                if dist <= 0.88:
                    blend = 1.0
                else:
                    t = (dist - 0.88) / (1.25 - 0.88)
                    blend = 0.5 * (1.0 + math.cos(t * math.pi))
                # Subtle natural corner depth darkening matching the surrounding sea
                corner_t = max(0.0, (x - 940) / 212.0 * 0.5 + (y - 660) / 204.0 * 0.5)
                tr = avg_r * (1.0 - corner_t * 0.14)
                tg = avg_g * (1.0 - corner_t * 0.14)
                tb = avg_b * (1.0 - corner_t * 0.14)
                orig = spx[x, y]
                spx[x, y] = (
                    int(round(orig[0] * (1.0 - blend) + tr * blend)),
                    int(round(orig[1] * (1.0 - blend) + tg * blend)),
                    int(round(orig[2] * (1.0 - blend) + tb * blend)),
                )

    # Step 2: Fit the island artwork into OUT_W x OUT_H with preserved aspect ratio (zero distortion!)
    # and slightly shifted upward by ~10px so the bottom-left legend pill has clean sea/coast room
    # while matching every interactive node coordinate in GameState.WORLD_MAP_NODES!
    target_w = OUT_W + 24  # tiny trim of empty far-left/right ocean margin while keeping all coasts 100% inside
    scale = target_w / float(sw)
    fit_w = int(round(sw * scale))
    fit_h = int(round(sh * scale))
    resized = src_clean.resize((fit_w, fit_h), Image.Resampling.LANCZOS)

    # Slightly enhance local contrast & crispness so coasts, peaks, and dunes pop at 1152x720
    resized = ImageEnhance.Contrast(resized).enhance(1.06)
    resized = ImageEnhance.Color(resized).enhance(1.05)
    resized = ImageEnhance.Sharpness(resized).enhance(1.18)

    # Compose onto seamless deep-ocean canvas (padded cleanly top & bottom)
    bg = build_ocean_background(src_clean, OUT_W, OUT_H)
    paste_x = (OUT_W - fit_w) // 2
    paste_y = (OUT_H - fit_h) // 2 - 14  # Lift island gently so SW palms clear bottom-left legend!

    # Create feathered alpha mask on top/bottom edges of resized image so ocean seam is 100% invisible
    mask = Image.new("L", (fit_w, fit_h), 255)
    mpx = mask.load()
    feather = 36
    for y in range(fit_h):
        a_top = min(1.0, y / float(feather))
        a_bot = min(1.0, (fit_h - 1 - y) / float(feather))
        a_val = int(round(255 * min(a_top, a_bot)))
        if a_val < 255:
            for x in range(fit_w):
                mpx[x, y] = a_val

    bg.paste(resized, (paste_x, paste_y), mask)
    out = bg.convert("RGBA")

    # Step 3: Build smooth deep-ocean mask so cartographic grid & delicate wave ripples appear ONLY on water
    raw_ocean = Image.new("L", (OUT_W, OUT_H), 0)
    opx = out.load()
    ompx = raw_ocean.load()
    for y in range(OUT_H):
        for x in range(OUT_W):
            r, g, b, _ = opx[x, y]
            ompx[x, y] = int(round(is_deep_ocean_pixel(r, g, b) * 255))
    # Smoothly blur ocean mask so grid lines & waves fade gently as they approach shallow turquoise reefs
    ocean_mask = raw_ocean.filter(ImageFilter.GaussianBlur(radius=6.0))
    om = ocean_mask.load()

    # Step 4: Subtle warm antique-gold cartographic lat/long grid + delicate horizontal ocean wave glints
    grid_layer = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    gpx = grid_layer.load()
    grid_step_x = 63
    grid_step_y = 55
    for x in range(grid_step_x, OUT_W, grid_step_x):
        for y in range(OUT_H):
            m = om[x, y] / 255.0
            if m > 0.08:
                gpx[x, y] = (218, 192, 134, int(round(30 * m)))
    for y in range(grid_step_y, OUT_H, grid_step_y):
        for x in range(OUT_W):
            m = om[x, y] / 255.0
            if m > 0.08:
                prev = gpx[x, y]
                a = max(prev[3], int(round(30 * m)))
                gpx[x, y] = (218, 192, 134, a)

    # Subtle wave dashes in open ocean (classic hand-drawn nautical chart texture)
    gdraw = ImageDraw.Draw(grid_layer)
    for row_i in range(2, OUT_H - 12, 18):
        for col_i in range(14, OUT_W - 24, 38):
            wx = col_i + ((row_i * 7) % 19)
            wy = row_i + ((col_i * 3) % 7) - 3
            if 10 <= wx < OUT_W - 20 and 10 <= wy < OUT_H - 10:
                m = om[wx, wy] / 255.0
                if m > 0.45:
                    wlen = 8 + ((wx + wy) % 7)
                    a = int(round(36 * m))
                    # Gentle curved pixel wave crest
                    gdraw.line([(wx, wy), (wx + wlen // 2, wy - 1), (wx + wlen, wy)], fill=(138, 198, 214, a), width=1)
                    gdraw.line([(wx + 2, wy + 2), (wx + wlen - 2, wy + 2)], fill=(96, 158, 180, int(a * 0.65)), width=1)

    out.alpha_composite(grid_layer)

    # Step 5: Unclipped detailed bronze compass rose seated cleanly in bottom-right open water
    # (well clear of the bottom-left legend panel and safely inset from right/bottom frame edges!)
    draw_crisp_compass_rose(out, OUT_W - 46, OUT_H - 46, outer_r=31)

    # Step 6: Subtle dark basalt inner frame vignette (keeps center bright, ties edges into bronze bezel)
    vpx = out.load()
    for y in range(OUT_H):
        for x in range(OUT_W):
            ed = min(x, y, OUT_W - 1 - x, OUT_H - 1 - y)
            if ed < 22:
                t = ((22 - ed) / 22.0) ** 1.6 * 0.38
                r, g, b, a = vpx[x, y]
                vpx[x, y] = (
                    int(round(r * (1.0 - t) + 12 * t)),
                    int(round(g * (1.0 - t) + 15 * t)),
                    int(round(b * (1.0 - t) + 22 * t)),
                    a,
                )

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT_PATH)
    print(f"[KINDLE MAP ART] Saved {OUT_PATH} ({OUT_W}x{OUT_H})")


if __name__ == "__main__":
    build_backdrop()
