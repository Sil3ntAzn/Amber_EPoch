"""
Generate high-detail 16-bit pixel-art textures (TEXTURE_FILTER_NEAREST) for
Amber Epoch's overhauled Worldhearth Volcanic Legendary Shrine (Groudon).

Outputs to res://assets/tiles/legendary_shrines/:
  - altar_amphitheater_top.png   (512x512 smooth concentric carved basalt dais + spiral magma channel)
  - altar_magma_mask.png         (512x512 smooth magma emission mask for animated shader)
  - altar_step_riser.png         (256x64  carved basalt steps with ancient glyphs & bronze trim)
  - pillar_fluted_petroglyph.png (256x256 fluted cylindrical column with spiral petroglyphs & lava cracks)
  - pillar_fissure_mask.png      (256x256 glowing magma fissure mask for pillars)
  - brazier_bronze_ornate.png    (128x64  ornate cast-bronze & dark-basalt brazier bowl)
  - lava_cascade_flow.png        (128x256 seamless scrolling molten lava cascade waterfall)
  - magma_lake_seamless.png      (256x256 rich swirling molten magma lake with dark basalt crust)
  - cavern_wall_basalt.png       (256x256 dark striated obsidian cavern rock with fine glowing veins)
  - vfx_pixel_flame_sheet.png    (128x32  4-frame pixel-art billboard flame animation)
  - vfx_pixel_smoke_puff.png     (32x32   soft pixel-art steam/ash puff)
  - vfx_pixel_ember.png          (16x16   crisp glowing amber spark)
"""

import math
import os
from PIL import Image, ImageDraw

OUT_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\tiles\legendary_shrines"
os.makedirs(OUT_DIR, exist_ok=True)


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


def smooth_noise(x, y, period_x=0, period_y=0, seed=0):
    ix = math.floor(x)
    iy = math.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    def h(ax, ay):
        if period_x > 0:
            ax %= period_x
        if period_y > 0:
            ay %= period_y
        return hash2(ax, ay, seed)

    v00 = h(ix, iy)
    v10 = h(ix + 1, iy)
    v01 = h(ix, iy + 1)
    v11 = h(ix + 1, iy + 1)
    return lerp(lerp(v00, v10, ux), lerp(v01, v11, ux), uy)


def fbm(x, y, octaves=4, px=0, py=0, seed=0):
    val = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        val += amp * smooth_noise(
            x * freq,
            y * freq,
            int(px * freq) if px > 0 else 0,
            int(py * freq) if py > 0 else 0,
            seed + o * 31,
        )
        norm += amp
        amp *= 0.5
        freq *= 2.0
    return val / max(1e-6, norm)


def quantize_pixel(rgb, levels=16):
    # Subtle 16-bit cohesive palette snapping (keeps smooth gradients without noisy grain)
    step = 255.0 / float(levels)
    return tuple(int(clamp(round(c / step) * step, 0, 255)) for c in rgb)


