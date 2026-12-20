"""
Generate crisp TEXTURE_FILTER_NEAREST HD-2D pixel-art assets for the Basalt Haven Polish Pass:
  1. Carved Basalt Stone Brazier / Fire-Bowl (`assets/props/carved_basalt_brazier.png`, 40x48)
  2. Shaded Folded Cloth Market Awning (`assets/props/berry_stall_awning_hd2d.png`, 64x36)
  3. Cedar-Framed Berry-Planting Soil Plots (`assets/props/berry_trees/berry_plot_empty_{dry,wet,mulched}.png`, 48x48)
  4. Baked Pixel-Art Town / Route / Pier Wooden Signs (ZERO sans-serif Label3D!):
     - `assets/props/hd2d_arch/wooden_signpost_basalt_haven.png` (56x48)
     - `assets/props/hd2d_arch/wooden_signpost_route_1.png` (56x48)
     - `assets/props/hd2d_arch/wooden_signpost_fishing_pier.png` (56x48)
"""
import math
import os
from PIL import Image, ImageDraw

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\props"
BERRY_DIR = os.path.join(ROOT, "berry_trees")
ARCH_DIR = os.path.join(ROOT, "hd2d_architecture")
os.makedirs(BERRY_DIR, exist_ok=True)
os.makedirs(ARCH_DIR, exist_ok=True)


def h2(x: int, y: int, seed: int = 0) -> int:
    v = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v ^ (v >> 16)) & 0xFF


def soft_outline(img: Image.Image, out_col: tuple[int, int, int, int]) -> Image.Image:
    w, h = img.size
    src = img.load()
    res = img.copy()
    dst = res.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 128:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 128:
                    dst[x, y] = out_col
                    break
    return res


