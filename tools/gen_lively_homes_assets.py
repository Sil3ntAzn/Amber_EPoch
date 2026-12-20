"""
Generate crisp Gen 5 (Pokemon BW2 x Octopath Traveler x Scarlet & Violet) HD-2D pixel-art
textures for Lively Town Exteriors and Multi-Zone Lived-In House Interiors:
  Exteriors (assets/props/):
    - window_flowerbox.png      (48x24 wooden flowerbox overflowing with vibrant blooms & vines)
    - porch_welcome_mat.png     (48x28 warm woven terracotta & amber welcome mat)
    - porch_firewood_stack.png  (40x32 stacked split oak logs under timber rain-hood)
    - porch_watering_can.png    (28x28 vintage copper-and-amber garden watering can)
    - hanging_cottage_sign.png  (40x32 iron bracket + swinging wooden amber-crest shingle)
    - chimney_smoke_puff.png    (16x16 soft pixel-art cream-white smoke/steam wisp)
    - window_golden_pane.png    (32x32 golden-hour reflected glass window pane, #FFF2C6 -> #F5B971)
  Interiors (assets/interiors/):
    - house_soft_oak_floor.png  (64x64 warm honey-oak planks, ~20% softened seams, zero shimmer)
    - house_kitchen_tile.png    (48x48 warm terracotta & cream kitchen tiles)
    - house_curtained_window.png(64x48 curtained sunlit golden-hour window, never flat white)
    - house_entry_foyer_props.png (48x48 coat rack hooks + umbrella stand for Entry Foyer)
    - dino_plushies_shelf.png   (64x32 shelf with Kindlony, Finnyx & Cycylo plushies!)
    - kitchen_hearth_pot.png    (48x48 simmering stew pot over glowing hearth embers)
"""
from pathlib import Path
from PIL import Image, ImageDraw
import math

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")