def build_altar_amphitheater_and_mask():
    """
    512x512 crisp pixel-art circular altar top + matching magma emission mask.
    Designed at 256x256 pixel grid then nearest-upscaled to 512x512? No — native 256x256
    with TEXTURE_FILTER_NEAREST gives super crisp 16-bit HD-2D pixel scale on a 7.8m dais!
    """
    sz = 256
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    mask = Image.new("RGBA", (sz, sz), (0, 0, 0, 255))
    px = img.load()
    mpx = mask.load()

    cx = (sz - 1) * 0.5
    cy = (sz - 1) * 0.5
    max_r = sz * 0.495

    # Palette (carved volcanic basalt + aged bronze + molten golden-amber)
    c_obsidian_dark = (22, 18, 22)
    c_basalt_base = (44, 38, 42)
    c_basalt_mid = (62, 54, 58)
    c_basalt_hi = (84, 72, 74)
    c_bronze_dark = (94, 62, 34)
    c_bronze_mid = (146, 102, 54)
    c_bronze_hi = (206, 154, 82)
    c_magma_deep = (204, 58, 16)
    c_magma_mid = (248, 146, 36)
    c_magma_hot = (255, 224, 118)
    c_magma_core = (255, 250, 210)

    # Spiral parameters: smooth Archimedean spiral merging tangentially into the r=0.548 outer magma ring
    turns = 2.50
    r_start = 0.032
    r_end = 0.548
    channel_half_w = 0.042

    for y in range(sz):
        for x in range(sz):
            dx = (x - cx) / max_r
            dy = (y - cy) / max_r
            r = math.hypot(dx, dy)
            if r > 1.0:
                px[x, y] = (0, 0, 0, 0)
                mpx[x, y] = (0, 0, 0, 255)
                continue

            ang = math.atan2(dy, dx)  # -pi .. pi
            ang_pos = ang if ang >= 0.0 else ang + math.tau

            # Subtle cohesive basalt stone texture (zero high-frequency static)
            stone_n = fbm(dx * 5.0 + 10.0, dy * 5.0 + 10.0, octaves=3, seed=17)
            col = lerp_rgb(c_basalt_base, c_basalt_mid, stone_n)

            # Concentric carved masonry rings (stone slab joints & bevels)
            ring_radii = [0.58, 0.72, 0.85, 0.94]
            in_bronze_band = False
            for idx_r, rr in enumerate(ring_radii):
                dist_ring = abs(r - rr)
                if dist_ring < 0.016:
                    # Raised aged-bronze inlaid molding ring
                    b_t = 1.0 - dist_ring / 0.016
                    col = lerp_rgb(c_bronze_dark, c_bronze_hi, b_t)
                    in_bronze_band = True
                elif dist_ring < 0.024:
                    col = c_obsidian_dark

            # Radial carved stone slab joints in outer rings
            if not in_bronze_band and r > 0.58 and r < 0.94:
                seg_count = 16 if r < 0.72 else (24 if r < 0.85 else 32)
                seg_phase = (ang_pos / math.tau) * seg_count
                frac = abs(seg_phase - round(seg_phase))
                if frac < 0.045:
                    col = c_obsidian_dark
                elif frac < 0.085:
                    col = lerp_rgb(col, c_basalt_hi, 0.45)

                # Ancient prehistoric geometric glyphs & basalt scrollwork carved into 0.72..0.85 band!
                if 0.74 < r < 0.83:
                    g_cell = (ang_pos / math.tau) * 18.0
                    gx = g_cell - math.floor(g_cell)  # 0..1
                    gy = (r - 0.74) / 0.09  # 0..1
                    # Interlocking spiral / chevron petroglyph motif
                    motif = False
                    if (0.18 < gx < 0.82) and (abs(gy - 0.22) < 0.09 or abs(gy - 0.78) < 0.09):
                        motif = True
                    if (abs(gx - 0.24) < 0.09 and gy > 0.22 and gy < 0.78):
                        motif = True
                    if (abs(gx - 0.76) < 0.09 and gy > 0.22 and gy < 0.62):
                        motif = True
                    if (0.38 < gx < 0.76) and abs(gy - 0.55) < 0.09:
                        motif = True
                    if motif:
                        col = lerp_rgb(c_bronze_dark, c_bronze_mid, 0.75)

                # Swirling volcanic scrollwork notches in 0.60..0.70 band
                if 0.605 < r < 0.695:
                    w_ang = (ang_pos / math.tau) * 24.0
                    wave = 0.65 + 0.028 * math.sin(w_ang * math.tau)
                    if abs(r - wave) < 0.011:
                        col = lerp_rgb(c_bronze_mid, c_bronze_hi, 0.55)
                    elif abs(r - wave) < 0.018:
                        col = c_obsidian_dark

            # Outer carved scalloped stone edge bevel (0.94..1.0)
            if r >= 0.94:
                edge_t = (r - 0.94) / 0.06
                col = lerp_rgb(c_basalt_hi, c_obsidian_dark, edge_t * 0.85)
                if r > 0.982:
                    col = c_bronze_dark

            # Smooth Golden-Amber Central Magma Spiral Channel!
            # Check distance to Archimedean spiral r(theta) = r_start + (r_end - r_start) * (theta / (turns * 2pi))
            best_spiral_d = 999.0
            spiral_t = 0.0
            for k in range(int(turns) + 2):
                theta = ang_pos + k * math.tau
                u = theta / (turns * math.tau)
                if 0.0 <= u <= 1.0:
                    r_sp = r_start + (r_end - r_start) * u
                    # Smoothly blend width into the outer ring width as u -> 1.0
                    w_here = channel_half_w * lerp(0.78, 0.62, math.pow(u, 2.5))
                    d_norm = abs(r - r_sp) / w_here
                    if d_norm < best_spiral_d:
                        best_spiral_d = d_norm
                        spiral_t = u

            # Inner radiant eye core
            if r < r_start + 0.045:
                d_eye = r / (r_start + 0.045)
                if d_eye < best_spiral_d:
                    best_spiral_d = d_eye
                    spiral_t = 0.0

            # Outer concentric lava ring channel connecting spiral exit to 6 radial spillway channels!
            d_ring_lava = abs(r - 0.548) / 0.024
            # 6 radial magma spillway channels leading straight to the circular rim at angles matching the 6 lava cascades!
            # Spillway angles: 30, 90, 150, 210, 270, 330 deg (skipping direct front-center staircase? Keep 6 symmetric cascades!)
            d_spill = 999.0
            if r >= 0.535:
                for sp_idx in range(6):
                    sp_ang = math.radians(30.0 + sp_idx * 60.0)
                    da = abs(((ang_pos - sp_ang + math.pi) % math.tau) - math.pi)
                    arc_dist = da * r
                    w_sp = 0.036 * lerp(0.85, 1.28, (r - 0.535) / 0.465)
                    d_spill = min(d_spill, arc_dist / w_sp)

            lava_d = min(best_spiral_d, d_ring_lava, d_spill)

            em_r = 0
            em_g = 0
            em_b = 0

            if lava_d < 1.38:
                if lava_d < 1.0:
                    # Inside glowing liquid magma channel: smooth core-to-edge gradient
                    heat = clamp(1.0 - lava_d * lava_d, 0.0, 1.0)
                    # Add slight organic magma swirl variation
                    swirl = fbm(dx * 8.0 + 3.0, dy * 8.0 + 3.0, octaves=2, seed=71)
                    heat = clamp(heat * 0.85 + swirl * 0.25, 0.0, 1.0)
                    if heat > 0.72:
                        col = lerp_rgb(c_magma_hot, c_magma_core, (heat - 0.72) / 0.28)
                    elif heat > 0.35:
                        col = lerp_rgb(c_magma_mid, c_magma_hot, (heat - 0.35) / 0.37)
                    else:
                        col = lerp_rgb(c_magma_deep, c_magma_mid, heat / 0.35)
                    # Emission mask: R = heat intensity, G = flow coord along spiral/radial, B = core boost
                    em_r = int(clamp(255.0 * (0.45 + 0.55 * heat), 0, 255))
                    em_g = int(clamp(255.0 * (spiral_t if best_spiral_d <= min(d_ring_lava, d_spill) else r), 0, 255))
                    em_b = int(clamp(255.0 * heat, 0, 255))
                else:
                    # Carved glowing stone lip / warm rim light flanking the lava channel
                    lip_t = 1.0 - (lava_d - 1.0) / 0.38
                    col = lerp_rgb(col, c_obsidian_dark, 0.65 * (1.0 - lip_t))
                    col = lerp_rgb(col, (148, 72, 24), 0.55 * lip_t)
                    em_r = int(clamp(90.0 * lip_t * lip_t, 0, 255))
                    em_g = int(clamp(255.0 * r, 0, 255))
                    em_b = 0

            # Subtle warm central glow baked lightly onto dark basalt stone inside r < 0.56
            if r < 0.56 and lava_d >= 1.0:
                warm_t = (1.0 - r / 0.56) * 0.24
                col = lerp_rgb(col, (120, 62, 24), warm_t)

            px[x, y] = (col[0], col[1], col[2], 255)
            mpx[x, y] = (em_r, em_g, em_b, 255)

    img.save(os.path.join(OUT_DIR, "altar_amphitheater_top.png"))
    mask.save(os.path.join(OUT_DIR, "altar_magma_mask.png"))


