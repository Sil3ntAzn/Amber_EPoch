#!/usr/bin/env python3
"""
Amber Epoch — Med-Bay 1F Polish Art & Pokémon BW2 RPG Font Porter
(tools/gen_medbay_polish_assets.py).

Generates crisp TEXTURE_FILTER_NEAREST assets:
 1. assets/interiors/medbay_wall_crest_plaque.png  (96x32) — Healing Crest / Capture-Orb Cross Emblem
 2. assets/interiors/medbay_2f_stairs_crest.png    (48x20) — Up-Stairs & Guild Crest stonework plaque
 3. assets/interiors/medbay_soft_wood_floor.png    (64x64) — Soft warm honey-oak planks (low-contrast seams)
 4. assets/interiors/medbay_sunset_window.png      (48x48) — Warm golden-hour sunset gradient (#FFF2C6 -> #F5B971)
And ports the authentic Gen 5 Pokémon BW2 RPG pixel fonts:
 5. assets/fonts/pokemon_bw2_bold.ttf   (from power clear bold.ttf)
 6. assets/fonts/pokemon_bw2_regular.ttf (from power clear.ttf)
"""

from __future__ import annotations

import math
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
INT_DIR = ROOT / "assets" / "interiors"
FONT_DIR = ROOT / "assets" / "fonts"

SRC_FONT_BOLD = Path(r"D:\InfiniteFusion2\Fonts\power clear bold.ttf")
SRC_FONT_REG = Path(r"D:\InfiniteFusion2\Fonts\power clear.ttf")


