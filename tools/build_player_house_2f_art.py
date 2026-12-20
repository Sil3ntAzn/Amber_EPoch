"""Build handcrafted 16-bit HD-2D pixel-art assets for the Protagonist's 2F Bedroom:
  - assets/tilesets/interior_house_atlas.png (128x96, 8x6 grid of 16x16 tiles)
  - assets/interiors/house_2f/study_desk.png (72x44)       : Oak desk, CRT monitor, keyboard, brass lamp, notes, Pokéball on stand, handheld console
  - assets/interiors/house_2f/desk_chair.png (20x22)       : Cozy oak chair
  - assets/interiors/house_2f/bookshelf_plushies.png (40x54): Bookshelf packed with colorful books + 3 prehistoric starter plushies on top
  - assets/interiors/house_2f/map_kindle_isles.png (44x32) : Framed Kindle Isles region map
  - assets/interiors/house_2f/painting_castle.png (38x32)  : Framed painting of an ancient castle
  - assets/interiors/house_2f/crt_tv_stand.png (42x40)     : CRT television on low wooden stand with glowing screen & retro console
  - assets/interiors/house_2f/potted_fern.png (24x32)      : Lush prehistoric potted fern in terracotta pot
  - assets/interiors/house_2f/patchwork_bed.png (56x42)    : Warm timber bed with patchwork quilt & plump pillow
  - assets/interiors/house_2f/bedside_lamp_table.png (24x34): Bedside oak nightstand with glowing warm lamp
  - assets/interiors/house_2f/timber_stairs.png (54x56)    : Detailed timber staircase & handrail leading down to 1F
  - assets/interiors/house_2f/window_day.png (52x40)       : Multi-paned window (Morning/Day golden sky + curtains)
  - assets/interiors/house_2f/window_dusk.png (52x40)      : Multi-paned window (Golden-hour sunset sky + curtains)
  - assets/interiors/house_2f/window_night.png (52x40)     : Multi-paned window (Starry indigo night sky + crescent moon + curtains)
  - assets/interiors/house_2f/woven_rug.png (108x68)       : Rich woven area rug with geometric tribal border & fringe
  - assets/interiors/house_2f/storage_chest.png (32x26)    : Warm oak & brass expedition trunk
  - assets/ui/frames/rest_dialog_bronze_navy_9p.png (48x48): Ornate gold-and-bronze pixel 9-patch border on dark navy
  - assets/ui/frames/rest_btn_gold_active_9p.png (32x24)   : Glowing gold outline button frame
  - assets/ui/frames/rest_btn_gold_muted_9p.png (32x24)    : Muted bronze-gold outline button frame
  - assets/ui/frames/rest_btn_coral_cancel_9p.png (32x24)  : Coral-red outline cancel button frame

All assets use crisp 16-bit pixel art (no anti-aliasing, lossless RGBA PNG).
"""

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
TILES_DIR = ROOT / "assets" / "tilesets"
PROPS_DIR = ROOT / "assets" / "interiors" / "house_2f"
FRAMES_DIR = ROOT / "assets" / "ui" / "frames"

for d in (TILES_DIR, PROPS_DIR, FRAMES_DIR):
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


# Shared warm handcrafted 16-bit interior palette
OUTLINE = hex_rgba("#24150E")
WALNUT_D = hex_rgba("#3B2214")
WALNUT_M = hex_rgba("#5A3620")
WALNUT_L = hex_rgba("#7A4C2E")
OAK_D = hex_rgba("#8A5A35")
OAK_M = hex_rgba("#B47C4A")
OAK_L = hex_rgba("#CFA068")
OAK_H = hex_rgba("#E4BC84")
PLANK_SEAM = hex_rgba("#764C2C")
PLANK_SHADOW = hex_rgba("#8C5D39")
PANEL_D = hex_rgba("#996A42")
PANEL_M = hex_rgba("#BD8B5A")
PANEL_L = hex_rgba("#D6A975")
PANEL_H = hex_rgba("#E7C291")
GOLD_D = hex_rgba("#9B6C24")
GOLD_M = hex_rgba("#D8A03B")
GOLD_L = hex_rgba("#FFE07A")
GOLD_W = hex_rgba("#FFF7CC")
CREAM_D = hex_rgba("#C8B89A")
CREAM_M = hex_rgba("#E8DCBE")
CREAM_L = hex_rgba("#FBF5E6")
SHADOW_SOFT = (24, 14, 10, 96)


def draw_wood_floor_tile(img: Image.Image, tx: int, ty: int, variant: int, top_shadow: bool = False):
    ox, oy = tx * 16, ty * 16
    # 4 horizontal floorboards per 16x16 tile (each 4px tall)
    base_tones = [OAK_M, OAK_L, OAK_M, OAK_L]
    for row_i in range(4):
        y = oy + row_i * 4
        c_main = base_tones[(row_i + variant) % 4]
        c_hi = OAK_H if c_main == OAK_L else OAK_L
        c_sh = OAK_D if c_main == OAK_M else OAK_M
        rect(img, ox, y, ox + 15, y + 3, c_main)
        hline(img, ox, ox + 15, y, c_hi)
        hline(img, ox, ox + 15, y + 3, PLANK_SEAM)
        # Subtle pixel wood grain dashes
        for gx in range(2, 14):
            h = (gx * 7 + row_i * 13 + variant * 19) % 11
            if h == 0:
                px(img, ox + gx, y + 1, c_sh)
            elif h == 3:
                px(img, ox + gx, y + 2, c_hi)
        # Staggered vertical plank joint (soft warm seam, subtle nail)
        joint_x = ((row_i * 7 + variant * 5 + 3) % 12) + 2
        vline(img, ox + joint_x, y, y + 3, PLANK_SHADOW)
        px(img, ox + joint_x - 1, y + 1, PLANK_SEAM)
        if joint_x + 1 < 15:
            px(img, ox + joint_x + 1, y + 2, c_hi)
    if top_shadow:
        # Soft cast shadow along the north baseboard
        for sy, alpha_c in [(0, WALNUT_D), (1, WALNUT_M), (2, OAK_D)]:
            for x in range(16):
                cur = img.getpixel((ox + x, oy + sy))
                # Blend toward shadow
                blended = (
                    (cur[0] * 3 + alpha_c[0] * 2) // 5,
                    (cur[1] * 3 + alpha_c[1] * 2) // 5,
                    (cur[2] * 3 + alpha_c[2] * 2) // 5,
                    255,
                )
                px(img, ox + x, oy + sy, blended)


