"""Generates crisp pixel-art assets for the Opening Cinematic overhaul:
1. assets/ui/ancient_amber_medallion.png (128x128):
   - Mathematically smooth tapered Fibonacci/Ammonite spiral with layered molten-amber shading
     (white-hot core -> bright gold -> rich amber -> deep burnt orange) and subtle ammonite chamber ribs.
   - Ornate carved basalt & beveled aged-bronze outer ring with 12 recessed prehistoric rune glyphs
     and 4 prong-set cardinal glowing amber gems (N, E, S, W).
2. assets/ui/cinematic/crest_flame.png (64x64)
3. assets/ui/cinematic/crest_wave.png (64x64)
4. assets/ui/cinematic/crest_leaf.png (64x64)
All outputs strictly crisp pixel art (no blur, exact alpha transparency) for TEXTURE_FILTER_NEAREST.
"""

import math
import os
from PIL import Image

BASE_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\ui"
CIN_DIR = os.path.join(BASE_DIR, "cinematic")
os.makedirs(CIN_DIR, exist_ok=True)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def lerp_rgb(c1, c2, t: float):
    t = clamp(t, 0.0, 1.0)
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
    )


def build_ancient_amber_medallion() -> None:
    sz = 128
    cx = (sz - 1) * 0.5
    cy = (sz - 1) * 0.5
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    px = img.load()

    # Palette
    INK = (12, 11, 16)
    BASALT_DARK = (20, 21, 28)
    BASALT_MID = (32, 34, 44)
    BASALT_HI = (50, 52, 66)
    BRONZE_LO = (76, 48, 22)
    BRONZE_MID = (140, 98, 57)
    BRONZE_HI = (206, 154, 86)
    BRONZE_GLINT = (255, 228, 152)

    AMBER_DEEP = (158, 46, 12)
    AMBER_RICH = (238, 128, 26)
    AMBER_GOLD = (255, 198, 66)
    AMBER_HOT = (255, 246, 206)

    # Precompute dense polyline samples along a graceful 3.1-turn Ammonite / Fibonacci spiral
    # r(t) grows smoothly from center (0) to r_max (37.5), with smooth tapered ribbon half-width
    spiral_pts = []
    num_samples = 720
    theta_max = 3.05 * 2.0 * math.pi
    for i in range(num_samples + 1):
        u = i / num_samples  # 0 at core -> 1 at outer lip
        theta = u * theta_max - math.pi * 0.35
        # Smooth organic ammonite growth curve (blended Archimedean + gentle exponential)
        r = 37.2 * (0.62 * u + 0.38 * (u ** 1.48))
        # Tapered thickness: glowing molten bead at core, thickening gracefully outward, tapering neatly at tip
        tip_taper = clamp((1.0 - u) * 9.5, 0.0, 1.0)
        core_swell = 1.0 + 0.45 * math.exp(-u * 14.0)
        half_w = (1.55 + 2.55 * (u ** 0.72)) * tip_taper * core_swell
        if u < 0.04:
            half_w = max(half_w, 2.8)
        sx = cx + math.cos(theta) * r
        sy = cy + math.sin(theta) * r
        spiral_pts.append((sx, sy, half_w, u, theta))

    # 12 recessed prehistoric rune glyph patterns (5x7 local polar grid around the basalt ring)
    RUNE_PATTERNS = [
        # 0: chevron peak
        ["00100", "01010", "10001", "00100", "01010", "00100", "00000"],
        # 1: double fang
        ["10001", "10101", "11011", "01010", "01010", "00100", "00000"],
        # 2: amber diamond
        ["00100", "01010", "10101", "01010", "00100", "00100", "00000"],
        # 3: lightning rune
        ["01110", "00100", "01000", "01110", "00010", "00100", "01000"],
        # 4: fossil trident
        ["10101", "10101", "01110", "00100", "00100", "01110", "00000"],
        # 5: stepped pyramid
        ["00100", "01110", "01010", "11011", "10001", "11111", "00000"],
    ]

    # Step 1: Paint circular basalt & aged-bronze medallion body + etched runes
    for y in range(sz):
        for x in range(sz):
            dx = x - cx
            dy = y - cy
            dist = math.hypot(dx, dy)
            if dist > 62.5:
                continue

            ang = math.atan2(dy, dx)
            # Top-left directional lighting scalar for crisp metallic bevels
            light_dir = (-dx * 0.68 - dy * 0.73) / max(1.0, dist)  # -1..+1

            # Outer carved stone silhouette & outer metallic bronze bezel
            if dist >= 60.8:
                px[x, y] = (*INK, 255)
            elif dist >= 57.6:
                # Outer beveled aged-bronze rim with subtle notched studs every 15 deg
                notch = abs(((math.degrees(ang) + 360.0) % 15.0) - 7.5)
                if dist > 59.6:
                    col = lerp_rgb(BRONZE_MID, BRONZE_GLINT, clamp(light_dir * 0.6 + 0.45, 0.0, 1.0))
                elif dist > 58.3:
                    col = lerp_rgb(BRONZE_LO, BRONZE_HI, clamp(light_dir * 0.55 + 0.48, 0.0, 1.0))
                else:
                    col = lerp_rgb(INK, BRONZE_LO, 0.65)
                if notch < 1.15 and 58.1 < dist < 59.9:
                    col = lerp_rgb(col, BRONZE_GLINT, 0.42)
                px[x, y] = (*col, 255)
            elif dist >= 56.2:
                # Recessed dark shadow channel separating outer bronze rim from carved basalt band
                px[x, y] = (*INK, 255)
            elif dist >= 45.2:
                # Carved basalt rune ring (r = 45.2..56.2) with subtle stone grain & 12 prehistoric glyphs!
                grain = ((x * 7 + y * 13) % 17 == 0)
                grain_d = ((x * 11 + y * 5) % 19 == 0)
                base_col = BASALT_MID
                if grain:
                    base_col = BASALT_HI
                elif grain_d:
                    base_col = BASALT_DARK
                # Subtle inner bevel along the stone band edges
                if dist > 54.8:
                    base_col = lerp_rgb(base_col, BASALT_DARK, 0.55)
                elif dist < 46.6:
                    base_col = lerp_rgb(base_col, BASALT_HI, 0.35 if light_dir > 0 else 0.12)

                # Etch 12 recessed prehistoric rune slots (skipping the 4 cardinal gem sockets at 0,90,180,270)
                deg = (math.degrees(ang) + 360.0) % 360.0
                sector_idx = int(deg // 22.5)  # 16 sectors of 22.5 deg; cardinal gems sit on 0,4,8,12
                sector_center = sector_idx * 22.5 + 11.25
                # Actually align cardinals cleanly at 0, 90, 180, 270 -> shift by 11.25
                deg_s = (deg + 11.25) % 360.0
                slot = int(deg_s // 22.5)
                local_a = (deg_s % 22.5) - 11.25  # -11.25..+11.25 deg
                is_cardinal = (slot % 4 == 0)
                if not is_cardinal:
                    # Subtle bronze divider tick between rune panels
                    if abs(abs(local_a) - 10.6) < 0.85 and 46.6 < dist < 54.8:
                        base_col = lerp_rgb(BRONZE_LO, BRONZE_MID, clamp(light_dir * 0.4 + 0.5, 0.0, 1.0))
                    else:
                        # Sample 5x7 rune bitmap mapped into polar coordinates
                        rx = int(round((local_a / 7.5 + 1.0) * 2.0))
                        ry = int(round(((54.4 - dist) / 7.6) * 6.0))
                        if 0 <= rx < 5 and 0 <= ry < 7:
                            pat = RUNE_PATTERNS[slot % len(RUNE_PATTERNS)]
                            if pat[ry][rx] == "1":
                                # Recessed glowing etched prehistoric amber-bronze glyph
                                glow_m = 0.5 + 0.5 * math.sin(slot * 1.7)
                                base_col = lerp_rgb(BRONZE_MID, AMBER_GOLD, 0.38 + 0.28 * glow_m)
                px[x, y] = (*base_col, 255)
            elif dist >= 43.8:
                px[x, y] = (*INK, 255)
            elif dist >= 41.2:
                # Inner beveled aged-bronze collar framing the molten amber spiral well
                if dist > 42.6:
                    col = lerp_rgb(BRONZE_MID, BRONZE_GLINT, clamp(-light_dir * 0.5 + 0.55, 0.0, 1.0))
                else:
                    col = lerp_rgb(BRONZE_LO, BRONZE_HI, clamp(light_dir * 0.5 + 0.42, 0.0, 1.0))
                px[x, y] = (*col, 255)
            elif dist >= 40.0:
                px[x, y] = (*INK, 255)
            else:
                # Deep recessed obsidian chamber well behind the glowing spiral with faint warm inner glow
                well_glow = math.exp(-((dist / 26.0) ** 2))
                col = lerp_rgb(BASALT_DARK, (54, 24, 12), well_glow * 0.62)
                if (x + y) % 4 == 0 and dist > 18.0:
                    col = lerp_rgb(col, BASALT_MID, 0.25)
                px[x, y] = (*col, 255)

    # Step 2: Sculpt the Smooth Tapered Molten-Amber Ammonite Spiral inside the obsidian well (r < 39.8)
    for y in range(int(cy - 41), int(cy + 42)):
        for x in range(int(cx - 41), int(cx + 42)):
            dist_c = math.hypot(x - cx, y - cy)
            if dist_c >= 39.8:
                continue
            # Find minimum normalized distance to any sample on the spiral curve
            best_nd = 999.0
            best_u = 0.0
            best_theta = 0.0
            best_dx = 0.0
            best_dy = 0.0
            for sx, sy, hw, u, theta in spiral_pts:
                if abs(x - sx) > hw + 4.5 or abs(y - sy) > hw + 4.5:
                    continue
                d = math.hypot(x - sx, y - sy)
                nd = d / max(0.35, hw)
                if nd < best_nd:
                    best_nd = nd
                    best_u = u
                    best_theta = theta
                    best_dx = (x - sx) / max(0.35, hw)
                    best_dy = (y - sy) / max(0.35, hw)

            if best_nd < 1.85:
                bg_r, bg_g, bg_b, _ = px[x, y]
                if best_nd >= 1.05:
                    # Warm molten bloom aura hugging the spiral edge inside the dark well
                    aura = clamp(1.0 - (best_nd - 1.05) / 0.80, 0.0, 1.0) ** 1.7
                    aura *= (1.0 - 0.35 * best_u)
                    col = lerp_rgb((bg_r, bg_g, bg_b), AMBER_DEEP, aura * 0.82)
                    px[x, y] = (*col, 255)
                elif best_nd >= 0.86:
                    # Crisp burnt-orange outer molten rim
                    col = lerp_rgb(AMBER_DEEP, AMBER_RICH, 0.35 * (1.0 - best_u))
                    px[x, y] = (*col, 255)
                else:
                    # Layered molten-amber sculptural fill:
                    # Cross-section profile (hot core along center ridge) + radial core-to-tip temperature drop
                    # + subtle ammonite chamber ribs along theta!
                    ridge = clamp(1.0 - best_nd / 0.86, 0.0, 1.0)
                    # Subtle directional bevel highlight from top-left
                    bevel = clamp((-best_dx * 0.55 - best_dy * 0.65) * 0.22, -0.18, 0.24)
                    # Ammonite fossil chamber flutes (gentle periodic sheen every ~24 deg on outer turns)
                    rib = 0.08 * math.sin(best_theta * 14.0) * clamp(best_u * 1.4, 0.0, 1.0)
                    heat = clamp(ridge * 0.78 + (1.0 - best_u) * 0.42 + bevel + rib, 0.0, 1.0)
                    # Quantize lightly into 5 crisp pixel-art molten bands so it looks hand-pixelled!
                    if heat > 0.84:
                        col = AMBER_HOT
                    elif heat > 0.62:
                        col = lerp_rgb(AMBER_GOLD, AMBER_HOT, (heat - 0.62) / 0.22)
                    elif heat > 0.38:
                        col = lerp_rgb(AMBER_RICH, AMBER_GOLD, (heat - 0.38) / 0.24)
                    else:
                        col = lerp_rgb(AMBER_DEEP, AMBER_RICH, heat / 0.38)
                    px[x, y] = (*col, 255)

    # Step 3: Mount Four Ornate Prong-Set Solid Glowing Cardinal Amber Diamond Gems (N, E, S, W) at r = 51.0
    for g_deg in (0.0, 90.0, 180.0, 270.0):
        rad = math.radians(g_deg)
        gx = cx + math.cos(rad) * 51.0
        gy = cy + math.sin(rad) * 51.0
        x0 = max(0, int(math.floor(gx - 8)))
        x1 = min(sz - 1, int(math.ceil(gx + 8)))
        y0 = max(0, int(math.floor(gy - 8)))
        y1 = min(sz - 1, int(math.ceil(gy + 8)))
        for ty in range(y0, y1 + 1):
            for tx in range(x0, x1 + 1):
                ox = tx - gx
                oy = ty - gy
                md = abs(ox) + abs(oy)
                ed = math.hypot(ox, oy)
                # 4 gleaming bronze corner bezel prongs gripping the diamond gem
                if abs(abs(ox) - 3.8) < 0.75 and abs(abs(oy) - 3.8) < 0.75:
                    px[tx, ty] = (*BRONZE_GLINT, 255)
                    continue
                if md <= 6.4:
                    if md >= 5.3:
                        px[tx, ty] = (*INK, 255)
                    elif md >= 4.1:
                        bcol = BRONZE_GLINT if (ox + oy < -0.5) else (BRONZE_HI if ox <= 0.5 else BRONZE_LO)
                        px[tx, ty] = (*bcol, 255)
                    elif md >= 3.1:
                        px[tx, ty] = (*AMBER_DEEP, 255)
                    elif md >= 1.7:
                        # Faceted diamond amber cuts (bright gold top-left facet, rich amber lower-right)
                        gcol = AMBER_GOLD if (ox + oy <= 0.3) else AMBER_RICH
                        px[tx, ty] = (*gcol, 255)
                    else:
                        gcol = AMBER_HOT if (ox <= 0.4 and oy <= 0.4) else AMBER_GOLD
                        px[tx, ty] = (*gcol, 255)
                elif ed < 6.8 and (abs(ox) <= 1.2 or abs(oy) <= 1.2):
                    px[tx, ty] = (*BRONZE_MID, 255)

    out_path = os.path.join(BASE_DIR, "ancient_amber_medallion.png")
    img.save(out_path)
    print(f"Saved {out_path} ({sz}x{sz})")


def build_elemental_crests() -> None:
    """Builds 3 crisp 64x64 pixel-art elemental crest watermarks (Flame, Wave, Leaf) in pure white+alpha
    so they tint cleanly behind Kindlony, Finnyx, and Cycylo inside the diagonal starter spotlight."""
    sz = 64
    c = (sz - 1) * 0.5

    # 1. FLAME CREST (Kindlony) — sleek curved prehistoric roaring flame emblem with tapered teardrop cutout
    im_f = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    pf = im_f.load()
    for y in range(sz):
        for x in range(sz):
            nx = (x - c) / 26.0
            ny = (y - c) / 26.0
            r = math.hypot(nx, ny)
            ang = math.atan2(ny, nx)
            in_ring = (0.86 <= r <= 0.96) and (math.sin(ang * 4.0) > -0.35)
            # Sweeping main curved flame tongue rising to a sharp S-curved point at top
            s_curve = 0.18 * math.sin((ny + 0.85) * 2.4) * clamp(0.65 - ny, 0.0, 1.4)
            u_y = clamp((ny + 0.84) / 1.58, 0.0, 1.0)  # 0 at tip -> 1 at base
            w_main = 0.62 * math.sin(u_y * math.pi) ** 0.72 * (0.45 + 0.55 * u_y)
            in_main = (-0.84 <= ny <= 0.74) and (abs(nx - s_curve) <= w_main)
            # Graceful side flame tongues sweeping upward
            in_left = (-0.36 <= ny <= 0.60) and (abs(nx + 0.36 + 0.14 * (0.3 - ny)) <= 0.22 * math.sin(clamp((ny + 0.36) / 0.96, 0.0, 1.0) * math.pi))
            in_right = (-0.28 <= ny <= 0.62) and (abs(nx - 0.36 - 0.12 * (0.3 - ny)) <= 0.22 * math.sin(clamp((ny + 0.28) / 0.90, 0.0, 1.0) * math.pi))
            # Smooth tapered teardrop hollow inside lower flame
            uh = clamp((ny + 0.16) / 0.76, 0.0, 1.0)
            w_hole = 0.27 * math.sin(uh * math.pi) ** 0.85 * (0.25 + 0.75 * uh)
            in_hole = (-0.16 <= ny <= 0.60) and (abs(nx - 0.04 * (0.3 - ny)) <= w_hole)
            # Inner glowing flame kernel teardrop
            uk = clamp((ny - 0.14) / 0.40, 0.0, 1.0)
            in_kernel = (0.14 <= ny <= 0.54) and (abs(nx) <= 0.12 * math.sin(uk * math.pi))
            if in_ring:
                pf[x, y] = (255, 255, 255, 195)
            elif ((in_main or in_left or in_right) and not in_hole) or in_kernel:
                pf[x, y] = (255, 255, 255, 240)
    im_f.save(os.path.join(CIN_DIR, "crest_flame.png"))

    # 2. WAVE CREST (Finnyx) — swirling tidal crest + twin droplet arcs inside a circular seal
    im_w = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    pw = im_w.load()
    for y in range(sz):
        for x in range(sz):
            nx = (x - c) / 26.0
            ny = (y - c) / 26.0
            r = math.hypot(nx, ny)
            ang = math.atan2(ny, nx)
            in_ring = (0.86 <= r <= 0.96) and (math.cos(ang * 3.0) > -0.35)
            # Sweeping ocean wave spiral crescent
            in_outer_wave = (0.34 <= r <= 0.72) and (ang > -2.35 and ang < 1.35)
            # Inner curling crest hook
            hook_d = math.hypot(nx - 0.14, ny + 0.10)
            in_hook = (0.14 <= hook_d <= 0.34) and (math.atan2(ny + 0.10, nx - 0.14) < 0.65)
            # Flowing lower tide ribbons
            rib1 = abs(ny - 0.38 - 0.10 * math.sin(nx * 5.2)) < 0.075 and abs(nx) < 0.68
            rib2 = abs(ny - 0.60 - 0.08 * math.sin(nx * 5.6 + 1.2)) < 0.065 and abs(nx) < 0.52
            # Top spray droplet
            drop = math.hypot((nx + 0.44) * 1.2, (ny + 0.46) * 0.9) < 0.14
            if in_ring:
                pw[x, y] = (255, 255, 255, 195)
            elif in_outer_wave or in_hook or rib1 or rib2 or drop:
                pw[x, y] = (255, 255, 255, 235)
    im_w.save(os.path.join(CIN_DIR, "crest_wave.png"))

    # 3. LEAF CREST (Cycylo) — crisp prehistoric cycad / canopy leaf emblem with carved center vein & lateral leaflets
    im_l = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    pl = im_l.load()
    for y in range(sz):
        for x in range(sz):
            nx = (x - c) / 26.0
            ny = (y - c) / 26.0
            r = math.hypot(nx, ny)
            ang = math.atan2(ny, nx)
            in_ring = (0.86 <= r <= 0.96) and (math.sin(ang * 6.0) > -0.25)
            # Rotate coordinates 32 deg so leaf sweeps heroically diagonally
            ca, sa = math.cos(0.52), math.sin(0.52)
            lx = nx * ca - ny * sa
            ly = nx * sa + ny * ca
            # Pointed almond canopy leaf silhouette
            half_w = 0.56 * math.sin(clamp((ly + 0.78) / 1.56, 0.0, 1.0) * math.pi) ** 0.85
            in_leaf = (-0.78 <= ly <= 0.78) and (abs(lx) <= half_w)
            # Cut out central midrib & angled veins for bold botanical graphic style
            mid_cut = (abs(lx) < 0.055) and (-0.56 <= ly <= 0.66)
            vein_cut = False
            for vy in (-0.34, -0.06, 0.22):
                vdist = abs((ly - vy) - abs(lx) * 0.72)
                if vdist < 0.045 and 0.06 < abs(lx) < half_w * 0.82:
                    vein_cut = True
            stem = (abs(lx) < 0.06) and (0.68 <= ly <= 0.92)
            if in_ring:
                pl[x, y] = (255, 255, 255, 195)
            elif (in_leaf and not mid_cut and not vein_cut) or stem:
                pl[x, y] = (255, 255, 255, 238)
    im_l.save(os.path.join(CIN_DIR, "crest_leaf.png"))
    print("Saved crest_flame.png, crest_wave.png, crest_leaf.png (64x64)")


if __name__ == "__main__":
    build_ancient_amber_medallion()
    build_elemental_crests()