def put(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def fill_rect(img: Image.Image, x0: int, y0: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            put(img, x, y, col)


def gen_wall_crest_plaque(out_path: Path) -> None:
    """96x32 handcrafted warm wood & hammered-gold plaque with Healing Cross + Capture-Orb Crest."""
    w, h = 96, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    walnut_dark = (52, 32, 22, 255)
    walnut_mid = (84, 52, 34, 255)
    gold_dark = (158, 114, 42, 255)
    gold_mid = (218, 170, 72, 255)
    gold_hi = (252, 224, 134, 255)
    crimson_dark = (132, 38, 34, 255)
    crimson_mid = (168, 52, 44, 255)
    crimson_hi = (192, 66, 54, 255)
    obsidian = (30, 32, 44, 255)
    orb_red = (224, 72, 58, 255)
    orb_hi = (252, 138, 114, 255)
    ivory = (246, 238, 222, 255)
    ivory_sh = (214, 202, 184, 255)
    cross_glow = (255, 222, 128, 255)

    # Outer walnut frame + inner gold molding (seamless continuous wood/lacquer!)
    fill_rect(img, 0, 0, w, h, walnut_dark)
    fill_rect(img, 1, 1, w - 2, h - 2, walnut_mid)
    fill_rect(img, 3, 3, w - 6, h - 6, gold_mid)
    fill_rect(img, 4, 4, w - 8, h - 8, gold_dark)
    # Rich seamless crimson lacquer panel with silky horizontal sheen (ZERO diagonal or vertical seams!)
    for y in range(5, h - 5):
        for x in range(5, w - 5):
            if y <= 7:
                c = crimson_hi
            elif y >= h - 8:
                c = crimson_dark
            elif y in (11, 20) and (x % 2 == 0):
                c = crimson_hi
            else:
                c = crimson_mid
            put(img, x, y, c)

    # Highlighted top/left bevel on inner gold trim
    for x in range(3, w - 3):
        put(img, x, 3, gold_hi)
    for y in range(3, h - 3):
        put(img, 3, y, gold_hi)

    # 4 Hammered brass corner rosettes
    for cx, cy in [(7, 7), (w - 8, 7), (7, h - 8), (w - 8, h - 8)]:
        fill_rect(img, cx - 1, cy - 1, 3, 3, gold_dark)
        put(img, cx, cy, gold_hi)
        put(img, cx - 1, cy - 1, gold_mid)

    # Flanking golden laurel / wing filigree on left & right of central crest
    for side in (-1, 1):
        for step in range(4):
            fx = 48 + side * (16 + step * 5)
            fy = 16
            # Center stem
            for dx in range(4):
                put(img, fx + side * dx, fy, gold_mid)
            # Upper & lower golden leaves
            put(img, fx + side * 1, fy - 2, gold_hi)
            put(img, fx + side * 2, fy - 3, gold_hi)
            put(img, fx + side * 3, fy - 2, gold_mid)
            put(img, fx + side * 1, fy + 2, gold_mid)
            put(img, fx + side * 2, fy + 3, gold_dark)
            put(img, fx + side * 3, fy + 2, gold_dark)
        # Small glowing amber diamond accent at outer wing tip
        tx = 48 + side * 37
        for dy in (-2, -1, 0, 1, 2):
            span = 2 - abs(dy)
            for dx in range(-span, span + 1):
                put(img, tx + dx, 16 + dy, gold_hi if abs(dx) + abs(dy) <= 1 else gold_mid)

    # Central circular gold-rimmed obsidian medallion (radius 11)
    mx, my = 48.0, 15.5
    for y in range(4, 28):
        for x in range(36, 61):
            d = math.hypot(x - mx, y - my)
            if 10.2 < d <= 11.4:
                put(img, x, y, walnut_dark)
            elif 8.9 < d <= 10.2:
                put(img, x, y, gold_hi if y < my else gold_mid)
            elif d <= 8.9:
                put(img, x, y, obsidian)

    # Radiant Golden-Ivory Healing Cross behind the Capture Orb
    fill_rect(img, 45, 7, 7, 18, gold_dark)
    fill_rect(img, 39, 13, 19, 6, gold_dark)
    fill_rect(img, 46, 8, 5, 16, cross_glow)
    fill_rect(img, 40, 14, 17, 4, cross_glow)
    fill_rect(img, 47, 9, 3, 14, ivory)
    fill_rect(img, 41, 15, 15, 2, ivory)

    # Iconic Capture-Orb Heart centered cleanly at (48, 15.5)
    for y in range(10, 22):
        for x in range(42, 55):
            d = math.hypot(x - mx, y - my)
            if 4.6 < d <= 5.6:
                put(img, x, y, walnut_dark)
            elif d <= 4.6:
                if abs(y - my) <= 0.7:
                    put(img, x, y, obsidian)
                elif y < my:
                    put(img, x, y, orb_hi if (x <= 47 and y <= 13) else orb_red)
                else:
                    put(img, x, y, ivory if y <= 18 else ivory_sh)
    # Bright center release clasp
    fill_rect(img, 47, 15, 3, 2, obsidian)
    put(img, 48, 15, gold_hi)
    put(img, 48, 16, ivory)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"[ART] Generated {out_path} ({w}x{h})")


def gen_2f_stairs_crest(out_path: Path) -> None:
    """48x20 compact carved stone & gold plaque with Up-Stairs icon + Guild Star Crest (zero vector text)."""
    w, h = 48, 20
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    ink = (36, 26, 22, 255)
    stone_bg = (48, 42, 46, 255)
    stone_hi = (66, 58, 62, 255)
    gold_dark = (158, 114, 42, 255)
    gold_mid = (224, 174, 74, 255)
    gold_hi = (255, 228, 142, 255)
    amber_glow = (255, 186, 68, 255)
    teal = (86, 206, 224, 255)

    fill_rect(img, 0, 0, w, h, ink)
    fill_rect(img, 1, 1, w - 2, h - 2, gold_mid)
    fill_rect(img, 2, 2, w - 4, h - 4, stone_bg)
    for x in range(2, w - 2):
        put(img, x, 2, stone_hi)
    # Corner rivets
    for cx, cy in [(3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)]:
        put(img, cx, cy, gold_hi)

    # Left half: Rising 3-step pixel staircase icon + crisp Up Arrow!
    # Step 1 (bottom-left), Step 2 (mid), Step 3 (upper-right)
    fill_rect(img, 7, 13, 14, 3, gold_dark)
    fill_rect(img, 7, 13, 13, 2, gold_mid)
    fill_rect(img, 11, 10, 10, 3, gold_dark)
    fill_rect(img, 11, 10, 9, 2, gold_mid)
    fill_rect(img, 15, 7, 6, 3, gold_dark)
    fill_rect(img, 15, 7, 5, 2, gold_hi)
    # Crisp rising arrow above steps
    for pt in [(9, 9), (10, 8), (11, 7), (12, 6), (10, 6), (11, 6), (12, 7), (12, 8)]:
        put(img, pt[0], pt[1], amber_glow)

    # Subtle vertical gold divider dot column at x = 24
    for y in (5, 8, 11, 14):
        put(img, 24, y, gold_dark)

    # Right half: Kindle Guild Shield / Amber Emblem Crest!
    # Shield silhouette centered at x = 35, y = 10
    for y in range(4, 16):
        half_w = 5 if y <= 10 else max(1, 5 - (y - 10))
        for x in range(35 - half_w, 35 + half_w + 1):
            is_rim = (x == 35 - half_w or x == 35 + half_w or y == 4 or y == 15)
            put(img, x, y, gold_hi if is_rim else (142, 46, 40, 255))
    # Glowing amber-teal star diamond inside guild shield
    for dy in (-2, -1, 0, 1, 2):
        span = 2 - abs(dy)
        for dx in range(-span, span + 1):
            put(img, 35 + dx, 9 + dy, gold_hi if (dx == 0 and dy == 0) else (amber_glow if abs(dx) + abs(dy) == 1 else teal))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"[ART] Generated {out_path} ({w}x{h})")