def add_1px_outline(img: Image.Image, col=(28, 22, 24, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 180:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    dst[x, y] = col
                    break
    return out


def gen_window_flowerbox(out_path: Path) -> None:
    lw, lh = 24, 12
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood_dk = (78, 48, 26, 255)
    wood_md = (128, 82, 46, 255)
    wood_hi = (164, 112, 66, 255)
    leaf_dk = (36, 94, 48, 255)
    leaf_md = (62, 138, 66, 255)
    leaf_hi = (106, 178, 82, 255)
    fl_red = (232, 76, 68, 255)
    fl_gold = (252, 206, 72, 255)
    fl_blue = (98, 174, 236, 255)
    fl_wht = (252, 246, 230, 255)

    # Wooden planter trough (lower half)
    d.rectangle([2, 6, 21, 10], fill=wood_md)
    d.line([(2, 6), (21, 6)], fill=wood_hi)
    d.line([(2, 10), (21, 10)], fill=wood_dk)
    d.line([(7, 7), (7, 9)], fill=wood_dk)
    d.line([(16, 7), (16, 9)], fill=wood_dk)

    # Lush greenery & trailing leaves
    for lx in range(2, 22):
        h_top = 3 if (lx % 3 == 0) else (2 if lx % 2 == 0 else 4)
        for ly in range(h_top, 7):
            c = leaf_hi if ly == h_top else (leaf_md if ly < 6 else leaf_dk)
            img.putpixel((lx, ly), c)
    # Trailing vines draping over wooden trough
    for vx, vy in [(3, 7), (3, 8), (4, 9), (12, 7), (12, 8), (19, 7), (20, 8), (20, 9)]:
        img.putpixel((vx, vy), leaf_md if vy < 9 else leaf_dk)

    # Colorful blossom clusters
    for fx, fy, fc in [
        (4, 3, fl_red), (5, 2, fl_red), (4, 2, fl_gold),
        (9, 2, fl_gold), (10, 3, fl_gold), (9, 3, fl_wht),
        (14, 2, fl_blue), (15, 3, fl_blue), (14, 3, fl_wht),
        (19, 3, fl_red), (18, 2, fl_red), (19, 2, fl_gold),
    ]:
        img.putpixel((fx, fy), fc)

    out = add_1px_outline(img, (26, 20, 22, 255)).resize((48, 24), Image.NEAREST)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)


def gen_porch_welcome_mat(out_path: Path) -> None:
    lw, lh = 24, 14
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rim = (102, 54, 32, 255)
    coir_md = (176, 124, 72, 255)
    coir_hi = (206, 154, 96, 255)
    terra = (196, 72, 52, 255)
    amber = (242, 184, 68, 255)

    d.rectangle([2, 2, 21, 11], fill=coir_md)
    d.rectangle([2, 2, 21, 2], fill=rim)
    d.rectangle([2, 11, 21, 11], fill=rim)
    d.rectangle([2, 2, 2, 11], fill=rim)
    d.rectangle([21, 2, 21, 11], fill=rim)
    # Woven diamond & inner border
    d.rectangle([4, 4, 19, 9], outline=terra)
    for y in range(5, 9):
        for x in range(5, 19):
            if (x + y) % 2 == 0:
                img.putpixel((x, y), coir_hi)
    # Amber center emblem
    d.polygon([(11, 5), (14, 7), (11, 8), (9, 7)], fill=amber)
    # Side fringe tassels
    for ty in (3, 5, 7, 9, 10):
        img.putpixel((1, ty), coir_hi)
        img.putpixel((22, ty), coir_hi)

    out = add_1px_outline(img, (34, 22, 18, 255)).resize((48, 28), Image.NEAREST)
    out.save(out_path)


def gen_porch_firewood_stack(out_path: Path) -> None:
    lw, lh = 20, 16
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    bark = (82, 52, 30, 255)
    wood_md = (164, 118, 72, 255)
    wood_hi = (212, 168, 112, 255)
    frame_dk = (58, 36, 20, 255)
    frame_md = (104, 66, 38, 255)

    # Timber log rack uprights & tiny sloped rain roof
    d.rectangle([2, 4, 3, 14], fill=frame_md)
    d.rectangle([16, 4, 17, 14], fill=frame_md)
    d.rectangle([1, 2, 18, 4], fill=frame_dk)
    d.line([(2, 2), (17, 2)], fill=frame_md)

    # 3 staggered rows of split oak log ends
    rows = [
        (12, [5, 8, 11, 14]),
        (9,  [6, 9, 12, 14]),
        (6,  [6, 10, 13]),
    ]
    for cy, xs in rows:
        for cx in xs:
            d.ellipse([cx - 2, cy - 1, cx + 1, cy + 2], fill=bark)
            d.rectangle([cx - 1, cy, cx, cy + 1], fill=wood_md)
            img.putpixel((cx - 1, cy), wood_hi)

    out = add_1px_outline(img, (26, 18, 16, 255)).resize((40, 32), Image.NEAREST)
    out.save(out_path)


def gen_porch_watering_can(out_path: Path) -> None:
    lw, lh = 14, 14
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cop_dk = (128, 66, 34, 255)
    cop_md = (196, 112, 54, 255)
    cop_hi = (242, 176, 98, 255)
    gold = (248, 212, 104, 255)

    # Can body
    d.rectangle([5, 6, 10, 12], fill=cop_md)
    d.line([(6, 6), (6, 11)], fill=cop_hi)
    d.line([(10, 6), (10, 12)], fill=cop_dk)
    d.line([(5, 6), (10, 6)], fill=gold)
    # Curved top handle
    d.arc([5, 3, 11, 8], start=180, end=360, fill=cop_dk, width=1)
    d.line([(10, 7), (12, 8), (12, 11), (10, 11)], fill=cop_dk)
    # Angled pouring spout & brass rose head
    d.line([(5, 10), (2, 6)], fill=cop_md, width=2)
    d.rectangle([1, 5, 2, 6], fill=gold)

    out = add_1px_outline(img, (28, 18, 16, 255)).resize((28, 28), Image.NEAREST)
    out.save(out_path)


def gen_hanging_cottage_sign(out_path: Path) -> None:
    lw, lh = 20, 16
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    iron = (44, 48, 58, 255)
    iron_hi = (88, 96, 112, 255)
    wood_dk = (74, 46, 26, 255)
    wood_md = (132, 86, 48, 255)
    wood_hi = (172, 120, 70, 255)
    amber = (246, 188, 66, 255)
    amber_hi = (255, 232, 138, 255)

    # Wrought-iron wall bracket at top
    d.rectangle([2, 2, 17, 3], fill=iron)
    d.line([(2, 2), (17, 2)], fill=iron_hi)
    d.rectangle([2, 2, 3, 7], fill=iron)
    # Hanging chains
    d.line([(6, 4), (6, 5)], fill=iron_hi)
    d.line([(14, 4), (14, 5)], fill=iron_hi)
    # Carved wooden shingle board
    d.rectangle([4, 6, 16, 13], fill=wood_md)
    d.rectangle([4, 6, 16, 13], outline=wood_dk)
    d.line([(5, 7), (15, 7)], fill=wood_hi)
    # Golden amber leaf/orb crest in center
    d.polygon([(10, 8), (13, 10), (10, 12), (7, 10)], fill=amber)
    img.putpixel((10, 9), amber_hi)

    out = add_1px_outline(img, (24, 18, 20, 255)).resize((40, 32), Image.NEAREST)
    out.save(out_path)


def gen_chimney_smoke_puff(out_path: Path) -> None:
    w, h = 16, 16
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    # Soft fluffy pixel-art cloud puff (rounded cluster of 3 overlapping pixel discs)
    blobs = [(6.5, 8.5, 4.6), (10.0, 8.0, 4.2), (8.0, 6.0, 4.0)]
    for y in range(h):
        for x in range(w):
            best = 0.0
            for bx, by, br in blobs:
                d = math.hypot(x - bx, y - by) / br
                if d < 1.0:
                    best = max(best, 1.0 - d)
            if best > 0.12:
                a = int(min(235, best * 260))
                shade = int(226 + best * 26)
                px[x, y] = (shade, shade - 4, shade - 12, a)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


def gen_window_golden_pane(out_path: Path) -> None:
    w, h = 32, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    # Warm golden-hour glass gradient (#FFF2C6 -> #F5B971) with diagonal reflection streak & cozy curtain silhouette
    for y in range(h):
        t = y / (h - 1)
        r = int(255 * (1 - t) + 240 * t)
        g = int(240 * (1 - t) + 178 * t)
        b = int(196 * (1 - t) + 106 * t)
        for x in range(w):
            rr, gg, bb = r, g, b
            # Diagonal sunlit window glint
            if abs((x + y) - 22) <= 2 or abs((x + y) - 27) <= 0:
                rr = min(255, rr + 14)
                gg = min(255, gg + 12)
                bb = min(255, bb + 14)
            # Soft warm wood mullion cross
            if x in (15, 16) or y in (15, 16) or x <= 1 or x >= 30 or y <= 1 or y >= 30:
                rr, gg, bb = 68, 44, 26
            px[x, y] = (rr, gg, bb, 255)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


def gen_house_soft_oak_floor(out_path: Path) -> None:
    """
    64x64 seamless warm honey-oak interior wood planks with ~20% softened mid-brown seams
    (no high-contrast grid lines, zero camera-motion shimmer!).
    """
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    tones = [(198, 156, 108), (190, 148, 102), (202, 160, 114), (194, 152, 105)]
    seam_h = (154, 116, 78)
    seam_v = (162, 124, 84)
    bevel = (210, 170, 122)
    joints = [18, 46, 8, 34]
    for y in range(h):
        pi = y // 16
        ly = y % 16
        br, bg, bb = tones[pi]
        jx = joints[pi]
        for x in range(w):
            wave = int(round(math.sin(x * 0.18 + pi * 1.9 + ly * 0.4) * 3.0))
            if ly == 15:
                r, g, b = seam_h
            elif ly == 0:
                r, g, b = bevel
            elif x == jx:
                r, g, b = seam_v
            else:
                sh = -3 if x < jx else 3
                r = max(0, min(255, br + sh + wave))
                g = max(0, min(255, bg + sh + wave))
                b = max(0, min(255, bb + sh + int(wave * 0.8)))
            img.putpixel((x, y), (r, g, b, 255))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


def gen_house_kitchen_tile(out_path: Path) -> None:
    """
    48x48 seamless warm cream & terracotta kitchen floor tiles with soft low-contrast grout.
    """
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    cream = (224, 212, 192)
    terra = (211, 181, 154)
    grout = (193, 177, 155)
    for y in range(h):
        for x in range(w):
            tx, ty = x // 16, y // 16
            lx, ly = x % 16, y % 16
            if lx == 0 or ly == 0:
                r, g, b = grout
            else:
                base = cream if (tx + ty) % 2 == 0 else terra
                speck = 3 if ((x * 7 + y * 13) % 19 == 0) else (-2 if ((x * 5 + y * 11) % 23 == 0) else 0)
                r = max(0, min(255, base[0] + speck))
                g = max(0, min(255, base[1] + speck))
                b = max(0, min(255, base[2] + speck))
            img.putpixel((x, y), (r, g, b, 255))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


def gen_house_curtained_window(out_path: Path) -> None:
    """
    64x48 (32x24 upscaled 2x) warm golden-hour window (#FFF2C6 -> #F5B971) framed with cozy
    terracotta/linen gathered curtains and a wooden curtain rod — never flat white!
    """
    lw, lh = 32, 24
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood_dk = (74, 46, 26, 255)
    wood_md = (124, 78, 44, 255)
    brass = (226, 178, 72, 255)
    curt_dk = (146, 56, 44, 255)
    curt_md = (196, 82, 62, 255)
    curt_hi = (226, 116, 88, 255)
    sill = (158, 108, 64, 255)

    # Outer wooden window casing
    d.rectangle([4, 3, 27, 21], fill=wood_dk)
    # Golden-hour sunset sky gradient inside window glass (#FFF2C6 -> #F5B971)
    for y in range(5, 20):
        t = (y - 5) / 14.0
        r = int(255 * (1 - t) + 244 * t)
        g = int(242 * (1 - t) + 182 * t)
        b = int(198 * (1 - t) + 112 * t)
        for x in range(6, 26):
            rr, gg, bb = r, g, b
            # Soft warm sunlit clouds
            if (y in (8, 9) and 9 <= x <= 14) or (y in (11, 12) and 17 <= x <= 23):
                rr, gg, bb = min(255, rr + 8), min(255, gg + 8), min(255, bb + 10)
            img.putpixel((x, y), (rr, gg, bb, 255))
    # Wooden mullions
    d.rectangle([15, 5, 16, 19], fill=wood_dk)
    d.rectangle([6, 12, 25, 13], fill=wood_dk)
    # Bottom wooden windowsill
    d.rectangle([3, 20, 28, 22], fill=wood_md)
    d.line([(3, 20), (28, 20)], fill=sill)

    # Gathered terracotta linen curtains draping neatly down left & right edges
    for side in (-1, 1):
        for y in range(3, 22):
            pinch = 1 if (12 <= y <= 15) else 0
            span = 5 - pinch if y < 14 else 4 + (y - 14) // 3
            for k in range(span):
                x = (3 + k) if side == -1 else (28 - k)
                c = curt_hi if (k % 2 == 0) else (curt_md if k < span - 1 else curt_dk)
                img.putpixel((x, y), c)
        # Golden curtain tie-back sash
        ty = 14
        if side == -1:
            d.line([(3, ty), (6, ty)], fill=brass)
        else:
            d.line([(25, ty), (28, ty)], fill=brass)

    # Wooden curtain rod + brass finials at top
    d.rectangle([2, 2, 29, 3], fill=wood_dk)
    d.rectangle([1, 1, 2, 3], fill=brass)
    d.rectangle([29, 1, 30, 3], fill=brass)

    out = img.resize((64, 48), Image.NEAREST)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)