def build_altar_step_riser():
    w, h = 256, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()

    c_dark = (22, 18, 22)
    c_base = (48, 40, 44)
    c_hi = (78, 66, 70)
    c_bronze_d = (92, 60, 32)
    c_bronze_h = (196, 144, 74)
    c_lava = (248, 128, 30)

    for y in range(h):
        ny = y / float(h - 1)
        for x in range(w):
            n = fbm(x / 16.0, y / 16.0, octaves=3, px=16, py=4, seed=41)
            col = lerp_rgb(c_base, c_hi, n * 0.75)

            # Top & bottom cast-bronze molding bands
            if y < 6:
                bt = 1.0 - abs(y - 2.5) / 3.5
                col = lerp_rgb(c_bronze_d, c_bronze_h, bt)
            elif y == 6 or y == h - 7:
                col = c_dark
            elif y > h - 7:
                bt = 1.0 - abs((h - 1 - y) - 2.5) / 3.5
                col = lerp_rgb(c_bronze_d, c_bronze_h, bt * 0.85)
            else:
                # Stone block masonry verticals (8 blocks across wrap)
                bx = x % 32
                if bx == 0 or bx == 31:
                    col = c_dark
                elif bx == 1:
                    col = lerp_rgb(col, c_hi, 0.5)

                # Carved ancient spiral/fret petroglyph band along middle of step riser
                if 18 <= y <= 45:
                    gx = (x % 32)
                    gy = y - 18  # 0..27
                    # Greek-key / Meso-prehistoric interlocking scroll carving
                    carved = False
                    if gy in (2, 3, 24, 25) and 4 <= gx <= 27:
                        carved = True
                    if gx in (4, 5) and 2 <= gy <= 25:
                        carved = True
                    if gx in (26, 27) and 2 <= gy <= 18:
                        carved = True
                    if gy in (17, 18) and 11 <= gx <= 27:
                        carved = True
                    if gx in (11, 12) and 9 <= gy <= 18:
                        carved = True
                    if gy in (9, 10) and 11 <= gx <= 20:
                        carved = True
                    if carved:
                        col = lerp_rgb(c_dark, c_bronze_d, 0.55)
                        if gy in (2, 9, 17, 24):
                            col = lerp_rgb(col, c_bronze_h, 0.35)

                # Subtle ember-warm volcanic fissures near bottom edge
                fiss = smooth_noise(x / 12.0, y / 10.0, 21, 6, seed=99)
                if fiss > 0.78 and y > 36:
                    col = lerp_rgb(col, c_lava, (fiss - 0.78) / 0.22 * 0.65)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(OUT_DIR, "altar_step_riser.png"))


