#!/usr/bin/env python3
"""
Amber Epoch — Bicycle & Pokérus Asset Generator (tools/gen_bike_and_pokerus_assets.py).

1. Ports authentic Pokémon Bicycle BGM (bgm_bicycle.ogg) and Bike Bell SFX (bike_bell.ogg).
2. Composites crisp 320x320 (4x4, 80x80 cell) Gen 5 HD-2D Riding Bicycle sprite sheets
   (player_female_bike.png & player_male_bike.png) directly from the existing walk sheets
   so character face, hair, and outfit match 1:1 on a handcrafted pixel-art Paleo-Bike.
3. Generates crisp TEXTURE_FILTER_NEAREST pixel-art dust puff (bike_dust_puff.png) and
   Pokérus cured Amber-Mark smiley icon (pokerus_cured_mark.png).
"""

from __future__ import annotations

import math
import shutil
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CHAR_DIR = ROOT / "assets" / "characters" / "bw2"
VFX_DIR = ROOT / "assets" / "vfx"
UI_DIR = ROOT / "assets" / "ui"
BGM_DIR = ROOT / "assets" / "audio" / "bgm"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"

SRC_BIKE_BGM = Path(r"D:\InfiniteFusion2\Audio\BGM\bicycle.ogg")
SRC_BIKE_SFX = Path(r"D:\InfiniteFusion2\Audio\SE\bike.ogg")

# Palette matching Aurora's warm Gen 5 HD-2D outline & amber-crimson accents
INK = (34, 24, 30, 255)
TIRE_DARK = (40, 44, 54, 255)
TIRE_MID = (64, 70, 84, 255)
RIM_SILVER = (188, 198, 212, 255)
RIM_BRIGHT = (232, 238, 246, 255)
SPOKE_COL = (140, 152, 168, 255)
FRAME_DARK = (146, 38, 36, 255)
FRAME_MID = (206, 58, 48, 255)
FRAME_HI = (242, 108, 82, 255)
GOLD_DARK = (164, 114, 38, 255)
GOLD_MID = (228, 174, 68, 255)
GOLD_HI = (255, 224, 128, 255)
SADDLE_DARK = (86, 48, 30, 255)
SADDLE_MID = (132, 78, 46, 255)
HANDLE_DARK = (92, 100, 114, 255)
HANDLE_HI = (212, 220, 230, 255)
BOOT_DARK = (58, 38, 32, 255)
BOOT_MID = (92, 62, 48, 255)
HEADLAMP_GLOW = (255, 236, 154, 255)
TAIL_RED = (246, 76, 68, 255)


def put(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def line_px(img: Image.Image, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int, int], thick: int = 1) -> None:
    dx = abs(x1 - x0)
    dy = abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    x, y = x0, y0
    while True:
        if thick <= 1:
            put(img, x, y, col)
        else:
            for oy in range(thick):
                for ox in range(thick):
                    put(img, x + ox, y + oy, col)
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x += sx
        if e2 < dx:
            err += dx
            y += sy


def draw_side_wheel(canvas: Image.Image, cx: int, cy: int, r: int, phase: int) -> None:
    """Crisp pixel-art spoked bicycle wheel at 40x40 logical resolution."""
    # Outer ink + rubber tire + metallic rim
    for y in range(cy - r - 1, cy + r + 2):
        for x in range(cx - r - 1, cx + r + 2):
            d = math.hypot(x - cx, y - cy)
            if r + 0.10 < d <= r + 0.90:
                put(canvas, x, y, INK)
            elif r - 1.1 <= d <= r + 0.10:
                put(canvas, x, y, TIRE_MID if y < cy else TIRE_DARK)
            elif r - 2.05 <= d < r - 1.1:
                put(canvas, x, y, RIM_BRIGHT if y < cy else RIM_SILVER)

    # Rotating spokes across 4 frames (0°, 45°, 90°, 135°)
    angles = [phase * (math.pi / 4.0) + k * (math.pi / 2.0) for k in range(4)]
    for ang in angles:
        sx = int(round(cx + math.cos(ang) * (r - 2.1)))
        sy = int(round(cy + math.sin(ang) * (r - 2.1)))
        line_px(canvas, cx, cy, sx, sy, SPOKE_COL)

    # Brass wheel hub
    put(canvas, cx, cy, GOLD_HI)
    put(canvas, cx + 1, cy, GOLD_DARK)
    put(canvas, cx, cy + 1, GOLD_DARK)


