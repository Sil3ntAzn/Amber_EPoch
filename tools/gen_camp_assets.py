"""Generate crisp HD-2D pixel-art campsite assets for KindleCampfire (res://assets/camp/).

All assets are authored natively for the 384x240 pixel viewport (scaled 3x to 1152x720)
with TEXTURE_FILTER_NEAREST, rich Octopath x Pokemon BW2 earthy shading, Bayer dithering,
and dark-tinted 1px silhouettes (zero white halos).
"""
import math
import os
import random
from PIL import Image, ImageDraw

OUT_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\camp"
os.makedirs(OUT_DIR, exist_ok=True)

BAYER_4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


def lerp(a, b, t):
    return a + (b - a) * t


def lerp_col(c1, c2, t):
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
        int(round(lerp(c1[3], c2[3], t))),
    )


def clamp_byte(v):
    return max(0, min(255, int(v)))


def add_dark_outline(img, outline_col=(18, 16, 22, 255)):
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 20:
                continue
            touch = False
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    touch = True
                    break
            if touch:
                dst[x, y] = outline_col
    return out


# 1. Dithered Twilight Sky Backdrop (384x130)
def make_sky_backdrop():
    w, h = 384, 130
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    stops = [
        (0.00, (16, 22, 46, 255)),
        (0.24, (28, 32, 64, 255)),
        (0.48, (54, 42, 76, 255)),
        (0.70, (104, 58, 74, 255)),
        (0.86, (168, 88, 62, 255)),
        (1.00, (214, 132, 72, 255)),
    ]
    for y in range(h):
        fy = y / float(h - 1)
        idx = 0
        while idx < len(stops) - 2 and fy > stops[idx + 1][0]:
            idx += 1
        t0, c0 = stops[idx]
        t1, c1 = stops[idx + 1]
        local_t = (fy - t0) / max(0.001, (t1 - t0))
        for x in range(w):
            b = (BAYER_4[y & 3][x & 3] + 0.5) / 16.0
            # Soft wispy twilight cloud streaks
            cloud = math.sin(x * 0.032 + y * 0.14) * math.cos(x * 0.015 - y * 0.08)
            ct = local_t
            if 0.42 < fy < 0.85 and cloud > 0.42:
                ct = min(1.0, ct + 0.16 * (cloud - 0.42))
            col = c1 if ct > b else c0
            px[x, y] = col
    img.save(os.path.join(OUT_DIR, "sky_backdrop.png"))