def build_pillar_fluted_and_fissure_mask():
    w, h = 256, 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    mask = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    mpx = mask.load()

    c_dark = (20, 17, 21)
    c_shadow = (36, 31, 37)
    c_mid = (62, 54, 60)
    c_hi = (92, 80, 84)
    c_bronze_d = (86, 56, 28)
    c_bronze_m = (146, 100, 50)
    c_bronze_h = (212, 158, 86)
    c_lava_d = (206, 56, 16)
    c_lava_h = (255, 206, 92)

    num_flutes = 12

    for y in range(h):
        ny = y / float(h - 1)
        for x in range(w):
            nx = x / float(w)
            # Smooth concave fluted shading across 12 cylindrical flutes
            f_phase = (nx * num_flutes) % 1.0
            # Concave flute lighting: sharp bright arris ridge at 0.0/1.0, shaded hollow in middle
            flute_ridge = abs(f_phase - 0.5) * 2.0  # 0 at center of groove, 1 at ridge
            flute_shade = math.pow(flute_ridge, 1.55)
            # Slight directional specular asymmetry for crisp 3D depth
            asym = math.sin(f_phase * math.tau) * 0.14
            n = fbm(nx * 12.0, ny * 12.0, octaves=3, px=12, py=12, seed=53)
            t = clamp(0.18 + flute_shade * 0.68 + asym + (n - 0.5) * 0.16, 0.0, 1.0)
            col = lerp_rgb(c_shadow, c_hi, t)
            if flute_ridge > 0.92:
                col = lerp_rgb(col, c_dark, 0.45)

            em = 0

            # Ornate cast-bronze & prehistoric spiral petroglyph collar bands near top & bottom!
            in_band = (14 <= y <= 46) or (210 <= y <= 242)
            if in_band:
                by = (y - 14) if y < 128 else (y - 210)  # 0..32
                if by <= 4 or by >= 28:
                    bt = 1.0 - abs((by if by <= 4 else (32 - by)) - 2.0) / 2.5
                    col = lerp_rgb(c_bronze_d, c_bronze_h, bt)
                elif by in (5, 27):
                    col = c_dark
                else:
                    # Carved prehistoric spiral petroglyph band (repeating 8 spirals around circumference)
                    col = lerp_rgb(c_dark, c_mid, 0.45 + 0.25 * n)
                    sx = ((x % 32) - 15.5) / 11.0
                    sy = (by - 16.0) / 9.5
                    sr = math.hypot(sx, sy)
                    sang = math.atan2(sy, sx)
                    if sang < 0:
                        sang += math.tau
                    # Crisp hollow prehistoric ammonite spiral glyph line
                    d_sp = 99.0
                    for k in range(3):
                        theta_s = sang + k * math.tau
                        u_s = theta_s / (1.85 * math.tau)
                        if 0.08 <= u_s <= 1.0:
                            r_target = 0.14 + 0.72 * u_s
                            d_sp = min(d_sp, abs(sr - r_target))
                    if d_sp < 0.065 and sr < 0.90:
                        col = lerp_rgb(c_bronze_m, c_bronze_h, 0.78)
                        em = 110  # Subtle warm amber glint in carved spiral grooves!
                    elif d_sp < 0.115 and sr < 0.92:
                        col = c_dark
            else:
                # Jagged vertical molten magma fissures running organically up the fluted basalt!
                # 4 winding volcanic veins around the column
                for vi in range(4):
                    base_x = (vi + 0.35) / 4.0
                    # Winding horizontal offset along height using periodic smooth noise
                    wiggle = (fbm(vi * 3.7, ny * 5.0, octaves=3, seed=120 + vi) - 0.5) * 0.11
                    wiggle += math.sin(ny * math.tau * 2.0 + vi * 1.9) * 0.025
                    cx_f = (base_x + wiggle) % 1.0
                    dx_wrap = min(abs(nx - cx_f), 1.0 - abs(nx - cx_f))
                    # Fade fissure slightly right at extreme ends
                    v_env = clamp(math.sin(ny * math.pi) * 1.35, 0.0, 1.0)
                    f_w = (0.0055 + 0.0035 * smooth_noise(vi * 7.0, ny * 14.0, seed=210)) * v_env
                    if dx_wrap < f_w:
                        ht = 1.0 - dx_wrap / max(1e-5, f_w)
                        col = lerp_rgb(c_lava_d, c_lava_h, ht)
                        em = max(em, int(clamp(160.0 + 95.0 * ht, 0, 255)))
                    elif dx_wrap < f_w * 2.3 and v_env > 0.15:
                        edge_t = 1.0 - (dx_wrap - f_w) / (f_w * 1.3)
                        col = lerp_rgb(col, c_dark, 0.7 * edge_t)
                        col = lerp_rgb(col, (140, 56, 18), 0.45 * edge_t)
                        em = max(em, int(55.0 * edge_t))

            px[x, y] = (col[0], col[1], col[2], 255)
            mpx[x, y] = (em, int(em * 0.55), 0, 255)

    img.save(os.path.join(OUT_DIR, "pillar_fluted_petroglyph.png"))
    mask.save(os.path.join(OUT_DIR, "pillar_fissure_mask.png"))