def draw_thin_wheel(canvas: Image.Image, cx: int, cy: int, half_h: int, phase: int) -> None:
    """Front/rear narrow vertical wheel for Down/Up views with animated tread notches."""
    for y in range(cy - half_h - 1, cy + half_h + 2):
        for x in range(cx - 2, cx + 3):
            if y == cy - half_h - 1 or y == cy + half_h + 1 or x == cx - 2 or x == cx + 2:
                if abs(x - cx) <= 1 or abs(y - cy) <= half_h - 1:
                    put(canvas, x, y, INK)
            else:
                if abs(x - cx) == 1:
                    put(canvas, x, y, TIRE_DARK)
                else:
                    # Scrolling tire tread band so wheel visibly rolls!
                    tread = ((y + phase) % 3) == 0
                    put(canvas, x, y, RIM_SILVER if tread else TIRE_MID)


def build_side_bike_layers(frame_idx: int) -> tuple[Image.Image, Image.Image]:
    """
    Returns (back_layer_80x80, front_layer_80x80) for Left-facing bicycle (Row 1).
    Drawn at 40x40 logical art pixels and nearest-upscaled 2x -> 80x80.
    """
    back = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    front = Image.new("RGBA", (40, 40), (0, 0, 0, 0))

    # Ground line at y = 37 (maps to y = 74..76 in 80x80 matching walk sheet feet!)
    r = 6
    front_wx, front_wy = 10, 31
    rear_wx, rear_wy = 30, 31
    crank_x, crank_y = 21, 31
    seat_x, seat_y = 24, 22
    stem_x, stem_y = 13, 21

    # Back layer: Wheels, frame, saddle, rear pedal
    draw_side_wheel(back, front_wx, front_wy, r, frame_idx)
    draw_side_wheel(back, rear_wx, rear_wy, r, frame_idx)

    # Rear & front mudguard fenders
    for fx, fy in [(front_wx, front_wy), (rear_wx, rear_wy)]:
        for ang_deg in range(215, 325, 10):
            rad = math.radians(ang_deg)
            gx = int(round(fx + math.cos(rad) * (r + 1.0)))
            gy = int(round(fy + math.sin(rad) * (r + 1.0)))
            put(back, gx, gy, GOLD_MID)
            put(back, gx, gy - 1, INK)

    # Crimson & amber-gold Paleo-Bike tubular diamond frame (ink border then fill)
    tubes = [
        (rear_wx, rear_wy, crank_x, crank_y),
        (rear_wx, rear_wy, seat_x, seat_y + 2),
        (crank_x, crank_y, seat_x, seat_y),
        (crank_x, crank_y, stem_x + 1, stem_y + 4),
        (seat_x, seat_y + 2, stem_x + 1, stem_y + 2),
        (front_wx, front_wy, stem_x, stem_y),
    ]
    for x0, y0, x1, y1 in tubes:
        line_px(back, x0, y0 - 1, x1, y1 - 1, INK)
        line_px(back, x0, y0 + 1, x1, y1 + 1, INK)
        line_px(back, x0 - 1, y0, x1 - 1, y1, INK)
        line_px(back, x0 + 1, y0, x1 + 1, y1, INK)
    for x0, y0, x1, y1 in tubes:
        line_px(back, x0, y0, x1, y1, FRAME_MID)
    # Highlight top tube & fork
    line_px(back, seat_x - 1, seat_y + 2, stem_x + 2, stem_y + 2, FRAME_HI)
    line_px(back, front_wx, front_wy - 1, stem_x, stem_y, GOLD_MID)

    # Leather saddle
    for sx in range(seat_x - 2, seat_x + 4):
        put(back, sx, seat_y - 1, INK)
        put(back, sx, seat_y, SADDLE_MID)
        put(back, sx, seat_y + 1, SADDLE_DARK)
    put(back, seat_x - 3, seat_y, INK)
    put(back, seat_x + 4, seat_y, INK)

    # Brass chainring at crank
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if dx * dx + dy * dy <= 4:
                put(back, crank_x + dx, crank_y + dy, GOLD_MID if (dx + dy) <= 0 else GOLD_DARK)
    put(back, crank_x, crank_y, INK)

    # Glowing amber headlamp & silver handlebars (in front layer so rider hands grip cleanly)
    # Handlebar stem + swept grip
    line_px(front, stem_x, stem_y + 1, stem_x + 2, stem_y - 2, INK, 2)
    line_px(front, stem_x, stem_y + 1, stem_x + 2, stem_y - 2, HANDLE_HI, 1)
    # Grip bar
    for gx in range(stem_x + 1, stem_x + 5):
        put(front, gx, stem_y - 3, INK)
        put(front, gx, stem_y - 2, HANDLE_DARK)
        put(front, gx, stem_y - 1, INK)
    # Tiny golden Bike Bell perched on handlebar!
    put(front, stem_x + 2, stem_y - 4, INK)
    put(front, stem_x + 2, stem_y - 3, GOLD_HI)
    # Front Amber Headlamp
    put(front, stem_x - 2, stem_y + 1, INK)
    put(front, stem_x - 1, stem_y, INK)
    put(front, stem_x - 1, stem_y + 1, HEADLAMP_GLOW)
    put(front, stem_x - 1, stem_y + 2, GOLD_MID)

    # Animated pedal crank arm + rider's outer boot pumping in a crisp circle!
    ang = frame_idx * (math.pi / 2.0) + 0.35
    px = int(round(crank_x + math.cos(ang) * 3.0))
    py = int(round(crank_y + math.sin(ang) * 3.0))
    line_px(front, crank_x, crank_y, px, py, HANDLE_HI)
    # Pedal + boot
    for bx in range(px - 2, px + 2):
        put(front, bx, py + 1, INK)
        put(front, bx, py, BOOT_MID)
        put(front, bx, py - 1, BOOT_DARK)
    put(front, px - 2, py, INK)
    put(front, px + 2, py, INK)
    # Leg/knee connecting saddle area to pumping boot
    knee_x = int(round((seat_x - 1 + px) * 0.5 - 2.0))
    knee_y = int(round((seat_y + 3 + py) * 0.5 - 1.0))
    line_px(front, seat_x - 1, seat_y + 3, knee_x, knee_y, INK, 2)
    line_px(front, knee_x, knee_y, px, py - 1, INK, 2)
    line_px(front, seat_x - 1, seat_y + 3, knee_x, knee_y, (64, 72, 86, 255), 1)
    line_px(front, knee_x, knee_y, px, py - 1, BOOT_MID, 1)

    return (
        back.resize((80, 80), Image.Resampling.NEAREST),
        front.resize((80, 80), Image.Resampling.NEAREST),
    )


