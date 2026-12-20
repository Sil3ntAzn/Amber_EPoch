"""
Generate handcrafted pixel-art UI & stage assets for the HD-2D Spotlight Intro Theater:
  1. assets/ui/dialogue_filigree_9patch.png   (64x64 ornate hammered-gold filigree NinePatchRect frame)
  2. assets/ui/amber_helix_crest_watermark.png (192x192 warm gold Fossil Ammonite & Amber-Helix emblem)
  3. Zero-halo crisp 1px dark-outlined alpha cleanup on intro Professor & Player trainer sprites
"""

import math
import os
from PIL import Image

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot"
UI_DIR = os.path.join(ROOT, "assets", "ui")
os.makedirs(UI_DIR, exist_ok=True)


def generate_dialogue_filigree_9patch() -> None:
    """64x64 pixel-art hammered-gold filigree NinePatchRect frame (patch_margin = 14px)."""
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    INK = (14, 13, 19, 255)
    OBSIDIAN = (17, 19, 27, 240)
    OBSIDIAN_RIM = (26, 28, 38, 246)
    GOLD_DK = (108, 76, 32, 255)
    GOLD_MID = (198, 152, 72, 255)
    GOLD_HI = (248, 206, 108, 255)
    AMBER_GEM = (255, 178, 56, 255)
    AMBER_SPEC = (255, 238, 168, 255)

    for y in range(h):
        for x in range(w):
            # Chamfer outer 2px corners for an antique plaque silhouette
            d_corner = min(x + y, (w - 1 - x) + y, x + (h - 1 - y), (w - 1 - x) + (h - 1 - y))
            if d_corner < 2:
                continue
            d_edge = min(x, y, w - 1 - x, h - 1 - y)
            if d_edge == 0 or d_corner == 2:
                px[x, y] = INK
            elif d_edge == 1:
                # Top & left sunlit hammered gold outer rail, bottom & right deeper antique bronze
                is_lit = (y == 1) or (x == 1)
                px[x, y] = GOLD_HI if is_lit else GOLD_MID
            elif d_edge == 2:
                px[x, y] = GOLD_MID if ((x + y) % 5 != 0) else GOLD_DK
            elif d_edge == 3:
                px[x, y] = GOLD_DK
            elif d_edge == 4:
                px[x, y] = INK
            elif d_edge == 5:
                # Subtle inner warm hairline bezel inside obsidian pane
                px[x, y] = (72, 58, 36, 244) if (y == 5 or x == 5) else OBSIDIAN_RIM
            else:
                px[x, y] = OBSIDIAN

    # Ornate hammered-gold corner filigree scroll brackets + faceted amber corner diamond clasps!
    corners = [
        (0, 0, 1, 1),
        (w - 1, 0, -1, 1),
        (0, h - 1, 1, -1),
        (w - 1, h - 1, -1, -1),
    ]
    for cx0, cy0, sx, sy in corners:
        def set_c(dx: int, dy: int, col) -> None:
            px[cx0 + dx * sx, cy0 + dy * sy] = col

        # Stepped gold filigree corner L-bracket (spans 11px along each edge inside 14px margin)
        for k in range(3, 12):
            set_c(k, 4, GOLD_MID if k < 10 else GOLD_DK)
            set_c(4, k, GOLD_MID if k < 10 else GOLD_DK)
            if k in (4, 6, 8):
                set_c(k, 5, GOLD_HI)
                set_c(5, k, GOLD_HI)
        # Inner scroll curl & antique clasp housing around (5,5)
        for dy in range(2, 9):
            for dx in range(2, 9):
                if dx + dy <= 11:
                    set_c(dx, dy, GOLD_DK)
        for dy in range(3, 8):
            for dx in range(3, 8):
                if dx + dy <= 9:
                    set_c(dx, dy, GOLD_MID)
        # Faceted Amber Corner Diamond Jewel at (4..6, 4..6)
        set_c(5, 3, GOLD_HI)
        set_c(3, 5, GOLD_HI)
        set_c(5, 5, AMBER_GEM)
        set_c(4, 5, AMBER_SPEC)
        set_c(5, 4, AMBER_SPEC)
        set_c(6, 5, GOLD_DK)
        set_c(5, 6, GOLD_DK)
        # Delicate gold finial bead extending into the inner corner at (8,8)
        set_c(7, 7, GOLD_HI)
        set_c(8, 7, GOLD_DK)
        set_c(7, 8, GOLD_DK)

    # Subtle rhythmic hammered-gold filigree dots along top/bottom middle edges (cleanly tileable)
    for x in range(16, w - 16, 4):
        px[x, 2] = GOLD_HI
        px[x, h - 3] = GOLD_DK

    out_path = os.path.join(UI_DIR, "dialogue_filigree_9patch.png")
    img.save(out_path)
    print(f"Generated {out_path} (64x64)")


