#!/usr/bin/env python3
"""
Builds crisp Gen 5 nearest-neighbor PNG assets for Cinnamoroll-inspired Chonk 2.0 (#480):
  - res://assets/pokemon/chonk/chonk_2_0_front.png        (96x96)
  - res://assets/pokemon/chonk/chonk_2_0_shiny.png        (96x96)
  - res://assets/pokemon/chonk/chonk_2_0_overworld.png    (256x64 — 4x 64x64 animated frames)
  - res://assets/pokemon/chonk/chonk_2.0_cinna.png        (96x96 alias)
  - res://assets/pokemon/chonk/chonk_2.0_cinna_shiny.png  (96x96 alias)
  - res://assets/sprites/cutouts/chonk_2_0.png            (96x96 synced cutout)
  - res://assets/ui/icons/sweet_strawberry.png            (24x24 held item pixel icon)

Performs flood-fill chroma-key extraction from solid #FF00FF magenta with clean edge de-fringing
(never touching interior pink blushes or red strawberry pixels) and enforces lossless, zero-mipmap
Godot Texture2D import settings.
"""

from collections import deque
from pathlib import Path
from PIL import Image

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
ARTIFACTS_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")

SRC_FRONT = ARTIFACTS_DIR / "chonk_2_sprite_1797761600818.jpg"
SRC_SHINY = ARTIFACTS_DIR / "shiny_chonk_2_0_sprite_1797761596985.jpg"
SRC_SLEEP = ARTIFACTS_DIR / "chonk_2_overworld_sprite_v3_1797761660520.jpg"

CHONK_DIR = PROJECT_ROOT / "assets" / "pokemon" / "chonk"
CUTOUT_PATH = PROJECT_ROOT / "assets" / "sprites" / "cutouts" / "chonk_2_0.png"
ICON_PATH = PROJECT_ROOT / "assets" / "ui" / "icons" / "sweet_strawberry.png"


def is_magenta_bg(r: int, g: int, b: int, loose: bool = False) -> bool:
    """Detects flat #FF00FF magenta background and JPEG compression halo on edges."""
    if loose:
        # Loose check used ONLY on outer flood-filled pixels adjacent to background
        return (r > 130 and b > 130 and g < min(r, b) - 45) or (r > 175 and b > 150 and g < 115)
    # Strict magenta chroma check
    return r > 170 and b > 160 and g < 95 and abs(r - b) < 85


def chroma_key_extract(src_path: Path) -> Image.Image:
    """Flood-fills #FF00FF background from image borders so interior colors are 100% protected."""
    img = Image.open(src_path).convert("RGBA")
    w, h = img.size
    px = img.load()

    visited = [[False] * w for _ in range(h)]
    bg = [[False] * w for _ in range(h)]
    q = deque()

    # Seed from all four image borders
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_magenta_bg(r, g, b, loose=True):
                visited[y][x] = True
                bg[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x]:
                r, g, b, _ = px[x, y]
                if is_magenta_bg(r, g, b, loose=True):
                    visited[y][x] = True
                    bg[y][x] = True
                    q.append((x, y))

    # Flood fill contiguous background
    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_magenta_bg(r, g, b, loose=False):
                    visited[ny][nx] = True
                    bg[ny][nx] = True
                    q.append((nx, ny))

    # Clean 2-pass outer edge de-fringe (removes JPEG magenta bleed without eating dark outlines)
    for _ in range(2):
        newly_bg = []
        for y in range(h):
            for x in range(w):
                if bg[y][x]:
                    continue
                r, g, b, _ = px[x, y]
                if not is_magenta_bg(r, g, b, loose=True):
                    continue
                # Only remove if touching current background
                touches_bg = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and bg[ny][nx]:
                        touches_bg = True
                        break
                if touches_bg:
                    newly_bg.append((x, y))
        for x, y in newly_bg:
            bg[y][x] = True

    # Also check enclosed magenta holes ONLY if purely bright #FF00FF (e.g., between crown prongs or ears/body)
    for y in range(h):
        for x in range(w):
            if not bg[y][x]:
                r, g, b, _ = px[x, y]
                if r > 225 and b > 215 and g < 45:
                    bg[y][x] = True

    # Apply alpha mask + neutralize any slight purple tint on immediate rim pixels
    for y in range(h):
        for x in range(w):
            if bg[y][x]:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b, a = px[x, y]
                # If touching transparent bg and slightly magenta-tinted, snap toward dark outline
                touches = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and bg[ny][nx]:
                        touches = True
                        break
                if touches and (r > g + 30 and b > g + 30 and r + b > 200):
                    # Blend rim cleanly toward dark slate outline
                    avg = max(32, min(78, g + 16))
                    px[x, y] = (avg, avg, min(96, avg + 12), 255)
                else:
                    px[x, y] = (r, g, b, 255)

    return img