def gen_soft_wood_floor(out_path: Path) -> None:
    """
    64x64 seamless tileable warm honey-oak hardwood planks with ~25% softer mid-brown seams
    (zero harsh near-black grid lines, zero camera-motion shimmer!).
    """
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))

    # 4 horizontal planks (16px tall each), warm honey-oak palette with gentle low-contrast mid-brown seams
    plank_tones = [
        (206, 174, 132),
        (198, 166, 124),
        (210, 179, 138),
        (202, 170, 128),
    ]
    # Soft warm mid-brown seam (~22% softer again so horizontal plank seams never shimmer during camera motion!)
    seam_h = (178, 148, 110)
    seam_v = (184, 154, 116)
    bevel_hi = (212, 182, 142)
    joints = [22, 50, 10, 38]

    for py in range(h):
        plank_idx = py // 16
        local_y = py % 16
        base_r, base_g, base_b = plank_tones[plank_idx]
        joint_x = joints[plank_idx]
        for px in range(w):
            # Subtle organic wood grain wave (very low amplitude so it never aliases/shimmers!)
            wave = math.sin(px * 0.19 + plank_idx * 1.7 + local_y * 0.45)
            grain_delta = int(round(wave * 2.2))
            if ((px * 5 + py * 11) % 37) == 0:
                grain_delta -= 2

            if local_y == 15:
                r, g, b = seam_h
            elif local_y == 0:
                r, g, b = bevel_hi
            elif px == joint_x:
                r, g, b = seam_v
            elif px == (joint_x + 1) % w:
                r = min(255, base_r + 7)
                g = min(255, base_g + 6)
                b = min(255, base_b + 5)
            else:
                # Slight natural tonal shift on the other side of the staggered butt joint
                seg_shift = -4 if px < joint_x else 3
                r = max(0, min(255, base_r + seg_shift + grain_delta))
                g = max(0, min(255, base_g + seg_shift + grain_delta))
                b = max(0, min(255, base_b + seg_shift + int(grain_delta * 0.8)))

            img.putpixel((px, py), (r, g, b, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"[ART] Generated {out_path} ({w}x{h})")


def gen_sunset_window(out_path: Path) -> None:
    """
    48x48 pixel-art warm golden-hour sunset gradient (#FFF2C6 -> #F5B971) with delicate
    sunlit cloud wisps and subtle warm low sun glow (replaces flat blown-out white pane).
    """
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))

    top_c = (212, 116, 62)    # #D4743E rich warm sunset coral-amber sky top (never washes out to white!)
    mid_c = (242, 166, 82)    # #F2A652 warm golden-hour amber-honey middle
    bot_c = (255, 214, 128)   # #FFD680 glowing golden-hour horizon bottom

    # 2x2 Bayer dither matrix for crisp pixel-art sunset banding
    bayer = ((0, 2), (3, 1))

    for y in range(h):
        t = y / float(h - 1)
        for x in range(w):
            # Subtle Bayer pixel dithering across gradient steps
            dith = (bayer[y & 1][x & 1] - 1.5) * 0.032
            u = max(0.0, min(1.0, t + dith))
            if u < 0.5:
                k = u * 2.0
                r = int(round(top_c[0] * (1.0 - k) + mid_c[0] * k))
                g = int(round(top_c[1] * (1.0 - k) + mid_c[1] * k))
                b = int(round(top_c[2] * (1.0 - k) + mid_c[2] * k))
            else:
                k = (u - 0.5) * 2.0
                r = int(round(mid_c[0] * (1.0 - k) + bot_c[0] * k))
                g = int(round(mid_c[1] * (1.0 - k) + bot_c[1] * k))
                b = int(round(mid_c[2] * (1.0 - k) + bot_c[2] * k))

            # Soft low golden sun halo near lower-left pane (x=15, y=32)
            sun_d = math.hypot(x - 15.0, y - 31.0)
            if sun_d < 13.0:
                glow = (1.0 - sun_d / 13.0) ** 1.6
                r = min(255, int(round(r + glow * 26)))
                g = min(255, int(round(g + glow * 24)))
                b = min(255, int(round(b + glow * 20)))

            # Delicate warm sunlit cloud wisps drifting across upper/middle panes
            if (10 <= y <= 14 and 8 <= x <= 38) or (21 <= y <= 24 and 18 <= x <= 44):
                wisp = math.sin((x - 6) * 0.24) * 0.5 + 0.5
                if wisp > 0.45:
                    r = min(255, r + 8)
                    g = min(255, g + 7)
                    b = min(255, b + 5)

            # Subtle warm wood-edge inner vignette along window sash perimeter
            if x <= 1 or x >= w - 2 or y <= 1 or y >= h - 2:
                r = int(r * 0.90)
                g = int(g * 0.87)
                b = int(b * 0.82)

            img.putpixel((x, y), (r, g, b, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)
    print(f"[ART] Generated {out_path} ({w}x{h})")


def port_bw2_fonts() -> None:
    FONT_DIR.mkdir(parents=True, exist_ok=True)
    for src, dst_name in [(SRC_FONT_BOLD, "pokemon_bw2_bold.ttf"), (SRC_FONT_REG, "pokemon_bw2_regular.ttf")]:
        if src.is_file():
            dst = FONT_DIR / dst_name
            shutil.copy2(src, dst)
            print(f"[FONT] Ported {dst} ({dst.stat().st_size} bytes)")
        else:
            print(f"[WARN] Source font not found: {src}")


def main() -> None:
    port_bw2_fonts()
    gen_wall_crest_plaque(INT_DIR / "medbay_wall_crest_plaque.png")
    gen_2f_stairs_crest(INT_DIR / "medbay_2f_stairs_crest.png")
    gen_soft_wood_floor(INT_DIR / "medbay_soft_wood_floor.png")
    gen_sunset_window(INT_DIR / "medbay_sunset_window.png")
    print("[DONE] Med-Bay polish assets & Pokémon BW2 pixel fonts ready!")


if __name__ == "__main__":
    main()