def generate_amber_helix_watermark() -> None:
    """192x192 crisp pixel-art warm gold Fossil Ammonite & Amber-Helix Crest watermark."""
    w, h = 192, 192
    cx, cy = 96.0, 96.0
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    GOLD_MAIN = (242, 186, 82)
    GOLD_SOFT = (206, 146, 54)
    GOLD_HI = (255, 224, 138)

    for y in range(h):
        for x in range(w):
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)  # -pi..pi

            alpha = 0
            col = GOLD_MAIN

            # Outer compass ring + segmented paleo-tech ticks
            if 83.0 <= r <= 86.0:
                alpha = 210
                col = GOLD_HI if abs(r - 84.5) < 0.8 else GOLD_SOFT
            elif 73.0 <= r <= 75.0:
                alpha = 165
                col = GOLD_MAIN
            elif 75.0 < r < 83.0:
                # 24 radial compass ticks + 8 major cardinal diamonds
                tick_ang = ((ang + math.pi) % (math.pi / 12.0)) / (math.pi / 12.0)
                if tick_ang < 0.14 or tick_ang > 0.86:
                    alpha = 140
                    col = GOLD_SOFT
                card_ang = ((ang + math.pi) % (math.pi / 4.0)) / (math.pi / 4.0)
                if (card_ang < 0.08 or card_ang > 0.92) and 76.0 <= r <= 82.0:
                    alpha = 230
                    col = GOLD_HI

            # Twin intertwining Amber-Helix wave rings around r = 56..68
            h_r1 = 60.0 + math.sin(ang * 4.0) * 6.5
            h_r2 = 60.0 - math.sin(ang * 4.0) * 6.5
            if abs(r - h_r1) < 1.65 or abs(r - h_r2) < 1.65:
                alpha = max(alpha, 195)
                col = GOLD_HI if abs(r - h_r1) < 1.65 else GOLD_MAIN

            # Central Sacred Fossil Ammonite Spiral (r = 5..46)
            if 4.5 <= r <= 47.0:
                # Logarithmic-style ammonite spiral curves + chamber ribs
                spiral_phase = (r * 0.42 - ang * 2.1) % (2.0 * math.pi)
                if spiral_phase < 0.52:
                    alpha = max(alpha, 215)
                    col = GOLD_HI if spiral_phase < 0.24 else GOLD_MAIN
                # Subtle radial septa chambers inside the ammonite shell
                septa = ((ang + math.pi + r * 0.04) % (math.pi / 7.0)) / (math.pi / 7.0)
                if r > 12.0 and r < 45.0 and septa < 0.09:
                    alpha = max(alpha, 120)

            # Inner core ring
            if 46.0 <= r <= 48.0:
                alpha = max(alpha, 175)
                col = GOLD_SOFT
            elif r <= 4.5:
                alpha = max(alpha, 225)
                col = GOLD_HI

            if alpha > 0:
                px[x, y] = (col[0], col[1], col[2], alpha)

    out_path = os.path.join(UI_DIR, "amber_helix_crest_watermark.png")
    img.save(out_path)
    print(f"Generated {out_path} (192x192)")


def clean_character_cutout(src_rel: str, dst_rel: str, outline_rgb: tuple[int, int, int]) -> None:
    """Removes semi-transparent halo fringe and enforces crisp binary alpha + 1px dark-tinted outline."""
    src_p = os.path.join(ROOT, src_rel)
    dst_p = os.path.join(ROOT, dst_rel)
    if not os.path.exists(src_p):
        print(f"WARN missing {src_p}")
        return
    im = Image.open(src_p).convert("RGBA")
    w, h = im.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    spx = im.load()
    opx = out.load()

    # Step 1: Hard alpha threshold (strips white/grey semi-transparent halo bleed completely!)
    for y in range(h):
        for x in range(w):
            r, g, b, a = spx[x, y]
            if a >= 175:
                opx[x, y] = (r, g, b, 255)

    # Step 2: Enforce crisp 1px dark-tinted silhouette outline around any exposed opaque edge
    to_outline: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if opx[x, y][3] >= 128:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and opx[nx, ny][3] >= 128:
                    to_outline.append((x, y))
                    break
    for x, y in to_outline:
        opx[x, y] = (outline_rgb[0], outline_rgb[1], outline_rgb[2], 255)

    out.save(dst_p)
    print(f"Cleaned {dst_rel} ({w}x{h}, 0 semi-alpha fringe)")


if __name__ == "__main__":
    generate_dialogue_filigree_9patch()
    generate_amber_helix_watermark()
    clean_character_cutout(
        r"assets\ui\intro_professor_portrait.png",
        r"assets\ui\intro_professor_portrait.png",
        (24, 18, 16),
    )
    clean_character_cutout(
        r"assets\characters\main_characters\trainers\player_a.png",
        r"assets\ui\intro_trainer_a.png",
        (20, 20, 28),
    )
    clean_character_cutout(
        r"assets\characters\main_characters\trainers\player_b.png",
        r"assets\ui\intro_trainer_b.png",
        (22, 18, 22),
    )
    clean_character_cutout(
        r"assets\characters\main_characters\trainers\aurora.png",
        r"assets\ui\intro_trainer_aurora.png",
        (24, 20, 22),
    )
    print("Intro theater art assets generated successfully!")
