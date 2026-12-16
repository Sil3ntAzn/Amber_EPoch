#!/usr/bin/env python3
"""
Builds authentic Nintendo DS Pokemon Black 2 & White 2 (Gen 5) pixel-art tiles,
slices the BW2 building sheet, and packs compact RGBA PNG atlases of the real
Amber Epoch character sprites, portraits, and Gen 5 Mesozoic creatures.
"""
import os, base64, json, math, random
from PIL import Image, ImageDraw

ROOT = "/home/antigravity/amber_epoch_godot"
ART_DIR = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/bd07a40d-6403-4301-94ef-44c166c18a42"
SCRATCH = os.path.join(ART_DIR, "scratch")
os.makedirs(SCRATCH, exist_ok=True)
os.makedirs(os.path.join(ROOT, "assets", "buildings"), exist_ok=True)
os.makedirs(os.path.join(ROOT, "assets", "atlases"), exist_ok=True)
os.makedirs(os.path.join(ROOT, "assets", "tiles"), exist_ok=True)


def remove_light_bg(img: Image.Image, thresh: int = 232) -> Image.Image:
    """Flood-fill background removal from corners for clean transparent sprites/buildings."""
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()
    # Sample corner avg color
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    bg = tuple(sum(c[i] for c in corners) // 4 for i in range(3))

    def is_bg(c):
        if c[3] < 20:
            return True
        dist = abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2])
        return dist < 52 or (c[0] > thresh and c[1] > thresh and c[2] > thresh and abs(c[0] - c[2]) < 24)

    visited = bytearray(w * h)
    stack = []
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(px[x, y]):
                stack.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg(px[x, y]):
                stack.append((x, y))

    while stack:
        x, y = stack.pop()
        idx = y * w + x
        if visited[idx]:
            continue
        visited[idx] = 1
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny * w + nx]:
                if is_bg(px[nx, ny]):
                    stack.append((nx, ny))
    return im


def fit_square_pixel(im: Image.Image, size: int, bottom_align: bool = True) -> Image.Image:
    im = im.convert("RGBA")
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    w, h = im.size
    pad = 2
    scale = min((size - pad * 2) / max(1, w), (size - pad * 2) / max(1, h))
    nw, nh = max(1, int(round(w * scale))), max(1, int(round(h * scale)))
    # Use NEAREST for small pixel sprites, BOX/LANCZOS for large generated sprites
    resample = Image.Resampling.NEAREST if max(w, h) <= 128 else Image.Resampling.LANCZOS
    resized = im.resize((nw, nh), resample)
    # Sharpen alpha to avoid fuzzy halos (authentic DS hard-edge pixel look!)
    rpx = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            rpx[x, y] = (r, g, b, 255 if a >= 110 else 0)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ox = (size - nw) // 2
    oy = (size - nh - 1) if bottom_align else (size - nh) // 2
    out.paste(resized, (ox, max(0, oy)), resized)
    return out