def draw_wood_wall_panel_tile(img: Image.Image, tx: int, ty: int, variant: int):
    ox, oy = tx * 16, ty * 16
    # Rustic vertical timber-paneled wall with subtle wood grain
    rect(img, ox, oy, ox + 15, oy + 15, PANEL_M)
    for col in range(0, 16, 4):
        vline(img, ox + col, oy, oy + 15, OAK_D)
        vline(img, ox + col + 1, oy, oy + 15, PANEL_L)
        vline(img, ox + col + 2, oy, oy + 15, PANEL_M)
        vline(img, ox + col + 3, oy, oy + 15, PANEL_D)
        # Subtle knot/grain speck
        ky = (col * 3 + variant * 5 + 4) % 13 + 1
        px(img, ox + col + 2, oy + ky, OAK_D)
    if variant == 1:
        # Exposed horizontal top timber beam
        rect(img, ox, oy, ox + 15, oy + 5, WALNUT_M)
        hline(img, ox, ox + 15, oy, OUTLINE)
        hline(img, ox, ox + 15, oy + 1, WALNUT_L)
        hline(img, ox, ox + 15, oy + 4, WALNUT_D)
        hline(img, ox, ox + 15, oy + 5, OUTLINE)
    elif variant == 2:
        # Wainscoting base trim + dark skirting rail meeting floor
        rect(img, ox, oy + 10, ox + 15, oy + 15, WALNUT_M)
        hline(img, ox, ox + 15, oy + 9, OUTLINE)
        hline(img, ox, ox + 15, oy + 10, WALNUT_L)
        hline(img, ox, ox + 15, oy + 14, WALNUT_D)
        hline(img, ox, ox + 15, oy + 15, OUTLINE)
        for sx in (3, 11):
            vline(img, ox + sx, oy + 11, oy + 13, WALNUT_D)
    elif variant == 3:
        # Exposed vertical structural walnut pillar/stud on wood wall
        rect(img, ox + 3, oy, ox + 12, oy + 15, WALNUT_M)
        vline(img, ox + 2, oy, oy + 15, OUTLINE)
        vline(img, ox + 3, oy, oy + 15, WALNUT_L)
        vline(img, ox + 4, oy, oy + 15, OAK_D)
        vline(img, ox + 11, oy, oy + 15, WALNUT_D)
        vline(img, ox + 12, oy, oy + 15, WALNUT_D)
        vline(img, ox + 13, oy, oy + 15, OUTLINE)
        # Iron stud nails
        px(img, ox + 7, oy + 3, GOLD_D)
        px(img, ox + 7, oy + 12, GOLD_D)


def draw_wall_frame_tile(img: Image.Image, tx: int, ty: int, side: str):
    ox, oy = tx * 16, ty * 16
    # Cutaway dark outer timber border tile
    rect(img, ox, oy, ox + 15, oy + 15, hex_rgba("#120D0C"))
    if side == "left":
        rect(img, ox + 8, oy, ox + 15, oy + 15, WALNUT_M)
        vline(img, ox + 8, oy, oy + 15, OUTLINE)
        vline(img, ox + 9, oy, oy + 15, WALNUT_L)
        vline(img, ox + 14, oy, oy + 15, WALNUT_D)
        vline(img, ox + 15, oy, oy + 15, OUTLINE)
    elif side == "right":
        rect(img, ox, oy, ox + 7, oy + 15, WALNUT_M)
        vline(img, ox, oy, oy + 15, OUTLINE)
        vline(img, ox + 1, oy, oy + 15, WALNUT_L)
        vline(img, ox + 6, oy, oy + 15, WALNUT_D)
        vline(img, ox + 7, oy, oy + 15, OUTLINE)
    elif side == "bottom":
        rect(img, ox, oy, ox + 15, oy + 7, WALNUT_M)
        hline(img, ox, ox + 15, oy, OUTLINE)
        hline(img, ox, ox + 15, oy + 1, WALNUT_L)
        hline(img, ox, ox + 15, oy + 6, WALNUT_D)
        hline(img, ox, ox + 15, oy + 7, OUTLINE)
    elif side == "top":
        rect(img, ox, oy + 8, ox + 15, oy + 15, WALNUT_M)
        hline(img, ox, ox + 15, oy + 8, OUTLINE)
        hline(img, ox, ox + 15, oy + 9, WALNUT_L)
        hline(img, ox, ox + 15, oy + 14, WALNUT_D)
        hline(img, ox, ox + 15, oy + 15, OUTLINE)
    elif side == "solid":
        rect(img, ox, oy, ox + 15, oy + 15, WALNUT_D)
        box_outline(img, ox + 1, oy + 1, ox + 14, oy + 14, WALNUT_M, OUTLINE)
        hline(img, ox + 2, ox + 13, oy + 2, WALNUT_L)


