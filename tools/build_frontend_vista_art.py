"""
Generate crisp 16-bit TEXTURE_FILTER_NEAREST pixel-art layers for:
  Part 1: Apex Anomaly Resonance / Awakening Cutscene dusk jungle backdrop
          -> assets/ui/apex_dusk_jungle_backdrop.png (384x240)
  Part 2: Title Screen zero-blur multi-layer parallax prehistoric sunset vista
          -> assets/ui/title_vista/title_sky_sunset.png          (512x256)
          -> assets/ui/title_vista/title_volcano_peak.png        (320x220)
          -> assets/ui/title_vista/title_mid_jungle_cliffs.png   (512x200)
          -> assets/ui/title_vista/title_waterfall_strip.png     (48x128)
          -> assets/ui/title_vista/title_pterosaur_sheet.png     (96x24, 2 frames 48x24)
"""

import math
import os
from PIL import Image, ImageDraw

UI_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\ui"
VISTA_DIR = os.path.join(UI_DIR, "title_vista")
os.makedirs(VISTA_DIR, exist_ok=True)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def lerp(a, b, t):
    return a + (b - a) * t


def lerp_rgb(c1, c2, t):
    t = clamp(t, 0.0, 1.0)
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
    )


def hash2(ix, iy, seed=0):
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def snoise(x, y, seed=0):
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    v00 = hash2(ix, iy, seed)
    v10 = hash2(ix + 1, iy, seed)
    v01 = hash2(ix, iy + 1, seed)
    v11 = hash2(ix + 1, iy + 1, seed)
    return lerp(lerp(v00, v10, ux), lerp(v01, v11, ux), uy)


def fbm(x, y, octaves=4, seed=0):
    val = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        val += amp * snoise(x * freq, y * freq, seed + o * 19)
        norm += amp
        amp *= 0.5
        freq *= 2.0
    return val / max(1e-6, norm)