def build_brazier_bronze_ornate():
    w, h = 128, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()

    c_patina = (42, 30, 24)
    c_bronze_d = (84, 54, 28)
    c_bronze_m = (144, 98, 48)
    c_bronze_h = (218, 166, 92)
    c_ember = (255, 136, 36)

    for y in range(h):
        ny = y / float(h - 1)
        for x in range(w):
            n = fbm(x / 10.0, y / 10.0, octaves=3, px=12, py=6, seed=77)
            # Curvature highlight along upper rim of bowl
            shade = clamp(0.25 + (1.0 - ny) * 0.55 + (n - 0.5) * 0.20, 0.0, 1.0)
            col = lerp_rgb(c_patina, c_bronze_m, shade)

            # Heavy lip rim at top (y: 0..10)
            if y < 10:
                rt = 1.0 - abs(y - 4.0) / 5.5
                col = lerp_rgb(c_bronze_d, c_bronze_h, rt)
                if y == 9:
                    col = c_patina
            elif 14 <= y <= 38:
                # Embossed bronze rivets + glowing volcanic air-slit vents!
                cx_cell = x % 16
                if cx_cell in (7, 8) and 18 <= y <= 32:
                    # Glowing ember slit inside bronze bowl
                    vt = 1.0 - abs(y - 25.0) / 8.0
                    col = lerp_rgb((150, 42, 12), c_ember, vt)
                elif cx_cell in (6, 9) and 17 <= y <= 33:
                    col = c_patina
                elif cx_cell in (2, 3, 13, 14) and y in (24, 25):
                    col = c_bronze_h  # Brass rivet stud
            elif y >= 50:
                # Base dark basalt collar
                col = lerp_rgb(c_patina, c_bronze_d, 0.35)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(OUT_DIR, "brazier_bronze_ornate.png"))