def build_tileset_atlas():
    # 8x4 tiles of 16x16 = 128x64
    atlas = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    # Row 0: Floor planks (0..3) + Shadowed top-edge floor planks (4..7)
    for v in range(4):
        draw_wood_floor_tile(atlas, v, 0, v, top_shadow=False)
        draw_wood_floor_tile(atlas, 4 + v, 0, v, top_shadow=True)
    # Row 1: Rustic wood walls (0: mid, 1: top crown beam, 2: wainscoting base, 3: pillar stud)
    #        Cutaway outer frame walls (4: left, 5: right, 6: bottom, 7: solid corner)
    for v in range(4):
        draw_wood_wall_panel_tile(atlas, v, 1, v)
    draw_wall_frame_tile(atlas, 4, 1, "left")
    draw_wall_frame_tile(atlas, 5, 1, "right")
    draw_wall_frame_tile(atlas, 6, 1, "bottom")
    draw_wall_frame_tile(atlas, 7, 1, "solid")
    # Row 2: Woven rug tiles (0: center, 1: border-h, 2: border-v, 3: corner) + plaster cream accent wall (4..7)
    rug_r = hex_rgba("#A8382C")
    rug_r2 = hex_rgba("#C9503A")
    rug_g = hex_rgba("#E0A844")
    rug_n = hex_rgba("#273B5B")
    for rx in range(4):
        ox, oy = rx * 16, 32
        rect(atlas, ox, oy, ox + 15, oy + 15, rug_r)
        for y in range(16):
            for x in range(16):
                if (x + y) % 4 == 0:
                    px(atlas, ox + x, oy + y, rug_r2)
        if rx == 0:
            # Center diamond motif
            for d in range(-4, 5):
                px(atlas, ox + 8 + d, oy + 8 - (4 - abs(d)), rug_g)
                px(atlas, ox + 8 + d, oy + 8 + (4 - abs(d)), rug_g)
            rect(atlas, ox + 7, oy + 7, ox + 9, oy + 9, rug_n)
            px(atlas, ox + 8, oy + 8, GOLD_L)
        elif rx == 1:
            hline(atlas, ox, ox + 15, oy + 1, rug_g)
            hline(atlas, ox, ox + 15, oy + 2, rug_n)
            hline(atlas, ox, ox + 15, oy + 14, rug_g)
        elif rx == 2:
            vline(atlas, ox + 1, oy, oy + 15, rug_g)
            vline(atlas, ox + 2, oy, oy + 15, rug_n)
            vline(atlas, ox + 14, oy, oy + 15, rug_g)
        else:
            box_outline(atlas, ox + 1, oy + 1, ox + 14, oy + 14, rug_r, rug_g)
            box_outline(atlas, ox + 3, oy + 3, ox + 12, oy + 12, rug_r2, rug_n)
    # Row 2 cols 4..7: Warm plaster-above-wainscot walls for rich timber-framed cabin look!
    for v in range(4):
        ox, oy = (4 + v) * 16, 32
        rect(atlas, ox, oy, ox + 15, oy + 15, CREAM_M)
        for y in range(16):
            for x in range(16):
                if (x * 5 + y * 11 + v * 3) % 13 == 0:
                    px(atlas, ox + x, oy + y, CREAM_D)
                elif (x * 7 + y * 3 + v * 5) % 17 == 0:
                    px(atlas, ox + x, oy + y, CREAM_L)
        if v == 1:
            # Top ceiling beam
            rect(atlas, ox, oy, ox + 15, oy + 5, WALNUT_M)
            hline(atlas, ox, ox + 15, oy, OUTLINE)
            hline(atlas, ox, ox + 15, oy + 1, WALNUT_L)
            hline(atlas, ox, ox + 15, oy + 4, WALNUT_D)
            hline(atlas, ox, ox + 15, oy + 5, OUTLINE)
        elif v == 2:
            # Half-wall wood paneling rail
            rect(atlas, ox, oy + 6, ox + 15, oy + 15, PANEL_M)
            hline(atlas, ox, ox + 15, oy + 5, OUTLINE)
            hline(atlas, ox, ox + 15, oy + 6, OAK_H)
            for cx in range(0, 16, 4):
                vline(atlas, ox + cx, oy + 7, oy + 15, OAK_D)
                vline(atlas, ox + cx + 1, oy + 7, oy + 15, PANEL_L)
            hline(atlas, ox, ox + 15, oy + 14, WALNUT_D)
            hline(atlas, ox, ox + 15, oy + 15, OUTLINE)
        elif v == 3:
            # Timber beam pillar on plaster
            rect(atlas, ox + 4, oy, ox + 11, oy + 15, WALNUT_M)
            vline(atlas, ox + 3, oy, oy + 15, OUTLINE)
            vline(img=atlas, x=ox + 4, y0=oy, y1=oy + 15, col=WALNUT_L)
            vline(atlas, ox + 10, oy, oy + 15, WALNUT_D)
            vline(atlas, ox + 11, oy, oy + 15, WALNUT_D)
            vline(atlas, ox + 12, oy, oy + 15, OUTLINE)

    # Row 3: Deep void background (0) + diagonal brace timber left/right (1, 2) on matching wood paneling!
    rect(atlas, 0, 48, 15, 63, hex_rgba("#0E0A0A"))
    for side_i, flip in [(1, False), (2, True)]:
        ox, oy = side_i * 16, 48
        # Match rustic vertical wood-paneled wall behind the timber knee brace
        rect(atlas, ox, oy, ox + 15, oy + 15, PANEL_M)
        for col in range(0, 16, 4):
            vline(atlas, ox + col, oy, oy + 15, OAK_D)
            vline(atlas, ox + col + 1, oy, oy + 15, PANEL_L)
            vline(atlas, ox + col + 2, oy, oy + 15, PANEL_M)
            vline(atlas, ox + col + 3, oy, oy + 15, PANEL_D)
        for i in range(16):
            bx = (15 - i) if not flip else i
            for w in range(-2, 3):
                px(atlas, ox + bx + w, oy + i, WALNUT_M if abs(w) < 2 else OUTLINE)
                if w == -1:
                    px(atlas, ox + bx + w, oy + i, WALNUT_L)
    out_path = TILES_DIR / "interior_house_atlas.png"
    atlas.save(out_path)
    print(f"OK: {out_path} ({atlas.size})")