def make_carved_basalt_brazier() -> None:
    """Grounded carved basalt pedestal & fire-bowl with glowing amber-ember coals nestled cleanly inside."""
    w, h = 40, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    stone_hi = (128, 122, 114, 255)
    stone_mid = (92, 88, 84, 255)
    stone_dk = (60, 58, 58, 255)
    stone_sh = (38, 36, 40, 255)
    bronze_hi = (204, 158, 76, 255)
    bronze_mid = (154, 110, 46, 255)
    bronze_dk = (98, 66, 26, 255)
    moss_hi = (98, 134, 62, 255)
    moss_dk = (62, 92, 42, 255)

    # 1. Stepped octagonal basalt plinth (y = 37..44)
    for y in range(37, 45):
        hw = 12 if y >= 41 else 10
        for x in range(20 - hw, 20 + hw):
            n = h2(x, y, 17)
            if y in (37, 41):
                col = stone_hi if x < 24 else stone_mid
            elif x < 14:
                col = stone_hi if n > 90 else stone_mid
            elif x > 25:
                col = stone_sh if n < 130 else stone_dk
            else:
                col = stone_mid if n > 110 else stone_dk
            px[x, y] = col

    # 2. Carved fluted basalt pedestal column (y = 26..37)
    for y in range(26, 37):
        hw = 7 if y < 35 else 8
        for x in range(20 - hw, 20 + hw):
            flute = (x - 20) % 3 == 0
            if x < 16:
                col = stone_hi if not flute else stone_mid
            elif x > 23:
                col = stone_sh if flute else stone_dk
            else:
                col = stone_mid if not flute else stone_dk
            px[x, y] = col
    # Hammered-bronze neck collar ring (y = 25..27)
    for y in (25, 26):
        for x in range(12, 28):
            px[x, y] = bronze_hi if (x < 18 and y == 25) else (bronze_dk if x > 23 else bronze_mid)

    # 3. Wide carved basalt fire-bowl basin (y = 16..25)
    for y in range(16, 25):
        t = (y - 16) / 8.0
        hw = int(round(13.5 - t * 5.2))
        for x in range(20 - hw, 20 + hw):
            n = h2(x, y, 31)
            if y == 16:
                # Hammered bronze lip rim!
                col = bronze_hi if x < 19 else (bronze_dk if x > 26 else bronze_mid)
            elif y == 17:
                col = bronze_dk if (x % 4 == 0) else stone_hi
            elif x < 15:
                col = stone_hi if n > 80 else stone_mid
            elif x > 24:
                col = stone_sh if n < 140 else stone_dk
            else:
                col = stone_mid if n > 95 else stone_dk
            px[x, y] = col

    # 4. Recessed dark charcoal & glowing amber-ember bed tucked INSIDE the bowl (y = 11..16)
    for y in range(11, 16):
        hw = 10 - abs(y - 14) * 2
        for x in range(20 - hw, 20 + hw):
            d = math.hypot((x - 19.5) / 9.5, (y - 14.5) / 3.8)
            if d > 1.05:
                continue
            n = h2(x, y, 53)
            if d < 0.45 and y <= 14:
                px[x, y] = (255, 224, 118, 255) if n > 90 else (246, 152, 46, 255)
            elif d < 0.78:
                px[x, y] = (232, 112, 34, 255) if n > 95 else (164, 58, 22, 255)
            else:
                px[x, y] = (72, 44, 34, 255)

    # Small controlled cozy flame lick nestled inside the bowl (NOT a giant ground fire!)
    flame_pts = [
        (19, 10, (255, 236, 148, 255)), (20, 10, (255, 224, 112, 255)),
        (18, 11, (248, 166, 52, 255)), (19, 11, (255, 242, 174, 255)), (20, 11, (255, 214, 96, 255)), (21, 11, (238, 128, 36, 255)),
        (19, 9, (246, 168, 56, 255)), (20, 8, (232, 120, 38, 255)),
        (16, 12, (238, 134, 42, 255)), (23, 12, (226, 116, 34, 255)),
    ]
    for fx, fy, fc in flame_pts:
        px[fx, fy] = fc

    # 5. Subtle mossy stone tufts grounding the plinth into the grass/cobbles
    for mx, my, mh in ((9, 44, 3), (12, 44, 2), (28, 44, 3), (30, 44, 2)):
        for k in range(mh):
            px[mx, my - k] = moss_hi if k == mh - 1 else moss_dk

    img = soft_outline(img, (28, 24, 24, 255))
    img.save(os.path.join(ROOT, "carved_basalt_brazier.png"))


def make_shaded_market_awning() -> None:
    """
    Warm muted terracotta & weathered-cream pixel-art shaded cloth awning (64x36)
    with fabric folds, subtle canvas grain dithering, stitched seams, and a scalloped front valance!
    """
    w, h = 64, 36
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    # Muted warm HD-2D cloth tones (matches warm sandstone plaza & timber stall — never neon orange/white!)
    rust_hi = (196, 102, 58, 255)
    rust_mid = (168, 78, 44, 255)
    rust_dk = (128, 54, 30, 255)
    rust_sh = (92, 36, 20, 255)

    cream_hi = (232, 216, 184, 255)
    cream_mid = (208, 190, 156, 255)
    cream_dk = (174, 156, 124, 255)
    cream_sh = (132, 114, 88, 255)

    for y in range(h):
        for x in range(w):
            # Scalloped front valance edge along bottom (y = 30..35)
            stripe_idx = x // 8
            local_x = x % 8
            is_rust = (stripe_idx % 2 == 0)
            if y >= 30:
                scallop_d = abs(local_x - 3.5) / 3.8
                max_y = 35.0 - (scallop_d * scallop_d) * 4.2
                if y > max_y:
                    continue

            # Subtle cloth pleat / fold wave across each 8px stripe
            fold = math.sin((local_x / 8.0) * math.pi) # 0 at seams, 1 at center billow
            # Top-to-bottom sun-to-eave slope shading
            slope_shade = y / float(h - 1)
            n = h2(x, y, 91)
            dither = 0.08 if ((x + y) % 2 == 0) else -0.08
            lum = fold * 0.45 + (1.0 - slope_shade) * 0.45 + ((n / 255.0) - 0.5) * 0.16 + dither

            # Crisp woven seam lines between stripes & above front valance fold (y == 28)
            is_seam = (local_x == 0 or y == 28 or y == 0)
            is_valance_edge = (y >= 30 and y >= int(34.0 - (abs(local_x - 3.5) / 3.8) ** 2 * 4.2))
            if is_valance_edge:
                col = rust_sh if is_rust else cream_sh
            elif is_seam:
                col = rust_dk if is_rust else cream_dk
            elif y >= 29:
                # Front hanging valance flap (slightly shaded under sun angle)
                if is_rust:
                    col = rust_mid if fold > 0.45 else rust_dk
                else:
                    col = cream_mid if fold > 0.45 else cream_dk
            else:
                if is_rust:
                    col = rust_hi if lum > 0.62 else (rust_mid if lum > 0.34 else rust_dk)
                else:
                    col = cream_hi if lum > 0.62 else (cream_mid if lum > 0.34 else cream_dk)
            px[x, y] = col

    img.save(os.path.join(ROOT, "berry_stall_awning_hd2d.png"))


