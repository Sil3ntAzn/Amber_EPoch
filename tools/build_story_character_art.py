#!/usr/bin/env python3
"""
Amber Epoch — Story Character Portraits & 4x4 Overworld Walk-Sheet Builder
(tools/build_story_character_art.py)

1. Post-processes the 7 Gen 5 BW2 character portraits into clean, transparent,
   strict-NEAREST 96x96 PNGs under assets/characters/bw2/portraits/.
2. Crafts 5 distinct 320x320 (4x4 grid, 80x80 cells) Gen 5 BW2 overworld walk
   sheets matching each character's exact visual identity:
     - vespera_walk.png   (violet-black hair, obsidian & gold-amber trench coat, amber brooch)
     - korr_walk.png      (dark crimson hair, cheek scar, basalt armor w/ magma-orange trim)
     - sera_walk.png      (teal-black asymmetrical bob, glowing cyan visor, navy/cyan lab coat)
     - taro_walk.png      (headband, spiky brown hair, leather smith apron & amber pendant)
     - aurelius_walk.png  (silver hair & beard, ivory/charcoal elder cloak & Tri-Era crest)
3. Cleans white-tear artifacts on syndicate_grunt_walk.png.
"""

from __future__ import annotations

from collections import deque
import os
from typing import Dict, Tuple

from PIL import Image

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
BW2_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "bw2")
PORTRAITS_DIR = os.path.join(BW2_DIR, "portraits")
ARTIFACT_DIR = r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630"

RAW_PORTRAITS: Dict[str, str] = {
    "valencius": "valencius_portrait_raw_1797482975662.jpg",
    "vex": "vex_portrait_raw_1797482948189.jpg",
    "vespera": "vespera_portrait_raw_1797482955309.jpg",
    "korr": "korr_portrait_raw_v2_1797482966913.jpg",
    "sera": "sera_portrait_raw_1797482945581.jpg",
    "taro": "taro_portrait_raw_1797482955800.jpg",
    "aurelius": "aurelius_portrait_raw_1797482955589.jpg",
}