def build_study_desk():
    # 76x48: Oak study desk with Retro CRT monitor, keyboard, brass desk lamp, paper notes,
    # red-and-white Pokéball sitting prominently on stand, and handheld console!
    img = Image.new("RGBA", (76, 48), (0, 0, 0, 0))
    # Contact shadow
    rect(img, 2, 42, 73, 46, SHADOW_SOFT)
    # Desk legs & right drawer pedestal
    box_outline(img, 4, 24, 11, 44, WALNUT_M, OUTLINE)
    vline(img, 6, 25, 43, WALNUT_L)
    box_outline(img, 54, 24, 71, 44, OAK_D, OUTLINE)
    # Two drawers with brass handles
    box_outline(img, 56, 26, 69, 33, OAK_M, WALNUT_D)
    hline(img, 61, 64, 29, GOLD_L)
    box_outline(img, 56, 35, 69, 42, OAK_M, WALNUT_D)
    hline(img, 61, 64, 38, GOLD_L)
    # Under-desk modesty panel
    rect(img, 12, 24, 53, 35, WALNUT_D)
    # Desk tabletop (perspective top + front lip)
    box_outline(img, 2, 16, 73, 25, OAK_L, OUTLINE)
    hline(img, 3, 72, 17, OAK_H)
    rect(img, 3, 22, 72, 24, OAK_D)
    hline(img, 3, 72, 22, OAK_M)

    # 1. Retro CRT Monitor (left-center: x=10..33, y=1..20)
    # Monitor stand
    box_outline(img, 17, 17, 26, 20, hex_rgba("#6E6B62"), OUTLINE)
    # Beige-cream retro CRT housing
    box_outline(img, 10, 2, 33, 18, hex_rgba("#C8C2B0"), OUTLINE)
    hline(img, 11, 32, 3, hex_rgba("#EAE5D6"))
    vline(img, 11, 3, 17, hex_rgba("#DCD6C4"))
    # Glowing cyan Paleo-PC CRT screen
    box_outline(img, 13, 5, 30, 15, hex_rgba("#12445A"), hex_rgba("#2C2D34"))
    rect(img, 14, 6, 29, 14, hex_rgba("#2288A8"))
    rect(img, 15, 7, 28, 12, hex_rgba("#4CD4F0"))
    # Tiny pixel UI bars on screen
    hline(img, 16, 23, 8, hex_rgba("#E8FFFF"))
    hline(img, 16, 26, 10, hex_rgba("#9CF2FF"))
    hline(img, 16, 21, 12, hex_rgba("#FFE27A"))
    px(img, 29, 16, hex_rgba("#4AE868"))  # green power LED

    # 2. Keyboard & Mouse in front of CRT
    box_outline(img, 11, 19, 30, 23, hex_rgba("#DDD7C7"), OUTLINE)
    for kx in range(13, 29, 2):
        px(img, kx, 20, hex_rgba("#6A665E"))
        px(img, kx, 21, hex_rgba("#8A857C"))
    box_outline(img, 32, 20, 35, 23, hex_rgba("#E4DEC8"), OUTLINE)

    # 3. Scattered Paper Notes & Pencil (x=37..48, y=17..23)
    box_outline(img, 37, 17, 45, 22, CREAM_L, hex_rgba("#8A7B62"))
    hline(img, 39, 43, 19, hex_rgba("#7690A8"))
    hline(img, 39, 44, 20, hex_rgba("#7690A8"))
    box_outline(img, 42, 18, 49, 23, CREAM_M, hex_rgba("#8A7B62"))
    hline(img, 44, 47, 20, hex_rgba("#B86048"))
    # Tiny red pencil
    hline(img, 46, 50, 22, hex_rgba("#D94238"))

    # 4. Prominent Red-and-White Pokéball on Bronze Display Stand (x=50..60, y=9..21)
    # Display stand pedestal
    box_outline(img, 51, 18, 59, 21, GOLD_M, OUTLINE)
    hline(img, 52, 58, 19, GOLD_L)
    # Crisp 9x9 Pokéball orb
    ball_cx, ball_cy = 55, 13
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
    # Center button
    rect(img, ball_cx - 1, ball_cy - 1, ball_cx + 1, ball_cy + 1, OUTLINE)
    px(img, ball_cx, ball_cy, hex_rgba("#FFFFFF"))

    # 5. Warm Brass Desk Lamp (right corner: x=61..72, y=3..20)
    box_outline(img, 63, 17, 70, 20, GOLD_D, OUTLINE)
    hline(img, 64, 69, 18, GOLD_M)
    vline(img, 66, 11, 17, GOLD_D)
    vline(img, 67, 11, 17, GOLD_L)
    # Glowing amber-cream lampshade
    box_outline(img, 61, 4, 72, 12, GOLD_L, OUTLINE)
    rect(img, 62, 5, 71, 11, GOLD_L)
    hline(img, 63, 70, 5, GOLD_W)
    rect(img, 64, 7, 69, 10, GOLD_W)
    hline(img, 62, 71, 11, GOLD_M)

    # 6. Cozy Wooden Chair tucked slightly in front (x=22..38, y=28..45)
    box_outline(img, 24, 30, 36, 39, OAK_M, OUTLINE)
    hline(img, 25, 35, 31, OAK_H)
    rect(img, 26, 33, 34, 35, WALNUT_D)  # backrest cutout
    box_outline(img, 23, 38, 37, 42, OAK_L, OUTLINE)
    vline(img, 24, 42, 46, WALNUT_D)
    vline(img, 36, 42, 46, WALNUT_D)

    out = PROPS_DIR / "study_desk.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_bookshelf_plushies():
    # 40x56: Oak bookshelf loaded with colorful books + 3 tiny prehistoric plushies on top!
    img = Image.new("RGBA", (40, 56), (0, 0, 0, 0))
    rect(img, 2, 51, 37, 55, SHADOW_SOFT)
    # Main bookcase cabinet (y=14..53)
    box_outline(img, 3, 14, 36, 53, OAK_M, OUTLINE)
    hline(img, 4, 35, 15, OAK_H)
    hline(img, 4, 35, 16, OAK_L)
    # 3 recessed book shelves
    book_cols = [
        hex_rgba("#D64038"), hex_rgba("#3888C4"), hex_rgba("#48A858"),
        hex_rgba("#E4A838"), hex_rgba("#9054B8"), hex_rgba("#E07438"),
        hex_rgba("#42B4A8"), hex_rgba("#D85888"), hex_rgba("#EDE2C4"),
    ]
    for s_idx, sy in enumerate([19, 29, 39]):
        rect(img, 6, sy, 33, sy + 7, WALNUT_D)
        bx = 7
        bi = s_idx * 4
        while bx < 31:
            bw = 3 if (bi % 3 != 0) else 4
            bh = 6 if (bi % 2 == 0) else 7
            col = book_cols[bi % len(book_cols)]
            box_outline(img, bx, sy + (8 - bh), min(32, bx + bw - 1), sy + 7, col, OUTLINE)
            # Crisp gold spine detail
            px(img, bx + 1, sy + (8 - bh) + 2, GOLD_L)
            bx += bw
            bi += 1
        # Shelf ledge
        hline(img, 5, 34, sy + 8, OAK_L)
        hline(img, 5, 34, sy + 9, WALNUT_D)
    # Bottom cabinet doors
    box_outline(img, 6, 49, 19, 52, OAK_D, WALNUT_D)
    box_outline(img, 20, 49, 33, 52, OAK_D, WALNUT_D)
    px(img, 17, 50, GOLD_L)
    px(img, 22, 50, GOLD_L)

    # 3 Adorable Prehistoric Starter Plushies sitting right on top shelf (y=3..14)!
    # Left: Kindlony (warm crimson-orange dino plush)
    box_outline(img, 6, 5, 14, 14, hex_rgba("#E45434"), OUTLINE)
    rect(img, 8, 9, 12, 13, hex_rgba("#F4CC80"))
    px(img, 8, 7, OUTLINE)
    px(img, 12, 7, OUTLINE)
    px(img, 5, 11, hex_rgba("#FFE052"))  # tiny flame tail tuft
    # Center: Finnyx (sky-blue finned dino plush)
    box_outline(img, 16, 4, 24, 14, hex_rgba("#38A8E4"), OUTLINE)
    rect(img, 18, 9, 22, 13, hex_rgba("#DCF6FF"))
    px(img, 18, 7, OUTLINE)
    px(img, 22, 7, OUTLINE)
    px(img, 15, 7, GOLD_L)
    px(img, 25, 7, GOLD_L)
    # Right: Cycylo (leaf-green cycad dino plush)
    box_outline(img, 26, 5, 34, 14, hex_rgba("#52B848"), OUTLINE)
    rect(img, 28, 9, 32, 13, hex_rgba("#DCF4B0"))
    rect(img, 28, 2, 32, 5, hex_rgba("#76D458"))
    hline(img, 28, 32, 2, OUTLINE)
    px(img, 28, 7, OUTLINE)
    px(img, 32, 7, OUTLINE)

    out = PROPS_DIR / "bookshelf_plushies.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_wall_decor():
    # 1. Framed Region Map of KINDLE ISLES (44x32)
    m = Image.new("RGBA", (44, 32), (0, 0, 0, 0))
    # Shadow under frame
    rect(m, 2, 29, 43, 31, SHADOW_SOFT)
    # Ornate bronze-wood frame
    box_outline(m, 1, 2, 42, 29, WALNUT_M, OUTLINE)
    box_outline(m, 2, 3, 41, 28, GOLD_M, WALNUT_D)
    # Ocean parchment map canvas
    rect(m, 4, 5, 39, 26, hex_rgba("#2D6B8E"))
    for y in range(5, 27):
        for x in range(4, 40):
            if (x + y) % 6 == 0:
                px(m, x, y, hex_rgba("#387CA0"))
    # Stylized 5 Kindle Isles islands (emerald/ochre/volcanic peak/glacier)
    # Central Triassic island
    rect(m, 15, 13, 26, 20, hex_rgba("#62A854"))
    rect(m, 17, 14, 24, 18, hex_rgba("#84C466"))
    # Volcanic caldera peak
    rect(m, 19, 11, 23, 15, hex_rgba("#8A543E"))
    px(m, 21, 11, hex_rgba("#FF6A2A"))
    # West lagoon island
    rect(m, 7, 15, 12, 21, hex_rgba("#72B45E"))
    rect(m, 8, 17, 11, 19, hex_rgba("#D8B86A"))
    # East badlands island
    rect(m, 29, 14, 36, 21, hex_rgba("#B8884E"))
    rect(m, 31, 15, 34, 18, hex_rgba("#8E643C"))
    # North glacier isle
    rect(m, 18, 6, 25, 9, hex_rgba("#D4EEF8"))
    # Dotted red sea routes
    for rx in range(13, 30, 2):
        px(m, rx, 22, hex_rgba("#FFE07A"))
    # Tiny hanging brass wire & pin
    px(m, 21, 0, GOLD_L)
    px(m, 22, 0, GOLD_L)
    px(m, 19, 1, GOLD_D)
    px(m, 24, 1, GOLD_D)
    # Bottom brass nameplate bar
    rect(m, 12, 27, 31, 28, GOLD_L)
    out_m = PROPS_DIR / "map_kindle_isles.png"
    m.save(out_m)
    print(f"OK: {out_m} ({m.size})")

    # 2. Framed Painting of an Ancient Castle (38x32)
    c = Image.new("RGBA", (38, 32), (0, 0, 0, 0))
    rect(c, 2, 29, 37, 31, SHADOW_SOFT)
    box_outline(c, 1, 2, 36, 29, WALNUT_M, OUTLINE)
    box_outline(c, 2, 3, 35, 28, GOLD_M, WALNUT_D)
    # Warm golden-twilight sky inside painting
    for y in range(5, 27):
        t = (y - 5) / 21.0
        if t < 0.35:
            col = hex_rgba("#4A5C8C")
        elif t < 0.65:
            col = hex_rgba("#B8765A")
        else:
            col = hex_rgba("#E8B468")
        hline(c, 4, 33, y, col)
    # Rolling hills foreground
    rect(c, 4, 21, 33, 26, hex_rgba("#3B5C3E"))
    rect(c, 4, 23, 33, 26, hex_rgba("#2B4430"))
    # Distant stone castle silhouette with towers & spires!
    stone_d = hex_rgba("#4A4458")
    stone_m = hex_rgba("#766E84")
    stone_l = hex_rgba("#A89EB4")
    roof_c = hex_rgba("#8A3434")
    # Main keep
    rect(c, 12, 13, 25, 22, stone_m)
    vline(c, 12, 13, 22, stone_d)
    vline(c, 25, 13, 22, stone_d)
    # Left & right turrets
    rect(c, 9, 11, 13, 22, stone_l)
    rect(c, 24, 11, 28, 22, stone_l)
    # Center spire
    rect(c, 16, 8, 21, 15, stone_l)
    # Crimson peaked roofs
    for i in range(4):
        hline(c, 16 + i // 2, 21 - i // 2, 7 - i, roof_c)
    hline(c, 9, 13, 10, roof_c)
    hline(c, 10, 12, 9, roof_c)
    hline(c, 24, 28, 10, roof_c)
    hline(c, 25, 27, 9, roof_c)
    # Glowing castle windows & arched gate
    px(c, 11, 14, GOLD_L)
    px(c, 26, 14, GOLD_L)
    px(c, 18, 11, GOLD_W)
    px(c, 19, 11, GOLD_W)
    rect(c, 17, 18, 20, 22, OUTLINE)
    px(c, 18, 19, GOLD_M)
    # Corner frame rivets
    for rx, ry in [(2, 3), (35, 3), (2, 28), (35, 28)]:
        px(c, rx, ry, GOLD_L)
    out_c = PROPS_DIR / "painting_castle.png"
    c.save(out_c)
    print(f"OK: {out_c} ({c.size})")


def build_crt_tv_and_fern():
    # 1. CRT Television on low wooden stand with glowing screen (42x40)
    tv = Image.new("RGBA", (42, 40), (0, 0, 0, 0))
    rect(tv, 2, 35, 39, 39, SHADOW_SOFT)
    # Low wooden TV stand
    box_outline(tv, 3, 23, 38, 36, OAK_M, OUTLINE)
    hline(tv, 4, 37, 24, OAK_H)
    rect(tv, 6, 27, 35, 33, WALNUT_D)
    # Retro game console + controller inside cubby
    box_outline(tv, 8, 29, 20, 32, hex_rgba("#606878"), OUTLINE)
    px(tv, 18, 30, hex_rgba("#FF5444"))
    box_outline(tv, 23, 29, 32, 32, hex_rgba("#B4B8C4"), OUTLINE)
    px(tv, 25, 30, hex_rgba("#262A34"))
    px(tv, 29, 30, hex_rgba("#E04238"))
    # Bunny-ear antennas
    for i in range(6):
        px(tv, 16 - i, 5 - i, hex_rgba("#6A7080"))
        px(tv, 25 + i, 5 - i, hex_rgba("#6A7080"))
    # Retro CRT TV box
    box_outline(tv, 7, 5, 34, 24, hex_rgba("#383E4E"), OUTLINE)
    hline(tv, 8, 33, 6, hex_rgba("#586278"))
    # Glowing pixel screen showing an animated prehistoric battle scene!
    box_outline(tv, 10, 8, 28, 21, hex_rgba("#1A4260"), OUTLINE)
    rect(tv, 11, 9, 27, 15, hex_rgba("#58C4F0"))  # sky
    rect(tv, 11, 16, 27, 20, hex_rgba("#62B858"))  # meadow
    # Tiny glowing creatures on screen
    rect(tv, 13, 14, 16, 17, hex_rgba("#FF6838"))
    rect(tv, 22, 13, 25, 17, hex_rgba("#FFE258"))
    # Crisp CRT glass glint
    px(tv, 12, 10, hex_rgba("#FFFFFF"))
    px(tv, 13, 10, hex_rgba("#E4FAFF"))
    px(tv, 12, 11, hex_rgba("#E4FAFF"))
    # Right side dials & power LED
    rect(tv, 30, 9, 32, 11, hex_rgba("#7A8296"))
    rect(tv, 30, 13, 32, 15, hex_rgba("#7A8296"))
    px(tv, 31, 19, hex_rgba("#54F078"))
    out_tv = PROPS_DIR / "crt_tv_stand.png"
    tv.save(out_tv)
    print(f"OK: {out_tv} ({tv.size})")

    # 2. Potted Prehistoric Fern (26x34) — lush arching green fronds with soft deep-forest outline
    fern = Image.new("RGBA", (26, 34), (0, 0, 0, 0))
    rect(fern, 5, 29, 20, 33, SHADOW_SOFT)
    # Terracotta pot
    box_outline(fern, 6, 19, 19, 22, hex_rgba("#C8643B"), OUTLINE)
    hline(fern, 7, 18, 20, hex_rgba("#E48252"))
    box_outline(fern, 7, 22, 18, 31, hex_rgba("#B0522E"), OUTLINE)
    vline(fern, 8, 23, 30, hex_rgba("#CE6C42"))
    vline(fern, 17, 23, 30, hex_rgba("#823A20"))
    hline(fern, 8, 17, 19, WALNUT_D)
    # Lush graceful fern fronds radiating upward & outward from pot center (13, 18)
    leaf_out = hex_rgba("#173B22")
    g_d = hex_rgba("#236B34")
    g_m = hex_rgba("#3EA446")
    g_l = hex_rgba("#76D458")
    g_h = hex_rgba("#B6F07C")
    leaves = {}
    def stamp_leaf(cx, cy, r_x, r_y, col):
        for dy in range(-r_y, r_y + 1):
            for dx in range(-r_x, r_x + 1):
                if (dx * dx) / max(1, r_x * r_x) + (dy * dy) / max(1, r_y * r_y) <= 1.1:
                    nx, ny = cx + dx, cy + dy
                    if 1 <= nx < 25 and 1 <= ny < 19:
                        leaves[(nx, ny)] = col
    # Central tall plume
    for y, c in [(17, g_d), (15, g_m), (13, g_m), (11, g_l), (9, g_l), (7, g_h), (5, g_h)]:
        stamp_leaf(13, y, 2 if y > 8 else 1, 1, c)
    # 2 pairs of graceful arching lateral fern fronds
    for side in (-1, 1):
        # Lower wide arching frond
        for step, (ox, oy, c) in enumerate([(3, 16, g_d), (5, 14, g_m), (7, 13, g_l), (9, 14, g_l), (10, 15, g_h)]):
            stamp_leaf(13 + side * ox, oy, 1, 1, c)
        # Upper arching frond
        for step, (ox, oy, c) in enumerate([(2, 12, g_m), (4, 10, g_l), (6, 8, g_l), (8, 8, g_h), (9, 9, g_h)]):
            stamp_leaf(13 + side * ox, oy, 1, 1, c)
    for (x, y) in list(leaves.keys()):
        for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            if (x + ox, y + oy) not in leaves and y + oy < 19:
                px(fern, x + ox, y + oy, leaf_out)
    for (x, y), col in leaves.items():
        px(fern, x, y, col)
    out_f = PROPS_DIR / "potted_fern.png"
    fern.save(out_f)
    print(f"OK: {out_f} ({fern.size})")


def build_patchwork_bed_and_lamp():
    # 1. Warm Wooden Bed with Patchwork Quilt & Fluffy Pillow (58x44)
    bed = Image.new("RGBA", (58, 44), (0, 0, 0, 0))
    rect(bed, 2, 38, 55, 43, SHADOW_SOFT)
    # Ornate wooden headboard (top: y=2..14)
    box_outline(bed, 3, 4, 54, 15, OAK_M, OUTLINE)
    hline(bed, 4, 53, 5, OAK_H)
    for sx in range(8, 52, 6):
        vline(bed, sx, 6, 13, WALNUT_D)
    # Corner bedposts with gold finials
    box_outline(bed, 2, 2, 6, 16, WALNUT_M, OUTLINE)
    box_outline(bed, 51, 2, 55, 16, WALNUT_M, OUTLINE)
    px(bed, 4, 3, GOLD_L)
    px(bed, 53, 3, GOLD_L)
    # Bed frame side rails & footboard
    box_outline(bed, 3, 14, 54, 39, WALNUT_M, OUTLINE)
    # Crisp white mattress & folded sheet top
    box_outline(bed, 5, 14, 52, 22, CREAM_L, OUTLINE)
    hline(bed, 6, 51, 21, CREAM_D)
    # Plump pillows (2 cozy pillows side by side)
    for px0 in (8, 30):
        box_outline(bed, px0, 11, px0 + 19, 19, CREAM_L, hex_rgba("#8A7E6E"))
        hline(bed, px0 + 2, px0 + 17, 12, hex_rgba("#FFFFFF"))
        hline(bed, px0 + 2, px0 + 17, 18, CREAM_D)
    # Handcrafted Patchwork Quilt (warm crimson, amber, teal, cream stitched squares!)
    quilt_palette = [
        hex_rgba("#C84434"), hex_rgba("#E4A842"), hex_rgba("#387C88"), hex_rgba("#E8D6B0"),
        hex_rgba("#D87236"), hex_rgba("#4E8E5A"), hex_rgba("#B43844"), hex_rgba("#D49B3E"),
    ]
    qx0, qy0 = 5, 21
    sq_w, sq_h = 8, 6
    for r in range(3):
        for c in range(6):
            x0 = qx0 + c * sq_w
            y0 = qy0 + r * sq_h
            col = quilt_palette[(r * 3 + c) % len(quilt_palette)]
            box_outline(bed, x0, y0, x0 + sq_w - 1, y0 + sq_h - 1, col, WALNUT_D)
            # Subtle highlight & stitch dot
            hline(bed, x0 + 1, x0 + sq_w - 2, y0 + 1, tuple(min(255, ch + 22) for ch in col[:3]) + (255,))
            px(bed, x0 + sq_w // 2, y0 + sq_h // 2, CREAM_L)
    # Folded quilt top cream cuff
    box_outline(bed, 5, 20, 52, 22, CREAM_M, WALNUT_D)
    hline(bed, 6, 51, 20, CREAM_L)
    # Footboard wood rail + sturdy legs
    box_outline(bed, 2, 36, 55, 41, OAK_M, OUTLINE)
    hline(bed, 3, 54, 37, OAK_H)
    box_outline(bed, 2, 34, 6, 42, WALNUT_M, OUTLINE)
    box_outline(bed, 51, 34, 55, 42, WALNUT_M, OUTLINE)
    px(bed, 4, 35, GOLD_L)
    px(bed, 53, 35, GOLD_L)
    out_bed = PROPS_DIR / "patchwork_bed.png"
    bed.save(out_bed)
    print(f"OK: {out_bed} ({bed.size})")

    # 2. Bedside Table with Glowing Warm Lamp (24x36)
    tbl = Image.new("RGBA", (24, 36), (0, 0, 0, 0))
    rect(tbl, 3, 31, 20, 35, SHADOW_SOFT)
    # Wooden nightstand
    box_outline(tbl, 4, 17, 19, 32, OAK_M, OUTLINE)
    hline(tbl, 5, 18, 18, OAK_H)
    box_outline(tbl, 6, 21, 17, 26, OAK_L, WALNUT_D)
    hline(tbl, 11, 12, 23, GOLD_L)  # brass knob
    box_outline(tbl, 6, 28, 17, 31, WALNUT_D, OUTLINE)
    # Warm glowing bedside lamp
    box_outline(tbl, 9, 15, 14, 18, GOLD_D, OUTLINE)
    vline(tbl, 11, 11, 15, GOLD_M)
    vline(tbl, 12, 11, 15, GOLD_L)
    # Glowing warm cream/amber lamp shade
    box_outline(tbl, 6, 3, 17, 12, GOLD_L, OUTLINE)
    rect(tbl, 7, 4, 16, 11, GOLD_L)
    rect(tbl, 8, 5, 15, 10, GOLD_W)
    hline(tbl, 7, 16, 11, GOLD_M)
    out_t = PROPS_DIR / "bedside_lamp_table.png"
    tbl.save(out_t)
    print(f"OK: {out_t} ({tbl.size})")


def build_timber_stairs():
    # 56x56: Detailed timber staircase descending right/down to 1F with walnut railings & balusters!
    img = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
    # Recessed dark stairwell void
    box_outline(img, 2, 4, 53, 51, hex_rgba("#160E0B"), OUTLINE)
    # 6 warm descending oak steps (left -> right)
    step_shades = [OAK_H, OAK_L, OAK_M, OAK_D, WALNUT_L, WALNUT_M]
    for si in range(6):
        sx0 = 4 + si * 8
        sx1 = min(51, sx0 + 7)
        col = step_shades[si]
        box_outline(img, sx0, 8, sx1, 43, col, OUTLINE)
        vline(img, sx0 + 1, 9, 42, tuple(min(255, c + 18) for c in col[:3]) + (255,))
        vline(img, sx1 - 1, 9, 42, WALNUT_D)
        # Subtle wood plank lines across tread
        for py in range(14, 42, 8):
            hline(img, sx0 + 1, sx1 - 1, py, WALNUT_D)
    # North upper handrail + turned balusters
    box_outline(img, 2, 2, 53, 8, WALNUT_M, OUTLINE)
    hline(img, 3, 52, 3, WALNUT_L)
    # South lower timber staircase railing with visible balusters & sturdy newel posts!
    box_outline(img, 2, 40, 53, 45, WALNUT_M, OUTLINE)
    hline(img, 3, 52, 41, WALNUT_L)
    for bx in range(8, 50, 7):
        box_outline(img, bx, 45, bx + 2, 52, OAK_D, OUTLINE)
    # Bottom rail base
    box_outline(img, 2, 50, 53, 54, WALNUT_D, OUTLINE)
    # Sturdy left & right newel posts with gold cap studs
    for nx in (1, 49):
        box_outline(img, nx, 36, nx + 5, 54, WALNUT_M, OUTLINE)
        hline(img, nx + 1, nx + 4, 37, OAK_L)
        px(img, nx + 2, 38, GOLD_L)
        px(img, nx + 3, 38, GOLD_L)
    out = PROPS_DIR / "timber_stairs.png"
    img.save(out)
    print(f"OK: {out} ({img.size})")


def build_windows():
    # Multi-paned 4-pane wooden window with cream curtains tied with amber ribbons (54x42)
    configs = {
        "window_day": [hex_rgba("#76C8F4"), hex_rgba("#A8E2FF"), hex_rgba("#FFF2C2"), hex_rgba("#FFE088")],
        "window_dusk": [hex_rgba("#4C4A88"), hex_rgba("#B45C5E"), hex_rgba("#F09448"), hex_rgba("#FFD26E")],
        "window_night": [hex_rgba("#0E1838"), hex_rgba("#182854"), hex_rgba("#243A72"), hex_rgba("#304C8A")],
    }
    for name, sky_bands in configs.items():
        w = Image.new("RGBA", (54, 42), (0, 0, 0, 0))
        # Shadow under sill
        rect(w, 2, 38, 51, 41, SHADOW_SOFT)
        # Outer timber window frame
        box_outline(w, 4, 2, 49, 36, WALNUT_M, OUTLINE)
        hline(w, 5, 48, 3, WALNUT_L)
        # Sky gradient inside window panes
        for py in range(5, 34):
            idx = min(3, int((py - 5) / 29.0 * 4.0))
            hline(w, 7, 46, py, sky_bands[idx])
        if name == "window_night":
            # Crisp stars + crescent moon!
            for sx, sy in [(13, 9), (21, 12), (34, 8), (40, 15), (15, 24), (37, 26)]:
                px(w, sx, sy, GOLD_W)
            # Crescent moon
            for dx, dy in [(0, -2), (1, -2), (-1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1), (0, 2), (1, 2)]:
                px(w, 35 + dx, 12 + dy, GOLD_L)
        else:
            # Soft drifting pixel clouds & warm sunlight reflection
            rect(w, 12, 11, 20, 13, CREAM_L)
            rect(w, 14, 10, 18, 11, hex_rgba("#FFFFFF"))
            rect(w, 30, 15, 40, 17, CREAM_L)
        # Multi-paned wooden mullions (crossbars)
        rect(w, 25, 4, 28, 34, WALNUT_M)
        vline(w, 25, 4, 34, OUTLINE)
        vline(w, 26, 4, 34, OAK_L)
        vline(w, 28, 4, 34, OUTLINE)
        rect(w, 6, 18, 47, 21, WALNUT_M)
        hline(w, 6, 47, 18, OUTLINE)
        hline(w, 6, 47, 19, OAK_L)
        hline(w, 6, 47, 21, OUTLINE)
        # Cozy tied-back cream curtains on left & right edges
        for side in ("L", "R"):
            for y in range(4, 36):
                # Pinched inward near tieback at y=22
                pinch = 3 if 19 <= y <= 25 else (1 if 15 <= y <= 29 else 0)
                cw = 8 - pinch
                if side == "L":
                    rect(w, 5, y, 5 + cw, y, CREAM_M)
                    px(w, 5 + cw, y, OUTLINE)
                    px(w, 6, y, CREAM_L)
                    if cw >= 5:
                        px(w, 5 + cw - 2, y, CREAM_D)
                else:
                    rect(w, 48 - cw, y, 48, y, CREAM_M)
                    px(w, 48 - cw, y, OUTLINE)
                    px(w, 47, y, CREAM_L)
                    if cw >= 5:
                        px(w, 48 - cw + 2, y, CREAM_D)
            # Amber curtain tieback ribbon
            if side == "L":
                rect(w, 5, 21, 10, 23, GOLD_M)
                hline(w, 5, 10, 21, GOLD_L)
            else:
                rect(w, 43, 21, 48, 23, GOLD_M)
                hline(w, 43, 48, 21, GOLD_L)
        # Wooden curtain rod + bottom window sill
        box_outline(w, 1, 1, 52, 4, WALNUT_D, OUTLINE)
        hline(w, 2, 51, 2, GOLD_M)
        box_outline(w, 2, 34, 51, 39, OAK_M, OUTLINE)
        hline(w, 3, 50, 35, OAK_H)
        out = PROPS_DIR / f"{name}.png"
        w.save(out)
        print(f"OK: {out} ({w.size})")


def build_woven_rug_and_chest():
    # 1. Warm Woven Area Rug with geometric border & fringe tassels (112x68)
    rug = Image.new("RGBA", (112, 68), (0, 0, 0, 0))
    # Subtle drop shadow
    rect(rug, 5, 3, 106, 65, (28, 16, 10, 72))
    # Woven fringe tassels left & right
    for fy in range(6, 62, 3):
        hline(rug, 1, 4, fy, CREAM_M)
        hline(rug, 107, 110, fy, CREAM_M)
        px(rug, 1, fy, CREAM_D)
        px(rug, 110, fy, CREAM_D)
    # Main rug body (terracotta crimson + indigo + amber gold bands)
    box_outline(rug, 5, 3, 106, 64, hex_rgba("#A6382E"), OUTLINE)
    box_outline(rug, 8, 6, 103, 61, hex_rgba("#273A58"), hex_rgba("#E0AA46"))
    box_outline(rug, 12, 10, 99, 57, hex_rgba("#B84636"), hex_rgba("#E8C472"))
    # Subtle woven thread texture
    for y in range(11, 57):
        for x in range(13, 99):
            if (x + y) % 4 == 0:
                px(rug, x, y, hex_rgba("#CA5642"))
    # Geometric pixel diamond medallions along center
    cx, cy = 55, 33
    for rad, col in [(18, hex_rgba("#E8C472")), (15, hex_rgba("#273A58")), (10, hex_rgba("#D88E36")), (5, hex_rgba("#F5E2B0"))]:
        for dy in range(-rad, rad + 1):
            span = int((rad - abs(dy)) * 1.45)
            hline(rug, cx - span, cx + span, cy + dy, col)
    # Side diamond accents
    for ax in (27, 84):
        for dy in range(-7, 8):
            span = 7 - abs(dy)
            hline(rug, ax - span, ax + span, cy + dy, hex_rgba("#E8C472") if abs(dy) > 3 else hex_rgba("#273A58"))
    out_r = PROPS_DIR / "woven_rug.png"
    rug.save(out_r)
    print(f"OK: {out_r} ({rug.size})")

    # 2. Warm Oak & Brass Expedition Chest (32x24)
    ch = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
    rect(ch, 2, 20, 29, 23, SHADOW_SOFT)
    box_outline(ch, 3, 4, 28, 21, OAK_M, OUTLINE)
    hline(ch, 4, 27, 5, OAK_H)
    hline(ch, 4, 27, 10, OUTLINE)
    hline(ch, 4, 27, 11, WALNUT_L)
    # Vertical brass straps
    for sx in (7, 23):
        rect(ch, sx, 4, sx + 2, 21, GOLD_D)
        vline(ch, sx + 1, 5, 20, GOLD_L)
    # Center brass clasp
    box_outline(ch, 14, 9, 17, 14, GOLD_L, OUTLINE)
    px(ch, 15, 12, OUTLINE)
    out_ch = PROPS_DIR / "storage_chest.png"
    ch.save(out_ch)
    print(f"OK: {out_ch} ({ch.size})")


def build_ui_9patch_frames():
    # 1. RestBedDialog Panel: Dark navy-blue background + ornate gold-and-bronze pixel border (48x48, margin 12)
    p = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    NAVY_BG = hex_rgba("#101A33", 248)
    NAVY_IN = hex_rgba("#162344", 248)
    DARK_OUT = hex_rgba("#090D18", 255)
    BRONZE_D = hex_rgba("#6E4822")
    BRONZE_M = hex_rgba("#9E6E35")
    BRONZE_L = hex_rgba("#D6A24C")
    GOLD_HI = hex_rgba("#FFE282")

    # Outer dark outline
    box_outline(p, 0, 0, 47, 47, NAVY_BG, DARK_OUT)
    # Bronze bevel frame
    box_outline(p, 1, 1, 46, 46, NAVY_BG, BRONZE_D)
    box_outline(p, 2, 2, 45, 45, NAVY_BG, BRONZE_M)
    box_outline(p, 3, 3, 44, 44, NAVY_BG, BRONZE_L)
    box_outline(p, 4, 4, 43, 43, NAVY_BG, BRONZE_D)
    box_outline(p, 5, 5, 42, 42, NAVY_BG, DARK_OUT)
    # Subtle inner filigree hairline
    box_outline(p, 7, 7, 40, 40, NAVY_BG, hex_rgba("#3D5378"))
    rect(p, 8, 8, 39, 39, NAVY_IN)
    # Ornate gold corner clasps (4 corners)
    corners = [(1, 1, 1, 1), (46, 1, -1, 1), (1, 46, 1, -1), (46, 46, -1, -1)]
    for cx, cy, dx, dy in corners:
        for i in range(8):
            px(p, cx + dx * i, cy + dy * 1, GOLD_HI if i < 6 else BRONZE_L)
            px(p, cx + dx * 1, cy + dy * i, GOLD_HI if i < 6 else BRONZE_L)
            px(p, cx + dx * i, cy + dy * 2, BRONZE_L)
            px(p, cx + dx * 2, cy + dy * i, BRONZE_L)
        # Corner gold diamond jewel
        px(p, cx + dx * 3, cy + dy * 3, GOLD_HI)
        px(p, cx + dx * 4, cy + dy * 3, GOLD_W)
        px(p, cx + dx * 3, cy + dy * 4, GOLD_W)
        px(p, cx + dx * 4, cy + dy * 4, GOLD_HI)
        # Corner notches
        px(p, cx - dx, cy - dy, (0, 0, 0, 0))
    # Subtle horizontal gold mid-edge accents
    hline(p, 20, 27, 2, GOLD_HI)
    hline(p, 20, 27, 45, GOLD_HI)
    p.save(FRAMES_DIR / "rest_dialog_bronze_navy_9p.png")

    # 2. Option buttons (32x24, margin 6): Active Gold, Muted Gold, Coral Cancel
    btn_specs = [
        ("rest_btn_gold_active_9p.png", hex_rgba("#1E2C4E"), hex_rgba("#293C66"), hex_rgba("#FFE272"), hex_rgba("#F2B63D")),
        ("rest_btn_gold_muted_9p.png",  hex_rgba("#131D36"), hex_rgba("#182544"), hex_rgba("#9E7D3F"), hex_rgba("#6E5428")),
        ("rest_btn_coral_cancel_9p.png", hex_rgba("#2A1824"), hex_rgba("#381E2C"), hex_rgba("#E86A5E"), hex_rgba("#A8423B")),
    ]
    for fname, bg, bg_hi, rim_hi, rim_d in btn_specs:
        b = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
        box_outline(b, 0, 0, 31, 23, bg, DARK_OUT)
        box_outline(b, 1, 1, 30, 22, bg, rim_hi)
        box_outline(b, 2, 2, 29, 21, bg, rim_d)
        hline(b, 3, 28, 3, bg_hi)
        # Crisp corner rivets
        for rx, ry in [(2, 2), (29, 2), (2, 21), (29, 21)]:
            px(b, rx, ry, rim_hi)
        # Clean notched pixel corners
        for nx, ny in [(0, 0), (31, 0), (0, 23), (31, 23)]:
            px(b, nx, ny, (0, 0, 0, 0))
        b.save(FRAMES_DIR / fname)
    print(f"OK: UI 9-patch frames written to {FRAMES_DIR}")


def main():
    build_tileset_atlas()
    build_study_desk()
    build_bookshelf_plushies()
    build_wall_decor()
    build_crt_tv_and_fern()
    build_patchwork_bed_and_lamp()
    build_timber_stairs()
    build_windows()
    build_woven_rug_and_chest()
    build_ui_9patch_frames()


if __name__ == "__main__":
    main()