# 2. Layered Volcanic Caldera Ridge (384x90) + Unshaded Glowing Magma Veins (384x90)
def make_caldera_and_magma():
    w, h = 384, 90
    ridge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    magma = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(ridge)
    mdraw = ImageDraw.Draw(magma)

    # Distant atmospheric back-ridge
    back_pts = [(0, h)]
    for x in range(0, w + 4, 4):
        y = 54 - 16 * math.exp(-((x - 78) / 52.0) ** 2) - 18 * math.exp(-((x - 308) / 56.0) ** 2)
        y += math.sin(x * 0.07) * 2.5
        back_pts.append((x, int(y)))
    back_pts.append((w, h))
    rdraw.polygon(back_pts, fill=(44, 34, 58, 255))

    # Main iconic Kindle Isles volcanic caldera silhouette (centered around x=192)
    def caldera_y(x):
        dx = x - 192.0
        cone = 58.0 * math.exp(-((dx / 92.0) ** 2))
        crater_dip = 11.0 * math.exp(-((dx / 15.0) ** 2))
        flank_l = 18.0 * math.exp(-(((x - 42.0) / 48.0) ** 2))
        flank_r = 22.0 * math.exp(-(((x - 342.0) / 52.0) ** 2))
        crag = math.sin(x * 0.14) * 2.0 + math.cos(x * 0.31) * 1.1
        return int(round(78.0 - cone + crater_dip - flank_l - flank_r + crag))

    main_pts = [(0, h)]
    for x in range(0, w):
        main_pts.append((x, max(12, min(h - 2, caldera_y(x)))))
    main_pts.append((w - 1, h))
    rdraw.polygon(main_pts, fill=(28, 23, 36, 255))

    # Subtle rocky ridge shading + warm twilight rim along left/crater ridges
    rpx = ridge.load()
    for x in range(w):
        cy = max(12, min(h - 2, caldera_y(x)))
        # Rim highlight
        if 0 <= cy < h:
            rpx[x, cy] = (68, 46, 56, 255)
        if 0 <= cy + 1 < h and (x % 3 != 0):
            rpx[x, cy + 1] = (46, 34, 48, 255)
        # Chiseled vertical volcanic basalt striations
        for y in range(cy + 3, h):
            v = math.sin(x * 0.22 + (y - cy) * 0.09)
            if v > 0.65:
                rpx[x, y] = (36, 29, 44, 255)
            elif v < -0.70:
                rpx[x, y] = (20, 17, 28, 255)

    # Subtle glowing volcanic crater plume & winding magma veins on caldera slopes (UNSHADED!)
    mpx = magma.load()
    # Soft warm crater radiance right above the caldera rim (x=192, y=28)
    for y in range(8, 44):
        for x in range(160, 224):
            d = math.hypot((x - 192.0) * 0.72, (y - 30.0) * 1.15)
            if d < 20.0:
                a = int(110 * (1.0 - d / 20.0) ** 1.8)
                b = (BAYER_4[y & 3][x & 3]) / 16.0
                if (1.0 - d / 20.0) > b * 0.45:
                    col = lerp_col((255, 190, 72, a), (220, 68, 26, int(a * 0.85)), d / 20.0)
                    mpx[x, y] = col

    # 3 thin glowing magma veins tracing down the volcano face
    vein_paths = [
        [(186, 33), (182, 40), (177, 45), (174, 53), (168, 60), (164, 68)],
        [(195, 34), (199, 42), (204, 48), (209, 57), (215, 65)],
        [(190, 35), (192, 44), (189, 52), (193, 61)],
    ]
    for path in vein_paths:
        mdraw.line(path, fill=(235, 76, 24, 155), width=2)
        mdraw.line(path, fill=(255, 198, 78, 225), width=1)

    ridge.save(os.path.join(OUT_DIR, "caldera_ridge.png"))
    magma.save(os.path.join(OUT_DIR, "magma_veins.png"))


# 3. Distant Prehistoric Araucaria & Cycad Treeline Silhouettes (384x68)
def make_distant_trees():
    w, h = 384, 68
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Low undulating treeline shrubbery along bottom
    shrub_pts = [(0, h)]
    for x in range(0, w + 4, 4):
        sy = 54 + int(math.sin(x * 0.12) * 3.5 + math.cos(x * 0.29) * 2.0)
        shrub_pts.append((x, sy))
    shrub_pts.append((w, h))
    draw.polygon(shrub_pts, fill=(18, 28, 24, 255))

    def draw_araucaria(cx, base_y, height, col_dark, col_mid, col_rim):
        top_y = base_y - height
        draw.rectangle([cx - 2, top_y + 6, cx + 2, base_y], fill=(22, 20, 22, 255))
        tiers = 5
        for ti in range(tiers):
            ty = top_y + 4 + int(ti * (height - 14) / float(tiers))
            span = 8 + ti * 4
            # Upcurved prehistoric araucaria boughs
            for side in (-1, 1):
                pts = [
                    (cx, ty + 2),
                    (cx + side * int(span * 0.55), ty + 4),
                    (cx + side * span, ty - 1),
                    (cx + side * int(span * 0.60), ty - 3),
                    (cx, ty - 2),
                ]
                draw.polygon(pts, fill=col_dark)
                draw.line([(cx + side * 2, ty - 2), (cx + side * span, ty - 1)], fill=col_rim, width=1)
        # Crown dome
        draw.ellipse([cx - 9, top_y - 3, cx + 9, top_y + 9], fill=col_dark)
        draw.arc([cx - 9, top_y - 3, cx + 9, top_y + 9], 200, 340, fill=col_rim, width=1)
        draw.ellipse([cx - 6, top_y, cx + 6, top_y + 7], fill=col_mid)

    def draw_cycad(cx, base_y, trunk_h, col_dark, col_mid, col_rim):
        top_y = base_y - trunk_h
        # Tapered textured cycad trunk
        draw.polygon([(cx - 4, base_y), (cx - 2, top_y), (cx + 2, top_y), (cx + 4, base_y)], fill=(28, 24, 22, 255))
        for ry in range(top_y + 3, base_y - 2, 4):
            draw.line([(cx - 2, ry), (cx + 2, ry + 1)], fill=(42, 34, 28, 255))
        # Sweeping layered frond crown
        for ang_deg in (-165, -140, -112, -88, -64, -38, -15):
            rad = math.radians(ang_deg)
            flen = 16 if abs(ang_deg + 90) > 35 else 13
            ex = cx + int(math.cos(rad) * flen)
            ey = top_y + int(math.sin(rad) * flen * 0.72) + (3 if abs(ang_deg + 90) > 55 else 0)
            mx = (cx + ex) // 2
            my = (top_y + ey) // 2 - 3
            draw.polygon([(cx, top_y), (mx - 2, my - 2), (ex, ey), (mx + 2, my + 2)], fill=col_dark)
            draw.line([(cx, top_y), (mx, my - 1), (ex, ey)], fill=col_mid, width=1)
            if ang_deg in (-140, -112, -88, -64):
                draw.point((mx, my - 2), fill=col_rim)

    c_dark = (17, 30, 24, 255)
    c_mid = (26, 44, 33, 255)
    c_rim = (58, 72, 52, 255)

    # Left grove framing tent & valley
    draw_araucaria(22, 66, 52, c_dark, c_mid, c_rim)
    draw_araucaria(58, 66, 44, (20, 33, 27, 255), (30, 48, 36, 255), c_rim)
    draw_cycad(94, 66, 28, c_dark, c_mid, (72, 82, 56, 255))
    draw_cycad(12, 66, 24, (14, 24, 20, 255), c_dark, c_mid)

    # Distant low trees flanking caldera foothills
    draw_araucaria(128, 64, 28, (24, 30, 34, 255), (32, 38, 42, 255), (56, 56, 58, 255))
    draw_araucaria(264, 64, 30, (24, 30, 34, 255), (32, 38, 42, 255), (56, 56, 58, 255))

    # Right grove framing ingredient rack
    draw_cycad(302, 66, 28, c_dark, c_mid, (72, 82, 56, 255))
    draw_araucaria(334, 66, 46, (20, 33, 27, 255), (30, 48, 36, 255), c_rim)
    draw_araucaria(366, 66, 54, c_dark, c_mid, c_rim)

    img.save(os.path.join(OUT_DIR, "distant_trees.png"))