def gen_entry_foyer_props(out_path: Path) -> None:
    """
    48x48 (24x24 upscaled 2x) wall coat hooks with an expedition jacket & straw hat
    above a ceramic umbrella stand holding a crimson & amber umbrella.
    """
    lw, lh = 24, 24
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood_dk = (74, 46, 26, 255)
    wood_md = (128, 84, 48, 255)
    brass = (228, 178, 72, 255)
    coat_md = (58, 114, 86, 255)
    coat_hi = (86, 152, 112, 255)
    scarf = (232, 156, 52, 255)
    pot_dk = (118, 62, 42, 255)
    pot_md = (176, 94, 62, 255)
    umb_r = (212, 58, 52, 255)
    umb_b = (68, 134, 196, 255)

    # Coat hook rail along upper wall
    d.rectangle([3, 3, 20, 5], fill=wood_md, outline=wood_dk)
    for hx in (6, 11, 17):
        img.putpixel((hx, 4), brass)
    # Hanging green explorer coat + amber scarf on left hook
    d.polygon([(5, 5), (8, 5), (10, 14), (3, 14)], fill=coat_md)
    d.line([(6, 6), (6, 13)], fill=coat_hi)
    d.rectangle([5, 5, 8, 7], fill=scarf)
    # Hanging woven hat on middle hook
    d.ellipse([10, 5, 15, 9], fill=(214, 176, 108, 255))
    d.line([(10, 7), (15, 7)], fill=(182, 68, 48, 255))

    # Terracotta umbrella stand on lower right + 2 tucked umbrellas
    d.line([(15, 11), (16, 16)], fill=umb_r, width=2)
    d.line([(18, 10), (17, 16)], fill=umb_b, width=2)
    d.rectangle([14, 10, 15, 11], fill=brass)
    d.rectangle([18, 9, 19, 10], fill=wood_dk)
    d.rectangle([14, 15, 20, 22], fill=pot_md)
    d.line([(14, 15), (20, 15)], fill=brass)
    d.line([(20, 15), (20, 22)], fill=pot_dk)

    out = add_1px_outline(img, (26, 20, 22, 255)).resize((48, 48), Image.NEAREST)
    out.save(out_path)


