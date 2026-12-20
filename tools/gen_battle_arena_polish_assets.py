"""
Generate Battle HUD, Arena Floor & Distinct Trainer/Spectator Polish Assets:
  1. Softened Arena Floor Textures (28-30% lower grout/grid contrast) + Worn Sand Center Patch:
       - res://assets/battle/arena_stadium_brick_soft.png
       - res://assets/battle/arena_outdoor_cobble_soft.png
       - res://assets/battle/arena_center_sand_patch.png
  2. Distinct Trainer Sprites (Zero duplicate silhouettes between Player, Rival Vex, Warden Taro, Route Trainers):
       - res://assets/characters/bw2/player_male_walk.png  (Heroic Cobalt-Blue & Cream Jacket + Red Scarf)
       - res://assets/characters/bw2/taro_walk.png         (Seasoned Broad-Shouldered Triassic Fossil-Smith: Slate-Charcoal Hair, Amber Forge Band, Terracotta/Leather Smith Apron)
  3. Dedicated 6-Role Civilian Stadium Spectator Pool (100% distinct from Player, Rival, Wardens, Route Trainers):
       - res://assets/characters/bw2/spectator_hiker_walk.png
       - res://assets/characters/bw2/spectator_lass_walk.png
       - res://assets/characters/bw2/spectator_youngster_walk.png
       - res://assets/characters/bw2/spectator_scholar_walk.png
       - res://assets/characters/bw2/spectator_cyclist_walk.png
       - res://assets/characters/bw2/spectator_elder_walk.png
"""

import math
import os
from PIL import Image, ImageDraw

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot"
TILES_DIR = os.path.join(ROOT, "assets", "tiles", "bw2")
BATTLE_DIR = os.path.join(ROOT, "assets", "battle")
BW2_DIR = os.path.join(ROOT, "assets", "characters", "bw2")
SCRATCH_DIR = r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\scratch"

os.makedirs(BATTLE_DIR, exist_ok=True)
os.makedirs(SCRATCH_DIR, exist_ok=True)


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        clamp_u8(c0[0] + (c1[0] - c0[0]) * t),
        clamp_u8(c0[1] + (c1[1] - c0[1]) * t),
        clamp_u8(c0[2] + (c1[2] - c0[2]) * t),
    )


def rgb_to_hsv(r: int, g: int, b: int) -> tuple[float, float, float]:
    rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
    mx, mn = max(rf, gf, bf), min(rf, gf, bf)
    d = mx - mn
    if d < 1e-6:
        h = 0.0
    elif mx == rf:
        h = (60.0 * ((gf - bf) / d)) % 360.0
    elif mx == gf:
        h = (60.0 * ((bf - rf) / d) + 120.0) % 360.0
    else:
        h = (60.0 * ((rf - gf) / d) + 240.0) % 360.0
    s = 0.0 if mx < 1e-6 else d / mx
    return h, s, mx