def build_front_bike_layers(frame_idx: int) -> tuple[Image.Image, Image.Image]:
    """Down-facing bicycle (Row 0): front wheel, fork, wide handlebars, headlamp, pedaling boots."""
    back = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    front = Image.new("RGBA", (40, 40), (0, 0, 0, 0))

    # Rear mudguard/frame hint behind legs
    for x in range(17, 23):
        put(back, x, 27, FRAME_DARK)
        put(back, x, 28, FRAME_DARK)

    # Pedaling boots alternating left/right height across 4 frames!
    left_y = 33 if frame_idx in (0, 1) else 31
    right_y = 31 if frame_idx in (0, 1) else 33
    for bx, by in [(15, left_y), (24, right_y)]:
        for dx in range(-2, 3):
            put(front, bx + dx, by - 1, INK)
            put(front, bx + dx, by, BOOT_MID)
            put(front, bx + dx, by + 1, BOOT_DARK)
            put(front, bx + dx, by + 2, INK)
        put(front, bx - 2, by, INK)
        put(front, bx + 2, by, INK)

    # Front narrow wheel centered at x=19..20, bottom y=37
    draw_thin_wheel(front, 20, 32, 5, frame_idx)

    # Front fork & crimson stem
    line_px(front, 18, 28, 19, 22, INK, 2)
    line_px(front, 22, 28, 21, 22, INK, 2)
    line_px(front, 18, 28, 19, 22, FRAME_MID, 1)
    line_px(front, 22, 28, 21, 22, FRAME_MID, 1)
    # Wide handlebars + grips + brass bell + glowing headlamp
    for x in range(11, 30):
        put(front, x, 20, INK)
        put(front, x, 21, HANDLE_HI if 14 <= x <= 26 else HANDLE_DARK)
        put(front, x, 22, INK)
    # Brass bell on left bar
    put(front, 15, 19, GOLD_HI)
    put(front, 16, 19, GOLD_DARK)
    # Center amber headlamp
    for y in range(21, 24):
        for x in range(19, 22):
            put(front, x, y, INK)
    put(front, 20, 22, HEADLAMP_GLOW)
    put(front, 20, 23, GOLD_MID)

    return (
        back.resize((80, 80), Image.Resampling.NEAREST),
        front.resize((80, 80), Image.Resampling.NEAREST),
    )