def make_dressed_berry_soil_plots() -> None:
    """
    Crisp 48x48 cedar-framed Berry-Planting Plots (dry, wet, mulched) with notched timber planter
    borders, tilled volcanic loam furrows, tiny wild clover sprouts, a corner prehistoric fern shoot,
    and a tiny wooden seed-marker stake so empty plots read clearly as intentional Berry Plots!
    """
    wood_hi = (166, 118, 72, 255)
    wood_mid = (132, 88, 50, 255)
    wood_dk = (92, 58, 32, 255)
    wood_out = (52, 34, 20, 255)
    leaf_sun = (176, 204, 88, 255)
    leaf_hi = (126, 168, 66, 255)
    leaf_mid = (84, 130, 50, 255)
    leaf_dk = (50, 84, 34, 255)

    modes = [
        ("berry_plot_empty_dry.png", False, False),
        ("berry_plot_empty_wet.png", True, False),
        ("berry_plot_empty_mulched.png", False, True),
    ]
    for fname, is_wet, is_mulched in modes:
        w, h = 48, 48
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()

        soil_hi = (78, 54, 38, 255) if is_wet else (138, 102, 68, 255)
        soil_mid = (58, 38, 26, 255) if is_wet else (112, 80, 52, 255)
        soil_dk = (38, 24, 16, 255) if is_wet else (82, 56, 36, 255)

        # Grounded low timber planter box (y = 22..43, x = 5..42) in 3/4 isometric top-front view!
        # Back wooden rim (y = 22..25)
        for y in range(22, 26):
            for x in range(6, 42):
                px[x, y] = wood_hi if y == 22 else (wood_mid if y <= 24 else wood_dk)

        # Interior rich tilled volcanic loam bed (y = 25..38, x = 8..39)
        for y in range(25, 39):
            for x in range(8, 40):
                furrow = (y % 4 == 0)
                n = h2(x, y, 211)
                if furrow:
                    col = soil_dk if n < 195 else soil_mid
                elif (y % 4 == 1):
                    col = soil_hi if n > 85 else soil_mid
                else:
                    col = soil_mid if n > 70 else soil_dk
                px[x, y] = col
                if is_wet and n > 236:
                    px[x, y] = (118, 166, 186, 255)
                elif is_mulched and n > 224:
                    px[x, y] = (224, 162, 64, 255)

        # Left & right side wooden rails (x = 6..8 and 39..41, y = 23..40)
        for y in range(23, 41):
            for x in (6, 7, 8):
                px[x, y] = wood_hi if x == 6 else (wood_mid if x == 7 else wood_dk)
            for x in (39, 40, 41):
                px[x, y] = wood_dk if x == 39 else (wood_mid if x == 40 else wood_hi)

        # Front wooden planter plank (y = 38..43, x = 5..42)
        for y in range(38, 44):
            for x in range(5, 43):
                seam = (x in (5, 42) or y == 43 or (x == 24 and y >= 40))
                if seam:
                    px[x, y] = wood_dk
                elif y == 38:
                    px[x, y] = wood_hi
                elif y <= 40:
                    px[x, y] = wood_mid
                else:
                    px[x, y] = wood_dk

        # 4 Sturdy corner timber pegs protruding subtly at corners!
        for cx, cy in ((6, 21), (40, 21), (6, 37), (40, 37)):
            for dy in range(5):
                for dx in range(3):
                    px[cx + dx - 1, cy + dy] = wood_hi if dy == 0 else (wood_mid if dx == 1 else wood_dk)

        # Tiny wooden Berry-Plot Marker Stake tucked at back-right corner (x = 34..37, y = 14..27)
        for y in range(15, 28):
            px[35, y] = wood_mid
            px[36, y] = wood_dk
        for y in range(14, 19):
            for x in range(32, 40):
                px[x, y] = wood_hi if y == 14 else (wood_mid if y <= 17 else wood_dk)
        # Tiny berry-leaf icon painted on the stake!
        px[35, 16] = leaf_sun
        px[36, 16] = leaf_hi
        px[36, 17] = (232, 168, 56, 255)

        # Delicate tiny wild sprouts & a small curled prehistoric fern tucked in the left corner!
        # Left corner miniature fern (x = 12, y = 26)
        for fx, fy, fc in (
            (12, 26, leaf_dk), (12, 25, leaf_mid), (11, 24, leaf_hi), (13, 24, leaf_hi),
            (10, 23, leaf_sun), (14, 23, leaf_sun), (12, 23, leaf_mid), (12, 22, leaf_hi),
            (9, 25, leaf_mid), (15, 25, leaf_mid),
        ):
            px[fx, fy] = fc
        # Tiny green clover sprouts inside soil furrows
        for sx, sy in ((20, 32), (28, 29), (25, 35)):
            px[sx, sy] = leaf_dk
            px[sx - 1, sy - 1] = leaf_hi
            px[sx + 1, sy - 1] = leaf_sun
            px[sx, sy - 1] = leaf_mid

        # Soft grass tufts hugging outer front corners of the planter border
        for gx, gy, gh in ((4, 43, 4), (7, 44, 3), (41, 44, 3), (43, 43, 4)):
            for k in range(gh):
                px[gx, gy - k] = leaf_hi if k == gh - 1 else leaf_mid

        img = soft_outline(img, wood_out)
        img.save(os.path.join(BERRY_DIR, fname))