# 4. Textured Dirt Clearing, Meadow Grass, Pebbles, Grass Tufts & Fallen Ferns (384x144)
def make_clearing_ground():
    w, h = 384, 144
    rng = random.Random(2026)
    img = Image.new("RGBA", (w, h), (38, 56, 40, 255))
    px = img.load()

    # Palette (warm sunlit-capable base so CanvasModulate + PointLight2D look natural at all times!)
    grass_dark = (40, 62, 42, 255)
    grass_mid = (52, 78, 50, 255)
    grass_hi = (68, 96, 60, 255)
    dirt_edge = (92, 76, 56, 255)
    dirt_mid = (116, 94, 68, 255)
    dirt_hi = (134, 108, 78, 255)
    ash_core = (76, 64, 54, 255)

    # Organic multi-octave value noise for natural earthy soil (zero polka-dot sine artifacts!)
    def h2(ix, iy):
        n = (ix * 374761393 + iy * 668265263) ^ 0x5BF03635
        n = (n ^ (n >> 13)) * 1274126177
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0

    def vnoise(fx, fy):
        ix, iy = int(math.floor(fx)), int(math.floor(fy))
        tx, ty = fx - ix, fy - iy
        tx = tx * tx * (3.0 - 2.0 * tx)
        ty = ty * ty * (3.0 - 2.0 * ty)
        a = lerp(h2(ix, iy), h2(ix + 1, iy), tx)
        b = lerp(h2(ix, iy + 1), h2(ix + 1, iy + 1), tx)
        return lerp(a, b, ty)

    cx, cy = 192.0, 56.0  # matches screen y = 96 + 56 = 152
    for y in range(h):
        for x in range(w):
            # Organic noisy elliptical distance from firepit center
            ang = math.atan2((y - cy) * 2.4, x - cx)
            wobble = math.sin(ang * 3.0) * 0.08 + math.cos(ang * 5.0 + 0.8) * 0.05
            dist = math.hypot((x - cx) / 138.0, (y - cy) / 48.0) + wobble
            fbm = vnoise(x * 0.08, y * 0.11) * 0.65 + vnoise(x * 0.24, y * 0.28) * 0.35
            grain = (fbm - 0.5) * 2.0
            b = (BAYER_4[y & 3][x & 3] + 0.5) / 16.0

            if dist < 0.23:
                col = ash_core if grain < 0.15 else dirt_edge
            elif dist < 0.78:
                t = (dist - 0.23) / 0.55
                if grain > 0.28:
                    col = dirt_hi if (0.95 - t * 0.55) > b else dirt_mid
                elif grain < -0.28:
                    col = dirt_edge
                else:
                    col = dirt_mid if (0.82 - t * 0.48) > b else dirt_edge
            elif dist < 0.96:
                t = (dist - 0.78) / 0.18
                col = grass_mid if t > b else dirt_edge
            else:
                if grain > 0.24 and y < h - 18:
                    col = grass_hi if (grain + 0.2) > b else grass_mid
                elif grain < -0.22 or y > h - 22:
                    col = grass_dark
                else:
                    col = grass_mid
            px[x, y] = col

    draw = ImageDraw.Draw(img)

    # Scatter mossy pebbles around clearing rim
    pebble_spots = [
        (82, 42), (110, 74), (136, 28), (248, 30), (274, 72), (306, 48),
        (68, 86), (154, 88), (232, 86), (318, 84), (96, 26), (290, 28),
        (124, 62), (262, 58), (168, 96), (222, 95),
    ]
    for sx, sy in pebble_spots:
        pr = rng.randint(2, 4)
        draw.ellipse([sx - pr, sy - pr + 1, sx + pr, sy + pr - 1], fill=(56, 58, 62, 255))
        draw.ellipse([sx - pr + 1, sy - pr + 1, sx + pr - 1, sy + pr - 2], fill=(86, 88, 92, 255))
        # Moss speck on top-left
        draw.point((sx - 1, sy - pr + 1), fill=(68, 102, 58, 255))

    # Crisp pixel grass tufts around clearing edges
    tuft_spots = [
        (36, 46), (52, 74), (72, 26), (92, 96), (126, 98), (262, 96),
        (298, 92), (332, 70), (348, 42), (312, 22), (44, 92), (344, 96),
        (114, 18), (274, 18), (164, 14), (224, 15), (64, 58), (324, 56),
    ]
    for tx, ty in tuft_spots:
        draw.line([(tx, ty), (tx - 3, ty - 5)], fill=(78, 114, 64, 255))
        draw.line([(tx, ty), (tx, ty - 6)], fill=(96, 134, 74, 255))
        draw.line([(tx, ty), (tx + 3, ty - 4)], fill=(66, 98, 56, 255))
        draw.line([(tx - 2, ty + 1), (tx + 2, ty + 1)], fill=(30, 48, 32, 255))

    # Fallen prehistoric fern fronds tucked naturally onto the dirt & grass edge
    fern_spots = [(104, 82, 1), (278, 84, -1), (138, 22, 1), (254, 24, -1)]
    for fx, fy, fdir in fern_spots:
        for i in range(0, 12, 2):
            sx = fx + i * fdir
            sy = fy + int(math.sin(i * 0.25) * 1.5)
            draw.point((sx, sy), fill=(52, 76, 42, 255))
            draw.line([(sx, sy), (sx - fdir, sy - 3)], fill=(68, 96, 52, 255))
            draw.line([(sx, sy), (sx - fdir, sy + 2)], fill=(44, 66, 38, 255))

    img.save(os.path.join(OUT_DIR, "clearing_ground.png"))