def soften_floor_tile(src_path: str, dst_path: str, pull_dark_amount: float, global_soften: float, warm_floor_rgb: tuple[int, int, int]) -> None:
    """Reduce dark mortar/grout contrast by ~28-30% while keeping crisp pixel-art stone texture."""
    src = Image.open(src_path).convert("RGBA")
    w, h = src.size
    px = src.load()

    # Compute mean RGB of tile
    sr = sg = sb = cnt = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 128:
                sr += r
                sg += g
                sb += b
                cnt += 1
    mr, mg, mb = sr / max(1, cnt), sg / max(1, cnt), sb / max(1, cnt)
    mean_luma = 0.299 * mr + 0.587 * mg + 0.114 * mb

    out = Image.new("RGBA", (w, h))
    opx = out.load()
    lumas_before = []
    lumas_after = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            luma = 0.299 * r + 0.587 * g + 0.114 * b
            lumas_before.append(luma)
            # Pull toward mean globally to reduce high-frequency shimmer
            nr = r + (mr - r) * global_soften
            ng = g + (mg - g) * global_soften
            nb = b + (mb - b) * global_soften
            # Extra lift specifically for harsh dark grout/mortar lines
            if luma < mean_luma * 0.86:
                darkness = max(0.0, min(1.0, (mean_luma * 0.86 - luma) / max(1.0, mean_luma * 0.86)))
                lift = pull_dark_amount * (0.45 + 0.55 * darkness)
                nr = nr + (warm_floor_rgb[0] - nr) * lift
                ng = ng + (warm_floor_rgb[1] - ng) * lift
                nb = nb + (warm_floor_rgb[2] - nb) * lift
            cr, cg, cb = clamp_u8(nr), clamp_u8(ng), clamp_u8(nb)
            opx[x, y] = (cr, cg, cb, a)
            lumas_after.append(0.299 * cr + 0.587 * cg + 0.114 * cb)

    out.save(dst_path)
    std_b = math.sqrt(sum((v - mean_luma) ** 2 for v in lumas_before) / len(lumas_before))
    mean_a = sum(lumas_after) / len(lumas_after)
    std_a = math.sqrt(sum((v - mean_a) ** 2 for v in lumas_after) / len(lumas_after))
    print(f"[FLOOR] {os.path.basename(dst_path)}: min {min(lumas_before):.1f}->{min(lumas_after):.1f}, std {std_b:.1f}->{std_a:.1f} ({(1.0 - std_a / max(1e-5, std_b)) * 100:.1f}% softer)")