def gen_dino_plushies_shelf(out_path: Path) -> None:
    """
    64x32 (32x16 upscaled 2x) wooden wall shelf holding cute Kindlony, Finnyx & Cycylo plushies!
    """
    lw, lh = 32, 16
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood_dk = (74, 46, 26, 255)
    wood_md = (138, 90, 50, 255)
    wood_hi = (178, 124, 74, 255)
    ink = (26, 20, 22, 255)

    # Shelf plank & twin brackets
    d.rectangle([2, 11, 29, 13], fill=wood_md)
    d.line([(2, 11), (29, 11)], fill=wood_hi)
    d.line([(2, 13), (29, 13)], fill=wood_dk)
    d.rectangle([5, 13, 6, 14], fill=wood_dk)
    d.rectangle([25, 13, 26, 14], fill=wood_dk)

    # 1. Left: Kindlony fire-raptor plush (crimson-orange body, golden belly & flame tail)
    d.ellipse([4, 4, 10, 10], fill=(226, 72, 46, 255))
    d.rectangle([6, 7, 8, 10], fill=(250, 202, 108, 255))
    d.rectangle([3, 8, 4, 9], fill=(255, 212, 68, 255))
    img.putpixel((8, 6), ink)
    img.putpixel((6, 6), ink)

    # 2. Center: Finnyx aqua-fin plush (ocean cyan body, golden cheek fins)
    d.ellipse([13, 4, 19, 10], fill=(56, 166, 216, 255))
    d.rectangle([15, 7, 17, 10], fill=(214, 242, 252, 255))
    img.putpixel((12, 6), (246, 196, 68, 255))
    img.putpixel((20, 6), (246, 196, 68, 255))
    img.putpixel((15, 6), ink)
    img.putpixel((17, 6), ink)

    # 3. Right: Cycylo leaf-crest plush (emerald body, leafy head crown)
    d.ellipse([22, 4, 28, 10], fill=(74, 176, 88, 255))
    d.rectangle([24, 7, 26, 10], fill=(224, 242, 178, 255))
    d.rectangle([24, 2, 26, 4], fill=(128, 214, 94, 255))
    img.putpixel((24, 6), ink)
    img.putpixel((26, 6), ink)

    out = add_1px_outline(img, ink).resize((64, 32), Image.NEAREST)
    out.save(out_path)