def downsample_crisp_sprite(
    extracted: Image.Image,
    canvas_w: int,
    canvas_h: int,
    max_w: int,
    max_h: int,
    bottom_pad: int = 4,
    quantize_colors: int = 48,
) -> Image.Image:
    """Crops tight bounding box, snaps to crisp nearest-neighbor pixel grid, and bottom-anchors."""
    bbox = extracted.getbbox()
    if bbox is None:
        return Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    cropped = extracted.crop(bbox)
    cw, ch = cropped.size
    scale = min(max_w / float(cw), max_h / float(ch))
    tw = max(1, int(round(cw * scale)))
    th = max(1, int(round(ch * scale)))

    # Nearest-neighbor resize directly from the high-res pixel grid preserves crisp pixel edges!
    # First sample cleanly via BOX for alpha-safe center sampling, then threshold alpha hard to 0/255
    resized_rgb = cropped.resize((tw, th), Image.NEAREST)
    # Hard alpha + optional crisp palette cleanup
    rpx = resized_rgb.load()
    for y in range(th):
        for x in range(tw):
            r, g, b, a = rpx[x, y]
            if a < 128 or (r > 210 and b > 200 and g < 65):
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)

    # Preserve full vibrant RGBA pixel colors (lossless — keeps vivid sky-blue eyes, pink blushes,
    # golden crown, and green strawberry leaves without MEDIANCUT color drift!)
    if quantize_colors > 0:
        pass

    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    ox = (canvas_w - tw) // 2
    oy = canvas_h - th - bottom_pad
    canvas.paste(resized_rgb, (ox, oy), resized_rgb)
    return canvas


def build_happy_waking_frame(sit_frame: Image.Image) -> Image.Image:
    """Creates Frame 2 (waking bounce): slight bouncy squash + happy curved sky-blue eyes & perked hop."""
    w, h = sit_frame.size
    bbox = sit_frame.getbbox()
    if bbox is None:
        return sit_frame.copy()
    cropped = sit_frame.crop(bbox)
    cw, ch = cropped.size
    # Bouncy waking squash-and-lift (slightly wider tummy bounce, 2px hop off floor!)
    bw = min(w - 2, cw + 2)
    bh = max(1, ch - 2)
    bounced = cropped.resize((bw, bh), Image.NEAREST)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ox = (w - bw) // 2
    oy = h - bh - 5  # 2px higher hop than resting sit frame (bottom_pad=3)
    out.paste(bounced, (ox, oy), bounced)

    # Convert ONLY the exact saturated sky-blue iris pixels into joyful happy curved arcs (^ ^)!
    px = out.load()
    blue_pts = []
    for y in range(16, 29):
        for x in range(21, w - 21):
            r, g, b, a = px[x, y]
            # Strict vivid sky-blue eye check (excludes pale ice-blue fur shading where b-r < 45)
            if a > 200 and b > 175 and (b - r) >= 58 and (g - r) >= 25:
                blue_pts.append((x, y))
    if len(blue_pts) >= 2:
        mid_x = w // 2
        left_eye = [p for p in blue_pts if p[0] < mid_x]
        right_eye = [p for p in blue_pts if p[0] >= mid_x]
        for cluster in (left_eye, right_eye):
            if not cluster:
                continue
            xs = [p[0] for p in cluster]
            ys = [p[1] for p in cluster]
            cx = (min(xs) + max(xs)) // 2
            cy = (min(ys) + max(ys)) // 2
            # Tightly clear ONLY the small eye oval around (cx, cy) (+/-2px x, +/-2px y)
            for ey in range(max(0, cy - 2), min(h, cy + 3)):
                for ex in range(max(0, cx - 2), min(w, cx + 3)):
                    r, g, b, a = px[ex, ey]
                    if a > 200 and ((b - r) >= 20 or (r > 235 and g > 235 and b > 235)):
                        px[ex, ey] = (252, 253, 255, 255)
            # Draw crisp happy blue curved eye arc ^
            arc_col = (74, 158, 232, 255)
            arc_hi = (128, 198, 250, 255)
            for dx, dy in ((-2, 1), (-1, 0), (0, 0), (1, 0), (2, 1)):
                ax, ay = cx + dx, cy + dy
                if 0 <= ax < w and 0 <= ay < h:
                    px[ax, ay] = arc_col if abs(dx) >= 1 else arc_hi
    return out


def build_sweet_strawberry_icon() -> Image.Image:
    """Draws a crisp 24x24 nearest-neighbor Gen 5 pixel-art Sweet Strawberry icon."""
    art = [
        "........................",
        "........................",
        "..........22............",
        ".........2332...........",
        "......11.1231.11........",
        ".....123112211321.......",
        "....12332233223321......",
        ".....112321123211.......",
        "......1rr1111rr1........",
        ".....1rHHrrrrrrr1.......",
        "....1rHHHrrSrrrrr1......",
        "....1rHHrrrerrrrD1......",
        "...1rrHrrrrrrrrDrD1.....",
        "...1rrrrSrrrrSrrDD1.....",
        "...1rrrrrrrrrrrrDD1.....",
        "....1rrSrrrrSrrDD1......",
        "....1rrrrrrrrrrDD1......",
        ".....1rrrrSrrrDD1.......",
        "......1rrrrrrDD1........",
        ".......1rrrrDD1.........",
        "........1rrDD1..........",
        ".........1111...........",
        "........................",
        "........................",
    ]
    pal = {
        ".": (0, 0, 0, 0),
        "1": (36, 22, 26, 255),     # Crisp dark berry-plum outline
        "2": (46, 138, 54, 255),    # Leaf shadow green
        "3": (106, 212, 82, 255),   # Leaf highlight green
        "r": (232, 46, 68, 255),    # Juicy ripe strawberry red
        "D": (168, 24, 48, 255),    # Deep ruby shading
        "H": (255, 166, 178, 255),  # Glossy highlight pink-white
        "S": (255, 232, 156, 255),  # Golden-cream strawberry seed
        "e": (244, 86, 98, 255),    # Warm midtone berry
    }
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(art):
        for x, ch in enumerate(row):
            px[x, y] = pal.get(ch, (0, 0, 0, 0))
    return img