def build_back_bike_layers(frame_idx: int) -> tuple[Image.Image, Image.Image]:
    """Up-facing bicycle (Row 3): handlebars ahead, rear crimson fender, tail light & rolling rear wheel."""
    back = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    front = Image.new("RGBA", (40, 40), (0, 0, 0, 0))

    # Wide handlebar ends peeking past torso
    for x in list(range(11, 15)) + list(range(26, 30)):
        put(back, x, 20, INK)
        put(back, x, 21, HANDLE_DARK)
        put(back, x, 22, INK)

    # Alternating boots on pedals
    left_y = 33 if frame_idx in (0, 1) else 31
    right_y = 31 if frame_idx in (0, 1) else 33
    for bx, by in [(15, left_y), (24, right_y)]:
        for dx in range(-2, 2):
            put(front, bx + dx, by, BOOT_DARK)
            put(front, bx + dx, by + 1, INK)

    # Rear rolling wheel in foreground
    draw_thin_wheel(front, 20, 32, 5, frame_idx)

    # Rear crimson fender + glowing tail reflector + leather saddle rear
    for x in range(18, 23):
        put(front, x, 26, INK)
        put(front, x, 27, FRAME_MID)
        put(front, x, 28, FRAME_DARK)
    put(front, 20, 27, TAIL_RED)
    for x in range(17, 24):
        put(front, x, 24, INK)
        put(front, x, 25, SADDLE_DARK)

    return (
        back.resize((80, 80), Image.Resampling.NEAREST),
        front.resize((80, 80), Image.Resampling.NEAREST),
    )


def generate_bike_sheet(walk_png: Path, out_png: Path) -> None:
    walk = Image.open(walk_png).convert("RGBA")
    sheet = Image.new("RGBA", (320, 320), (0, 0, 0, 0))

    for row in range(4):
        for col in range(4):
            src_cell = walk.crop((col * 80, row * 80, (col + 1) * 80, (row + 1) * 80))
            # Extract rider torso, head & seated hem (keep crisp top 60px, trim standing boots)
            rider = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
            crop_h = 60 if row in (1, 2) else 58
            rider.paste(src_cell.crop((0, 0, 80, crop_h)), (0, 0))

            bob_y = -2 if (col % 2 == 1) else 0
            cell = Image.new("RGBA", (80, 80), (0, 0, 0, 0))

            if row == 0:
                back_l, front_l = build_front_bike_layers(col)
                cell.alpha_composite(back_l, (0, 0))
                cell.alpha_composite(rider, (0, -2 + bob_y))
                cell.alpha_composite(front_l, (0, 0))
            elif row == 1:
                back_l, front_l = build_side_bike_layers(col)
                cell.alpha_composite(back_l, (0, 0))
                # Rider sits naturally on leather saddle leaning slightly toward handlebars
                cell.alpha_composite(rider, (4, -2 + bob_y))
                cell.alpha_composite(front_l, (0, 0))
            elif row == 2:
                # Mirror Left bike cleanly for Right riding profile!
                back_l, front_l = build_side_bike_layers(col)
                back_r = back_l.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                front_r = front_l.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                cell.alpha_composite(back_r, (0, 0))
                cell.alpha_composite(rider, (-4, -2 + bob_y))
                cell.alpha_composite(front_r, (0, 0))
            else:
                back_l, front_l = build_back_bike_layers(col)
                cell.alpha_composite(back_l, (0, 0))
                cell.alpha_composite(rider, (0, -2 + bob_y))
                cell.alpha_composite(front_l, (0, 0))

            # Clean strict binary alpha (zero semi-transparent halo fringe!)
            px = cell.load()
            for y in range(80):
                for x in range(80):
                    r, g, b, a = px[x, y]
                    px[x, y] = (r, g, b, 255) if a >= 140 else (0, 0, 0, 0)

            sheet.paste(cell, (col * 80, row * 80))

    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png)
    print(f"[ART] Generated {out_png} ({sheet.size[0]}x{sheet.size[1]})")