def gen_kitchen_hearth_pot(out_path: Path) -> None:
    """
    48x48 (24x24 upscaled 2x) cast-iron simmering stew pot over warm glowing hearth coals!
    """
    lw, lh = 24, 24
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    iron_dk = (36, 38, 46, 255)
    iron_md = (62, 66, 78, 255)
    iron_hi = (104, 110, 126, 255)
    stew_md = (212, 118, 46, 255)
    stew_hi = (248, 176, 68, 255)
    herb = (82, 168, 72, 255)
    ember_r = (232, 72, 34, 255)
    ember_y = (255, 198, 68, 255)
    ladle = (156, 102, 54, 255)

    # Glowing hearth coals underneath
    d.ellipse([4, 17, 19, 22], fill=ember_r)
    d.ellipse([7, 18, 16, 21], fill=ember_y)

    # Round cast-iron stew cauldron + handles
    d.ellipse([4, 8, 19, 19], fill=iron_md)
    d.ellipse([5, 9, 18, 18], fill=iron_dk)
    d.rectangle([3, 11, 4, 13], fill=iron_hi)
    d.rectangle([19, 11, 20, 13], fill=iron_hi)
    d.line([(6, 12), (6, 16)], fill=iron_hi)

    # Simmering golden-amber berry stew + wooden ladle sticking out!
    d.ellipse([6, 7, 17, 11], fill=stew_md)
    d.ellipse([8, 8, 15, 10], fill=stew_hi)
    img.putpixel((9, 9), herb)
    img.putpixel((13, 8), herb)
    d.line([(14, 9), (18, 4)], fill=ladle, width=2)

    out = add_1px_outline(img, (24, 18, 20, 255)).resize((48, 48), Image.NEAREST)
    out.save(out_path)


if __name__ == "__main__":
    props = ROOT / "assets/props"
    inter = ROOT / "assets/interiors"
    gen_window_flowerbox(props / "window_flowerbox.png")
    gen_porch_welcome_mat(props / "porch_welcome_mat.png")
    gen_porch_firewood_stack(props / "porch_firewood_stack.png")
    gen_porch_watering_can(props / "porch_watering_can.png")
    gen_hanging_cottage_sign(props / "hanging_cottage_sign.png")
    gen_chimney_smoke_puff(props / "chimney_smoke_puff.png")
    gen_window_golden_pane(props / "window_golden_pane.png")
    gen_house_soft_oak_floor(inter / "house_soft_oak_floor.png")
    gen_house_kitchen_tile(inter / "house_kitchen_tile.png")
    gen_house_curtained_window(inter / "house_curtained_window.png")
    gen_entry_foyer_props(inter / "house_entry_foyer_props.png")
    gen_dino_plushies_shelf(inter / "dino_plushies_shelf.png")
    gen_kitchen_hearth_pot(inter / "kitchen_hearth_pot.png")
    print("[ART] Generated all 13 Lively Exteriors & Scarlet/Violet House Interior pixel-art assets!")