def write_lossless_import_hint(png_path: Path) -> None:
    """Ensures any existing .import file enforces Lossless compression & no mipmaps."""
    imp = png_path.with_suffix(png_path.suffix + ".import")
    if not imp.exists():
        return
    txt = imp.read_text(encoding="utf-8")
    replacements = {
        "compress/mode=": "compress/mode=0",
        "mipmaps/generate=": "mipmaps/generate=false",
        "process/fix_alpha_border=": "process/fix_alpha_border=false",
    }
    out_lines = []
    for line in txt.splitlines():
        replaced = False
        for prefix, target in replacements.items():
            if line.startswith(prefix):
                out_lines.append(target)
                replaced = True
                break
        if not replaced:
            out_lines.append(line)
    imp.write_text("\n".join(out_lines) + "\n", encoding="utf-8")


def main() -> None:
    CHONK_DIR.mkdir(parents=True, exist_ok=True)
    CUTOUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    ICON_PATH.parent.mkdir(parents=True, exist_ok=True)

    # 1. Front Battle Sprite (96x96)
    front_raw = chroma_key_extract(SRC_FRONT)
    front_96 = downsample_crisp_sprite(front_raw, 96, 96, 86, 88, bottom_pad=4, quantize_colors=40)
    front_out = CHONK_DIR / "chonk_2_0_front.png"
    front_96.save(front_out, "PNG", optimize=True)
    front_96.save(CHONK_DIR / "chonk_2.0_cinna.png", "PNG", optimize=True)
    front_96.save(CUTOUT_PATH, "PNG", optimize=True)

    # 2. Shiny Battle Sprite (96x96)
    shiny_raw = chroma_key_extract(SRC_SHINY)
    shiny_96 = downsample_crisp_sprite(shiny_raw, 96, 96, 86, 88, bottom_pad=4, quantize_colors=44)
    shiny_out = CHONK_DIR / "chonk_2_0_shiny.png"
    shiny_96.save(shiny_out, "PNG", optimize=True)
    shiny_96.save(CHONK_DIR / "chonk_2.0_cinna_shiny.png", "PNG", optimize=True)

    # 3. Overworld 4-Frame Animated Spritesheet (256x64 — 4 frames of 64x64)
    #   Frame 0: sleeping inhale
    #   Frame 1: sleeping exhale (gently puffed belly breath)
    #   Frame 2: waking bounce (perked ears, happy curved blue eyes, tummy bounce)
    #   Frame 3: alert sitting inspecting player & holding strawberry
    sleep_raw = chroma_key_extract(SRC_SLEEP)
    f0_sleep = downsample_crisp_sprite(sleep_raw, 64, 64, 58, 48, bottom_pad=4, quantize_colors=36)
    f1_sleep = downsample_crisp_sprite(sleep_raw, 64, 64, 60, 50, bottom_pad=3, quantize_colors=36)
    f3_sit = downsample_crisp_sprite(front_raw, 64, 64, 54, 58, bottom_pad=3, quantize_colors=38)
    f2_wake = build_happy_waking_frame(f3_sit)

    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for i, frame in enumerate((f0_sleep, f1_sleep, f2_wake, f3_sit)):
        sheet.paste(frame, (i * 64, 0), frame)
    ow_out = CHONK_DIR / "chonk_2_0_overworld.png"
    sheet.save(ow_out, "PNG", optimize=True)

    # 4. Sweet Strawberry 24x24 pixel-art held item icon
    berry_icon = build_sweet_strawberry_icon()
    berry_icon.save(ICON_PATH, "PNG", optimize=True)

    for p in (front_out, shiny_out, ow_out, CHONK_DIR / "chonk_2.0_cinna.png", CHONK_DIR / "chonk_2.0_cinna_shiny.png", CUTOUT_PATH, ICON_PATH):
        write_lossless_import_hint(p)

    print(f"OK: {front_out} ({front_96.size})")
    print(f"OK: {shiny_out} ({shiny_96.size})")
    print(f"OK: {ow_out} ({sheet.size})")
    print(f"OK: {CUTOUT_PATH} ({front_96.size})")
    print(f"OK: {ICON_PATH} ({berry_icon.size})")


if __name__ == "__main__":
    main()