# 5. Detailed Paleo-Research Field Tent (96x66)
def make_field_tent():
    w, h = 96, 66
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Soft ground contact shadow
    draw.ellipse([8, 52, 88, 63], fill=(16, 18, 16, 125))

    # Back canvas slope (warm expedition ochre-terracotta)
    draw.polygon([(12, 54), (42, 14), (72, 16), (86, 52)], fill=(146, 86, 48, 255))
    # Ribbed canvas shading on side wall
    for sx in range(44, 82, 7):
        draw.line([(sx, 18), (sx + 6, 52)], fill=(124, 70, 38, 255), width=1)
        draw.line([(sx + 1, 18), (sx + 7, 52)], fill=(166, 102, 58, 255), width=1)

    # Front A-frame gable face
    draw.polygon([(10, 56), (42, 14), (64, 56)], fill=(186, 114, 62, 255))
    # Sun/fire-lit right bevel of tent roof
    draw.polygon([(42, 14), (64, 56), (56, 56), (42, 22)], fill=(208, 134, 76, 255))

    # Cozy dark recessed doorway with glowing bedroll glimpse inside
    draw.polygon([(26, 56), (42, 28), (54, 56)], fill=(42, 28, 24, 255))
    # Bedroll + pillow inside tent
    draw.rectangle([33, 49, 49, 55], fill=(92, 64, 52, 255))
    draw.rectangle([34, 48, 43, 52], fill=(158, 124, 78, 255))
    # Rolled-back amber-trimmed tent flaps
    draw.polygon([(22, 56), (34, 34), (37, 37), (28, 56)], fill=(218, 162, 92, 255))
    draw.polygon([(56, 56), (46, 34), (43, 37), (52, 56)], fill=(176, 122, 66, 255))

    # Timber ridge pole & upright wooden frame poles
    draw.line([(42, 10), (42, 28)], fill=(96, 64, 38, 255), width=2)
    draw.line([(42, 14), (72, 16)], fill=(116, 78, 46, 255), width=2)
    # Kindle Guild amber-crest badge on side canvas
    draw.ellipse([58, 30, 68, 40], fill=(74, 52, 34, 255))
    draw.ellipse([60, 32, 66, 38], fill=(228, 168, 64, 255))
    draw.point((63, 35), fill=(255, 240, 178, 255))

    # Staked guy-ropes
    draw.line([(12, 54), (4, 59)], fill=(186, 164, 126, 255), width=1)
    draw.rectangle([3, 57, 5, 61], fill=(108, 76, 48, 255))
    draw.line([(85, 51), (92, 56)], fill=(186, 164, 126, 255), width=1)
    draw.rectangle([91, 54, 93, 58], fill=(108, 76, 48, 255))

    # Leather expedition field satchel leaning on right side
    draw.rectangle([72, 44, 84, 54], fill=(92, 58, 36, 255))
    draw.rectangle([73, 45, 83, 48], fill=(122, 80, 48, 255))
    draw.rectangle([77, 48, 79, 50], fill=(228, 178, 76, 255))

    img = add_dark_outline(img, (24, 18, 18, 255))
    img.save(os.path.join(OUT_DIR, "field_tent.png"))