def optimize_png(im: Image.Image, path: str, colors: int = 128) -> int:
    # Fast paletted RGBA PNG quantization (keeps crisp pixel colors & tiny size!)
    q = im.quantize(colors=colors, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    q.save(path, format="PNG", optimize=True)
    return os.path.getsize(path)


def build_real_character_and_portrait_atlases():
    ow_dir = os.path.join(ROOT, "assets", "characters", "main_characters", "overworld")
    pt_dir = os.path.join(ROOT, "assets", "portraits")

    # 8x5 grid of 48x48 cells = 384x240!
    # Row 0: player_a [down0, down1, up0, up1, left0, left1, right0, right1]
    # Row 1: player_b [down0, down1, up0, up1, left0, left1, right0, right1]
    # Row 2..4: 18 NPCs!
    CELL = 48
    atlas = Image.new("RGBA", (CELL * 8, CELL * 5), (0, 0, 0, 0))

    for row_idx, who in enumerate(["player_a", "player_b"]):
        walk = Image.open(os.path.join(ow_dir, f"{who}_walk.png")).convert("RGBA")
        cw, ch = walk.size[0] // 4, walk.size[1] // 4
        # RPG Maker rows: 0=down, 1=left, 2=right, 3=up
        # Our engine dirBase: down=0, up=2, left=4, right=6
        dir_rows = [(0, 0), (3, 2), (1, 4), (2, 6)]
        for src_r, dst_c in dir_rows:
            f0 = fit_square_pixel(walk.crop((0 * cw, src_r * ch, 1 * cw, (src_r + 1) * ch)), CELL)
            f1 = fit_square_pixel(walk.crop((1 * cw, src_r * ch, 2 * cw, (src_r + 1) * ch)), CELL)
            atlas.paste(f0, (dst_c * CELL, row_idx * CELL), f0)
            atlas.paste(f1, ((dst_c + 1) * CELL, row_idx * CELL), f1)

    npc_order = [
        "professor", "rowan", "vesper", "flint", "nurse_joy", "talon_grunt", "marla", "tobi",
        "bram", "wren", "odessa", "hale", "aurora", "juno", "rook", "lys",
        "ezra", "mika"
    ]
    npc_index = {}
    for idx, name in enumerate(npc_order):
        r = 2 + idx // 8
        c = idx % 8
        im = Image.open(os.path.join(ow_dir, f"{name}_down.png")).convert("RGBA")
        cell = fit_square_pixel(im, CELL)
        atlas.paste(cell, (c * CELL, r * CELL), cell)
        npc_index[name] = [c, r]

    chars_path = os.path.join(ROOT, "assets", "atlases", "real_chars_atlas.png")
    sz_chars = optimize_png(atlas, chars_path, colors=160)

    # Portraits atlas: 20 portraits (player_a, player_b + 18 NPCs) -> 5 cols x 4 rows of 48x48 = 240x192
    pt_order = ["player_a", "player_b"] + npc_order
    pt_atlas = Image.new("RGBA", (48 * 5, 48 * 4), (0, 0, 0, 0))
    pt_index = {}
    for idx, name in enumerate(pt_order):
        c, r = idx % 5, idx // 5
        im = Image.open(os.path.join(pt_dir, f"{name}.png")).convert("RGBA")
        cell = fit_square_pixel(im, 48, bottom_align=True)
        pt_atlas.paste(cell, (c * 48, r * 48), cell)
        pt_index[name] = [c, r]
    pt_path = os.path.join(ROOT, "assets", "atlases", "real_portraits_atlas.png")
    sz_pt = optimize_png(pt_atlas, pt_path, colors=140)

    # Gen 5 Dino atlas: 8 creatures x 64x64 = 512x64
    dino_order = ["pyroraptor", "spinosurge", "triceroot", "voltraptor", "ambershell", "ankylosteel", "aurevoir", "quetzalquaza"]
    d_atlas = Image.new("RGBA", (64 * 8, 64), (0, 0, 0, 0))
    for i, sp in enumerate(dino_order):
        sp_path = os.path.join(ROOT, "assets", "sprites", "quetzalquaza_overworld.png" if sp == "quetzalquaza" else f"{sp}.png")
        im = Image.open(sp_path).convert("RGBA")
        if sp == "aurevoir":
            w, h = im.size
            im = im.crop((int(w * 0.28), int(h * 0.08), int(w * 0.72), int(h * 0.94)))
            # Strip dark-slate grid background pixels (low saturation & dark/mid gray-blue)
            im = remove_light_bg(im, thresh=999)
            px = im.load()
            for y in range(im.size[1]):
                for x in range(im.size[0]):
                    r, g, b, a = px[x, y]
                    if a > 0 and max(r, g, b) < 92 and (max(r, g, b) - min(r, g, b)) < 26 and b >= r:
                        px[x, y] = (0, 0, 0, 0)
        elif sp == "quetzalquaza":
            w, h = im.size
            im = im.crop((int(w * 0.06), int(h * 0.06), int(w * 0.90), int(h * 0.92)))
            im = remove_light_bg(im, thresh=236)
        else:
            c0 = im.getpixel((0, 0))
            if c0[3] > 200:
                im = remove_light_bg(im, thresh=242)
        cell = fit_square_pixel(im, 64, bottom_align=True)
        d_atlas.paste(cell, (i * 64, 0), cell)
    d_path = os.path.join(ROOT, "assets", "atlases", "real_dinos_atlas.png")
    sz_dinos = optimize_png(d_atlas, d_path, colors=192)

    print(f"Atlases built: chars={sz_chars/1024:.1f}KB, portraits={sz_pt/1024:.1f}KB, dinos={sz_dinos/1024:.1f}KB")
    return chars_path, pt_path, d_path, npc_index, pt_index


def slice_bw2_building_sheet():
    src = os.path.join(ART_DIR, "bw2_town_buildings_sheet_1797382698534.jpg")
    if not os.path.exists(src):
        return
    im = Image.open(src).convert("RGBA")
    im.save(os.path.join(ROOT, "assets", "buildings", "bw2_town_buildings_sheet.png"))
    w, h = im.size
    # Cleanly crop the 4 hero buildings + props into transparent PNGs for Godot 4
    crops = {
        "bw2_pokecenter.png":  (0.16, 0.04, 0.49, 0.40),
        "bw2_caldera_gym.png": (0.51, 0.03, 0.84, 0.43),
        "bw2_paleo_lab.png":   (0.18, 0.37, 0.53, 0.78),
        "bw2_town_house.png":  (0.58, 0.43, 0.81, 0.78),
        "bw2_cobble_tile.png": (0.14, 0.77, 0.33, 0.96),
        "bw2_streetlamp.png":  (0.33, 0.77, 0.42, 0.96),
        "bw2_fence.png":       (0.42, 0.78, 0.51, 0.95),
        "bw2_itemball.png":    (0.51, 0.82, 0.58, 0.94),
        "bw2_water_pond.png":  (0.58, 0.75, 0.75, 0.96),
        "bw2_fern_prop.png":   (0.74, 0.77, 0.86, 0.96),
    }
    for fname, (x0, y0, x1, y1) in crops.items():
        sub = im.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))
        clean = remove_light_bg(sub, thresh=215)
        bbox = clean.getbbox()
        if bbox:
            clean = clean.crop(bbox)
        clean.save(os.path.join(ROOT, "assets", "buildings", fname))
    print(f"Sliced {len(crops)} transparent BW2 building & prop PNGs into assets/buildings/")