def build_lava_cascade_flow():
    w, h = 128, 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()

    c_crust = (86, 22, 12)
    c_red = (204, 48, 14)
    c_orange = (248, 128, 26)
    c_gold = (255, 208, 76)
    c_white = (255, 248, 198)

    for y in range(h):
        ny = y / float(h)
        for x in range(w):
            nx = x / float(w)
            # Vertical streaming lava ribbons (periodic in Y for seamless scrolling!)
            stream = fbm(nx * 6.0, ny * 4.0, octaves=4, px=6, py=4, seed=303)
            streak = fbm(nx * 14.0, ny * 3.0, octaves=3, px=14, py=3, seed=317)
            # Hotter near center of waterfall chute, darker cooled crust near edges
            center_heat = 1.0 - math.pow(abs(nx - 0.5) * 2.0, 2.2)
            heat = clamp(stream * 0.55 + streak * 0.35 + center_heat * 0.32 - 0.14, 0.0, 1.0)

            if heat > 0.78:
                col = lerp_rgb(c_gold, c_white, (heat - 0.78) / 0.22)
            elif heat > 0.52:
                col = lerp_rgb(c_orange, c_gold, (heat - 0.52) / 0.26)
            elif heat > 0.26:
                col = lerp_rgb(c_red, c_orange, (heat - 0.26) / 0.26)
            else:
                col = lerp_rgb(c_crust, c_red, heat / 0.26)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(OUT_DIR, "lava_cascade_flow.png"))