# 6. Hanging Amber Tent Lantern (18x28)
def make_tent_lantern():
    w, h = 18, 28
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    # Wrought-iron crooked lantern post
    draw.line([(3, 27), (3, 4)], fill=(58, 60, 68, 255), width=2)
    draw.line([(3, 4), (11, 4)], fill=(76, 78, 88, 255), width=2)
    draw.line([(11, 4), (11, 8)], fill=(92, 94, 104, 255), width=1)
    # Lantern cap & base
    draw.rectangle([8, 8, 14, 10], fill=(64, 52, 42, 255))
    draw.rectangle([8, 17, 14, 19], fill=(64, 52, 42, 255))
    # Glowing amber glass chamber
    draw.rectangle([9, 10, 13, 17], fill=(246, 168, 52, 255))
    draw.rectangle([10, 11, 12, 16], fill=(255, 232, 136, 255))
    draw.point((11, 13), fill=(255, 252, 224, 255))
    img = add_dark_outline(img, (20, 18, 22, 255))
    img.save(os.path.join(OUT_DIR, "tent_lantern.png"))


# 7. Wooden Supply Crates & Rolled Expedition Map (52x36)
def make_supply_crates():
    w, h = 52, 36
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse([4, 26, 48, 34], fill=(16, 18, 16, 115))

    # Larger bottom crate
    draw.rectangle([6, 13, 28, 30], fill=(128, 86, 48, 255))
    draw.rectangle([8, 15, 26, 28], fill=(148, 102, 58, 255))
    draw.line([(8, 21), (26, 21)], fill=(96, 62, 34, 255))
    draw.line([(8, 15), (26, 28)], fill=(112, 74, 40, 255), width=2)
    # Iron corner rivets
    for rx, ry in [(7, 14), (27, 14), (7, 29), (27, 29)]:
        draw.rectangle([rx, ry, rx + 1, ry + 1], fill=(74, 78, 88, 255))

    # Smaller stacked crate / barrel right
    draw.rectangle([26, 18, 44, 31], fill=(112, 74, 42, 255))
    draw.rectangle([28, 20, 42, 29], fill=(134, 92, 52, 255))
    draw.line([(28, 24), (42, 24)], fill=(86, 56, 30, 255))
    # Rolled leather map scroll & coiled rope on top
    draw.rectangle([10, 8, 24, 13], fill=(214, 190, 142, 255))
    draw.rectangle([15, 8, 18, 13], fill=(178, 62, 46, 255))
    draw.ellipse([30, 12, 41, 18], fill=(178, 144, 92, 255))
    draw.ellipse([33, 14, 38, 16], fill=(98, 72, 42, 255))

    img = add_dark_outline(img, (24, 18, 16, 255))
    img.save(os.path.join(OUT_DIR, "supply_crates.png"))