def draw_cycad_palm_silhouette(draw, base_x, base_y, trunk_h, frond_r, col_trunk, col_frond, col_rim, lean=0.0):
    # Slightly curved stout cycad trunk
    top_x = base_x + lean
    top_y = base_y - trunk_h
    steps = max(6, int(trunk_h // 3))
    for i in range(steps + 1):
        t = i / float(steps)
        tx = lerp(base_x, top_x, t) + math.sin(t * math.pi) * lean * 0.25
        ty = lerp(base_y, top_y, t)
        w = lerp(6.0, 3.2, t)
        draw.rectangle([tx - w, ty - 2, tx + w, ty + 2], fill=col_trunk)
        if i % 2 == 0:
            draw.line([(tx - w, ty), (tx + w, ty)], fill=col_rim, width=1)

    # Sweeping prehistoric palm/cycad fronds radiating from crown
    angles = [-165, -138, -108, -72, -42, -15, 16, 164]
    for a_deg in angles:
        ang = math.radians(a_deg)
        length = frond_r * (0.95 if abs(a_deg) < 120 else 0.78)
        prev = (top_x, top_y)
        for s in range(1, 9):
            u = s / 8.0
            droop = u * u * (frond_r * 0.42)
            fx = top_x + math.cos(ang) * length * u
            fy = top_y + math.sin(ang) * length * u + droop
            thick = max(1, int(round((1.0 - u * 0.65) * 4.0)))
            draw.line([prev, (fx, fy)], fill=col_frond, width=thick)
            # Crisp rim highlight along upper frond spine
            if u < 0.75:
                draw.point((int(fx), int(fy - 1)), fill=col_rim)
            # Serrated leaflet blades hanging along frond
            if 0.15 < u < 0.92:
                lf_len = (1.0 - abs(u - 0.5) * 1.4) * (frond_r * 0.26)
                draw.line([(fx, fy), (fx + math.cos(ang + 1.1) * lf_len, fy + abs(math.sin(ang + 1.1)) * lf_len + 2.0)], fill=col_frond, width=1)
                draw.line([(fx, fy), (fx + math.cos(ang - 1.1) * lf_len, fy + abs(math.sin(ang - 1.1)) * lf_len + 1.5)], fill=col_frond, width=1)
            prev = (fx, fy)


def draw_amber_crystal_cluster(draw, cx, by, scale=1.0):
    # Multi-pronged glowing golden-amber pixel crystal cluster perched on a cliff ridge
    prongs = [
        (-7, -14, 4, (238, 124, 24), (255, 208, 76)),
        (6, -12, 4, (230, 114, 22), (255, 198, 68)),
        (0, -20, 5, (255, 166, 36), (255, 244, 174)),
    ]
    for dx, dy, hw, c_body, c_hi in prongs:
        px = cx + dx * scale
        tip_y = by + dy * scale
        half_w = max(2.0, hw * scale)
        poly = [
            (px - half_w, by),
            (px - half_w * 0.75, lerp(by, tip_y, 0.72)),
            (px, tip_y),
            (px + half_w * 0.75, lerp(by, tip_y, 0.72)),
            (px + half_w, by),
        ]
        draw.polygon(poly, fill=c_body, outline=(62, 24, 12))
        hi_poly = [
            (px - half_w * 0.25, lerp(by, tip_y, 0.22)),
            (px, tip_y + 1),
            (px + half_w * 0.35, lerp(by, tip_y, 0.66)),
            (px, lerp(by, tip_y, 0.32)),
        ]
        draw.polygon(hi_poly, fill=c_hi)


def build_apex_dusk_jungle_backdrop():
    """384x240 crisp layered dusk jungle & smoking volcano backdrop for Part 1."""
    w, h = 384, 240
    img = Image.new("RGBA", (w, h), (14, 12, 18, 255))
    px = img.load()

    # 1. Warm volcanic dusk sky gradient with subtle 16-bit cloud strata
    c_zenith = (16, 13, 28)
    c_mid_sky = (56, 26, 40)
    c_horizon = (162, 68, 30)
    c_glow = (224, 124, 42)
    for y in range(h):
        ny = y / float(h)
        if ny < 0.36:
            col = lerp_rgb(c_zenith, c_mid_sky, ny / 0.36)
        elif ny < 0.66:
            col = lerp_rgb(c_mid_sky, c_horizon, (ny - 0.36) / 0.30)
        else:
            col = lerp_rgb(c_horizon, (26, 16, 22), (ny - 0.66) / 0.34)
        for x in range(w):
            # Subtle backlit dusk cloud streaks
            if y < 148:
                cn = fbm(x / 36.0, y / 12.0, octaves=3, seed=11)
                if cn > 0.56:
                    ct = clamp((cn - 0.56) / 0.24, 0.0, 1.0) * (1.0 - abs(ny - 0.42) * 1.8)
                    if ct > 0.0:
                        col_c = lerp_rgb(col, c_glow, ct * 0.38)
                        px[x, y] = (col_c[0], col_c[1], col_c[2], 255)
                        continue
            px[x, y] = (col[0], col[1], col[2], 255)

    draw = ImageDraw.Draw(img, "RGBA")

    # 2. Distant Smoking Volcano Peak (offset slightly left-center so peak frames behind scanner!)
    vx, vy_top = 128, 56
    # Rising backlit volcanic smoke plume drifting right
    for i in range(14):
        u = i / 13.0
        sx = vx + 6 + u * 86 + math.sin(u * 4.0) * 6
        sy = vy_top - 4 - u * 26
        sr = 8 + u * 16
        sa = int(lerp(92, 18, u))
        sc = lerp_rgb((186, 92, 46), (48, 32, 44), u)
        draw.ellipse([sx - sr, sy - sr * 0.65, sx + sr, sy + sr * 0.65], fill=(sc[0], sc[1], sc[2], sa))

    # Volcano silhouette with glowing caldera cleft
    volc_poly = [
        (0, 178), (38, 134), (82, 102), (112, 62),
        (124, 58), (134, 62), (144, 57), (168, 92),
        (218, 134), (275, 168), (0, 178),
    ]
    draw.polygon(volc_poly, fill=(32, 20, 30, 255))
    # Subtle volcanic ridge highlight on sun-facing right flank
    draw.polygon([(144, 57), (168, 92), (218, 134), (186, 138), (148, 86)], fill=(54, 28, 32, 255))
    # Glowing caldera lip & magma fissure
    draw.polygon([(122, 60), (134, 64), (143, 59), (136, 70), (128, 69)], fill=(255, 146, 38, 235))
    draw.line([(132, 67), (136, 84), (131, 98)], fill=(238, 92, 24, 195), width=2)

    # 3. Far-Right Volcanic Cliffs & Terraced Mesa Silhouettes
    cliff_r = [
        (215, 168), (252, 126), (274, 122), (294, 96),
        (332, 92), (356, 76), (384, 72), (384, 195), (215, 195),
    ]
    draw.polygon(cliff_r, fill=(24, 17, 26, 255))
    draw.line([(252, 126), (274, 122), (294, 96), (332, 92), (356, 76), (384, 72)], fill=(124, 56, 30, 190), width=1)

    # 4. Midground Terraced Prehistoric Jungle Valley & Misty Basalt Ridge
    mid_poly = [
        (0, 148), (44, 142), (96, 152), (156, 164),
        (232, 162), (296, 148), (344, 140), (384, 144),
        (384, 240), (0, 240),
    ]
    draw.polygon(mid_poly, fill=(18, 15, 22, 255))
    # Subtle warm dusk mist band separating mid valley & foreground silhouettes
    for my in range(148, 176):
        mt = 1.0 - abs(my - 162) / 14.0
        draw.line([(0, my), (w, my)], fill=(168, 76, 32, int(36 * mt)))

    # 5. Foreground Crisp Prehistoric Cycad & Jungle Palm Silhouettes framing left & right edges!
    col_tr = (14, 12, 17, 255)
    col_fr = (12, 14, 16, 255)
    col_rim = (98, 52, 24, 210)
    draw_cycad_palm_silhouette(draw, 22, 232, 118, 56, col_tr, col_fr, col_rim, lean=14.0)
    draw_cycad_palm_silhouette(draw, 64, 236, 72, 38, col_tr, col_fr, col_rim, lean=-8.0)
    draw_cycad_palm_silhouette(draw, 358, 232, 112, 54, col_tr, col_fr, col_rim, lean=-16.0)
    draw_cycad_palm_silhouette(draw, 318, 236, 68, 36, col_tr, col_fr, col_rim, lean=10.0)

    # Foreground low fern/rock clusters along bottom corners
    for fx, fy, fr in [(12, 214, 22), (48, 220, 18), (92, 224, 15), (292, 224, 15), (336, 220, 18), (370, 214, 22)]:
        draw.ellipse([fx - fr, fy - fr * 0.55, fx + fr, fy + fr * 0.65], fill=(12, 13, 16, 255))

    img.save(os.path.join(UI_DIR, "apex_dusk_jungle_backdrop.png"))


def build_title_sky_sunset():
    """512x256 zero-blur warm prehistoric sunset sky with stepped 16-bit backlit clouds & golden sun."""
    w, h = 512, 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()

    c_top = (28, 30, 68)       # deep twilight indigo-violet
    c_upper = (92, 46, 78)     # warm dusk plum
    c_mid = (204, 88, 44)      # vibrant coral-orange sunset
    c_low = (248, 154, 54)     # rich golden amber horizon
    c_sun = (255, 238, 162)    # luminous solar core

    sun_x, sun_y = 256.0, 178.0

    for y in range(h):
        ny = y / float(h - 1)
        if ny < 0.24:
            base = lerp_rgb(c_top, c_upper, ny / 0.24)
        elif ny < 0.56:
            base = lerp_rgb(c_upper, c_mid, (ny - 0.24) / 0.32)
        elif ny < 0.84:
            base = lerp_rgb(c_mid, c_low, (ny - 0.56) / 0.28)
        else:
            base = lerp_rgb(c_low, (212, 108, 48), (ny - 0.84) / 0.16)

        for x in range(w):
            # Subtle warm radial sun glow behind the volcano peak
            sd = math.hypot((x - sun_x) * 0.72, (y - sun_y) * 1.15) / 145.0
            col = base
            if sd < 1.0:
                st = math.pow(1.0 - sd, 2.0)
                col = lerp_rgb(col, c_sun, st * 0.65)

            # Crisp 16-bit layered horizontal sunset cloud ribbons (quantized bands, zero blur!)
            if 28 < y < 186:
                cn = fbm(x / 46.0, y / 13.0, octaves=3, seed=71)
                band_env = math.sin(((y - 28) / 158.0) * math.pi)
                cloud_v = cn * 0.8 + band_env * 0.26
                if cloud_v > 0.62:
                    # Underside lit bright gold, upper cloud deck warm coral-violet
                    cn_below = fbm(x / 46.0, (y + 3) / 13.0, octaves=3, seed=71)
                    if cn_below < cn - 0.015:
                        col = lerp_rgb(col, (255, 212, 114), 0.72)
                    elif cloud_v > 0.72:
                        col = lerp_rgb(col, (148, 66, 72), 0.52)
                    else:
                        col = lerp_rgb(col, (238, 128, 62), 0.58)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(VISTA_DIR, "title_sky_sunset.png"))


def build_title_volcano_peak():
    """320x220 crisp smoking central prehistoric volcano peak with glowing caldera & flanking ridges."""
    w, h = 320, 220
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")

    # Distant mountain range shoulders (crisp atmospheric purple-brown ridges)
    far_l = [(0, 220), (0, 152), (42, 126), (86, 134), (126, 158), (126, 220)]
    far_r = [(194, 220), (194, 156), (236, 128), (278, 118), (320, 144), (320, 220)]
    draw.polygon(far_l, fill=(72, 42, 54, 255))
    draw.polygon(far_r, fill=(76, 44, 54, 255))
    # Sunlit ridge rims
    draw.line([(42, 126), (86, 134), (126, 158)], fill=(196, 108, 56, 220), width=2)
    draw.line([(236, 128), (278, 118), (320, 144)], fill=(214, 124, 62, 220), width=2)

    # Central Grand Worldhearth Volcano Peak (crisp layered basalt facets!)
    cx = 160
    peak_y = 42
    body = [
        (26, 220), (76, 146), (114, 96), (138, 48),
        (150, 42), (160, 48), (172, 43), (184, 52),
        (208, 98), (248, 148), (294, 220),
    ]
    draw.polygon(body, fill=(58, 34, 44, 255))

    # Shaded left volcanic slope + warm sunlit golden-ochre right volcanic slope
    left_shade = [(26, 220), (76, 146), (114, 96), (138, 48), (150, 42), (154, 120), (132, 220)]
    right_lit = [(172, 43), (184, 52), (208, 98), (248, 148), (294, 220), (222, 220), (186, 124)]
    draw.polygon(left_shade, fill=(44, 26, 38, 255))
    draw.polygon(right_lit, fill=(92, 50, 46, 255))

    # Crisp rocky volcanic rib lines & golden-rim edges
    draw.line([(138, 48), (114, 96), (76, 146), (26, 220)], fill=(128, 66, 48, 230), width=2)
    draw.line([(172, 43), (184, 52), (208, 98), (248, 148), (294, 220)], fill=(238, 144, 64, 240), width=2)

    # Glowing molten caldera rim + fine glowing magma rivulets coursing down the peak!
    draw.polygon([(146, 46), (160, 52), (174, 46), (168, 56), (152, 56)], fill=(255, 168, 48, 255))
    draw.polygon([(152, 48), (160, 51), (168, 48), (164, 53), (156, 53)], fill=(255, 244, 178, 255))
    # Magma vein lines
    draw.line([(158, 54), (154, 78), (161, 102), (156, 128)], fill=(255, 118, 28, 225), width=2)
    draw.line([(165, 54), (174, 76), (170, 96)], fill=(242, 92, 22, 200), width=1)

    img.save(os.path.join(VISTA_DIR, "title_volcano_peak.png"))


def build_title_mid_jungle_cliffs():
    """512x200 crisp terraced jungle cliffs framing left & right of the canyon, with
    notched waterfall channels and glowing amber crystal clusters perched on the ridges!"""
    w, h = 512, 200
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")

    # Palette: crisp sunlit volcanic cliff stone + lush prehistoric jungle canopy
    c_cliff_dark = (48, 34, 40, 255)
    c_cliff_mid = (76, 52, 50, 255)
    c_cliff_lit = (118, 78, 58, 255)
    c_grass_dark = (42, 74, 44, 255)
    c_grass_mid = (68, 116, 54, 255)
    c_grass_hi = (118, 164, 68, 255)

    # LEFT TERRACED JUNGLE CLIFF (x: 0..205, waterfall notch around x=116..138)
    l_base = [(0, 200), (0, 62), (74, 60), (96, 78), (154, 82), (186, 118), (208, 200)]
    draw.polygon(l_base, fill=c_cliff_dark)
    # Stepped rock ledges & warm sunset face planes
    draw.polygon([(14, 76), (86, 76), (96, 116), (26, 116)], fill=c_cliff_mid)
    draw.polygon([(82, 86), (154, 86), (174, 146), (92, 146)], fill=c_cliff_mid)
    draw.polygon([(138, 102), (182, 118), (196, 188), (144, 188)], fill=c_cliff_lit)
    # Horizontal basalt cliff strata cracks
    for sy in range(74, 192, 14):
        draw.line([(6, sy), (min(198, 96 + (sy - 60)), sy)], fill=(34, 24, 30, 210), width=1)
        draw.line([(10, sy + 1), (min(192, 92 + (sy - 60)), sy + 1)], fill=(138, 92, 62, 130), width=1)
    # Lush overhanging grass canopy terraces
    draw.polygon([(0, 56), (76, 54), (96, 74), (154, 78), (184, 114), (170, 120), (144, 88), (84, 84), (66, 68), (0, 70)], fill=c_grass_dark)
    draw.polygon([(0, 54), (74, 52), (94, 70), (152, 74), (180, 110), (168, 112), (144, 82), (86, 78), (68, 62), (0, 62)], fill=c_grass_mid)
    draw.line([(0, 54), (74, 52), (94, 70), (152, 74), (180, 110)], fill=c_grass_hi, width=2)

    # RIGHT TERRACED JUNGLE CLIFF (x: 306..512, waterfall notch around x=372..394)
    r_base = [(304, 200), (326, 114), (358, 78), (416, 74), (440, 56), (512, 58), (512, 200)]
    draw.polygon(r_base, fill=c_cliff_dark)
    draw.polygon([(332, 114), (378, 94), (368, 188), (316, 188)], fill=c_cliff_lit)
    draw.polygon([(360, 84), (432, 82), (424, 152), (346, 152)], fill=c_cliff_mid)
    draw.polygon([(426, 72), (504, 70), (508, 136), (418, 136)], fill=c_cliff_mid)
    for sy in range(72, 192, 14):
        x0 = max(316, 418 - (sy - 60))
        draw.line([(x0, sy), (508, sy)], fill=(34, 24, 30, 210), width=1)
        draw.line([(x0 + 4, sy + 1), (504, sy + 1)], fill=(142, 96, 66, 135), width=1)
    draw.polygon([(326, 110), (358, 74), (416, 70), (440, 52), (512, 54), (512, 66), (444, 66), (422, 82), (366, 86), (340, 118)], fill=c_grass_dark)
    draw.polygon([(330, 108), (360, 72), (418, 68), (442, 50), (512, 52), (512, 60), (444, 58), (420, 76), (364, 78), (338, 110)], fill=c_grass_mid)
    draw.line([(330, 108), (360, 72), (418, 68), (442, 50), (512, 52)], fill=c_grass_hi, width=2)

    # Prehistoric jungle silhouettes & palms crowning the terraced ridges
    for px_c, py_c, h_c, r_c, ln in [
        (36, 56, 30, 20, 5), (72, 56, 22, 16, -4), (146, 78, 22, 15, 4),
        (366, 74, 24, 16, -5), (448, 54, 32, 20, -6), (484, 56, 24, 16, 4),
    ]:
        draw_cycad_palm_silhouette(draw, px_c, py_c, h_c, r_c, (42, 30, 26, 255), (38, 68, 40, 255), (124, 166, 74, 230), lean=ln)

    # Glowing Amber Crystal Clusters perched prominently on BOTH mid-cliff ridges!
    draw_amber_crystal_cluster(draw, 86, 70, scale=1.05)
    draw_amber_crystal_cluster(draw, 162, 92, scale=0.82)
    draw_amber_crystal_cluster(draw, 350, 92, scale=0.85)
    draw_amber_crystal_cluster(draw, 424, 68, scale=1.08)

    img.save(os.path.join(VISTA_DIR, "title_mid_jungle_cliffs.png"))


def build_title_waterfall_strip():
    """48x128 seamless vertical pixel-art tumbling waterfall texture."""
    w, h = 48, 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    c_deep = (84, 156, 198)
    c_mid = (146, 212, 236)
    c_foam = (242, 248, 252)

    for y in range(h):
        ny = y / float(h)
        for x in range(w):
            nx = x / float(w - 1)
            # Periodic vertical streaks for seamless scrolling
            s1 = math.sin(nx * math.tau * 3.0 + math.sin(ny * math.tau * 2.0) * 0.6)
            s2 = snoise(nx * 10.0, (y % 64) / 8.0, seed=91)
            center_f = 1.0 - math.pow(abs(nx - 0.5) * 2.0, 2.4)
            v = clamp(center_f * 0.65 + s1 * 0.18 + s2 * 0.35, 0.0, 1.0)
            if v > 0.78:
                col = c_foam
            elif v > 0.48:
                col = c_mid
            else:
                col = c_deep
            alpha = int(clamp(center_f * 255.0 * 1.15, 0, 235))
            px[x, y] = (col[0], col[1], col[2], alpha)

    img.save(os.path.join(VISTA_DIR, "title_waterfall_strip.png"))


def build_title_pterosaur_sheet():
    """96x24 (2 frames 48x24) crisp soaring pterosaur silhouettes backlit by sunset gold."""
    w, h = 96, 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img, "RGBA")

    dark = (34, 22, 34, 245)
    rim = (242, 154, 62, 220)

    # Frame 0: wings swept UP
    # Head crest & beak pointing right
    draw.polygon([(24, 12), (33, 13), (26, 15), (20, 12), (17, 10)], fill=dark)
    draw.line([(18, 10), (24, 11), (32, 13)], fill=rim, width=1)
    # Body & tail
    draw.polygon([(14, 13), (24, 12), (23, 15), (12, 15)], fill=dark)
    # Swept-up wings
    draw.polygon([(20, 12), (8, 4), (4, 6), (13, 13)], fill=dark)
    draw.polygon([(23, 12), (35, 3), (42, 6), (27, 13)], fill=dark)
    draw.line([(8, 4), (20, 11)], fill=rim, width=1)
    draw.line([(23, 11), (35, 3)], fill=rim, width=1)

    # Frame 1: wings swept DOWN (offset +48)
    ox = 48
    draw.polygon([(ox + 24, 10), (ox + 33, 11), (ox + 26, 13), (ox + 20, 10), (ox + 17, 8)], fill=dark)
    draw.line([(ox + 18, 8), (ox + 24, 9), (ox + 32, 11)], fill=rim, width=1)
    draw.polygon([(ox + 14, 11), (ox + 24, 10), (ox + 23, 13), (ox + 12, 13)], fill=dark)
    draw.polygon([(ox + 20, 11), (ox + 7, 18), (ox + 4, 15), (ox + 14, 10)], fill=dark)
    draw.polygon([(ox + 23, 11), (ox + 37, 19), (ox + 42, 15), (ox + 27, 10)], fill=dark)
    draw.line([(ox + 14, 10), (ox + 20, 10)], fill=rim, width=1)
    draw.line([(ox + 24, 10), (ox + 41, 14)], fill=rim, width=1)

    img.save(os.path.join(VISTA_DIR, "title_pterosaur_sheet.png"))


if __name__ == "__main__":
    build_apex_dusk_jungle_backdrop()
    build_title_sky_sunset()
    build_title_volcano_peak()
    build_title_mid_jungle_cliffs()
    build_title_waterfall_strip()
    build_title_pterosaur_sheet()
    print("[FRONTEND ART] Generated all 6 crisp 16-bit vista & awakening textures!")