def build_bw2_godot_tiles_64():
    """Upgrade Godot's 3D terrain & building tiles to crisp 64x64 BW2 pixel art."""
    out_dir = os.path.join(ROOT, "assets", "tiles")
    rng = random.Random(512)

    def save(im, name):
        im.save(os.path.join(out_dir, name))

    # 1. BW2 Unova Lush Grass (64x64 with crisp pixel grass blades & micro-shading)
    im = Image.new("RGBA", (64, 64), (74, 158, 72, 255))
    d = ImageDraw.Draw(im)
    for y in range(0, 64, 2):
        for x in range(0, 64, 2):
            v = rng.random()
            if v < 0.25:
                d.rectangle([x, y, x + 1, y + 1], fill=(60, 138, 60, 255))
            elif v > 0.82:
                d.rectangle([x, y, x + 1, y + 1], fill=(104, 188, 86, 255))
    for _ in range(18):
        bx, by = rng.randint(2, 60), rng.randint(4, 60)
        d.rectangle([bx, by, bx + 1, by + 3], fill=(42, 108, 48, 255))
        d.rectangle([bx + 2, by + 1, bx + 3, by + 3], fill=(122, 206, 98, 255))
    save(im, "grass_bw2.png")

    # 2. BW2 Cobblestone Town Plaza (64x64 interlocking stone bricks + mortar)
    im = Image.new("RGBA", (64, 64), (118, 114, 104, 255))
    d = ImageDraw.Draw(im)
    stones = [(174, 168, 154, 255), (160, 154, 140, 255), (186, 180, 166, 255), (148, 144, 132, 255)]
    for row in range(4):
        off = 8 if row % 2 else 0
        for col in range(-1, 5):
            x0, y0 = col * 16 + off, row * 16
            c = stones[(row * 3 + col) % len(stones)]
            d.rectangle([x0 + 1, y0 + 1, x0 + 14, y0 + 14], fill=c)
            d.line([x0 + 1, y0 + 1, x0 + 14, y0 + 1], fill=(208, 204, 192, 255))
            d.line([x0 + 1, y0 + 14, x0 + 14, y0 + 14], fill=(102, 98, 90, 255))
    save(im, "stone_ruin_bw2.png")

    # 3. BW2 Shimmering Water (64x64 rich DS cerulean-teal with stepped wave crests)
    im = Image.new("RGBA", (64, 64), (24, 132, 168, 255))
    d = ImageDraw.Draw(im)
    for y in range(0, 64, 8):
        d.rectangle([0, y, 63, y + 3], fill=(32, 154, 188, 255))
    for wx, wy, wl in [(4, 6, 14), (30, 14, 18), (12, 26, 16), (42, 34, 14), (6, 46, 18), (34, 54, 16)]:
        d.rectangle([wx, wy, wx + wl, wy + 1], fill=(138, 232, 248, 255))
        d.rectangle([wx + 2, wy + 2, wx + wl - 2, wy + 3], fill=(18, 106, 142, 255))
    save(im, "water_bw2.png")

    # 4. BW2 Fossil-Arch Bridge Planks + Steel Rivets (64x64)
    im = Image.new("RGBA", (64, 64), (146, 102, 62, 255))
    d = ImageDraw.Draw(im)
    for y in range(0, 64, 8):
        col = (162, 116, 72, 255) if (y // 8) % 2 == 0 else (142, 98, 58, 255)
        d.rectangle([0, y, 63, y + 6], fill=col)
        d.line([0, y, 63, y], fill=(192, 146, 98, 255))
        d.line([0, y + 7, 63, y + 7], fill=(82, 52, 28, 255))
        for rx in (6, 56):
            d.rectangle([rx, y + 2, rx + 2, y + 4], fill=(74, 82, 94, 255))
    save(im, "bridge_planks_bw2.png")

    # 5. BW2 Stratified Sandstone Cliff Wall (64x64)
    im = Image.new("RGBA", (64, 64), (132, 96, 66, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 10], fill=(72, 154, 68, 255))
    d.rectangle([0, 10, 63, 13], fill=(42, 94, 42, 255))
    bands = [(158, 118, 82, 255), (124, 88, 58, 255), (144, 106, 72, 255), (96, 66, 44, 255)]
    for i, by in enumerate([14, 28, 42, 54]):
        d.rectangle([0, by, 63, by + 13], fill=bands[i])
        for cx in range(4, 60, 14):
            d.line([cx, by, cx + 2, by + 12], fill=(64, 42, 28, 255))
    save(im, "cliff_rock_bw2.png")

    # 6. BW2 Pokemon Center / Modern Wall (64x64 cream stucco + panoramic blue glass + red stripe)
    im = Image.new("RGBA", (64, 64), (226, 224, 214, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 8], fill=(214, 72, 52, 255))
    d.rectangle([0, 8, 63, 10], fill=(24, 24, 32, 255))
    # Blue glass windows
    for wx in (6, 36):
        d.rectangle([wx, 14, wx + 22, 34], fill=(24, 24, 32, 255))
        d.rectangle([wx + 2, 16, wx + 20, 32], fill=(72, 182, 228, 255))
        d.line([wx + 4, 18, wx + 10, 24], fill=(198, 244, 255, 255), width=2)
    # Stone plinth & sliding door center hint
    d.rectangle([0, 52, 63, 63], fill=(142, 148, 158, 255))
    d.rectangle([22, 38, 42, 63], fill=(24, 24, 32, 255))
    d.rectangle([24, 40, 40, 62], fill=(86, 198, 238, 255))
    d.line([32, 40, 32, 62], fill=(24, 24, 32, 255))
    save(im, "hut_wall_bw2.png")

    # 7. BW2 Curved Red-Amber Roof Shingles (64x64)
    im = Image.new("RGBA", (64, 64), (206, 76, 48, 255))
    d = ImageDraw.Draw(im)
    for y in range(0, 64, 8):
        shade = (232, 102, 62, 255) if y < 24 else ((204, 74, 46, 255) if y < 48 else (164, 52, 34, 255))
        d.rectangle([0, y, 63, y + 6], fill=shade)
        d.line([0, y + 7, 63, y + 7], fill=(112, 34, 24, 255))
        for x in range((y // 8 % 2) * 8, 64, 16):
            d.line([x, y, x, y + 6], fill=(132, 42, 28, 255))
    save(im, "thatch_roof_bw2.png")

    # 8. BW2 Amber Temple / Caldera Gym Wall (64x64 carved basalt + glowing amber veins)
    im = Image.new("RGBA", (64, 64), (78, 70, 66, 255))
    d = ImageDraw.Draw(im)
    for row in range(4):
        off = 8 if row % 2 else 0
        for col in range(-1, 5):
            x0, y0 = col * 16 + off, row * 16
            d.rectangle([x0 + 1, y0 + 1, x0 + 14, y0 + 14], fill=(96, 86, 80, 255))
            d.line([x0 + 1, y0 + 1, x0 + 14, y0 + 1], fill=(128, 118, 108, 255))
            d.line([x0 + 1, y0 + 14, x0 + 14, y0 + 14], fill=(48, 42, 40, 255))
    # Glowing amber rune inlay band
    d.rectangle([0, 28, 63, 35], fill=(24, 24, 32, 255))
    for rx in range(4, 60, 12):
        d.rectangle([rx, 30, rx + 7, 33], fill=(248, 178, 42, 255))
    save(im, "temple_wall_bw2.png")
    print("Upgraded 8 core Godot 64x64 BW2 pixel textures in assets/tiles/")


if __name__ == "__main__":
    chars_p, pt_p, dino_p, npc_idx, pt_idx = build_real_character_and_portrait_atlases()
    slice_bw2_building_sheet()
    build_bw2_godot_tiles_64()

    # Export JSON metadata + base64 strings to scratch for clean embedding in bw2_25d_prototype.html
    def b64(p):
        with open(p, "rb") as f:
            return "data:image/png;base64," + base64.b64encode(f.read()).decode("ascii")

    # Pack compact 4-building + 2-prop BW2 pixel atlas (6 x 96x96 = 576x96)
    b_atlas = Image.new("RGBA", (96 * 6, 96), (0, 0, 0, 0))
    b_names = ["bw2_pokecenter.png", "bw2_caldera_gym.png", "bw2_paleo_lab.png", "bw2_town_house.png", "bw2_streetlamp.png", "bw2_fence.png"]
    for idx, fn in enumerate(b_names):
        p = os.path.join(ROOT, "assets", "buildings", fn)
        if os.path.exists(p):
            bim = Image.open(p).convert("RGBA")
            # Trim tiny bottom edge leak if any
            if fn == "bw2_pokecenter.png":
                bim = bim.crop((0, 0, bim.size[0], int(bim.size[1] * 0.94)))
            elif fn == "bw2_streetlamp.png":
                bim = bim.crop((int(bim.size[0] * 0.14), 0, int(bim.size[0] * 0.52), bim.size[1]))
            elif fn == "bw2_fence.png":
                bim = bim.crop((0, 0, bim.size[0], int(bim.size[1] * 0.54)))
            cell = fit_square_pixel(bim, 96, bottom_align=True)
            b_atlas.paste(cell, (idx * 96, 0), cell)
    b_path = os.path.join(ROOT, "assets", "atlases", "bw2_buildings_atlas.png")
    sz_b = optimize_png(b_atlas, b_path, colors=160)
    print(f"Packed BW2 buildings & props atlas: {sz_b/1024:.1f}KB -> {b_path}")

    # Also export crisp DS-native compact web atlases (<40KB total base64) for bw2_25d_prototype.html
    def shrink_png(src_path, dst_path, new_size, colors=96):
        im = Image.open(src_path).convert("RGBA").resize(new_size, Image.Resampling.NEAREST)
        optimize_png(im, dst_path, colors=colors)
        return b64(dst_path)

    web_chars = shrink_png(chars_p, os.path.join(SCRATCH, "web_chars.png"), (32 * 8, 32 * 5), colors=112)
    web_pts   = shrink_png(pt_p,    os.path.join(SCRATCH, "web_pts.png"),   (32 * 5, 32 * 4), colors=96)
    web_dinos = shrink_png(dino_p,  os.path.join(SCRATCH, "web_dinos.png"), (48 * 8, 48),     colors=128)
    web_blds  = shrink_png(b_path,  os.path.join(SCRATCH, "web_blds.png"),  (72 * 6, 72),     colors=112)

    web_meta = {
        "npc_index": npc_idx,
        "portrait_index": pt_idx,
        "chars_b64": web_chars,
        "portraits_b64": web_pts,
        "dinos_b64": web_dinos,
        "buildings_b64": web_blds,
    }
    web_json = os.path.join(SCRATCH, "bw2_web_atlases.json")
    with open(web_json, "w") as f:
        json.dump(web_meta, f, indent=2)
    print(f"Wrote DS-native web atlas bundle: {os.path.getsize(web_json)/1024:.1f}KB -> {web_json}")