# 8. Wooden Berry & Ingredient Rack (56x50)
def make_berry_rack():
    w, h = 56, 50
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse([6, 40, 50, 48], fill=(16, 18, 16, 115))

    # Timber A-frame rack legs & shelves
    draw.rectangle([8, 6, 12, 44], fill=(112, 74, 42, 255))
    draw.rectangle([44, 6, 48, 44], fill=(112, 74, 42, 255))
    # Small pitched thatch/canvas sun-canopy on top
    draw.polygon([(4, 10), (28, 3), (52, 10), (48, 14), (8, 14)], fill=(154, 112, 62, 255))
    draw.line([(6, 10), (50, 10)], fill=(192, 148, 86, 255))

    # Top hanging herb bundles (sage green & golden amber roots)
    for hx, hcol in [(17, (78, 126, 68, 255)), (27, (196, 142, 56, 255)), (37, (68, 112, 72, 255))]:
        draw.line([(hx, 14), (hx, 18)], fill=(178, 152, 108, 255))
        draw.polygon([(hx - 3, 24), (hx, 17), (hx + 3, 24)], fill=hcol)

    # Middle shelf with glowing Amber Honey jars & spice bowl
    draw.rectangle([10, 26, 46, 29], fill=(138, 92, 52, 255))
    draw.rectangle([14, 19, 20, 26], fill=(238, 164, 42, 255))
    draw.rectangle([15, 18, 19, 19], fill=(172, 118, 68, 255))
    draw.point((16, 21), fill=(255, 244, 176, 255))
    draw.rectangle([23, 20, 29, 26], fill=(224, 108, 46, 255))
    draw.rectangle([24, 19, 28, 20], fill=(172, 118, 68, 255))
    draw.ellipse([33, 21, 42, 26], fill=(104, 72, 48, 255))
    draw.ellipse([34, 21, 41, 24], fill=(116, 184, 86, 255))

    # Bottom woven berry baskets overflowing with Oran-Sap (blue), Cinder-Pecha (coral), Amber-Sitrus (gold)
    draw.rectangle([10, 38, 46, 41], fill=(122, 82, 46, 255))
    baskets = [
        (13, (64, 152, 224, 255), (144, 214, 255, 255)),
        (24, (236, 98, 86, 255), (255, 176, 158, 255)),
        (35, (238, 182, 48, 255), (255, 236, 142, 255)),
    ]
    for bx, bcol, bhi in baskets:
        draw.rectangle([bx, 33, bx + 9, 38], fill=(146, 106, 62, 255))
        draw.line([(bx, 35), (bx + 9, 35)], fill=(108, 74, 40, 255))
        # Mound of berries
        for ox, oy in [(2, 31), (5, 30), (7, 32), (4, 32)]:
            draw.ellipse([bx + ox - 1, oy - 1, bx + ox + 1, oy + 1], fill=bcol)
            draw.point((bx + ox, oy - 1), fill=bhi)

    img = add_dark_outline(img, (24, 18, 16, 255))
    img.save(os.path.join(OUT_DIR, "berry_rack.png"))


