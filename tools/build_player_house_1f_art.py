"""Build handcrafted 16-bit HD-2D pixel-art assets for the Protagonist's 1F Living Room & Kitchen
plus the unified HD-2D Bronze-and-Navy DialogueBox 9-patch UI frames:

  - Extends assets/tilesets/interior_house_atlas.png (128x64 -> 128x80):
      Row 4 (cols 0..3): Warm cream-and-terracotta kitchen tiles
      Row 4 (cols 4..7): Warm cream-and-terracotta kitchen tiles with north baseboard cast shadow
  - assets/interiors/house_1f/:
      retro_fridge.png              (28x46)
      kitchen_stove_counter.png     (66x44)  [Brick stove, glowing grate, simmering pot, Pokéball on wood counter]
      spice_utensil_shelf.png       (56x26)  [Overhead spice/jar shelf + hanging brass utensils]
      dining_table_set.png          (62x44)  [Oak dining table, 4 chairs, plates & dishes]
      potted_flowers.png            (24x34)  [Front-left terracotta potted flowering plant]
      living_rug_red_orange.png     (114x68) [Red-orange patterned woven living room rug]
      coffee_table.png              (30x18)  [Low wooden coffee table with mug]
      plush_red_sofa.png            (48x26)  [Plush dark-red sofa facing north]
      green_armchair.png            (26x28)  [Cozy green cushioned armchair]
      standing_floor_lamp.png       (20x42)  [Brass & oak standing floor lamp with glowing shade]
      window_checkered_day.png      (54x42)  [Multi-paned window with red-and-cream checkered curtains]
      window_checkered_dusk.png     (54x42)
      window_checkered_night.png    (54x42)
      bookshelf_tall.png            (38x56)  [Tall bookshelf packed with colorful books]
      timber_stairs_up.png          (56x54)  [Timber staircase ascending up to 2F with balusters]
      right_wall_art.png            (18x28)  [Framed botanical/landscape wall art]
      welcome_mat.png               (38x18)  [Woven entryway welcome mat]
      coat_rack.png                 (22x36)  [Foyer walnut coat rack & umbrella crock]
      floor_threshold.png           (6x128)  [Oak floor transition strip between kitchen tile & living planks]
  - assets/ui/frames/:
      dialogue_box_navy_bronze_9p.png  (48x48) [Deep #101828/#162033 navy + ornate double gold/bronze filigree]
      dialogue_nameplate_9p.png        (32x24) [Framed bronze-and-navy speaker badge]
      dialogue_portrait_frame_9p.png   (32x32) [Subtle bronze-trimmed portrait inset frame]
"""

from pathlib import Path
from PIL import Image

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
TILES_DIR = ROOT / "assets" / "tilesets"
PROPS_1F_DIR = ROOT / "assets" / "interiors" / "house_1f"
FRAMES_DIR = ROOT / "assets" / "ui" / "frames"

for d in (TILES_DIR, PROPS_1F_DIR, FRAMES_DIR):
    d.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def px(img: Image.Image, x: int, y: int, col):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, col):
    for y in range(max(0, y0), min(img.height, y1 + 1)):
        for x in range(max(0, x0), min(img.width, x1 + 1)):
            img.putpixel((x, y), col)


def hline(img: Image.Image, x0: int, x1: int, y: int, col):
    rect(img, x0, y, x1, y, col)


def vline(img: Image.Image, x: int, y0: int, y1: int, col):
    rect(img, x, y0, x, y1, col)


def box_outline(img: Image.Image, x0: int, y0: int, x1: int, y1: int, fill, border):
    rect(img, x0, y0, x1, y1, fill)
    hline(img, x0, x1, y0, border)
    hline(img, x0, x1, y1, border)
    vline(img, x0, y0, y1, border)
    vline(img, x1, y0, y1, border)


# Shared 16-bit HD-2D warm palette (exact match with 2F Bedroom)
OUTLINE = hex_rgba("#24150E")
WALNUT_D = hex_rgba("#3B2214")
WALNUT_M = hex_rgba("#5A3620")
WALNUT_L = hex_rgba("#7A4C2E")
OAK_D = hex_rgba("#8A5A35")
OAK_M = hex_rgba("#B47C4A")
OAK_L = hex_rgba("#CFA068")
OAK_H = hex_rgba("#E4BC84")
GOLD_D = hex_rgba("#9B6C24")
GOLD_M = hex_rgba("#D8A03B")
GOLD_L = hex_rgba("#FFE07A")
GOLD_W = hex_rgba("#FFF7CC")
CREAM_D = hex_rgba("#C8B89A")
CREAM_M = hex_rgba("#E8DCBE")
CREAM_L = hex_rgba("#FBF5E6")
SHADOW_SOFT = (24, 14, 10, 96)


def draw_kitchen_tile(img: Image.Image, tx: int, ty: int, variant: int, top_shadow: bool = False):
    ox, oy = tx * 16, ty * 16
    # Warm cream-and-terracotta checkerboard tiles (2x2 sub-tiles of 8x8 inside each 16x16 cell)
    grout = hex_rgba("#9C7B5C")
    cream_base = hex_rgba("#E8DAC0")
    cream_hi = hex_rgba("#F6ECDA")
    cream_sh = hex_rgba("#D6C3A4")
    terra_base = hex_rgba("#C86B44")
    terra_hi = hex_rgba("#DE8358")
    terra_sh = hex_rgba("#A85232")

    rect(img, ox, oy, ox + 15, oy + 15, grout)
    for sub_y in range(2):
        for sub_x in range(2):
            sx = ox + sub_x * 8
            sy = oy + sub_y * 8
            is_terra = ((sub_x + sub_y) % 2) == 1
            c_m = terra_base if is_terra else cream_base
            c_h = terra_hi if is_terra else cream_hi
            c_s = terra_sh if is_terra else cream_sh
            # 7x7 tile with 1px warm grout seam on right & bottom
            rect(img, sx, sy, sx + 6, sy + 6, c_m)
            hline(img, sx, sx + 6, sy, c_h)
            vline(img, sx, sy, sy + 6, c_h)
            hline(img, sx + 1, sx + 6, sy + 6, c_s)
            vline(img, sx + 6, sy + 1, sy + 6, c_s)
            # Subtle handcrafted terracotta/stoneware fleck
            fx = (sub_x * 3 + sub_y * 5 + variant * 2 + 2) % 4 + 2
            fy = (sub_x * 5 + sub_y * 2 + variant * 3 + 1) % 4 + 2
            px(img, sx + fx, sy + fy, c_s if (variant % 2 == 0) else c_h)

    if top_shadow:
        for sy, alpha_c in [(0, WALNUT_D), (1, WALNUT_M), (2, OAK_D)]:
            for x in range(16):
                cur = img.getpixel((ox + x, oy + sy))
                blended = (
                    (cur[0] * 3 + alpha_c[0] * 2) // 5,
                    (cur[1] * 3 + alpha_c[1] * 2) // 5,
                    (cur[2] * 3 + alpha_c[2] * 2) // 5,
                    255,
                )
                px(img, ox + x, oy + sy, blended)