def strip_white_bg_floodfill(img: Image.Image, thresh: int = 236) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q: deque[Tuple[int, int]] = deque()

    def is_bg(r: int, g: int, b: int) -> bool:
        return r >= thresh and g >= thresh and b >= thresh and (max(r, g, b) - min(r, g, b)) <= 22

    # Seed border pixels (top, left, right — keep bottom chest solidly anchored)
    for x in range(w):
        for y in (0, 1, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, 1, w - 2, w - 1):
            r, g, b, _ = px[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_bg(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # 1px soft white halo cleanup around outer silhouette
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r >= 215 and g >= 215 and b >= 215 and (max(r, g, b) - min(r, g, b)) <= 24:
                adj_trans = sum(
                    1
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if px[nx, ny][3] == 0
                )
                if adj_trans >= 2:
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def build_portraits() -> None:
    os.makedirs(PORTRAITS_DIR, exist_ok=True)
    for char_id, filename in RAW_PORTRAITS.items():
        src_path = os.path.join(ARTIFACT_DIR, filename)
        if not os.path.exists(src_path):
            raise FileNotFoundError(f"Missing raw portrait: {src_path}")
        raw = Image.open(src_path)
        # First downscale cleanly to 192x192 with NEAREST to preserve crisp pixel clusters,
        # flood-fill strip white background, then crop tightly and place bottom-aligned in 96x96.
        mid = raw.resize((192, 192), Image.Resampling.NEAREST)
        cutout = strip_white_bg_floodfill(mid, thresh=232)
        small = cutout.resize((96, 96), Image.Resampling.NEAREST)
        bbox = small.getbbox()
        out = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        if bbox:
            cropped = small.crop(bbox)
            cw, ch = cropped.size
            # Scale slightly if smaller than 92px height while preserving NEAREST pixel sharpness
            scale = min(92.0 / max(1, cw), 92.0 / max(1, ch))
            if scale > 1.05:
                nw = min(96, int(round(cw * scale)))
                nh = min(96, int(round(ch * scale)))
                cropped = cropped.resize((nw, nh), Image.Resampling.NEAREST)
                cw, ch = cropped.size
            ox = (96 - cw) // 2
            oy = 96 - ch  # Anchor bust cleanly to bottom edge of portrait frame
            out.paste(cropped, (ox, oy), cropped)
        else:
            out = small
        dst_path = os.path.join(PORTRAITS_DIR, f"{char_id}_portrait.png")
        out.save(dst_path)
        print(f"[PORTRAIT] Saved {dst_path} ({out.size})")


def rgb_to_hsv_simple(r: int, g: int, b: int) -> Tuple[float, float, float]:
    rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
    mx = max(rf, gf, bf)
    mn = min(rf, gf, bf)
    df = mx - mn
    if df == 0.0:
        h = 0.0
    elif mx == rf:
        h = (60.0 * ((gf - bf) / df) + 360.0) % 360.0
    elif mx == gf:
        h = (60.0 * ((bf - rf) / df) + 120.0) % 360.0
    else:
        h = (60.0 * ((rf - gf) / df) + 240.0) % 360.0
    s = 0.0 if mx == 0.0 else df / mx
    v = mx
    return h, s, v


def lerp_rgb(c1: Tuple[int, int, int], c2: Tuple[int, int, int], t: float) -> Tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
    )


def scale_shade(base: Tuple[int, int, int], factor: float) -> Tuple[int, int, int]:
    return (
        max(0, min(255, int(round(base[0] * factor)))),
        max(0, min(255, int(round(base[1] * factor)))),
        max(0, min(255, int(round(base[2] * factor)))),
    )


def build_vespera_sheet() -> None:
    """Director Vespera: violet-black hair, obsidian & gold-amber trench coat, glowing amber brooch."""
    src = Image.open(os.path.join(BW2_DIR, "rival_vex_walk.png")).convert("RGBA")
    w, h = src.size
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
                    hue, sat, val = rgb_to_hsv_simple(r, g, b)
                    # Keep crisp dark outlines
                    if val < 0.22:
                        continue
                    # 1. Silver-lavender hair (high value, bluish-violet low-mid sat, upper half)
                    if ly < 46 and ((hue >= 200 and hue <= 310 and sat < 0.45 and val > 0.45) or (sat < 0.16 and val > 0.58)):
                        t = (val - 0.45) / 0.52
                        nr, ng, nb = lerp_rgb((28, 22, 46), (82, 66, 118), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Orange/gold visor on face -> replace visor with skin/eyes & hair bangs cleanly
                    elif ly < 42 and hue >= 18 and hue <= 58 and sat > 0.42 and val > 0.48:
                        # Convert golden visor pixels into warm skin/golden eye accent
                        if val > 0.78:
                            px[x0 + lx, y0 + ly] = (242, 206, 178, a)
                        elif val > 0.62:
                            px[x0 + lx, y0 + ly] = (232, 168, 42, a)
                        else:
                            px[x0 + lx, y0 + ly] = (176, 118, 76, a)
                    # 3. Crimson coat trim -> radiant gold-amber Syndicate filigree
                    elif ly >= 36 and ((hue <= 22 or hue >= 320) and sat > 0.30 and val > 0.26):
                        t = (val - 0.25) / 0.65
                        nr, ng, nb = lerp_rgb((168, 110, 20), (255, 214, 88), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 4. Dark coat body -> deeper obsidian-indigo with subtle aristocratic sheen
                    elif ly >= 38 and sat < 0.30 and val <= 0.46:
                        nr, ng, nb = lerp_rgb((18, 20, 30), (54, 52, 74), (val - 0.18) / 0.32)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)

            # Add iconic hexagonal glowing gold-amber chest brooch on down-facing row (row 0)
            if cell_y == 0:
                for dy in range(47, 53):
                    for dx in range(38, 43):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            if 39 <= dx <= 41 and 48 <= dy <= 51:
                                px[x0 + dx, y0 + dy] = (255, 208, 64, 255)
                            else:
                                px[x0 + dx, y0 + dy] = (182, 116, 18, 255)

    dst = os.path.join(BW2_DIR, "vespera_walk.png")
    out.save(dst)
    print(f"[SHEET] Saved {dst} ({out.size})")


def build_sera_sheet() -> None:
    """Admin Sera: asymmetrical teal-black bob, glowing cyan visor, navy & silver Syndicate coat w/ cyan circuits."""
    src = Image.open(os.path.join(BW2_DIR, "rival_vex_walk.png")).convert("RGBA")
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
                    hue, sat, val = rgb_to_hsv_simple(r, g, b)
                    if val < 0.20:
                        continue
                    # 1. Hair -> sharp teal-black asymmetrical bob
                    if ly < 46 and ((hue >= 200 and hue <= 310 and sat < 0.45 and val > 0.45) or (sat < 0.16 and val > 0.58)):
                        t = (val - 0.44) / 0.52
                        nr, ng, nb = lerp_rgb((16, 40, 48), (58, 124, 134), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Orange visor -> glowing translucent cyan tactical visor!
                    elif ly < 42 and hue >= 18 and hue <= 62 and sat > 0.36 and val > 0.42:
                        t = (val - 0.40) / 0.58
                        nr, ng, nb = lerp_rgb((0, 178, 224), (178, 250, 255), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 3. Crimson coat trim -> glowing cyan circuit seams
                    elif ly >= 34 and ((hue <= 24 or hue >= 318) and sat > 0.28 and val > 0.25):
                        t = (val - 0.24) / 0.65
                        nr, ng, nb = lerp_rgb((0, 148, 198), (92, 242, 255), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 4. Coat lapels/body -> dark clinical navy & slate-silver
                    elif ly >= 36 and sat < 0.30 and val <= 0.50:
                        t = (val - 0.18) / 0.34
                        nr, ng, nb = lerp_rgb((22, 32, 48), (112, 132, 156), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)

            # Expand her cyan visor neatly across both eyes on row 0 so it reads immediately
            if cell_y == 0:
                for dy in range(28, 34):
                    for dx in range(30, 50):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            r, g, b, _ = px[x0 + dx, y0 + dy]
                            _, sat, val = rgb_to_hsv_simple(r, g, b)
                            # Tint eye/bridge pixels behind translucent visor cyan
                            if val > 0.32 and (r > 130 or b > 140):
                                px[x0 + dx, y0 + dy] = (
                                    int(r * 0.30 + 38 * 0.70),
                                    int(g * 0.35 + 225 * 0.65),
                                    int(b * 0.35 + 252 * 0.65),
                                    255,
                                )

    dst = os.path.join(BW2_DIR, "sera_walk.png")
    out.save(dst)
    print(f"[SHEET] Saved {dst} ({out.size})")


def build_korr_sheet() -> None:
    """Admin Korr: cropped dark crimson-brown hair, volcanic charcoal armor, glowing magma-orange conduit trim."""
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
                    hue, sat, val = rgb_to_hsv_simple(r, g, b)
                    if val < 0.17:
                        continue
                    # 1. Dark knit beanie -> cropped dark crimson-brown hair
                    if ly < 28 and sat < 0.25 and val >= 0.17 and val < 0.52:
                        t = (val - 0.17) / 0.35
                        nr, ng, nb = lerp_rgb((82, 26, 24), (156, 56, 46), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Beard on lower face (rows 0-2) -> clean weathered skin jawline
                    elif cell_y != 3 and 33 <= ly <= 42 and hue >= 5 and hue <= 34 and sat > 0.32 and val < 0.68:
                        t = (val - 0.28) / 0.40
                        nr, ng, nb = lerp_rgb((196, 134, 96), (236, 182, 142), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 3. Red jacket -> heavy obsidian-basalt armor with sleek magma-orange conduit trim
                    elif ly >= 41 and ((hue <= 24 or hue >= 335) and sat > 0.30):
                        if val > 0.68:
                            # Glowing magma-orange conduit trim on shoulder edges only
                            px[x0 + lx, y0 + ly] = (255, 114, 34, a)
                        else:
                            t = (val - 0.18) / 0.50
                            nr, ng, nb = lerp_rgb((28, 28, 36), (72, 68, 80), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)

            # Add subtle glowing magma-orange shoulder conduit chevrons on all rows
            for dy in range(44, 52):
                for dx in (24, 25, 54, 55):
                    if px[x0 + dx, y0 + dy][3] > 128 and dy in (46, 47, 48):
                        px[x0 + dx, y0 + dy] = (255, 108, 28, 255)
            # Diagonal cheek scar on down-facing row
            if cell_y == 0:
                for i in range(4):
                    sx, sy = 44 + i, 33 + i
                    if px[x0 + sx, y0 + sy][3] > 128:
                        px[x0 + sx, y0 + sy] = (176, 98, 76, 255)

    dst = os.path.join(BW2_DIR, "korr_walk.png")
    out.save(dst)
    print(f"[SHEET] Saved {dst} ({out.size})")


def build_taro_sheet() -> None:
    """Warden Taro: charcoal headband, spiky dark brown hair, burnt-orange smithing tunic, brown apron + glowing amber pendant."""
    src = Image.open(os.path.join(BW2_DIR, "scout_male_walk.png")).convert("RGBA")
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
                    hue, sat, val = rgb_to_hsv_simple(r, g, b)
                    if val < 0.18:
                        continue
                    # 1. Hair -> deeper espresso-chestnut brown
                    if ly < 42 and hue >= 10 and hue <= 38 and sat > 0.34 and val < 0.78:
                        nr, ng, nb = scale_shade((r, g, b), 0.78)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Green explorer jacket -> burnt-orange smith tunic & leather apron
                    elif ly >= 40 and hue >= 52 and hue <= 165 and sat > 0.16:
                        # Center torso becomes rugged leather blacksmith apron; sleeves stay burnt-orange
                        if 31 <= lx <= 48 and ly <= 64:
                            t = (val - 0.25) / 0.55
                            nr, ng, nb = lerp_rgb((74, 52, 38), (126, 94, 68), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                        else:
                            t = (val - 0.25) / 0.55
                            nr, ng, nb = lerp_rgb((152, 62, 24), (222, 110, 48), t)
                            px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 3. Warm tan skin tone
                    elif ly < 42 and hue >= 14 and hue <= 36 and sat <= 0.45 and val >= 0.72:
                        px[x0 + lx, y0 + ly] = (
                            max(0, r - 12),
                            max(0, g - 22),
                            max(0, b - 28),
                            a,
                        )

            # Charcoal headband band across upper brow
            for dy in range(19, 24):
                for dx in range(25, 55):
                    if px[x0 + dx, y0 + dy][3] > 128:
                        r, g, b, _ = px[x0 + dx, y0 + dy]
                        _, _, val = rgb_to_hsv_simple(r, g, b)
                        if val > 0.18:
                            px[x0 + dx, y0 + dy] = (52, 54, 62, 255) if dy != 21 else (74, 78, 88, 255)

            # Glowing amber crystal pendant on front-facing row
            if cell_y == 0:
                for dy in range(48, 54):
                    for dx in range(38, 42):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            if 39 <= dx <= 40 and 49 <= dy <= 52:
                                px[x0 + dx, y0 + dy] = (255, 206, 56, 255)
                            else:
                                px[x0 + dx, y0 + dy] = (196, 114, 16, 255)

    dst = os.path.join(BW2_DIR, "taro_walk.png")
    out.save(dst)
    print(f"[SHEET] Saved {dst} ({out.size})")


def build_aurelius_sheet() -> None:
    """Grand Warden Aurelius: swept-back silver hair & beard, ivory-and-charcoal elder cloak, gold-and-cyan Tri-Era crest."""
    src = Image.open(os.path.join(BW2_DIR, "professor_walk.png")).convert("RGBA")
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
                    hue, sat, val = rgb_to_hsv_simple(r, g, b)
                    if val < 0.14:
                        continue
                    # 1. Brown hair & beard -> regal silver-white (including deep back-hair shadows)
                    if ly < 44 and hue >= 6 and hue <= 48 and sat > 0.12 and val < 0.64:
                        t = (val - 0.14) / 0.50
                        nr, ng, nb = lerp_rgb((132, 144, 164), (236, 242, 250), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 2. Green vest & brown satchel -> deep charcoal ceremonial tunic
                    elif ly >= 40 and ((hue >= 50 and hue <= 165 and sat > 0.15) or (hue >= 12 and hue <= 44 and sat > 0.25 and val < 0.72)):
                        t = (val - 0.20) / 0.52
                        nr, ng, nb = lerp_rgb((34, 38, 50), (84, 92, 110), t)
                        px[x0 + lx, y0 + ly] = (nr, ng, nb, a)
                    # 3. White coat -> warm ceremonial ivory cloak with subtle slate trim
                    elif ly >= 40 and sat < 0.16 and val >= 0.56:
                        px[x0 + lx, y0 + ly] = (
                            min(255, int(r * 0.96)),
                            min(255, int(g * 0.96)),
                            min(255, int(b * 0.92)),
                            a,
                        )

            # Glowing gold-and-cyan Tri-Era crest clasp on down-facing row
            if cell_y == 0:
                for dy in range(45, 53):
                    for dx in range(36, 44):
                        if px[x0 + dx, y0 + dy][3] > 128:
                            if 38 <= dx <= 41 and 47 <= dy <= 50:
                                px[x0 + dx, y0 + dy] = (64, 238, 255, 255)
                            elif 37 <= dx <= 42 and 46 <= dy <= 51:
                                px[x0 + dx, y0 + dy] = (242, 186, 48, 255)

    dst = os.path.join(BW2_DIR, "aurelius_walk.png")
    out.save(dst)
    print(f"[SHEET] Saved {dst} ({out.size})")


def clean_syndicate_grunt_sheet() -> None:
    """Fix stray pure-white horizontal tear bars inside syndicate_grunt_walk.png."""
    path = os.path.join(BW2_DIR, "syndicate_grunt_walk.png")
    if not os.path.exists(path):
        return
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    px = img.load()
    fixed = 0
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a > 200 and r > 245 and g > 245 and b > 245:
                # Replace white tear pixel with the solid neighbor above (or transparent if background)
                above = px[x, y - 1]
                below = px[x, y + 1]
                if above[3] > 128 and below[3] > 128 and not (above[0] > 240 and above[1] > 240 and above[2] > 240):
                    px[x, y] = above
                    fixed += 1
                elif below[3] > 128 and not (below[0] > 240 and below[1] > 240 and below[2] > 240):
                    px[x, y] = below
                    fixed += 1
                else:
                    px[x, y] = (0, 0, 0, 0)
                    fixed += 1
    if fixed > 0:
        img.save(path)
        print(f"[CLEAN] Fixed {fixed} white-tear pixels in {path}")


def main() -> None:
    build_portraits()
    build_vespera_sheet()
    build_sera_sheet()
    build_korr_sheet()
    build_taro_sheet()
    build_aurelius_sheet()
    clean_syndicate_grunt_sheet()
    print("[DONE] All 7 story portraits and 5 new 4x4 walk sheets built cleanly.")


if __name__ == "__main__":
    main()