# 9. Stone-Rimmed Firepit, Glowing Coals & Crossed Logs (56x32)
def make_firepit_base():
    w, h = 56, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx, cy = 28, 17

    # Soft charred earth rim under stones
    draw.ellipse([3, 6, 53, 30], fill=(32, 24, 20, 175))
    # Glowing bed of ember coals in center
    draw.ellipse([12, 10, 44, 24], fill=(82, 26, 14, 255))
    draw.ellipse([15, 12, 41, 22], fill=(168, 54, 18, 255))
    draw.ellipse([19, 14, 37, 20], fill=(246, 134, 34, 255))
    for ex, ey in [(22, 16), (28, 15), (33, 17), (26, 18)]:
        draw.point((ex, ey), fill=(255, 232, 132, 255))

    # Crossed charred firewood logs
    draw.line([(15, 19), (40, 14)], fill=(86, 50, 28, 255), width=4)
    draw.line([(16, 18), (39, 13)], fill=(116, 70, 38, 255), width=1)
    draw.line([(16, 13), (40, 20)], fill=(72, 40, 22, 255), width=4)
    draw.line([(17, 13), (38, 19)], fill=(104, 62, 34, 255), width=1)

    # Ring of 11 jagged hand-shaded hearth stones
    stones = 11
    for i in range(stones):
        ang = i * math.tau / stones
        sx = int(round(cx + math.cos(ang) * 20.5))
        sy = int(round(cy + math.sin(ang) * 9.5))
        draw.ellipse([sx - 4, sy - 3, sx + 4, sy + 3], fill=(78, 80, 88, 255))
        draw.ellipse([sx - 3, sy - 3, sx + 2, sy + 1], fill=(114, 116, 124, 255))
        # Warm inner-facing fire bounce tint on stones
        ix = int(round(sx - math.cos(ang) * 2.0))
        iy = int(round(sy - math.sin(ang) * 1.0))
        draw.point((ix, iy), fill=(196, 124, 68, 255))

    img = add_dark_outline(img, (22, 18, 20, 255))
    img.save(os.path.join(OUT_DIR, "firepit_base.png"))


# 10. Wrought-Iron Tripod & Bubbling Cast-Iron Stew Cauldron (54x54)
def make_tripod_cauldron():
    w, h = 54, 54
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    top = (27, 4)

    # Back tripod leg
    draw.line([(27, 4), (29, 34)], fill=(48, 46, 52, 255), width=2)
    # Left & right sturdy hammered-iron legs
    draw.line([(27, 4), (7, 48)], fill=(64, 62, 70, 255), width=2)
    draw.line([(26, 4), (6, 48)], fill=(96, 94, 106, 255), width=1)
    draw.line([(27, 4), (47, 48)], fill=(54, 52, 60, 255), width=2)
    draw.line([(28, 4), (48, 48)], fill=(86, 84, 96, 255), width=1)
    # Rope / iron apex lashings & chain
    draw.rectangle([24, 3, 30, 8], fill=(122, 92, 54, 255))
    for cy in range(8, 20, 2):
        draw.rectangle([26, cy, 28, cy + 1], fill=(116, 120, 132, 255))

    # Cast-iron cauldron pot suspended over fire
    draw.ellipse([17, 19, 37, 36], fill=(38, 42, 50, 255))
    draw.ellipse([19, 20, 32, 31], fill=(58, 62, 74, 255))
    # Warm fire-glow reflection along cauldron bottom belly
    draw.arc([18, 22, 36, 36], 25, 155, fill=(214, 108, 38, 255), width=2)
    # Rolled rim & handle bail
    draw.ellipse([16, 18, 38, 24], fill=(64, 68, 78, 255))
    draw.arc([19, 13, 35, 22], 180, 360, fill=(108, 112, 124, 255), width=1)
    # Rich simmering golden-amber Paleo-Stew surface inside pot
    draw.ellipse([19, 19, 35, 23], fill=(224, 146, 42, 255))
    draw.ellipse([21, 20, 32, 22], fill=(252, 208, 88, 255))
    # Floating herb & berry bits in the stew
    draw.point((23, 21), fill=(96, 172, 74, 255))
    draw.point((29, 21), fill=(226, 76, 62, 255))
    draw.point((26, 20), fill=(255, 248, 198, 255))

    img = add_dark_outline(img, (18, 16, 22, 255))
    img.save(os.path.join(OUT_DIR, "tripod_cauldron.png"))