# Compact 3x5 crisp bitmap pixel font for baking legible signage right into wooden planks!
FONT_3X5 = {
    "A": ["010", "101", "111", "101", "101"],
    "B": ["110", "101", "110", "101", "110"],
    "E": ["111", "100", "110", "100", "111"],
    "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"],
    "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"],
    "L": ["100", "100", "100", "100", "111"],
    "N": ["1001", "1101", "1011", "1001", "1001"],
    "O": ["010", "101", "101", "101", "010"],
    "P": ["110", "101", "110", "100", "100"],
    "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"],
    "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"],
    "V": ["101", "101", "101", "101", "010"],
    "1": ["010", "110", "010", "010", "111"],
    " ": ["000", "000", "000", "000", "000"],
}


def draw_pixel_text(px, text: str, cx: int, top_y: int, fg, shadow) -> None:
    glyphs = [FONT_3X5.get(ch, FONT_3X5[" "]) for ch in text.upper()]
    total_w = sum(len(g[0]) + 1 for g in glyphs) - 1
    gx = cx - total_w // 2
    for glyph in glyphs:
        gw = len(glyph[0])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    px[gx + rx, top_y + ry + 1] = shadow
                    px[gx + rx, top_y + ry] = fg
        gx += gw + 1


def make_baked_pixel_signposts() -> None:
    """
    Generate baked pixel-art wooden signposts with carved golden crests & pixel-font lettering
    (eliminating sharp sans-serif Label3Ds on wooden town/route/pier signs!).
    """
    specs = [
        ("wooden_signpost_basalt_haven.png", "BASALT", "HAVEN", "ammonite"),
        ("wooden_signpost_route_1.png", "ROUTE 1", "", "arrow"),
        ("wooden_signpost_fishing_pier.png", "FISHING", "PIER", "wave"),
    ]
    wood_hi = (176, 128, 76, 255)
    wood_mid = (142, 98, 56, 255)
    wood_dk = (98, 64, 36, 255)
    wood_sh = (68, 44, 24, 255)
    plank_bg = (122, 82, 46, 255)
    plank_lt = (156, 110, 64, 255)
    gold_hi = (248, 212, 98, 255)
    gold_mid = (212, 158, 52, 255)
    gold_dk = (142, 96, 28, 255)
    txt_fg = (248, 238, 210, 255)
    txt_sh = (54, 34, 18, 255)

    for fname, line1, line2, crest in specs:
        w, h = 56, 48
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()

        # Sturdy vertical oak post (x = 25..30, y = 26..45)
        for y in range(26, 46):
            for x in range(25, 31):
                px[x, y] = wood_hi if x == 25 else (wood_mid if x <= 28 else wood_dk)

        # Carved wooden signboard frame (x = 5..50, y = 7..27)
        for y in range(7, 28):
            for x in range(5, 51):
                border = (y in (7, 8, 26, 27) or x in (5, 6, 49, 50))
                if border:
                    px[x, y] = wood_hi if (y == 7 or x == 5) else (wood_sh if (y == 27 or x == 50) else wood_dk)
                else:
                    grain = (y % 4 == 0)
                    px[x, y] = plank_lt if (y == 9) else (wood_dk if grain and (x % 3 == 0) else plank_bg)

        # Tiny brass corner rivets + top golden ammonite/trail/wave Town Crest medallion!
        for rx, ry in ((7, 9), (48, 9), (7, 25), (48, 25)):
            px[rx, ry] = gold_hi

        # Top carved crest badge centered at (28, 5)
        for y in range(2, 9):
            for x in range(23, 33):
                d = math.hypot((x - 27.5) / 4.8, (y - 5.2) / 3.2)
                if d <= 1.0:
                    px[x, y] = gold_dk if d > 0.72 else (gold_hi if y <= 4 else gold_mid)
        if crest == "ammonite":
            for ax, ay in ((27, 4), (28, 4), (29, 5), (28, 6), (26, 6), (26, 5)):
                px[ax, ay] = txt_sh
        elif crest == "arrow":
            for ax, ay in ((27, 4), (28, 4), (28, 5), (29, 5), (27, 6), (28, 6)):
                px[ax, ay] = txt_sh
        else:
            for ax, ay in ((25, 6), (26, 5), (27, 6), (28, 5), (29, 6), (30, 5)):
                px[ax, ay] = (86, 192, 224, 255)

        # Crisp baked pixel-font lettering centered cleanly on the oak board!
        if line2:
            draw_pixel_text(px, line1, 28, 11, txt_fg, txt_sh)
            draw_pixel_text(px, line2, 28, 18, gold_hi, txt_sh)
        else:
            draw_pixel_text(px, line1, 28, 15, txt_fg, txt_sh)

        # Soft mossy grass blades hugging the post base
        for gx, gy, gh in ((23, 45, 4), (24, 46, 3), (31, 46, 3), (32, 45, 4)):
            for k in range(gh):
                px[gx, gy - k] = (126, 168, 66, 255) if k == gh - 1 else (78, 122, 48, 255)

        img = soft_outline(img, (38, 24, 14, 255))
        img.save(os.path.join(ARCH_DIR, fname))


if __name__ == "__main__":
    make_carved_basalt_brazier()
    make_shaded_market_awning()
    make_dressed_berry_soil_plots()
    make_baked_pixel_signposts()
    print("[GEN BASALT POLISH] Generated stone brazier, shaded cloth awning, 3 cedar Berry Plots & 3 baked pixel-art wooden signs!")