def build_magma_lake_seamless():
    sz = 256
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 255))
    px = img.load()

    c_crust_dark = (38, 18, 18)
    c_crust_warm = (92, 28, 16)
    c_red = (198, 46, 14)
    c_orange = (246, 122, 24)
    c_gold = (255, 206, 74)
    c_hot = (255, 246, 186)

    for y in range(sz):
        ny = y / float(sz)
        for x in range(sz):
            nx = x / float(sz)
            # Domain-warped seamless magma currents
            wx = fbm(nx * 4.0, ny * 4.0, octaves=3, px=4, py=4, seed=401)
            wy = fbm(nx * 4.0 + 2.3, ny * 4.0 + 1.7, octaves=3, px=4, py=4, seed=409)
            v = fbm((nx + wx * 0.22) * 5.0, (ny + wy * 0.22) * 5.0, octaves=4, px=5, py=5, seed=419)
            # Ridged lava rivers between darker floating crust plates
            river = 1.0 - abs(v * 2.0 - 1.0)
            heat = clamp(math.pow(river, 1.35) * 0.85 + v * 0.25, 0.0, 1.0)

            if heat > 0.82:
                col = lerp_rgb(c_gold, c_hot, (heat - 0.82) / 0.18)
            elif heat > 0.58:
                col = lerp_rgb(c_orange, c_gold, (heat - 0.58) / 0.24)
            elif heat > 0.36:
                col = lerp_rgb(c_red, c_orange, (heat - 0.36) / 0.22)
            elif heat > 0.20:
                col = lerp_rgb(c_crust_warm, c_red, (heat - 0.20) / 0.16)
            else:
                col = lerp_rgb(c_crust_dark, c_crust_warm, heat / 0.20)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(OUT_DIR, "magma_lake_seamless.png"))


def build_cavern_wall_basalt():
    sz = 256
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 255))
    px = img.load()

    c_deep = (18, 12, 15)
    c_rock = (38, 24, 26)
    c_ridge = (62, 38, 36)
    c_glow = (224, 72, 20)
    c_amber = (255, 166, 48)

    for y in range(sz):
        ny = y / float(sz)
        for x in range(sz):
            nx = x / float(sz)
            # Columnar volcanic basalt rock strata (subtle vertical cliffs)
            strata = fbm(nx * 8.0, ny * 3.0, octaves=4, px=8, py=3, seed=501)
            col = lerp_rgb(c_deep, c_ridge, strata * 0.85)

            # Fine glowing vertical magma fissures (NOT blocky giant red blobs!)
            vein_n = fbm(nx * 6.0, ny * 2.0, octaves=3, px=6, py=2, seed=521)
            ridge_d = abs(vein_n - 0.52)
            # Stronger lava bounce near bottom of cavern walls (ny > 0.65)
            bottom_warm = clamp((ny - 0.55) / 0.45, 0.0, 1.0)
            col = lerp_rgb(col, (112, 36, 18), bottom_warm * 0.48)

            if ridge_d < 0.012:
                ht = 1.0 - ridge_d / 0.012
                col = lerp_rgb(c_glow, c_amber, ht * 0.75)
            elif ridge_d < 0.026:
                ht = 1.0 - (ridge_d - 0.012) / 0.014
                col = lerp_rgb(col, (124, 34, 14), ht * 0.65)

            px[x, y] = (col[0], col[1], col[2], 255)

    img.save(os.path.join(OUT_DIR, "cavern_wall_basalt.png"))