# 11. 6-Frame Animated Pixel-Art Campfire Flame Sprite Sheet (144x24 = 6 frames of 24x24)
def make_flame_sheet():
    fw, fh, frames = 24, 24, 6
    sheet = Image.new("RGBA", (fw * frames, fh), (0, 0, 0, 0))
    px = sheet.load()
    for fi in range(frames):
        phase = fi * math.tau / frames
        ox = fi * fw
        for y in range(fh):
            for x in range(fw):
                # Normalized coordinates: base near y=21, tip near y=4
                ny = (21.5 - y) / 17.0
                if ny < -0.05 or ny > 1.05:
                    continue
                sway = math.sin(phase + ny * 3.8) * (2.4 * ny) + math.cos(phase * 2.0 + ny * 2.1) * (1.0 * ny)
                nx = (x - 11.5 - sway) / max(0.25, (1.0 - ny * 0.72) * 7.2)
                d = math.hypot(nx, (ny - 0.18) * 0.92)
                # Flickering side tongues
                tongue = 0.18 * math.sin(phase * 1.0 + x * 0.65 - ny * 4.0) * ny
                val = 1.0 - d + tongue
                if val > 0.56 and ny < 0.55:
                    px[ox + x, y] = (255, 248, 186, 255)
                elif val > 0.34 and ny < 0.78:
                    px[ox + x, y] = (255, 174, 52, 255)
                elif val > 0.14:
                    px[ox + x, y] = (232, 82, 32, 235)
    sheet.save(os.path.join(OUT_DIR, "flame_sheet.png"))


# 12. Foreground Silhouetted Prehistoric Ferns & Mossy Rocks (Left & Right 108x74)
def make_foreground_ferns():
    w, h = 108, 74
    img_l = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img_l)

    # Dark mossy foreground boulders anchored bottom-left
    draw.polygon([(0, h), (0, 44), (16, 40), (34, 48), (44, 62), (48, h)], fill=(16, 20, 20, 255))
    draw.polygon([(2, 46), (15, 42), (30, 50), (24, 56), (4, 56)], fill=(26, 36, 30, 255))
    draw.line([(8, 43), (22, 45), (32, 51)], fill=(44, 66, 46, 255), width=1)

    # Layered sweeping prehistoric fern fronds arching from bottom-left corner
    fronds = [
        (4, 64, 72, 48, (14, 24, 18, 255), (26, 42, 30, 255)),
        (2, 54, 56, 24, (12, 22, 16, 255), (30, 50, 34, 255)),
        (0, 36, 34, 10, (16, 28, 20, 255), (36, 58, 38, 255)),
        (16, 70, 92, 62, (12, 20, 16, 255), (24, 38, 28, 255)),
    ]
    for x0, y0, x1, y1, c_dark, c_hi in fronds:
        steps = 16
        for i in range(steps + 1):
            t = i / float(steps)
            fx = lerp(x0, x1, t)
            fy = lerp(y0, y1, t) - math.sin(t * math.pi) * 9.0
            ang = math.atan2(y1 - y0, x1 - x0)
            leaf_len = (1.0 - t * 0.72) * 11.0
            for side in (-1, 1):
                la = ang + side * 1.15
                lx = fx + math.cos(la) * leaf_len
                ly = fy + math.sin(la) * leaf_len
                draw.line([(fx, fy), (lx, ly)], fill=c_dark, width=3)
                if side == -1:
                    draw.line([(fx, fy), (lx, ly)], fill=c_hi, width=1)
        draw.line([(x0, y0), (x1, y1)], fill=(20, 32, 22, 255), width=2)

    img_l.save(os.path.join(OUT_DIR, "fg_ferns_left.png"))
    img_r = img_l.transpose(Image.FLIP_LEFT_RIGHT)
    img_r.save(os.path.join(OUT_DIR, "fg_ferns_right.png"))


# 13. Glowing Faceted Amber Fetch Toy (14x14)
def make_amber_toy():
    w, h = 14, 14
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse([2, 2, 11, 11], fill=(224, 126, 28, 255))
    draw.ellipse([3, 3, 10, 10], fill=(252, 186, 54, 255))
    draw.ellipse([4, 3, 8, 7], fill=(255, 238, 152, 255))
    draw.point((5, 4), fill=(255, 255, 232, 255))
    img = add_dark_outline(img, (28, 18, 12, 255))
    img.save(os.path.join(OUT_DIR, "amber_toy.png"))


if __name__ == "__main__":
    make_sky_backdrop()
    make_caldera_and_magma()
    make_distant_trees()
    make_clearing_ground()
    make_field_tent()
    make_tent_lantern()
    make_supply_crates()
    make_berry_rack()
    make_firepit_base()
    make_tripod_cauldron()
    make_flame_sheet()
    make_foreground_ferns()
    make_amber_toy()
    print(f"Generated 14 HD-2D campsite assets in {OUT_DIR}")