def build_center_sand_patch(dst_path: str) -> None:
    """Crisp 160x112 pixel-art dithered worn sand/dirt battle center patch for clean creature contrast."""
    w, h = 160, 112
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = (w - 1) * 0.5, (h - 1) * 0.5
    rx, ry = w * 0.45, h * 0.44

    # 4x4 Bayer matrix for authentic HD-2D pixel-art feathered edge dither
    bayer4 = [
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ]

    def hash2(ix: int, iy: int) -> float:
        n = (ix * 374761393 + iy * 668265263) ^ (ix * 1274126177)
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return (n & 0xFFFF) / 65535.0

    for y in range(h):
        for x in range(w):
            nx = (x - cx) / rx
            ny = (y - cy) / ry
            ang = math.atan2(ny, nx)
            # Organic worn battle-ground silhouette perturbation
            wobble = (
                0.065 * math.sin(ang * 3.0 + 0.6)
                + 0.045 * math.cos(ang * 5.0 - 1.1)
                + 0.025 * math.sin(ang * 9.0 + 2.0)
            )
            d = math.sqrt(nx * nx + ny * ny) - wobble
            if d >= 1.04:
                continue

            # Smooth coverage curve with pixel-art dithered fade from d=0.58 to d=1.02
            if d <= 0.54:
                cov = 1.0
            else:
                cov = max(0.0, min(1.0, 1.0 - (d - 0.54) / 0.48))

            thresh = (bayer4[y % 4][x % 4] + 0.5) / 16.0
            if cov < 0.88 and cov < thresh * 0.92:
                continue

            # Warm worn sandstone/packed-earth palette with subtle scuff arcs & grain
            n1 = hash2(x // 2, y // 2)
            n2 = hash2(x, y)
            # Subtle central footwork wear ring
            ring_wear = math.exp(-((d - 0.42) ** 2) / 0.018)
            base_c = lerp_rgb((176, 149, 108), (192, 168, 128), 0.35 + 0.35 * (1.0 - min(1.0, d)))
            if n1 < 0.16:
                base_c = lerp_rgb(base_c, (148, 124, 88), 0.45)  # fine compacted pebble shade
            elif n1 > 0.86:
                base_c = lerp_rgb(base_c, (206, 184, 144), 0.42)  # sunlit sand speck
            if ring_wear > 0.35 and (x + y * 2) % 3 == 0:
                base_c = lerp_rgb(base_c, (198, 176, 138), 0.25 * ring_wear)
            if n2 < 0.05 and d < 0.72:
                base_c = lerp_rgb(base_c, (132, 108, 76), 0.52)

            alpha = clamp_u8(204.0 * min(1.0, cov * 1.18))
            if d > 0.72:
                alpha = clamp_u8(alpha * max(0.28, (1.04 - d) / 0.32))
            px[x, y] = (base_c[0], base_c[1], base_c[2], alpha)

    img.save(dst_path)
    print(f"[FLOOR] Saved worn sand center patch: {dst_path} ({img.size})")


def build_heroic_player_male() -> None:
    """
    Upgrade player_male_walk.png so he reads unmistakably as the Blue-Team Protagonist:
    Crisp Cobalt-Blue & Cream explorer jacket + bright scarlet scarf (zero visual confusion with Rival Vex's dark obsidian trenchcoat!).
    """
    src_path = os.path.join(BW2_DIR, "player_male_walk.png")
    src = Image.open(src_path).convert("RGBA")
    # Idempotency guard: if jacket already has vivid cobalt blue pixels, skip re-tinting
    check_px = src.load()
    cobalt_hits = 0
    for cy in range(46, 60):
        for cx in range(24, 56):
            r, g, b, a = check_px[cx, cy]
            if a > 128 and b > 140 and b > r + 40:
                cobalt_hits += 1
    if cobalt_hits >= 25:
        print(f"[TRAINER] player_male_walk.png already upgraded to Heroic Cobalt-Blue ({cobalt_hits} cobalt px); skipping.")
        return
    out = src.copy()
    px = out.load()

    for cell_y in range(4):
        for cell_x in range(4):
            x0, y0 = cell_x * 80, cell_y * 80
            for ly in range(80):
                for lx in range(80):
                    r, g, b, a = px[x0 + lx, y0 + ly]
                    if a < 128:
                        continue
                    hue, sat, val = rgb_to_hsv(r, g, b)
                    if val < 0.14:
                        continue  # preserve crisp 1px dark ink outlines
                    # Convert dark charcoal/navy coat (ly 40..66, cool desaturated/blue-slate) -> Vibrant Heroic Cobalt-Blue Jacket!
                    if 40 <= ly <= 66 and not ((hue <= 28 or hue >= 332) and sat > 0.35) and not (32 <= hue <= 56 and sat > 0.40):
                        # Keep skin hands untouched (warm peach hue 12..36, high val)
                        if 10 <= hue <= 36 and val > 0.56 and sat > 0.22:
                            continue
                        # Inner chest stripe (center vertical placket on front view) -> crisp cream explorer shirt
                        if cell_y == 0 and 36 <= lx <= 43 and 46 <= ly <= 60:
                            t = max(0.0, min(1.0, (val - 0.15) / 0.55))
                            nr, ng, nb = lerp_rgb((212, 218, 228), (246, 244, 236), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                        elif sat < 0.55 and val < 0.62:
                            t = max(0.0, min(1.0, (val - 0.14) / 0.44))
                            nr, ng, nb = lerp_rgb((28, 76, 158), (82, 162, 242), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # Brighten crisp cyan/cobalt sleeve cuffs & hem accent
                    if 56 <= ly <= 62 and sat < 0.45 and 0.18 <= val < 0.50:
                        t = (val - 0.18) / 0.32
                        nr, ng, nb = lerp_rgb((42, 118, 206), (112, 196, 252), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # Add vibrant cobalt cap/visor gleam or brighten red scarf slightly for clear pop
                    if 38 <= ly <= 54 and (hue <= 18 or hue >= 342) and sat > 0.42:
                        px[x0 + lx, y0 + ly] = (clamp_u8(min(255, r * 1.12)), clamp_u8(g * 0.96), clamp_u8(b * 0.96), a)

            # Crisp white-gold explorer emblem buckle on chest (front row)
            if cell_y == 0:
                for dy in range(52, 56):
                    for dx in range(38, 42):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            px[x0 + dx, y0 + dy] = (250, 214, 78, 255) if (39 <= dx <= 40) else (196, 138, 28, 255)

    out.save(src_path)
    print(f"[TRAINER] Upgraded player_male_walk.png -> Heroic Cobalt-Blue & Cream Jacket ({out.size})")


def build_distinct_warden_taro() -> None:
    """
    Rebuild taro_walk.png so Warden Taro is unmistakably a seasoned Triassic Fossil-Smith Gym Leader:
    Built on the broad-shouldered adult frame with tousled charcoal-slate hair (NO knit beanie!),
    hammered-amber forge headband, weathered clean jawline + short bronze goatee,
    deep terracotta-copper smithing vest over dark obsidian sleeves, and amber fossil clasp.
    ZERO resemblance to boyish scout_male OR bearded ranger!
    """
    src = Image.open(os.path.join(BW2_DIR, "ranger_walk.png")).convert("RGBA")
    out = src.copy()
    px = out.load()

    for cell_y in range(4):
        for cell_x in range(4):
            x0, y0 = cell_x * 80, cell_y * 80
            for ly in range(80):
                for lx in range(80):
                    r, g, b, a = px[x0 + lx, y0 + ly]
                    if a < 128:
                        continue
                    hue, sat, val = rgb_to_hsv(r, g, b)
                    if val < 0.14:
                        continue
                    # 1. Knit beanie (ly < 28) -> Tousled charcoal-slate hair with subtle warm fossil-dust highlights
                    if ly < 28 and sat < 0.28 and val < 0.62:
                        t = max(0.0, min(1.0, (val - 0.14) / 0.42))
                        nr, ng, nb = lerp_rgb((42, 46, 58), (102, 108, 126), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Full red-brown beard on face -> tanned weathered adult jaw with clean dark chin goatee only
                    elif cell_y != 3 and 31 <= ly <= 42 and hue >= 5 and hue <= 36 and sat > 0.28 and val < 0.68:
                        if 36 <= lx <= 43 and 38 <= ly <= 42 and cell_y == 0:
                            # Neat charcoal goatee
                            px[x0 + lx, y0 + ly] = (54, 56, 66, a)
                        else:
                            t = max(0.0, min(1.0, (val - 0.22) / 0.42))
                            nr, ng, nb = lerp_rgb((186, 128, 92), (232, 178, 138), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 3. Red ranger jacket -> Hammered Terracotta & Bronze Fossil-Smith Vest + Dark Leather Apron
                    elif ly >= 41 and ((hue <= 28 or hue >= 332) and sat > 0.28):
                        if 31 <= lx <= 48 and ly <= 66:
                            # Heavy dark-leather blacksmith apron in center
                            t = max(0.0, min(1.0, (val - 0.16) / 0.56))
                            nr, ng, nb = lerp_rgb((66, 44, 30), (124, 86, 56), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                        else:
                            # Rich burnt-amber / terracotta smithing tunic on shoulders & arms
                            t = max(0.0, min(1.0, (val - 0.16) / 0.56))
                            nr, ng, nb = lerp_rgb((156, 68, 22), (238, 134, 48), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 4. Inner dark grey shirt -> Deep charcoal undershirt
                    elif ly >= 42 and sat < 0.24 and 0.20 <= val <= 0.52:
                        t = (val - 0.20) / 0.32
                        nr, ng, nb = lerp_rgb((36, 38, 46), (72, 74, 86), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)

            # Hammered-Amber Forge Headband across brow (vivid signature silhouette!)
            for dy in range(19, 24):
                for dx in range(23, 57):
                    if px[x0 + dx, y0 + dy][3] > 128:
                        if dy == 19 or dy == 23:
                            px[x0 + dx, y0 + dy] = (128, 72, 18, 255)
                        elif dy == 21:
                            px[x0 + dx, y0 + dy] = (255, 206, 66, 255)
                        else:
                            px[x0 + dx, y0 + dy] = (224, 146, 34, 255)
            # Small bronze forehead fossil-crest plate on front row
            if cell_y == 0:
                for dy in range(18, 25):
                    for dx in range(37, 43):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            if 38 <= dx <= 41 and 20 <= dy <= 22:
                                px[x0 + dx, y0 + dy] = (255, 232, 118, 255)
                            else:
                                px[x0 + dx, y0 + dy] = (92, 54, 22, 255)
                # Glowing amber crystal clasp on leather blacksmith apron
                for dy in range(47, 54):
                    for dx in range(37, 43):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            if 38 <= dx <= 41 and 49 <= dy <= 52:
                                px[x0 + dx, y0 + dy] = (255, 198, 52, 255)
                            else:
                                px[x0 + dx, y0 + dy] = (158, 86, 18, 255)

    dst = os.path.join(BW2_DIR, "taro_walk.png")
    out.save(dst)
    print(f"[TRAINER] Rebuilt distinct Warden Taro: {dst} ({out.size})")


def recolor_spectator_sheet(
    base_name: str,
    out_name: str,
    hair_dark: tuple[int, int, int],
    hair_light: tuple[int, int, int],
    outfit_dark: tuple[int, int, int],
    outfit_light: tuple[int, int, int],
    pants_dark: tuple[int, int, int],
    pants_light: tuple[int, int, int],
    head_band_color: tuple[int, int, int] | None = None,
    cap_color: tuple[int, int, int] | None = None,
    glasses_color: tuple[int, int, int] | None = None,
    skin_shift: tuple[int, int, int] = (0, 0, 0),
) -> None:
    """Create a genuinely distinct civilian Stadium Spectator 4x4 walk/cheer sheet."""
    src = Image.open(os.path.join(BW2_DIR, base_name)).convert("RGBA")
    out = src.copy()
    px = out.load()

    for cell_y in range(4):
        for cell_x in range(4):
            x0, y0 = cell_x * 80, cell_y * 80
            for ly in range(80):
                for lx in range(80):
                    r, g, b, a = px[x0 + lx, y0 + ly]
                    if a < 128:
                        continue
                    hue, sat, val = rgb_to_hsv(r, g, b)
                    if val < 0.21:
                        continue  # preserve crisp 1px dark ink outlines & eye pupils

                    # Detect warm skin tones across BOTH light and rich tan/brown complexions
                    # (scout_female has rich warm tan skin down to val ~0.44 and sat up to ~0.72 in the face band 22..44)
                    in_face_box = (cell_y != 3 and 24 <= ly <= 43 and 28 <= lx <= 51)
                    is_eye_iris = (cell_y == 0 and 27 <= ly <= 36 and ((29 <= lx <= 36) or (43 <= lx <= 50)))
                    is_skin = (
                        (10 <= hue <= 40 and sat <= 0.76 and val >= 0.44 and in_face_box)
                        or (10 <= hue <= 38 and sat <= 0.62 and val >= 0.52 and 44 <= ly <= 60)
                    )
                    if is_eye_iris:
                        continue  # preserve crisp natural eye irises & specular sparkles
                    if is_skin:
                        px[x0 + lx, y0 + ly] = (
                            clamp_u8(r + skin_shift[0]),
                            clamp_u8(g + skin_shift[1]),
                            clamp_u8(b + skin_shift[2]),
                            a,
                        )
                    elif ly < 42:
                        # Hair & headwear pixels (avoid eye whites & forehead skin)
                        if not (sat < 0.14 and val > 0.78):
                            t = max(0.0, min(1.0, (val - 0.18) / 0.56))
                            nr, ng, nb = lerp_rgb(hair_dark, hair_light, t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    elif 42 <= ly <= 62:
                        # Torso / jersey / jacket
                        t = max(0.0, min(1.0, (val - 0.18) / 0.62))
                        nr, ng, nb = lerp_rgb(outfit_dark, outfit_light, t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    elif ly > 62:
                        # Lower pants / boots (keep dark boot outlines intact)
                        if val >= 0.26:
                            t = max(0.0, min(1.0, (val - 0.22) / 0.52))
                            nr, ng, nb = lerp_rgb(pants_dark, pants_light, t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)

            # Optional distinct cap crown (gives instant silhouette & color variety in the bleachers!)
            if cap_color is not None:
                c_dark = (clamp_u8(cap_color[0] * 0.62), clamp_u8(cap_color[1] * 0.62), clamp_u8(cap_color[2] * 0.62))
                c_hi = (clamp_u8(min(255, cap_color[0] * 1.18)), clamp_u8(min(255, cap_color[1] * 1.18)), clamp_u8(min(255, cap_color[2] * 1.18)))
                for dy in range(10, 22):
                    for dx in range(22, 58):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            r, g, b, _ = px[x0 + dx, y0 + dy]
                            _, _, v = rgb_to_hsv(r, g, b)
                            if v > 0.15:
                                if dy == 20 or dy == 21:
                                    px[x0 + dx, y0 + dy] = (242, 240, 234, 255)  # crisp white cap brim/band
                                else:
                                    px[x0 + dx, y0 + dy] = (*lerp_rgb(c_dark, c_hi, (22 - dy) / 12.0), 255)

            # Optional colorful hair ribbon / sports headband
            if head_band_color is not None:
                for dy in range(17, 21):
                    for dx in range(24, 56):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            r, g, b, _ = px[x0 + dx, y0 + dy]
                            _, _, v = rgb_to_hsv(r, g, b)
                            if v > 0.15:
                                px[x0 + dx, y0 + dy] = (*head_band_color, 255)

            # Optional round glasses on front view
            if glasses_color is not None and cell_y == 0:
                for gx in (31, 32, 33, 34, 35, 44, 45, 46, 47, 48):
                    for gy in (29, 34):
                        if px[x0 + gx, y0 + gy][3] > 128:
                            px[x0 + gx, y0 + gy] = (*glasses_color, 255)
                for gy in range(29, 35):
                    for gx in (31, 35, 44, 48):
                        if px[x0 + gx, y0 + gy][3] > 128:
                            px[x0 + gx, y0 + gy] = (*glasses_color, 255)

    dst = os.path.join(BW2_DIR, out_name)
    out.save(dst)
    print(f"[SPECTATOR] Saved {out_name} ({out.size})")


def build_spectator_pool() -> None:
    """Build 6 visually distinct civilian Stadium Spectator sheets (zero clones of Player, Rival, Wardens, or Route Trainers!)."""
    # 1. Hiker Fan: tan sunhat, silver-brown hair, forest-green hiking vest
    recolor_spectator_sheet(
        "ranger_walk.png",
        "spectator_hiker_walk.png",
        hair_dark=(84, 72, 62), hair_light=(154, 138, 120),
        outfit_dark=(42, 96, 52), outfit_light=(112, 168, 96),
        pants_dark=(74, 58, 42), pants_light=(126, 102, 74),
        cap_color=(196, 164, 104),
        skin_shift=(4, -2, -4),
    )
    # 2. Lass Fan: bright golden-blonde hair, crimson ribbon, sky-blue cheer jersey
    recolor_spectator_sheet(
        "mom_walk.png",
        "spectator_lass_walk.png",
        hair_dark=(166, 124, 36), hair_light=(248, 218, 98),
        outfit_dark=(42, 118, 198), outfit_light=(138, 206, 252),
        pants_dark=(46, 58, 86), pants_light=(94, 112, 148),
        head_band_color=(224, 52, 64),
        skin_shift=(8, 4, 2),
    )
    # 3. Youngster Fan: crimson baseball cap, jet-black hair, sunny yellow sporty hoodie
    recolor_spectator_sheet(
        "scout_male_walk.png",
        "spectator_youngster_walk.png",
        hair_dark=(28, 30, 38), hair_light=(64, 68, 82),
        outfit_dark=(176, 124, 24), outfit_light=(252, 214, 74),
        pants_dark=(38, 52, 92), pants_light=(78, 98, 148),
        cap_color=(208, 44, 48),
        skin_shift=(0, 0, 0),
    )
    # 4. Scholar Fan: deep indigo-teal hair, silver glasses, plum/burgundy sweater-vest
    recolor_spectator_sheet(
        "scout_female_walk.png",
        "spectator_scholar_walk.png",
        hair_dark=(32, 54, 72), hair_light=(72, 114, 140),
        outfit_dark=(104, 38, 86), outfit_light=(184, 92, 152),
        pants_dark=(44, 42, 56), pants_light=(88, 86, 108),
        glasses_color=(214, 224, 240),
        skin_shift=(-14, -10, -8),
    )
    # 5. Cyclist Fan: fiery ginger hair, teal & gold athletic windbreaker, crisp white visor
    recolor_spectator_sheet(
        "scout_male_walk.png",
        "spectator_cyclist_walk.png",
        hair_dark=(156, 56, 22), hair_light=(242, 126, 48),
        outfit_dark=(24, 124, 126), outfit_light=(72, 212, 198),
        pants_dark=(34, 42, 54), pants_light=(72, 82, 98),
        head_band_color=(244, 242, 232),
        skin_shift=(6, 2, -2),
    )
    # 6. Elder Fan: warm silver-white hair, lavender-rose cardigan & cream scarf
    recolor_spectator_sheet(
        "mom_walk.png",
        "spectator_elder_walk.png",
        hair_dark=(138, 144, 158), hair_light=(234, 238, 246),
        outfit_dark=(142, 74, 98), outfit_light=(224, 156, 174),
        pants_dark=(68, 62, 68), pants_light=(118, 110, 118),
        skin_shift=(-6, -8, -8),
    )


def build_verification_contact_sheet() -> None:
    """Save a quick contact sheet showing softened floors + updated trainers & 6 civilian spectators."""
    out = Image.new("RGBA", (620, 320), (24, 28, 36, 255))
    draw = ImageDraw.Draw(out)

    # Row 1: Floor tiles before/after + center sand patch
    floor_items = [
        ("Stadium Orig", os.path.join(TILES_DIR, "carved_masonry_hd2d.png")),
        ("Stadium Soft", os.path.join(BATTLE_DIR, "arena_stadium_brick_soft.png")),
        ("Cobble Orig", os.path.join(TILES_DIR, "mossy_cobble_hd2d.png")),
        ("Cobble Soft", os.path.join(BATTLE_DIR, "arena_outdoor_cobble_soft.png")),
        ("Sand Patch", os.path.join(BATTLE_DIR, "arena_center_sand_patch.png")),
    ]
    for i, (lbl, p) in enumerate(floor_items):
        im = Image.open(p).convert("RGBA").resize((96, 68), Image.NEAREST)
        x = 12 + i * 118
        out.alpha_composite(im, (x, 12))
        draw.text((x + 2, 84), lbl, fill=(235, 235, 240, 255))

    # Row 2 & 3: Trainers + 6 Spectators
    chars = [
        "player_male_walk.png",
        "player_female_walk.png",
        "rival_vex_walk.png",
        "taro_walk.png",
        "scout_male_walk.png",
        "ranger_walk.png",
        "spectator_hiker_walk.png",
        "spectator_lass_walk.png",
        "spectator_youngster_walk.png",
        "spectator_scholar_walk.png",
        "spectator_cyclist_walk.png",
        "spectator_elder_walk.png",
    ]
    for i, fn in enumerate(chars):
        im = Image.open(os.path.join(BW2_DIR, fn)).convert("RGBA")
        fw, fh = im.width // 4, im.height // 4
        f0 = im.crop((0, 0, fw, fh)).resize((80, 80), Image.NEAREST)
        cx = 12 + (i % 6) * 100
        cy = 108 + (i // 6) * 102
        out.alpha_composite(f0, (cx + 8, cy))
        draw.text((cx + 2, cy + 82), fn.replace("_walk.png", "").replace("spectator_", "fan_")[:14], fill=(235, 235, 240, 255))

    save_p = os.path.join(SCRATCH_DIR, "battle_polish_assets_audit.png")
    out.save(save_p)
    print(f"[AUDIT] Saved verification contact sheet: {save_p}")


if __name__ == "__main__":
    soften_floor_tile(
        os.path.join(TILES_DIR, "carved_masonry_hd2d.png"),
        os.path.join(BATTLE_DIR, "arena_stadium_brick_soft.png"),
        pull_dark_amount=0.58,
        global_soften=0.25,
        warm_floor_rgb=(172, 158, 134),
    )
    soften_floor_tile(
        os.path.join(TILES_DIR, "mossy_cobble_hd2d.png"),
        os.path.join(BATTLE_DIR, "arena_outdoor_cobble_soft.png"),
        pull_dark_amount=0.64,
        global_soften=0.24,
        warm_floor_rgb=(112, 104, 88),
    )
    build_center_sand_patch(os.path.join(BATTLE_DIR, "arena_center_sand_patch.png"))
    build_heroic_player_male()
    build_distinct_warden_taro()
    build_spectator_pool()
    build_verification_contact_sheet()