def generate_dust_puff(out_png: Path) -> None:
    """Crisp 16x16 warm sandstone pixel-art dust puff for Bicycle rear-wheel trail."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    # Layered warm cream/sandstone cloud puffs with subtle darker underside
    puffs = [
        (7.5, 8.5, 5.2, (196, 178, 146, 255)),
        (5.5, 9.0, 3.6, (218, 202, 172, 255)),
        (10.0, 9.0, 3.5, (214, 196, 164, 255)),
        (7.5, 6.8, 3.8, (242, 232, 208, 255)),
        (6.8, 6.2, 2.2, (255, 248, 232, 255)),
    ]
    for cx, cy, rad, col in puffs:
        for y in range(16):
            for x in range(16):
                if math.hypot(x - cx, y - cy) <= rad:
                    img.putpixel((x, y), col)
    out_png.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_png)
    print(f"[ART] Generated {out_png} (16x16)")


def generate_pokerus_cured_mark(out_png: Path) -> None:
    """Crisp 12x12 golden-violet Cured Amber-Mark smiley badge for PartyCard & Summary."""
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    violet_rim = (146, 84, 214, 255)
    gold_fill = (255, 210, 96, 255)
    gold_hi = (255, 240, 172, 255)
    face_ink = (56, 24, 82, 255)

    for y in range(12):
        for x in range(12):
            d = math.hypot(x - 5.5, y - 5.5)
            if 4.3 < d <= 5.2:
                img.putpixel((x, y), INK)
            elif 3.4 < d <= 4.3:
                img.putpixel((x, y), violet_rim)
            elif d <= 3.4:
                img.putpixel((x, y), gold_hi if (x + y <= 8) else gold_fill)

    # Classic crisp pixel smiley eyes + curved smile
    for pt in [(4, 4), (7, 4), (3, 6), (4, 7), (5, 7), (6, 7), (7, 7), (8, 6)]:
        img.putpixel(pt, face_ink)

    out_png.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_png)
    print(f"[ART] Generated {out_png} (12x12)")


def port_bike_audio() -> None:
    BGM_DIR.mkdir(parents=True, exist_ok=True)
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    if SRC_BIKE_BGM.is_file():
        dst = BGM_DIR / "bgm_bicycle.ogg"
        shutil.copy2(SRC_BIKE_BGM, dst)
        print(f"[AUDIO] Ported {dst} ({dst.stat().st_size} bytes)")
    else:
        raise FileNotFoundError(f"Missing bike BGM source: {SRC_BIKE_BGM}")
    if SRC_BIKE_SFX.is_file():
        dst = SFX_DIR / "bike_bell.ogg"
        shutil.copy2(SRC_BIKE_SFX, dst)
        print(f"[AUDIO] Ported {dst} ({dst.stat().st_size} bytes)")
    else:
        raise FileNotFoundError(f"Missing bike SFX source: {SRC_BIKE_SFX}")


def main() -> None:
    port_bike_audio()
    generate_bike_sheet(CHAR_DIR / "player_female_walk.png", CHAR_DIR / "player_female_bike.png")
    generate_bike_sheet(CHAR_DIR / "player_male_walk.png", CHAR_DIR / "player_male_bike.png")
    generate_dust_puff(VFX_DIR / "bike_dust_puff.png")
    generate_pokerus_cured_mark(UI_DIR / "pokerus_cured_mark.png")
    print("[DONE] All Bicycle & Pokérus assets ready!")


if __name__ == "__main__":
    main()
