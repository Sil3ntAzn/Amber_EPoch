"""Generates smooth, seamless Pokémon Platinum/BDSP-style prehistoric rock strata
and high-contrast sculpted multi-tone pixel-art fossils for Paleo-Excavation."""

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\excavation")
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, v))


def lerp_rgb(a, b, t: float):
    t = clamp(t)
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )


def hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def periodic_value_noise(x: int, y: int, period: int, cell: int, seed: int) -> float:
    gx = (x % period) / float(cell)
    gy = (y % period) / float(cell)
    x0 = int(math.floor(gx))
    y0 = int(math.floor(gy))
    fx = gx - x0
    fy = gy - y0
    # smoothstep
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    cells = max(1, period // cell)
    x1 = (x0 + 1) % cells
    y1 = (y0 + 1) % cells
    v00 = hash2(x0 % cells, y0 % cells, seed)
    v10 = hash2(x1, y0 % cells, seed)
    v01 = hash2(x0 % cells, y1, seed)
    v11 = hash2(x1, y1, seed)
    top = v00 + (v10 - v00) * sx
    bot = v01 + (v11 - v01) * sx
    return top + (bot - top) * sy


def add_outline(img: Image.Image, col=(20, 14, 12, 255), thickness: int = 2) -> Image.Image:
    w, h = img.size
    px = img.load()
    out = img.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 20:
                continue
            near = False
            for dy in range(-thickness, thickness + 1):
                for dx in range(-thickness, thickness + 1):
                    if dx * dx + dy * dy > thickness * thickness + 1:
                        continue
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 20:
                        near = True
                        break
                if near:
                    break
            if near:
                opx[x, y] = col
    return out


def build_strata_tiles():
    """5 clean, multi-tone 64x64 (4x4 tileable at 16px/cell) geological strata sheets using
    cohesive color clusters and ZERO random per-pixel static/grain or inner box borders."""
    size = 64

    def paint_cluster(px_buf, cx: int, cy: int, pts: list[tuple[int, int, tuple[int, int, int]]]) -> None:
        for dx, dy, col in pts:
            px_buf[(cx + dx) % size, (cy + dy) % size] = (*col, 255)

    # 0: Recessed dark charcoal-slate bedrock slab (calm backdrop so unearthed fossils POP!)
    img0 = Image.new("RGBA", (size, size))
    p0 = img0.load()
    pal0 = [(23, 22, 30), (29, 28, 37), (36, 35, 45)]
    for y in range(size):
        for x in range(size):
            n1 = periodic_value_noise(x, y, size, 16, 101)
            n2 = periodic_value_noise(x, y, size, 8, 109)
            wave = 0.5 + 0.5 * math.sin((y * math.tau / 16.0) + n1 * 1.8)
            t = clamp(n1 * 0.55 + n2 * 0.25 + wave * 0.20)
            idx = 0 if t < 0.36 else (1 if t < 0.72 else 2)
            c = pal0[idx]
            if abs(math.sin((y * math.tau / 32.0) + n1 * 2.1)) > 0.965:
                c = (17, 16, 22)
            p0[x, y] = (*c, 255)
    img0.save(OUT_DIR / "strata_0_slab.png")

    # 1: Smooth warm sandstone (Layer 1 Silt — cohesive layered color bands, zero sand static!)
    img1 = Image.new("RGBA", (size, size))
    p1 = img1.load()
    pal1 = [(176, 132, 78), (202, 158, 98), (224, 184, 122), (240, 208, 150)]
    for y in range(size):
        for x in range(size):
            n1 = periodic_value_noise(x, y, size, 16, 211)
            n2 = periodic_value_noise(x, y, size, 8, 223)
            wave = 0.5 + 0.5 * math.sin((y * math.tau / 21.33) + n1 * 2.6 + math.cos(x * math.tau / 32.0) * 0.45)
            t = clamp(n1 * 0.42 + n2 * 0.22 + wave * 0.36)
            idx = 0 if t < 0.24 else (1 if t < 0.54 else (2 if t < 0.80 else 3))
            p1[x, y] = (*pal1[idx], 255)
    # Tasteful clustered sandstone pebbles (2x2 / 3x2 sculpted grains, zero single-pixel static)
    for cx, cy in [(7, 6), (26, 13), (47, 9), (14, 29), (38, 25), (55, 34), (9, 49), (30, 46), (50, 56)]:
        paint_cluster(p1, cx, cy, [
            (0, 0, (248, 224, 174)), (1, 0, (238, 206, 148)),
            (0, 1, (192, 148, 92)), (1, 1, (158, 116, 68)),
        ])
    img1.save(OUT_DIR / "strata_1_silt.png")

    # 2: Cohesive terracotta clay / amber shale (Layer 2 — smooth organic strata + clustered clay facets)
    img2 = Image.new("RGBA", (size, size))
    p2 = img2.load()
    pal2 = [(114, 62, 32), (144, 82, 42), (174, 104, 54), (198, 128, 70)]
    for y in range(size):
        for x in range(size):
            n1 = periodic_value_noise(x, y, size, 16, 307)
            n2 = periodic_value_noise(x, y, size, 8, 313)
            band = 0.5 + 0.5 * math.sin((y * math.tau / 16.0) + n1 * 2.8 + math.sin(x * math.tau / 32.0) * 0.5)
            t = clamp(n1 * 0.38 + n2 * 0.22 + band * 0.40)
            idx = 0 if t < 0.23 else (1 if t < 0.54 else (2 if t < 0.82 else 3))
            p2[x, y] = (*pal2[idx], 255)
    # Clean horizontal clay bedding seams + 4 sculpted warm amber inclusions
    for cx, cy in [(6, 11), (34, 7), (19, 27), (49, 23), (11, 43), (40, 47), (25, 58)]:
        paint_cluster(p2, cx, cy, [
            (0, 0, (92, 48, 24)), (1, 0, (92, 48, 24)), (2, 0, (92, 48, 24)), (3, 1, (92, 48, 24)),
            (0, -1, (186, 116, 62)), (1, -1, (186, 116, 62)),
        ])
    for cx, cy in [(14, 15), (46, 12), (29, 36), (54, 49)]:
        paint_cluster(p2, cx, cy, [
            (0, 0, (250, 198, 92)), (1, 0, (226, 146, 44)),
            (0, 1, (196, 114, 34)), (1, 1, (108, 56, 26)),
        ])
    img2.save(OUT_DIR / "strata_2_shale.png")

    # 3: Clean chiseled volcanic slate / basalt (Layer 3 — cohesive slate blocks & smooth ridges)
    img3 = Image.new("RGBA", (size, size))
    p3 = img3.load()
    pal3 = [(46, 50, 62), (62, 68, 82), (80, 88, 106), (102, 110, 130)]
    for y in range(size):
        for x in range(size):
            n1 = periodic_value_noise(x, y, size, 16, 409)
            n2 = periodic_value_noise(x, y, size, 8, 419)
            ridge = 0.5 + 0.5 * math.sin(((x * 0.45 + y) * math.tau / 21.33) + n1 * 2.5)
            t = clamp(n1 * 0.46 + n2 * 0.22 + ridge * 0.32)
            idx = 0 if t < 0.26 else (1 if t < 0.56 else (2 if t < 0.82 else 3))
            p3[x, y] = (*pal3[idx], 255)
    # Subtle stepped slate cleave ledges (cohesive multi-pixel lines, zero white snow static!)
    for cx, cy in [(8, 8), (38, 14), (20, 31), (50, 28), (12, 49), (42, 53)]:
        paint_cluster(p3, cx, cy, [
            (0, 0, (116, 126, 148)), (1, 0, (116, 126, 148)), (2, 0, (96, 104, 124)),
            (0, 1, (34, 38, 48)), (1, 1, (34, 38, 48)), (2, 1, (34, 38, 48)), (3, 1, (34, 38, 48)),
        ])
    img3.save(OUT_DIR / "strata_3_basalt.png")

    # 4: Deep speckled indestructible obsidian / iron-vein rock (Layer 4 — sculpted facets & iron crystal veins)
    img4 = Image.new("RGBA", (size, size))
    p4 = img4.load()
    pal4 = [(18, 22, 32), (28, 34, 48), (42, 50, 68), (58, 68, 90)]
    for y in range(size):
        for x in range(size):
            n1 = periodic_value_noise(x, y, size, 16, 503)
            n2 = periodic_value_noise(x, y, size, 8, 509)
            t = clamp(n1 * 0.62 + n2 * 0.38)
            idx = 0 if t < 0.30 else (1 if t < 0.62 else (2 if t < 0.86 else 3))
            c = pal4[idx]
            vein = abs(math.sin(((x + y * 0.85) * math.tau / 21.33) + n1 * 2.4))
            if vein < 0.085:
                c = (132, 152, 184)
            elif vein < 0.145:
                c = (78, 92, 118)
            p4[x, y] = (*c, 255)
    # Clean clustered iron-crystal glints (2px sculpted specks, zero static noise)
    for cx, cy in [(6, 5), (23, 11), (42, 8), (57, 19), (12, 27), (31, 30), (49, 38), (8, 51), (27, 55), (46, 58)]:
        paint_cluster(p4, cx, cy, [
            (0, 0, (226, 238, 255)), (1, 0, (152, 174, 206)),
            (0, 1, (124, 144, 176)),
        ])
    img4.save(OUT_DIR / "strata_4_obsidian.png")


def build_collapse_rubble_and_dust():
    """3 multi-tone shaded 24x24 pixel-art collapse boulders + 16x16 mineral dust puff sprite
    replacing flat untextured polygons on the Wall Collapsed overlay!"""
    boulder_specs = [
        # (filename, palette [deep, shadow, mid, lit, spec], outline, angular_poly_pts)
        (
            "rubble_boulder_0.png",
            [(28, 31, 40), (46, 51, 64), (72, 79, 96), (104, 113, 134), (140, 150, 174)],
            (14, 15, 20, 255),
            [(5, 3), (15, 2), (21, 7), (20, 16), (14, 21), (5, 19), (2, 11)],
        ),
        (
            "rubble_boulder_1.png",
            [(72, 38, 20), (108, 58, 30), (148, 86, 44), (186, 118, 64), (222, 160, 96)],
            (26, 14, 10, 255),
            [(3, 6), (11, 2), (19, 5), (21, 13), (16, 20), (7, 21), (2, 14)],
        ),
        (
            "rubble_boulder_2.png",
            [(102, 74, 42), (142, 106, 60), (184, 144, 86), (218, 180, 120), (244, 216, 160)],
            (30, 20, 12, 255),
            [(6, 2), (17, 4), (21, 11), (18, 19), (10, 21), (3, 16), (2, 8)],
        ),
    ]
    for bi, (fname, pal, out_col, poly_pts) in enumerate(boulder_specs):
        sz = 24
        mask_img = Image.new("L", (sz, sz), 0)
        ImageDraw.Draw(mask_img).polygon(poly_pts, fill=255)
        mpx = mask_img.load()
        img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
        px = img.load()
        cx, cy = 11.5, 11.5
        for y in range(1, sz - 1):
            for x in range(1, sz - 1):
                if mpx[x, y] == 0:
                    continue
                nx = (x - cx) / 9.5
                ny = (y - cy) / 9.5
                # Planar faceted rock planes (top-left lit facet, mid face, deep right-bottom plane)
                top_facet = (nx * 0.45 + ny * 0.95) < (-0.18 + (bi - 1) * 0.08)
                right_shadow = (nx * 0.85 + ny * 0.55) > 0.46
                bot_shadow = ny > 0.52
                ridge_hi = abs((nx * 0.45 + ny * 0.95) - (-0.18 + (bi - 1) * 0.08)) < 0.14 and nx < 0.45
                crack = abs(nx * 0.65 - ny * 0.85 + (0.12 if bi != 1 else -0.10)) < 0.10 and abs(nx) < 0.55 and abs(ny) < 0.55
                if crack:
                    c = pal[0]
                elif ridge_hi:
                    c = pal[4]
                elif top_facet:
                    c = pal[3] if nx < 0.15 else pal[2]
                elif right_shadow or bot_shadow:
                    c = pal[0] if (nx + ny > 0.85) else pal[1]
                else:
                    c = pal[2] if (nx + ny < 0.15) else pal[1]
                px[x, y] = (*c, 255)
        img = add_outline(img, out_col, thickness=1)
        img.save(OUT_DIR / fname)

    # Soft multi-tone 16x16 mineral dust puff sprite
    d_img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    dpx = d_img.load()
    puff_circles = [(7.5, 8.2, 4.8), (4.8, 9.2, 3.2), (10.8, 9.0, 3.4), (7.6, 5.6, 3.3)]
    for y in range(16):
        for x in range(16):
            best = 9.0
            for px0, py0, pr in puff_circles:
                nd = math.hypot(x - px0, y - py0) / pr
                if nd < best:
                    best = nd
            if best <= 1.0:
                if best > 0.84:
                    col = (126, 112, 94, 128)
                elif y < 7 and x < 9:
                    col = (228, 212, 184, 210)
                elif y < 10:
                    col = (192, 174, 146, 195)
                else:
                    col = (146, 130, 108, 175)
                dpx[x, y] = col
    d_img.save(OUT_DIR / "rubble_dust_puff.png")


def build_raptor_claw():
    """Sculpted 64x96 ivory-bone Raptor Claw (2x3 cell L-mask) with carved blood-groove ridge."""
    w, h = 64, 96
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    # Curve running from top-left hooked tip down to knuckle and curving right into foot socket
    pts = []
    steps = 260
    for i in range(steps + 1):
        t = i / float(steps)
        if t < 0.58:
            u = t / 0.58
            cx = 20.0 - math.sin(u * math.pi) * 6.5 + u * 2.5
            cy = 10.0 + u * 54.0
            rad = 2.6 + (u ** 0.78) * 10.2
        else:
            u = (t - 0.58) / 0.42
            cx = 22.5 + u * 30.0
            cy = 64.0 + math.sin(u * math.pi * 0.65) * 15.5
            rad = 12.8 - u * 3.2 + math.sin(u * math.pi) * 1.4
        pts.append((cx, cy, rad, t))

    # Paint bone mass with directional ivory shading + dark carved blood-groove along spine
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            best_d = 999.0
            best_rad = 1.0
            best_t = 0.0
            best_dx = 0.0
            best_dy = 0.0
            for cx, cy, rad, t in pts:
                dx = x - cx
                dy = y - cy
                d = math.hypot(dx, dy)
                norm_d = d / max(0.5, rad)
                if norm_d < best_d:
                    best_d = norm_d
                    best_rad = rad
                    best_t = t
                    best_dx = dx / max(0.5, rad)
                    best_dy = dy / max(0.5, rad)
            if best_d <= 1.0:
                # Subtle bone-ridge striations along claw length
                ridge = math.sin(best_t * 36.0) * 0.06
                light = clamp(0.62 - best_dx * 0.42 - best_dy * 0.28 + ridge)
                # Carved dark blood-groove along inner-upper spine of the talon
                groove = abs(best_dx + 0.14) < 0.14 and best_t > 0.14 and best_t < 0.72
                # Knuckle joint ridge near t ~ 0.62..0.92
                knuckle_notch = best_t > 0.66 and abs(math.sin((best_t - 0.66) * 26.0)) > 0.90 and best_d > 0.35
                if groove:
                    c = lerp_rgb((118, 86, 52), (166, 130, 86), light)
                elif knuckle_notch:
                    c = (138, 102, 62)
                elif light > 0.78:
                    c = (254, 246, 222)  # crisp warm ivory highlight
                elif light > 0.56:
                    c = (236, 212, 166)  # sculpted bone midtone
                elif light > 0.36:
                    c = (192, 154, 104)  # warm bone shadow
                else:
                    c = (136, 98, 58)    # deep underside crevice
                px[x, y] = (*c, 255)

    img = add_outline(img, (24, 16, 14, 255), thickness=2)
    img.save(OUT_DIR / "item_raptor_claw.png")


def build_amber_core():
    """Glowing translucent faceted 64x64 Amber Core / Mosquito with crisp crystal highlights."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w * 0.5, h * 0.5

    # Hexagonal/faceted organic resin teardrop silhouette
    for y in range(4, h - 4):
        for x in range(4, w - 4):
            dx = (x - cx) / 23.0
            dy = (y - cy) / 25.0
            # Taper slightly at top for organic amber teardrop gem
            taper = 1.0 + dy * 0.14
            ang = math.atan2(dy, dx)
            facet_r = 0.94 + 0.06 * math.cos(ang * 6.0 + 0.5)
            d = math.hypot(dx / taper, dy) / facet_r
            if d <= 1.0:
                # Faceted refraction zones
                plane = (dx * 0.65 + dy * 0.75)
                if d > 0.88:
                    c = (146, 56, 10)   # deep honey-garnet edge
                elif d > 0.74:
                    c = (212, 102, 16)  # rich burnt-amber bevel
                elif plane < -0.35 and d < 0.74:
                    c = (255, 244, 182)  # bright specular crystal facet
                elif d < 0.42:
                    c = (255, 214, 84)   # radiant golden core glow
                else:
                    c = (244, 154, 28)   # translucent warm amber body
                # Crisp diagonal specular glint streak
                if abs((x - y) + 6) <= 1 and d < 0.62 and x < cx + 2:
                    c = (255, 252, 224)
                px[x, y] = (*c, 255)

    # Preserved prehistoric mosquito silhouette suspended cleanly in the glowing core
    d_draw = ImageDraw.Draw(img)
    bug = (56, 22, 8, 235)
    wing = (128, 62, 14, 190)
    d_draw.line([(30, 26), (34, 34), (36, 40)], fill=bug, width=2)  # body & abdomen
    d_draw.ellipse([27, 23, 32, 28], fill=bug)                       # head/thorax
    d_draw.line([(28, 24), (22, 21)], fill=bug, width=1)             # proboscis
    d_draw.polygon([(31, 27), (43, 22), (41, 28)], fill=wing)        # right wing
    d_draw.polygon([(29, 28), (19, 32), (24, 35)], fill=wing)        # left wing
    for lx, ly in [(24, 30), (25, 36), (39, 31), (40, 38)]:
        d_draw.line([(32, 30), (lx, ly)], fill=bug, width=1)

    img = add_outline(img, (32, 14, 8, 255), thickness=2)
    img.save(OUT_DIR / "item_amber_mosquito.png")


def build_volcanic_core():
    """64x64 Dark Obsidian Geode split open to reveal a blazing molten orange-gold crystal core."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w * 0.5, h * 0.5
    for y in range(4, h - 4):
        for x in range(4, w - 4):
            dx = (x - cx) / 24.0
            dy = (y - cy) / 24.0
            ang = math.atan2(dy, dx)
            r = math.hypot(dx, dy) / (0.92 + 0.08 * math.sin(ang * 5.0 + 0.4))
            if r <= 1.0:
                fissure = abs(math.sin(ang * 3.0 + r * 2.2)) < 0.16 and r < 0.88
                if r < 0.28:
                    c = (255, 246, 166)  # white-hot core
                elif r < 0.46 or fissure:
                    c = (255, 134, 32)   # glowing magma veins
                elif r < 0.54:
                    c = (196, 56, 22)    # crimson heat rim
                else:
                    lit = dx * 0.5 + dy * 0.6
                    c = (94, 86, 102) if lit < -0.2 else ((62, 56, 70) if lit < 0.25 else (38, 34, 46))
                px[x, y] = (*c, 255)
    img = add_outline(img, (18, 12, 18, 255), thickness=2)
    img.save(OUT_DIR / "item_volcanic_core.png")


def build_ammonite_coil():
    """96x96 Sculpted Ivory & Golden-Ochre Spiral Ammonite Fossil with crisp ribbed chambers."""
    w, h = 96, 96
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w * 0.5, h * 0.5
    max_r = 41.0
    for y in range(4, h - 4):
        for x in range(4, w - 4):
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            if r <= max_r:
                ang = math.atan2(dy, dx)
                rib = math.sin(ang * 16.0 + r * 0.26)
                light = clamp(0.55 - (dx / max_r) * 0.28 - (dy / max_r) * 0.28 + rib * 0.24)
                if r > max_r - 3.5:
                    c = (132, 86, 44)
                elif light > 0.72:
                    c = (252, 238, 196)
                elif light > 0.48:
                    c = (224, 184, 118)
                elif light > 0.28:
                    c = (176, 128, 72)
                else:
                    c = (122, 80, 42)
                px[x, y] = (*c, 255)
    # Crisp dark carved logarithmic spiral groove
    draw = ImageDraw.Draw(img)
    prev = None
    for i in range(420):
        t = i / 420.0
        th = t * 3.15 * math.pi + 0.35
        sr = 3.0 + (max_r - 4.0) * (t ** 1.05)
        pt = (cx + math.cos(th) * sr, cy + math.sin(th) * sr)
        if prev is not None:
            draw.line([prev, pt], fill=(78, 44, 22, 255), width=2)
        prev = pt
    img = add_outline(img, (24, 14, 10, 255), thickness=2)
    img.save(OUT_DIR / "item_ammonite_coil.png")


def build_tyrant_skull():
    """96x128 Sculpted Tyrannosaur Fossil Skull with carved orbital sockets & ivory teeth."""
    w, h = 96, 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(6, h - 6):
        for x in range(6, w - 6):
            fx = x / float(w)
            fy = y / float(h)
            cran = ((fx - 0.60) / 0.30) ** 2 + ((fy - 0.28) / 0.20) ** 2 <= 1.0
            snout = ((fx - 0.38) / 0.30) ** 2 + ((fy - 0.50) / 0.22) ** 2 <= 1.0
            jaw = ((fx - 0.46) / 0.28) ** 2 + ((fy - 0.80) / 0.11) ** 2 <= 1.0
            hinge = fx > 0.54 and fx < 0.78 and fy > 0.44 and fy < 0.82
            mouth = fx > 0.12 and fx < 0.58 and fy > 0.64 and fy < 0.76
            if (cran or snout or jaw or hinge) and not mouth:
                eye = ((fx - 0.64) / 0.095) ** 2 + ((fy - 0.28) / 0.085) ** 2 <= 1.0
                fen = ((fx - 0.38) / 0.085) ** 2 + ((fy - 0.46) / 0.075) ** 2 <= 1.0
                nostril = ((fx - 0.19) / 0.05) ** 2 + ((fy - 0.48) / 0.035) ** 2 <= 1.0
                if eye or fen or nostril:
                    c = (32, 22, 20)
                else:
                    light = clamp(0.95 - fx * 0.42 - fy * 0.45)
                    if light > 0.62:
                        c = (252, 242, 214)
                    elif light > 0.42:
                        c = (224, 198, 152)
                    elif light > 0.25:
                        c = (176, 144, 100)
                    else:
                        c = (126, 94, 62)
                px[x, y] = (*c, 255)
    # Ivory fangs along upper jaw
    draw = ImageDraw.Draw(img)
    for tx in [18, 27, 36, 45, 53]:
        draw.polygon([(tx, 80), (tx + 5, 80), (tx + 2, 91)], fill=(254, 248, 226, 255), outline=(42, 28, 20, 255))
    img = add_outline(img, (24, 16, 14, 255), thickness=2)
    img.save(OUT_DIR / "item_tyrant_skull.png")


def build_amber_shard():
    """32x64 Faceted Glowing Amber Crystal Prism."""
    w, h = 32, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(4, h - 4):
        if y < 18:
            hw = max(1, int((y - 4) * 0.85))
        elif y > h - 18:
            hw = max(1, int((h - 5 - y) * 0.85))
        else:
            hw = 11
        for x in range(w // 2 - hw, w // 2 + hw):
            if 2 <= x < w - 2:
                rel = (x - w // 2) / max(1.0, float(hw))
                if rel < -0.55:
                    c = (255, 246, 196)
                elif rel < 0.0:
                    c = (255, 196, 56)
                elif rel < 0.55:
                    c = (228, 128, 20)
                else:
                    c = (160, 70, 12)
                if abs(x - (w // 2 - 2)) <= 1 and 14 <= y <= h - 16:
                    c = (255, 252, 228)
                px[x, y] = (*c, 255)
    img = add_outline(img, (30, 14, 8, 255), thickness=2)
    img.save(OUT_DIR / "item_amber_shard.png")


if __name__ == "__main__":
    build_strata_tiles()
    build_collapse_rubble_and_dust()
    build_raptor_claw()
    build_amber_core()
    build_volcanic_core()
    build_ammonite_coil()
    build_tyrant_skull()
    build_amber_shard()
    print("Generated 5 seamless 64x64 strata + 3 rubble boulders + dust puff + 6 sculpted fossils in", OUT_DIR)