def extend_interior_house_atlas():
    atlas_path = TILES_DIR / "interior_house_atlas.png"
    existing = Image.open(atlas_path).convert("RGBA")
    new_h = max(80, existing.height)
    atlas = Image.new("RGBA", (128, new_h), (0, 0, 0, 0))
    # Preserve Rows 0..3 identically so 2F Bedroom stays 100% unchanged!
    atlas.paste(existing.crop((0, 0, 128, 64)), (0, 0))
    # Row 4: Cream-and-terracotta kitchen tiles (cols 0..3 normal, cols 4..7 north-shadowed)
    for v in range(4):
        draw_kitchen_tile(atlas, v, 4, v, top_shadow=False)
        draw_kitchen_tile(atlas, 4 + v, 4, v, top_shadow=True)
    atlas.save(atlas_path)
    print(f"OK: extended {atlas_path} ({atlas.size})")


def build_retro_fridge():
    # 28x46: Vintage rounded cream refrigerator (back-left kitchen corner)
    img = Image.new("RGBA", (28, 46), (0, 0, 0, 0))
    rect(img, 3, 41, 24, 45, SHADOW_SOFT)
    fr_m = hex_rgba("#EBE1CB")
    fr_l = hex_rgba("#FBF5E8")
    fr_d = hex_rgba("#C8BC9E")
    fr_sh = hex_rgba("#A2967A")
    chrome_l = hex_rgba("#E4ECF4")
    chrome_d = hex_rgba("#768494")

    # Main cabinet with softly rounded vintage top corners
    box_outline(img, 3, 3, 24, 42, fr_m, OUTLINE)
    px(img, 3, 3, (0, 0, 0, 0))
    px(img, 24, 3, (0, 0, 0, 0))
    px(img, 4, 4, OUTLINE)
    px(img, 23, 4, OUTLINE)
    # Top bevel highlight & left enamel gleam
    hline(img, 5, 22, 4, fr_l)
    hline(img, 5, 22, 5, fr_l)
    vline(img, 4, 6, 40, fr_l)
    vline(img, 5, 6, 39, fr_l)
    vline(img, 23, 6, 40, fr_d)
    vline(img, 22, 6, 40, fr_d)
    # Freezer / Fridge door seam
    hline(img, 4, 23, 17, OUTLINE)
    hline(img, 4, 23, 18, fr_l)
    hline(img, 4, 23, 16, fr_sh)
    # Chrome retro curved handles (right edge of doors)
    box_outline(img, 19, 8, 21, 14, chrome_l, chrome_d)
    vline(img, 20, 9, 13, hex_rgba("#FFFFFF"))
    box_outline(img, 19, 21, 21, 30, chrome_l, chrome_d)
    vline(img, 20, 22, 29, hex_rgba("#FFFFFF"))
    # Cute magnets & pinned note on fridge door!
    box_outline(img, 7, 22, 13, 28, CREAM_L, fr_sh)
    hline(img, 9, 12, 25, hex_rgba("#7488A4"))
    hline(img, 9, 11, 26, hex_rgba("#7488A4"))
    px(img, 10, 22, hex_rgba("#E04438"))  # red magnet
    rect(img, 14, 10, 16, 12, hex_rgba("#4EA858"))  # green berry magnet
    # Bottom vent grille & dark feet
    rect(img, 4, 37, 23, 41, fr_d)
    for vx in range(6, 22, 2):
        vline(img, vx, 38, 40, WALNUT_D)
    rect(img, 5, 42, 8, 44, OUTLINE)
    rect(img, 19, 42, 22, 44, OUTLINE)

    out = PROPS_1F_DIR / "retro_fridge.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_kitchen_stove_counter():
    # 66x44: Brick-and-wood stove/counter with glowing fire grate, simmering cooking pot,
    #        wooden counter cabinets, and a prominent red-and-white Pokéball resting on the counter!
    img = Image.new("RGBA", (66, 44), (0, 0, 0, 0))
    rect(img, 2, 39, 63, 43, SHADOW_SOFT)

    brick_d = hex_rgba("#783226")
    brick_m = hex_rgba("#A84836")
    brick_l = hex_rgba("#C8644C")
    mortar = hex_rgba("#C4AE92")
    iron_d = hex_rgba("#24242C")
    iron_m = hex_rgba("#404452")
    iron_l = hex_rgba("#6A7082")

    # 1. Left half (x=2..33): Brick hearth wood-fired stove!
    box_outline(img, 2, 15, 33, 40, brick_m, OUTLINE)
    # Brick courses on front
    for by in range(19, 39, 4):
        hline(img, 3, 32, by, mortar)
        off = 4 if ((by // 4) % 2 == 0) else 0
        for bx in range(4 + off, 32, 8):
            vline(img, bx, by + 1, min(39, by + 3), mortar)
            px(img, bx + 1, by + 1, brick_l)
            if bx + 2 < 32:
                px(img, bx + 2, by + 2, brick_d)
    # Cast-iron stovetop slab
    box_outline(img, 2, 12, 33, 19, iron_m, OUTLINE)
    hline(img, 3, 32, 13, iron_l)
    # Arched glowing stove firebox grate (x=10..25, y=24..37)
    box_outline(img, 10, 24, 25, 38, iron_d, OUTLINE)
    rect(img, 12, 26, 23, 36, hex_rgba("#52160C"))
    # Glowing amber-orange embers & flames inside grate!
    rect(img, 13, 31, 22, 36, hex_rgba("#D84818"))
    rect(img, 14, 30, 21, 35, hex_rgba("#FF8224"))
    rect(img, 15, 32, 20, 35, hex_rgba("#FFD652"))
    rect(img, 16, 33, 19, 34, GOLD_W)
    # Vertical iron grate bars across fire
    for gx in (14, 17, 20, 23):
        vline(img, gx, 26, 36, iron_d)

    # Simmering cast-iron cooking pot sitting on left burner (x=8..26, y=3..16)
    box_outline(img, 9, 6, 25, 16, iron_m, OUTLINE)
    vline(img, 10, 7, 15, iron_l)
    vline(img, 24, 7, 15, iron_d)
    # Pot handles
    rect(img, 7, 9, 9, 11, iron_l)
    rect(img, 25, 9, 27, 11, iron_l)
    # Simmering golden stew rim + slightly ajar domed copper/iron lid so steam escapes!
    hline(img, 10, 24, 7, hex_rgba("#F2A83A"))
    hline(img, 11, 23, 6, hex_rgba("#FFE07A"))
    box_outline(img, 10, 3, 24, 6, hex_rgba("#C8723A"), OUTLINE)
    hline(img, 12, 22, 4, hex_rgba("#EAA05A"))
    box_outline(img, 16, 1, 18, 3, GOLD_L, OUTLINE)

    # 2. Right half (x=33..63): Warm timber kitchen counter & cabinets!
    box_outline(img, 33, 15, 63, 40, OAK_M, OUTLINE)
    # Butcher-block wooden countertop
    box_outline(img, 32, 12, 64, 19, OAK_L, OUTLINE)
    hline(img, 33, 63, 13, OAK_H)
    hline(img, 33, 63, 18, OAK_D)
    # Two timber cupboard doors with brass knobs + top drawer
    box_outline(img, 35, 21, 61, 25, OAK_L, WALNUT_D)
    hline(img, 46, 50, 23, GOLD_L)
    box_outline(img, 35, 27, 47, 38, OAK_D, WALNUT_D)
    box_outline(img, 49, 27, 61, 38, OAK_D, WALNUT_D)
    px(img, 45, 32, GOLD_L)
    px(img, 51, 32, GOLD_L)
    # Cutting board & fresh berry on counter (x=36..45)
    box_outline(img, 36, 13, 45, 17, CREAM_M, WALNUT_D)
    rect(img, 38, 12, 40, 14, hex_rgba("#4CA84C"))  # fresh herb
    px(img, 42, 14, hex_rgba("#E04838"))  # berry
    # Prominent Red-and-White Pokéball resting right on the kitchen counter (x=48..58, y=5..15)!
    # Tiny dark contact shadow under ball
    hline(img, 50, 56, 15, WALNUT_D)
    ball_cx, ball_cy = 53, 10
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            d2 = dx * dx + dy * dy
            if d2 > 20:
                continue
            x, y = ball_cx + dx, ball_cy + dy
            if d2 >= 13:
                px(img, x, y, OUTLINE)
            elif dy == 0:
                px(img, x, y, OUTLINE)
            elif dy < 0:
                col = hex_rgba("#FF9B8E") if (dx == -2 and dy == -2) else (hex_rgba("#E83838") if dy < -1 else hex_rgba("#B82028"))
                px(img, x, y, col)
            else:
                px(img, x, y, hex_rgba("#FBF8F0") if dy < 3 else hex_rgba("#C8C2B8"))
    rect(img, ball_cx - 1, ball_cy - 1, ball_cx + 1, ball_cy + 1, OUTLINE)
    px(img, ball_cx, ball_cy, hex_rgba("#FFFFFF"))

    out = PROPS_1F_DIR / "kitchen_stove_counter.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_spice_utensil_shelf():
    # 56x26: Overhead oak spice/jar shelf with colorful spice/honey jars & hanging brass utensils!
    img = Image.new("RGBA", (56, 26), (0, 0, 0, 0))
    # Subtle wall shadow beneath shelf
    rect(img, 3, 14, 52, 16, SHADOW_SOFT)
    # Wooden wall brackets
    box_outline(img, 6, 13, 9, 18, WALNUT_M, OUTLINE)
    box_outline(img, 46, 13, 49, 18, WALNUT_M, OUTLINE)
    # Main horizontal oak shelf plank
    box_outline(img, 2, 10, 53, 14, OAK_M, OUTLINE)
    hline(img, 3, 52, 11, OAK_H)
    # Spice & amber-honey jars lined neatly on top of the shelf (y=2..10)
    jars = [
        (5, 6, hex_rgba("#F2A832")),   # Amber honey jar
        (13, 5, hex_rgba("#D64234")),  # Paprika/chili jar
        (20, 6, hex_rgba("#52A848")),  # Dried herbs jar
        (28, 5, hex_rgba("#F4ECD4")),  # Sea-salt crock
        (35, 6, hex_rgba("#B45498")),  # Berry jam jar
        (43, 6, hex_rgba("#E89238")),  # Golden sap jar
    ]
    for jx, jw, jcol in jars:
        box_outline(img, jx, 4, jx + jw - 1, 10, jcol, OUTLINE)
        box_outline(img, jx + 1, 2, jx + jw - 2, 4, WALNUT_L, OUTLINE)
        px(img, jx + 1, 5, CREAM_L)  # glass glint
    # Brass utensil rail below shelf (y=16)
    hline(img, 10, 45, 16, GOLD_M)
    hline(img, 10, 45, 15, OUTLINE)
    # Hanging utensils: brass ladle (x=14), whisk (x=23), spatula (x=32), mini cast-iron skillet (x=40)
    # Ladle
    vline(img, 15, 16, 22, GOLD_L)
    box_outline(img, 13, 21, 17, 24, GOLD_M, OUTLINE)
    # Whisk
    vline(img, 23, 16, 20, OAK_L)
    box_outline(img, 21, 20, 25, 24, hex_rgba("#C8D0DC"), hex_rgba("#5A6272"))
    # Spatula
    vline(img, 31, 16, 21, GOLD_L)
    box_outline(img, 29, 21, 33, 24, hex_rgba("#BCC6D4"), OUTLINE)
    # Mini hanging iron skillet
    vline(img, 40, 16, 19, hex_rgba("#464A58"))
    box_outline(img, 37, 19, 43, 24, hex_rgba("#383C48"), OUTLINE)
    rect(img, 39, 21, 41, 22, hex_rgba("#585E70"))

    out = PROPS_1F_DIR / "spice_utensil_shelf.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_dining_table_set():
    # 62x44: Warm wooden dining table with 4 oak chairs (2 north, 2 south) & plates/dishes/mugs!
    img = Image.new("RGBA", (62, 44), (0, 0, 0, 0))
    rect(img, 6, 37, 55, 42, SHADOW_SOFT)

    # 1. Two North Chairs tucked behind table (x=14..26 and x=35..47, y=2..14)
    for cx0 in (14, 35):
        box_outline(img, cx0, 2, cx0 + 12, 12, OAK_M, OUTLINE)
        hline(img, cx0 + 1, cx0 + 11, 3, OAK_H)
        rect(img, cx0 + 2, 5, cx0 + 10, 7, WALNUT_D)  # backrest cutout
        hline(img, cx0 + 2, cx0 + 10, 9, OAK_L)

    # 2. Table legs & apron
    box_outline(img, 8, 25, 13, 39, WALNUT_M, OUTLINE)
    box_outline(img, 48, 25, 53, 39, WALNUT_M, OUTLINE)
    rect(img, 14, 26, 47, 31, WALNUT_D)

    # 3. Main Oak Dining Tabletop (x=5..56, y=10..29)
    box_outline(img, 5, 10, 56, 29, OAK_L, OUTLINE)
    hline(img, 6, 55, 11, OAK_H)
    rect(img, 6, 26, 55, 28, OAK_D)
    hline(img, 6, 55, 26, OAK_M)
    # Subtle tabletop plank seams
    hline(img, 7, 54, 15, OAK_M)
    hline(img, 7, 54, 21, OAK_M)

    # Table runner down center (cream & terracotta stitched cloth)
    rect(img, 24, 11, 37, 25, CREAM_M)
    vline(img, 24, 11, 25, hex_rgba("#C8523A"))
    vline(img, 37, 11, 25, hex_rgba("#C8523A"))
    # Centerpiece bread/berry basket on runner
    box_outline(img, 26, 15, 35, 21, hex_rgba("#C88A42"), OUTLINE)
    rect(img, 28, 16, 33, 19, hex_rgba("#E8B458"))
    px(img, 29, 17, hex_rgba("#E04438"))
    px(img, 32, 18, hex_rgba("#58B44C"))

    # 4 Place Settings (white plates, golden stew bowls & mugs)
    dish_pos = [(10, 12), (43, 12), (10, 19), (43, 19)]
    for dx, dy in dish_pos:
        box_outline(img, dx, dy, dx + 6, dy + 4, CREAM_L, hex_rgba("#8A8276"))
        rect(img, dx + 2, dy + 1, dx + 4, dy + 3, hex_rgba("#E49A42"))  # warm stew in bowl
        # Tiny mug beside plate
        mx = dx + 8 if dx < 30 else dx - 3
        box_outline(img, mx, dy + 1, mx + 2, dy + 3, hex_rgba("#4888B4"), OUTLINE)

    # 4. Two South Chairs tucked in front (x=14..26 and x=35..47, y=28..42)
    for cx0 in (14, 35):
        box_outline(img, cx0, 29, cx0 + 12, 37, OAK_M, OUTLINE)
        hline(img, cx0 + 1, cx0 + 11, 30, OAK_H)
        rect(img, cx0 + 2, 32, cx0 + 10, 34, WALNUT_D)
        box_outline(img, cx0, 36, cx0 + 12, 39, OAK_L, OUTLINE)
        box_outline(img, cx0 + 1, 39, cx0 + 3, 42, WALNUT_M, OUTLINE)
        box_outline(img, cx0 + 9, 39, cx0 + 11, 42, WALNUT_M, OUTLINE)

    out = PROPS_1F_DIR / "dining_table_set.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_potted_flowers():
    # 24x34: Front-left terracotta potted flowering plant (lush leaves + warm coral/gold blossoms)
    img = Image.new("RGBA", (24, 34), (0, 0, 0, 0))
    rect(img, 4, 29, 19, 33, SHADOW_SOFT)
    # Terracotta pot
    box_outline(img, 5, 19, 18, 22, hex_rgba("#C8643B"), OUTLINE)
    hline(img, 6, 17, 20, hex_rgba("#E48252"))
    box_outline(img, 6, 22, 17, 31, hex_rgba("#B0522E"), OUTLINE)
    vline(img, 7, 23, 30, hex_rgba("#CE6C42"))
    vline(img, 16, 23, 30, hex_rgba("#823A20"))
    # Lush dark-outlined leaf cluster
    leaf_out = hex_rgba("#173B22")
    g_d = hex_rgba("#236B34")
    g_m = hex_rgba("#3EA446")
    g_l = hex_rgba("#72CE54")
    leaves = {}
    for cx, cy, rx, ry, col in [
        (12, 16, 6, 3, g_d), (12, 13, 7, 4, g_m), (7, 14, 4, 3, g_m),
        (17, 14, 4, 3, g_m), (12, 10, 5, 3, g_l), (8, 9, 3, 2, g_l), (16, 10, 3, 2, g_l),
    ]:
        for dy in range(-ry, ry + 1):
            for dx in range(-rx, rx + 1):
                if (dx * dx) / max(1, rx * rx) + (dy * dy) / max(1, ry * ry) <= 1.05:
                    nx, ny = cx + dx, cy + dy
                    if 1 <= nx < 23 and 2 <= ny < 19:
                        leaves[(nx, ny)] = col
    for (x, y) in list(leaves.keys()):
        for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            if (x + ox, y + oy) not in leaves and y + oy < 19:
                px(img, x + ox, y + oy, leaf_out)
    for (x, y), col in leaves.items():
        px(img, x, y, col)
    # Cheerful coral-red, warm yellow, and cream flower blooms!
    blooms = [
        (7, 8, hex_rgba("#F25852"), GOLD_W),
        (12, 5, hex_rgba("#FFD64A"), hex_rgba("#E05A2B")),
        (17, 9, hex_rgba("#FF7B98"), GOLD_W),
        (11, 12, hex_rgba("#FFF5D6"), GOLD_M),
        (15, 14, hex_rgba("#F25852"), GOLD_W),
    ]
    for fx, fy, petal, center in blooms:
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            px(img, fx + dx, fy + dy, petal)
        px(img, fx, fy, center)

    out = PROPS_1F_DIR / "potted_flowers.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_living_room_furniture():
    # 1. Red-Orange Patterned Woven Rug (114x68)
    rug = Image.new("RGBA", (114, 68), (0, 0, 0, 0))
    rect(rug, 5, 3, 108, 65, (28, 14, 10, 72))
    # Cream woven fringe tassels on left & right
    for fy in range(6, 62, 3):
        hline(rug, 1, 4, fy, CREAM_M)
        hline(rug, 109, 112, fy, CREAM_M)
        px(rug, 1, fy, CREAM_D)
        px(rug, 112, fy, CREAM_D)
    # Rich red-orange terracotta & sunset amber woven bands
    box_outline(rug, 5, 3, 108, 64, hex_rgba("#9E2E22"), OUTLINE)
    box_outline(rug, 8, 6, 105, 61, hex_rgba("#D86626"), hex_rgba("#F4C458"))
    box_outline(rug, 12, 10, 101, 57, hex_rgba("#B83E28"), hex_rgba("#FFE088"))
    # Subtle hand-loomed diagonal weave
    for y in range(11, 57):
        for x in range(13, 101):
            if (x + y) % 4 == 0:
                px(rug, x, y, hex_rgba("#CC4E30"))
            elif (x - y) % 6 == 0:
                px(rug, x, y, hex_rgba("#A63422"))
    # Geometric tribal diamonds along center
    cx, cy = 56, 33
    for rad, col in [
        (17, hex_rgba("#F4C458")), (14, hex_rgba("#D86626")),
        (10, hex_rgba("#7C221C")), (6, hex_rgba("#F6DC96")), (2, hex_rgba("#C84428")),
    ]:
        for dy in range(-rad, rad + 1):
            span = int((rad - abs(dy)) * 1.45)
            hline(rug, cx - span, cx + span, cy + dy, col)
    for ax in (27, 86):
        for dy in range(-7, 8):
            span = 7 - abs(dy)
            hline(rug, ax - span, ax + span, cy + dy, hex_rgba("#F4C458") if abs(dy) > 3 else hex_rgba("#D86626"))
    rug.save(PROPS_1F_DIR / "living_rug_red_orange.png")
    print(f"OK: {PROPS_1F_DIR / 'living_rug_red_orange.png'} ({rug.size})")

    # 2. Low Wooden Coffee Table (30x18)
    ct = Image.new("RGBA", (30, 18), (0, 0, 0, 0))
    rect(ct, 2, 14, 27, 17, SHADOW_SOFT)
    box_outline(ct, 4, 11, 7, 16, WALNUT_M, OUTLINE)
    box_outline(ct, 22, 11, 25, 16, WALNUT_M, OUTLINE)
    box_outline(ct, 2, 3, 27, 13, OAK_L, OUTLINE)
    hline(ct, 3, 26, 4, OAK_H)
    rect(ct, 3, 10, 26, 12, OAK_D)
    hline(ct, 4, 25, 7, OAK_M)
    # Tiny cream coaster + warm tea mug + field notebook
    box_outline(ct, 6, 5, 13, 9, CREAM_L, WALNUT_D)
    hline(ct, 8, 12, 7, hex_rgba("#4C78A8"))
    box_outline(ct, 19, 4, 23, 8, CREAM_M, OUTLINE)
    rect(ct, 20, 5, 22, 6, hex_rgba("#C86432"))
    ct.save(PROPS_1F_DIR / "coffee_table.png")
    print(f"OK: {PROPS_1F_DIR / 'coffee_table.png'} ({ct.size})")

    # 3. Plush Dark-Red Sofa facing north (48x26)
    sofa = Image.new("RGBA", (48, 26), (0, 0, 0, 0))
    rect(sofa, 2, 21, 45, 25, SHADOW_SOFT)
    red_d = hex_rgba("#5C161E")
    red_m = hex_rgba("#8A242E")
    red_l = hex_rgba("#B23640")
    red_h = hex_rgba("#CE5258")
    # Wooden legs
    box_outline(sofa, 4, 21, 7, 24, WALNUT_M, OUTLINE)
    box_outline(sofa, 40, 21, 43, 24, WALNUT_M, OUTLINE)
    # Seat cushion deck (visible from top-front perspective facing north)
    box_outline(sofa, 6, 3, 41, 14, red_l, OUTLINE)
    hline(sofa, 7, 40, 4, red_h)
    vline(sofa, 23, 4, 13, red_d)
    vline(sofa, 24, 4, 13, red_d)
    # Left & right plush rolled armrests
    box_outline(sofa, 2, 4, 9, 21, red_m, OUTLINE)
    hline(sofa, 3, 8, 5, red_h)
    box_outline(sofa, 38, 4, 45, 21, red_m, OUTLINE)
    hline(sofa, 39, 44, 5, red_h)
    # High tufted plush backrest facing south (closest to camera, since sofa faces north toward TV!)
    box_outline(sofa, 5, 10, 42, 22, red_m, OUTLINE)
    hline(sofa, 6, 41, 11, red_h)
    hline(sofa, 6, 41, 12, red_l)
    rect(sofa, 6, 18, 41, 21, red_d)
    # Subtle cushion seam & golden brass studs on armrests
    vline(sofa, 23, 11, 20, red_d)
    px(sofa, 5, 11, GOLD_L)
    px(sofa, 42, 11, GOLD_L)
    sofa.save(PROPS_1F_DIR / "plush_red_sofa.png")
    print(f"OK: {PROPS_1F_DIR / 'plush_red_sofa.png'} ({sofa.size})")

    # 4. Cozy Green Cushioned Armchair (26x28) facing left-down toward living room rug
    ch = Image.new("RGBA", (26, 28), (0, 0, 0, 0))
    rect(ch, 3, 23, 22, 27, SHADOW_SOFT)
    gr_d = hex_rgba("#1E462C")
    gr_m = hex_rgba("#346E46")
    gr_l = hex_rgba("#529460")
    gr_h = hex_rgba("#76B87E")
    # Sturdy walnut legs
    box_outline(ch, 5, 22, 8, 26, WALNUT_M, OUTLINE)
    box_outline(ch, 17, 22, 20, 26, WALNUT_M, OUTLINE)
    # High cushioned green backrest
    box_outline(ch, 5, 2, 22, 15, gr_m, OUTLINE)
    hline(ch, 6, 21, 3, gr_h)
    hline(ch, 6, 21, 4, gr_l)
    # Plump tufted seat cushion
    box_outline(ch, 3, 12, 21, 22, gr_l, OUTLINE)
    hline(ch, 4, 20, 13, gr_h)
    rect(ch, 4, 19, 20, 21, gr_d)
    # Curved wooden/upholstered armrests
    box_outline(ch, 2, 10, 6, 22, WALNUT_M, OUTLINE)
    vline(ch, 3, 11, 20, OAK_L)
    box_outline(ch, 19, 8, 23, 22, gr_m, OUTLINE)
    vline(ch, 20, 9, 20, gr_h)
    # Cozy warm throw pillow tucked in seat
    box_outline(ch, 12, 8, 18, 14, hex_rgba("#E4A842"), OUTLINE)
    hline(ch, 13, 17, 9, GOLD_W)
    ch.save(PROPS_1F_DIR / "green_armchair.png")
    print(f"OK: {PROPS_1F_DIR / 'green_armchair.png'} ({ch.size})")

    # 5. Standing Floor Lamp (20x42) with glowing golden lampshade
    lp = Image.new("RGBA", (20, 42), (0, 0, 0, 0))
    rect(lp, 4, 37, 15, 41, SHADOW_SOFT)
    # Weighted brass & walnut base
    box_outline(lp, 5, 35, 14, 39, GOLD_D, OUTLINE)
    hline(lp, 6, 13, 36, GOLD_L)
    # Slender oak/brass standing pole
    box_outline(lp, 8, 15, 11, 36, WALNUT_M, OUTLINE)
    vline(lp, 9, 16, 35, GOLD_M)
    # Brass collar
    box_outline(lp, 7, 14, 12, 16, GOLD_L, OUTLINE)
    # Wide glowing cream-amber pleated floor-lamp shade (y=2..15)
    for y in range(2, 15):
        half_w = 4 + (y - 2) // 3
        x0, x1 = 9 - half_w, 10 + half_w
        hline(lp, x0, x1, y, GOLD_L)
        px(lp, x0, y, OUTLINE)
        px(lp, x1, y, OUTLINE)
        if y == 2 or y == 14:
            hline(lp, x0, x1, y, OUTLINE)
        elif y == 13:
            hline(lp, x0 + 1, x1 - 1, y, GOLD_M)
        else:
            # Bright warm glowing core
            hline(lp, x0 + 2, x1 - 2, y, GOLD_W)
    # Top finial knob
    box_outline(lp, 9, 0, 10, 2, GOLD_L, OUTLINE)
    lp.save(PROPS_1F_DIR / "standing_floor_lamp.png")
    print(f"OK: {PROPS_1F_DIR / 'standing_floor_lamp.png'} ({lp.size})")


def build_checkered_windows():
    # Multi-paned center back window with red-and-cream checkered curtains (54x42)
    configs = {
        "window_checkered_day": [hex_rgba("#72C4F4"), hex_rgba("#A8E2FF"), hex_rgba("#FFF2C2"), hex_rgba("#FFE088")],
        "window_checkered_dusk": [hex_rgba("#4C4A88"), hex_rgba("#B45C5E"), hex_rgba("#F09448"), hex_rgba("#FFD26E")],
        "window_checkered_night": [hex_rgba("#0E1838"), hex_rgba("#182854"), hex_rgba("#243A72"), hex_rgba("#304C8A")],
    }
    chk_red = hex_rgba("#C84438")
    chk_pink = hex_rgba("#E48C78")
    chk_cr = hex_rgba("#FBF2DC")
    for name, sky_bands in configs.items():
        w = Image.new("RGBA", (54, 42), (0, 0, 0, 0))
        rect(w, 2, 38, 51, 41, SHADOW_SOFT)
        box_outline(w, 4, 2, 49, 36, WALNUT_M, OUTLINE)
        hline(w, 5, 48, 3, WALNUT_L)
        for py in range(5, 34):
            idx = min(3, int((py - 5) / 29.0 * 4.0))
            hline(w, 7, 46, py, sky_bands[idx])
        if name.endswith("_night"):
            for sx, sy in [(14, 9), (21, 12), (33, 8), (39, 15), (16, 24), (36, 26)]:
                px(w, sx, sy, GOLD_W)
            for dx, dy in [(0, -2), (1, -2), (-1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1), (0, 2), (1, 2)]:
                px(w, 34 + dx, 12 + dy, GOLD_L)
        else:
            rect(w, 13, 11, 21, 13, CREAM_L)
            rect(w, 15, 10, 19, 11, hex_rgba("#FFFFFF"))
            rect(w, 30, 15, 39, 17, CREAM_L)
        # Multi-paned mullions
        rect(w, 25, 4, 28, 34, WALNUT_M)
        vline(w, 25, 4, 34, OUTLINE)
        vline(w, 26, 4, 34, OAK_L)
        vline(w, 28, 4, 34, OUTLINE)
        rect(w, 6, 18, 47, 21, WALNUT_M)
        hline(w, 6, 47, 18, OUTLINE)
        hline(w, 6, 47, 19, OAK_L)
        hline(w, 6, 47, 21, OUTLINE)

        # Red-and-cream checkered gingham curtains (top valance + left & right tied drapes!)
        # Top checkered valance (y=4..8)
        for vy in range(4, 9):
            for vx in range(6, 48):
                cx_i = (vx // 2) % 2
                cy_i = (vy // 2) % 2
                c = chk_red if (cx_i == 0 and cy_i == 0) else (chk_cr if (cx_i == 1 and cy_i == 1) else chk_pink)
                px(w, vx, vy, c)
        hline(w, 6, 47, 9, OUTLINE)

        for side in ("L", "R"):
            for y in range(5, 36):
                pinch = 3 if 19 <= y <= 25 else (1 if 15 <= y <= 29 else 0)
                cw = 8 - pinch
                x_range = range(5, 5 + cw) if side == "L" else range(48 - cw + 1, 49)
                for x in x_range:
                    cx_i = (x // 2) % 2
                    cy_i = (y // 2) % 2
                    c = chk_red if (cx_i == 0 and cy_i == 0) else (chk_cr if (cx_i == 1 and cy_i == 1) else chk_pink)
                    px(w, x, y, c)
                edge_x = (5 + cw) if side == "L" else (48 - cw)
                px(w, edge_x, y, OUTLINE)
            # Golden tieback ribbon
            if side == "L":
                rect(w, 5, 21, 10, 23, GOLD_M)
                hline(w, 5, 10, 21, GOLD_L)
            else:
                rect(w, 43, 21, 48, 23, GOLD_M)
                hline(w, 43, 48, 21, GOLD_L)

        # Wooden curtain rod & window sill
        box_outline(w, 1, 1, 52, 4, WALNUT_D, OUTLINE)
        hline(w, 2, 51, 2, GOLD_M)
        box_outline(w, 2, 34, 51, 39, OAK_M, OUTLINE)
        hline(w, 3, 50, 35, OAK_H)
        out = PROPS_1F_DIR / f"{name}.png"
        w.save(out)
        print(f"OK: {out} ({w.size})")


def build_bookshelf_stairs_and_extras():
    # 1. Tall Bookshelf packed with colorful books (38x56)
    bs = Image.new("RGBA", (38, 56), (0, 0, 0, 0))
    rect(bs, 2, 51, 35, 55, SHADOW_SOFT)
    box_outline(bs, 3, 3, 34, 53, WALNUT_M, OUTLINE)
    hline(bs, 4, 33, 4, OAK_L)
    hline(bs, 4, 33, 5, OAK_M)
    book_cols = [
        hex_rgba("#D64038"), hex_rgba("#3888C4"), hex_rgba("#48A858"),
        hex_rgba("#E4A838"), hex_rgba("#9054B8"), hex_rgba("#E07438"),
        hex_rgba("#42B4A8"), hex_rgba("#D85888"), hex_rgba("#EDE2C4"),
    ]
    # 4 packed shelves!
    for s_idx, sy in enumerate([8, 18, 28, 38]):
        rect(bs, 6, sy, 31, sy + 7, WALNUT_D)
        bx = 7
        bi = s_idx * 5 + 2
        while bx < 29:
            bw = 3 if (bi % 3 != 0) else 4
            bh = 6 if (bi % 2 == 0) else 7
            col = book_cols[bi % len(book_cols)]
            box_outline(bs, bx, sy + (8 - bh), min(30, bx + bw - 1), sy + 7, col, OUTLINE)
            px(bs, bx + 1, sy + (8 - bh) + 2, GOLD_L)
            bx += bw
            bi += 1
        hline(bs, 5, 32, sy + 8, OAK_L)
        hline(bs, 5, 32, sy + 9, WALNUT_D)
    box_outline(bs, 6, 48, 18, 52, OAK_D, WALNUT_D)
    box_outline(bs, 19, 48, 31, 52, OAK_D, WALNUT_D)
    px(bs, 16, 50, GOLD_L)
    px(bs, 21, 50, GOLD_L)
    bs.save(PROPS_1F_DIR / "bookshelf_tall.png")
    print(f"OK: {PROPS_1F_DIR / 'bookshelf_tall.png'} ({bs.size})")

    # 2. Timber Staircase Leading UP to 2F (56x54)
    st = Image.new("RGBA", (56, 54), (0, 0, 0, 0))
    box_outline(st, 2, 4, 53, 50, hex_rgba("#1A100C"), OUTLINE)
    # 6 warm oak steps rising left -> right toward 2F landing (lighter toward top-right!)
    step_shades = [WALNUT_L, OAK_D, OAK_M, OAK_L, OAK_H, CREAM_M]
    for si in range(6):
        sx0 = 4 + si * 8
        sx1 = min(51, sx0 + 7)
        top_y = 14 - si  # subtle upward rise toward 2F
        col = step_shades[si]
        box_outline(st, sx0, top_y, sx1, 41, col, OUTLINE)
        vline(st, sx0 + 1, top_y + 1, 40, tuple(min(255, c + 16) for c in col[:3]) + (255,))
        vline(st, sx1 - 1, top_y + 1, 40, WALNUT_D)
        for py in range(top_y + 6, 40, 8):
            hline(st, sx0 + 1, sx1 - 1, py, WALNUT_D)
    # Upper rail along north edge
    box_outline(st, 2, 2, 53, 8, WALNUT_M, OUTLINE)
    hline(st, 3, 52, 3, WALNUT_L)
    # Lower timber balustrade rail & balusters
    box_outline(st, 2, 38, 53, 43, WALNUT_M, OUTLINE)
    hline(st, 3, 52, 39, WALNUT_L)
    for bx in range(8, 50, 7):
        box_outline(st, bx, 43, bx + 2, 50, OAK_D, OUTLINE)
    box_outline(st, 2, 48, 53, 52, WALNUT_D, OUTLINE)
    # Sturdy newel posts with gold finial studs
    for nx in (1, 49):
        box_outline(st, nx, 34, nx + 5, 52, WALNUT_M, OUTLINE)
        hline(st, nx + 1, nx + 4, 35, OAK_L)
        px(st, nx + 2, 36, GOLD_L)
        px(st, nx + 3, 36, GOLD_L)
    st.save(PROPS_1F_DIR / "timber_stairs_up.png")
    print(f"OK: {PROPS_1F_DIR / 'timber_stairs_up.png'} ({st.size})")

    # 3. Framed Wall Art along Right Wainscoting (18x28)
    wa = Image.new("RGBA", (18, 28), (0, 0, 0, 0))
    rect(wa, 2, 25, 16, 27, SHADOW_SOFT)
    box_outline(wa, 1, 2, 16, 25, WALNUT_M, OUTLINE)
    box_outline(wa, 2, 3, 15, 24, GOLD_M, WALNUT_D)
    # Scenic golden amber-forest / botanical print inside
    rect(wa, 4, 5, 13, 22, hex_rgba("#2D5248"))
    rect(wa, 4, 5, 13, 13, hex_rgba("#E4B668"))
    rect(wa, 4, 10, 13, 15, hex_rgba("#C87A4B"))
    # Stylized golden prehistoric fern leaf emblem
    for ly in range(8, 20):
        px(wa, 8, ly, GOLD_L)
        if ly % 2 == 0 and ly > 9 and ly < 19:
            px(wa, 6, ly - 1, hex_rgba("#76C868"))
            px(wa, 7, ly, hex_rgba("#76C868"))
            px(wa, 10, ly - 1, hex_rgba("#76C868"))
            px(wa, 9, ly, hex_rgba("#76C868"))
    for rx, ry in [(2, 3), (15, 3), (2, 24), (15, 24)]:
        px(wa, rx, ry, GOLD_L)
    wa.save(PROPS_1F_DIR / "right_wall_art.png")
    print(f"OK: {PROPS_1F_DIR / 'right_wall_art.png'} ({wa.size})")

    # 4. Woven Welcome Mat (38x18)
    wm = Image.new("RGBA", (38, 18), (0, 0, 0, 0))
    rect(wm, 2, 14, 35, 17, SHADOW_SOFT)
    box_outline(wm, 2, 2, 35, 15, hex_rgba("#B67B42"), OUTLINE)
    box_outline(wm, 4, 4, 33, 13, hex_rgba("#8A3A2C"), hex_rgba("#E8C478"))
    for y in range(5, 13):
        for x in range(5, 33):
            if (x + y) % 3 == 0:
                px(wm, x, y, hex_rgba("#A84E36"))
    hline(wm, 10, 27, 8, hex_rgba("#F2D898"))
    wm.save(PROPS_1F_DIR / "welcome_mat.png")
    print(f"OK: {PROPS_1F_DIR / 'welcome_mat.png'} ({wm.size})")

    # 5. Entry Foyer Coat Rack & Umbrella Crock (22x36)
    cr = Image.new("RGBA", (22, 36), (0, 0, 0, 0))
    rect(cr, 3, 31, 18, 35, SHADOW_SOFT)
    # Stand base & center pole
    box_outline(cr, 5, 30, 16, 33, WALNUT_M, OUTLINE)
    box_outline(cr, 9, 5, 12, 31, WALNUT_M, OUTLINE)
    vline(cr, 10, 6, 30, OAK_L)
    # Brass hooks + draped sage expedition cloak + amber explorer hat
    hline(cr, 5, 16, 8, GOLD_L)
    box_outline(cr, 7, 2, 14, 6, hex_rgba("#C88A3B"), OUTLINE)  # explorer hat
    hline(cr, 5, 16, 6, hex_rgba("#A46C28"))
    box_outline(cr, 3, 9, 10, 22, hex_rgba("#38724C"), OUTLINE)  # hanging green cloak
    vline(cr, 5, 10, 21, hex_rgba("#529664"))
    # Ceramic umbrella crock at bottom-right
    box_outline(cr, 13, 21, 19, 32, hex_rgba("#4A6C88"), OUTLINE)
    vline(cr, 15, 16, 21, hex_rgba("#D85240"))  # umbrella handle
    px(cr, 16, 15, hex_rgba("#D85240"))
    cr.save(PROPS_1F_DIR / "coat_rack.png")
    print(f"OK: {PROPS_1F_DIR / 'coat_rack.png'} ({cr.size})")

    # 6. Oak Floor Threshold Strip (6x128) cleanly transitioning Kitchen Tile -> Living Wood Floor
    th = Image.new("RGBA", (6, 128), (0, 0, 0, 0))
    rect(th, 1, 0, 4, 127, OAK_M)
    vline(th, 0, 0, 127, OUTLINE)
    vline(th, 1, 0, 127, OAK_H)
    vline(th, 4, 0, 127, WALNUT_D)
    vline(th, 5, 0, 127, OUTLINE)
    for ty in range(8, 128, 16):
        hline(th, 1, 4, ty, WALNUT_D)
    th.save(PROPS_1F_DIR / "floor_threshold.png")
    print(f"OK: {PROPS_1F_DIR / 'floor_threshold.png'} ({th.size})")


def build_dialogue_ui_9patch_frames():
    # 1. DialogueBox Main Frame (48x48, patch margin 12):
    #    Deep navy-blue semi-opaque panel (#101828 / #162033) + ornate gold-and-bronze double border + filigree corners!
    NAVY_OUT = hex_rgba("#101828", 242)
    NAVY_IN = hex_rgba("#162033", 242)
    DARK_OUT = hex_rgba("#070B14", 255)
    BRONZE_D = hex_rgba("#6E4822")
    BRONZE_M = hex_rgba("#9E6E35")
    BRONZE_L = hex_rgba("#D8A44A")
    GOLD_HI = hex_rgba("#FFE282")
    FILIGREE_IN = hex_rgba("#3A4F73", 230)

    p = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    # Outer dark outline + double gold-and-bronze border
    box_outline(p, 0, 0, 47, 47, NAVY_OUT, DARK_OUT)
    box_outline(p, 1, 1, 46, 46, NAVY_OUT, BRONZE_D)
    box_outline(p, 2, 2, 45, 45, NAVY_OUT, GOLD_HI)     # Outer bright gold rim
    box_outline(p, 3, 3, 44, 44, NAVY_OUT, BRONZE_M)
    box_outline(p, 4, 4, 43, 43, NAVY_OUT, DARK_OUT)    # Dark channel separating double border
    box_outline(p, 5, 5, 42, 42, NAVY_OUT, BRONZE_L)    # Inner bronze-gold border!
    box_outline(p, 6, 6, 41, 41, NAVY_OUT, BRONZE_D)
    box_outline(p, 7, 7, 40, 40, NAVY_OUT, FILIGREE_IN)
    rect(p, 8, 8, 39, 39, NAVY_IN)
    # Subtle top-to-bottom interior navy sheen
    hline(p, 8, 39, 8, hex_rgba("#1E2C47", 244))
    hline(p, 8, 39, 39, hex_rgba("#0E1524", 244))

    # Ornate filigree gold corner clasps & flourishes
    corners = [(1, 1, 1, 1), (46, 1, -1, 1), (1, 46, 1, -1), (46, 46, -1, -1)]
    for cx, cy, dx, dy in corners:
        for i in range(9):
            px(p, cx + dx * i, cy + dy * 1, GOLD_HI if i < 7 else BRONZE_L)
            px(p, cx + dx * 1, cy + dy * i, GOLD_HI if i < 7 else BRONZE_L)
            px(p, cx + dx * i, cy + dy * 2, BRONZE_L)
            px(p, cx + dx * 2, cy + dy * i, BRONZE_L)
        # Inner corner filigree scroll curls
        px(p, cx + dx * 4, cy + dy * 4, GOLD_HI)
        px(p, cx + dx * 5, cy + dy * 4, GOLD_W)
        px(p, cx + dx * 4, cy + dy * 5, GOLD_W)
        px(p, cx + dx * 5, cy + dy * 5, GOLD_HI)
        px(p, cx + dx * 7, cy + dy * 5, BRONZE_L)
        px(p, cx + dx * 5, cy + dy * 7, BRONZE_L)
        # Crisp notched outer corner pixels
        px(p, cx - dx, cy - dy, (0, 0, 0, 0))
    # Mid-edge filigree gold dashes
    hline(p, 20, 27, 2, GOLD_W)
    hline(p, 20, 27, 45, GOLD_W)
    p.save(FRAMES_DIR / "dialogue_box_navy_bronze_9p.png")

    # 2. Framed Bronze-and-Navy Speaker Nameplate Badge (32x24, patch margin 7)
    np = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
    box_outline(np, 0, 0, 31, 23, NAVY_OUT, DARK_OUT)
    box_outline(np, 1, 1, 30, 22, NAVY_OUT, BRONZE_D)
    box_outline(np, 2, 2, 29, 21, NAVY_OUT, GOLD_HI)
    box_outline(np, 3, 3, 28, 20, NAVY_OUT, BRONZE_M)
    box_outline(np, 4, 4, 27, 19, NAVY_IN, DARK_OUT)
    hline(np, 5, 26, 5, hex_rgba("#213254", 248))
    # Corner gold studs + notched outer corners
    for sx, sy in [(2, 2), (29, 2), (2, 21), (29, 21)]:
        px(np, sx, sy, GOLD_W)
    for nx, ny in [(0, 0), (31, 0), (0, 23), (31, 23)]:
        px(np, nx, ny, (0, 0, 0, 0))
    np.save(FRAMES_DIR / "dialogue_nameplate_9p.png")

    # 3. Subtle Bronze-and-Navy Portrait Inset Backing Frame (32x32, patch margin 5)
    pf = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    box_outline(pf, 0, 0, 31, 31, hex_rgba("#0C1322", 244), DARK_OUT)
    box_outline(pf, 1, 1, 30, 30, hex_rgba("#0C1322", 244), BRONZE_M)
    box_outline(pf, 2, 2, 29, 29, hex_rgba("#121D34", 244), GOLD_L)
    box_outline(pf, 3, 3, 28, 28, hex_rgba("#14213B", 244), DARK_OUT)
    for cx, cy in [(2, 2), (29, 2), (2, 29), (29, 29)]:
        px(pf, cx, cy, GOLD_W)
    pf.save(FRAMES_DIR / "dialogue_portrait_frame_9p.png")
    print(f"OK: DialogueBox 9-patch frames written to {FRAMES_DIR}")


def main():
    extend_interior_house_atlas()
    build_retro_fridge()
    build_kitchen_stove_counter()
    build_spice_utensil_shelf()
    build_dining_table_set()
    build_potted_flowers()
    build_living_room_furniture()
    build_checkered_windows()
    build_bookshelf_stairs_and_extras()
    build_dialogue_ui_9patch_frames()


if __name__ == "__main__":
    main()