def build_vfx_pixel_textures():
    # 1. 4-frame 32x32 pixel-art billboard flame sheet (128x32)
    fw, fh = 32, 32
    sheet = Image.new("RGBA", (fw * 4, fh), (0, 0, 0, 0))
    spx = sheet.load()
    for frame in range(4):
        phase = frame * math.tau / 4.0
        for y in range(fh):
            ny = y / float(fh - 1)  # 0 top .. 1 bottom
            for x in range(fw):
                nx = (x - (fw - 1) * 0.5) / (fw * 0.46)
                # Animated flickering flame sway
                sway = math.sin(ny * 4.5 - phase) * 0.18 * (1.0 - ny)
                # Teardrop flame silhouette width
                width = math.pow(max(0.0, ny), 0.55) * math.pow(max(0.0, 1.0 - ny), 0.30) * 1.48
                # Secondary licking tongue
                lick = 0.16 * math.sin(ny * 8.0 + phase * 1.5 + nx * 2.0) * (1.0 - ny)
                dx = abs(nx - sway)
                d = dx / max(0.02, width + lick)
                # Cut out very bottom edge nicely
                bot_fade = clamp((1.0 - ny) * 6.0, 0.0, 1.0)
                top_fade = clamp(ny * 4.0, 0.0, 1.0)
                if d < 1.0 and bot_fade > 0.05 and top_fade > 0.05:
                    core = clamp((1.0 - d) * (0.45 + 0.55 * ny), 0.0, 1.0)
                    if core > 0.68:
                        rgb = (255, 250, 210)
                    elif core > 0.45:
                        rgb = (255, 206, 72)
                    elif core > 0.24:
                        rgb = (248, 114, 24)
                    else:
                        rgb = (196, 42, 14)
                    alpha = int(clamp(255.0 * clamp((1.0 - d) * 2.2, 0.0, 1.0) * bot_fade * top_fade, 0, 255))
                    spx[frame * fw + x, y] = (rgb[0], rgb[1], rgb[2], alpha)
    sheet.save(os.path.join(OUT_DIR, "vfx_pixel_flame_sheet.png"))

    # 2. 32x32 soft pixel-art steam/smoke puff
    smoke = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    smpx = smoke.load()
    blobs = [(16, 17, 10.5), (11, 15, 7.5), (21, 15, 7.5), (16, 11, 8.0)]
    for y in range(32):
        for x in range(32):
            best = 0.0
            for bx, by, br in blobs:
                d = math.hypot(x - bx, y - by) / br
                if d < 1.0:
                    best = max(best, 1.0 - d * d)
            if best > 0.08:
                tone = int(lerp(135, 225, best))
                # Warm volcanic ash/steam tint
                a = int(clamp(best * 175.0, 0, 190))
                smpx[x, y] = (tone, int(tone * 0.92), int(tone * 0.86), a)
    smoke.save(os.path.join(OUT_DIR, "vfx_pixel_smoke_puff.png"))

    # 3. 16x16 crisp glowing pixel ember spark
    ember = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    epx = ember.load()
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 7.5) / 6.8
            if d < 1.0:
                t = 1.0 - d
                if t > 0.65:
                    col = (255, 250, 215, 255)
                elif t > 0.35:
                    col = (255, 192, 62, 235)
                else:
                    col = (242, 92, 22, int(210 * (t / 0.35)))
                epx[x, y] = col
    ember.save(os.path.join(OUT_DIR, "vfx_pixel_ember.png"))


if __name__ == "__main__":
    build_altar_amphitheater_and_mask()
    build_altar_step_riser()
    build_pillar_fluted_and_fissure_mask()
    build_brazier_bronze_ornate()
    build_lava_cascade_flow()
    build_magma_lake_seamless()
    build_cavern_wall_basalt()
    build_vfx_pixel_textures()
    print("[SHRINE ART] Generated all 12 crisp 16-bit volcanic shrine textures in:", OUT_DIR)
