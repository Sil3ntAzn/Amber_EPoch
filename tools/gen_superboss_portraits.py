"""Build crisp pixel-art portraits (96x96) and overworld sprites (64x64) for all 7 Superboss Trainers.

Processes the high-craft B2W2 pixel art for Champion Cynthia (portrait + chroma-keyed
overworld sprite) and builds clean, distinctive 96x96 pixel-art portraits and 64x64
overworld sprites for Red, Ash, Steven Stone, N, Blue, and Lance.
"""
from __future__ import annotations

import pathlib
from collections import deque
from PIL import Image, ImageDraw

ROOT = pathlib.Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
PORTRAIT_DIR = ROOT / "assets" / "portraits" / "superboss"
CHAR_DIR = ROOT / "assets" / "characters" / "superboss"
BRAIN_DIR = pathlib.Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")

CYNTHIA_PORTRAIT_SRC = BRAIN_DIR / "cynthia_bw2_portrait_1797678536306.jpg"
CYNTHIA_OW_SRC = BRAIN_DIR / "cynthia_bw2_overworld_sprite_1797678534261.jpg"


def _is_magenta_bg(r: int, g: int, b: int) -> bool:
    return r > 175 and b > 175 and g < 115 and (r - g) > 85 and (b - g) > 85


def _process_cynthia_portrait() -> None:
    if not CYNTHIA_PORTRAIT_SRC.exists():
        raise FileNotFoundError(CYNTHIA_PORTRAIT_SRC)
    img = Image.open(CYNTHIA_PORTRAIT_SRC).convert("RGBA")
    # Downsample cleanly to crisp 96x96 pixel-art portrait matching assets/portraits/*.png
    # First downsample via BOX to preserve true pixel clusters, then quantize lightly to crisp 16-bit feel
    small = img.resize((96, 96), Image.Resampling.BOX)
    small.save(PORTRAIT_DIR / "cynthia_portrait.png")


def _process_cynthia_overworld() -> None:
    if not CYNTHIA_OW_SRC.exists():
        raise FileNotFoundError(CYNTHIA_OW_SRC)
    img = Image.open(CYNTHIA_OW_SRC).convert("RGBA")
    w, h = img.size
    px = img.load()

    # Flood-fill chroma-key from all 4 border edges to cleanly strip magenta without touching interior
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        q.append((x, 0))
        q.append((x, h - 1))
    for y in range(h):
        q.append((0, y))
        q.append((w - 1, y))

    while q:
        cx, cy = q.popleft()
        if cx < 0 or cy < 0 or cx >= w or cy >= h or visited[cy][cx]:
            continue
        r, g, b, a = px[cx, cy]
        if _is_magenta_bg(r, g, b):
            visited[cy][cx] = True
            px[cx, cy] = (0, 0, 0, 0)
            q.append((cx + 1, cy))
            q.append((cx - 1, cy))
            q.append((cx, cy + 1))
            q.append((cx, cy - 1))

    # Despill 1px JPEG halo pixels adjacent to transparent background
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r > 150 and b > 150 and g < 120 and (r - g) > 55 and (b - g) > 55:
                # Check if touches transparent pixel
                if (
                    px[x + 1, y][3] == 0
                    or px[x - 1, y][3] == 0
                    or px[x, y + 1][3] == 0
                    or px[x, y - 1][3] == 0
                ):
                    px[x, y] = (0, 0, 0, 0)

    # Crop tight bounding box and place centered bottom-aligned onto crisp 64x64 pixel canvas
    bbox = img.getbbox()
    if bbox is None:
        raise RuntimeError("Cynthia overworld chroma-key produced empty image")
    cropped = img.crop(bbox)
    cw, ch = cropped.size
    target_h = 56
    target_w = max(1, int(round(cw * (target_h / float(ch)))))
    if target_w > 56:
        target_w = 56
        target_h = max(1, int(round(ch * (target_w / float(cw)))))
    # Nearest downsample keeps crisp B2W2 sprite pixels
    resized = cropped.resize((target_w, target_h), Image.Resampling.NEAREST)
    # Clean any stray semi-transparent or purple/magenta JPEG fringe pixels on silhouette edges
    rpx = resized.load()
    for y in range(target_h):
        for x in range(target_w):
            r, g, b, a = rpx[x, y]
            if a < 128 or (r > 135 and b > 135 and g < 115 and (r - g) > 40 and (b - g) > 40):
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)
    # Second pass: neutralize any dark-purple edge pixels touching transparency into crisp 1px dark outline
    for _pass in range(2):
        updates = []
        for y in range(target_h):
            for x in range(target_w):
                r, g, b, a = rpx[x, y]
                if a == 0:
                    continue
                touches_bg = (
                    x == 0 or y == 0 or x == target_w - 1 or y == target_h - 1
                    or rpx[x - 1, y][3] == 0 or rpx[x + 1, y][3] == 0
                    or rpx[x, y - 1][3] == 0 or rpx[x, y + 1][3] == 0
                )
                if touches_bg and (r - g) > 22 and (b - g) > 22:
                    if (r + b) > 230 and g < 105:
                        updates.append((x, y, (0, 0, 0, 0)))
                    else:
                        updates.append((x, y, (28, 24, 32, 255)))
        for ux, uy, col in updates:
            rpx[ux, uy] = col

    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ox = (64 - target_w) // 2
    oy = 62 - target_h
    canvas.paste(resized, (ox, oy), resized)
    canvas.save(CHAR_DIR / "cynthia_overworld.png")


def _draw_pixel_portrait(
    out_path: pathlib.Path,
    bg_top: tuple[int, int, int],
    bg_bot: tuple[int, int, int],
    skin: tuple[int, int, int],
    hair: tuple[int, int, int],
    coat: tuple[int, int, int],
    accent: tuple[int, int, int],
    hat: tuple[int, int, int] | None = None,
    hat_accent: tuple[int, int, int] | None = None,
    long_hair: bool = False,
    spiky_hair: bool = False,
    cape: tuple[int, int, int] | None = None,
) -> None:
    # Draw cleanly on 48x48 pixel grid then 2x nearest scale to crisp 96x96
    im = Image.new("RGBA", (48, 48), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    for y in range(48):
        t = y / 47.0
        c = tuple(int(bg_top[i] * (1.0 - t) + bg_bot[i] * t) for i in range(3)) + (255,)
        d.line([(0, y), (47, y)], fill=c)

    # Subtle ambient vignette lines
    outline = (22, 18, 26, 255)
    skin_sh = tuple(max(0, c - 26) for c in skin) + (255,)
    hair_sh = tuple(max(0, c - 34) for c in hair) + (255,)
    hair_hi = tuple(min(255, c + 36) for c in hair) + (255,)
    coat_sh = tuple(max(0, c - 32) for c in coat) + (255,)

    if cape is not None:
        cape_sh = tuple(max(0, c - 35) for c in cape) + (255,)
        d.polygon([(5, 47), (10, 26), (38, 26), (43, 47)], fill=cape + (255,), outline=outline)
        d.line([(12, 30), (9, 47)], fill=cape_sh)
        d.line([(36, 30), (39, 47)], fill=cape_sh)

    # Shoulders & torso
    d.rounded_rectangle([9, 30, 39, 48], radius=5, fill=coat + (255,), outline=outline)
    d.rectangle([19, 31, 29, 47], fill=coat_sh)
    # Lapels & accent tie / shirt / collar
    d.polygon([(17, 30), (24, 39), (31, 30)], fill=accent + (255,), outline=outline)
    d.rectangle([21, 26, 27, 32], fill=skin_sh, outline=outline)

    # Back hair for long-haired trainers (N, Cynthia-style)
    if long_hair:
        d.rounded_rectangle([11, 12, 37, 36], radius=6, fill=hair_sh, outline=outline)

    # Head
    d.rounded_rectangle([14, 11, 34, 29], radius=7, fill=skin + (255,), outline=outline)
    d.rectangle([15, 25, 33, 28], fill=skin_sh)

    # Eyes & expression
    d.rectangle([18, 19, 20, 22], fill=(24, 24, 34, 255))
    d.rectangle([28, 19, 30, 22], fill=(24, 24, 34, 255))
    d.point((18, 19), fill=(255, 255, 255, 255))
    d.point((28, 19), fill=(255, 255, 255, 255))
    # Confident brow & mouth
    d.line([(17, 17), (21, 18)], fill=outline)
    d.line([(27, 18), (31, 17)], fill=outline)
    d.line([(22, 25), (26, 25)], fill=(120, 72, 62, 255))

    # Front hair
    d.rounded_rectangle([13, 8, 35, 17], radius=5, fill=hair + (255,), outline=outline)
    d.line([(16, 10), (31, 10)], fill=hair_hi)
    if spiky_hair:
        d.polygon([(11, 16), (15, 9), (19, 15)], fill=hair + (255,), outline=outline)
        d.polygon([(20, 14), (24, 5), (29, 14)], fill=hair + (255,), outline=outline)
        d.polygon([(29, 15), (33, 8), (37, 16)], fill=hair + (255,), outline=outline)

    # Iconic cap (Red, Ash, N)
    if hat is not None:
        d.rounded_rectangle([12, 5, 36, 15], radius=5, fill=hat + (255,), outline=outline)
        if hat_accent is not None:
            d.rectangle([18, 7, 30, 12], fill=hat_accent + (255,))
        d.rectangle([10, 13, 38, 16], fill=hat + (255,), outline=outline)

    im_96 = im.resize((96, 96), Image.Resampling.NEAREST)
    im_96.save(out_path)


def _draw_overworld_sprite(
    out_path: pathlib.Path,
    skin: tuple[int, int, int],
    hair: tuple[int, int, int],
    coat: tuple[int, int, int],
    accent: tuple[int, int, int],
    hat: tuple[int, int, int] | None = None,
) -> None:
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ol = (20, 18, 26, 255)
    # Boots
    d.rectangle([11, 27, 14, 30], fill=(38, 36, 44, 255), outline=ol)
    d.rectangle([17, 27, 20, 30], fill=(38, 36, 44, 255), outline=ol)
    # Coat/body
    d.rectangle([10, 16, 21, 27], fill=coat + (255,), outline=ol)
    d.rectangle([14, 17, 17, 25], fill=accent + (255,))
    # Arms
    d.rectangle([8, 17, 10, 23], fill=coat + (255,), outline=ol)
    d.rectangle([21, 17, 23, 23], fill=coat + (255,), outline=ol)
    # Head
    d.rounded_rectangle([10, 6, 21, 16], radius=3, fill=skin + (255,), outline=ol)
    d.rectangle([12, 11, 13, 13], fill=ol)
    d.rectangle([18, 11, 19, 13], fill=ol)
    d.rectangle([10, 5, 21, 10], fill=hair + (255,), outline=ol)
    if hat is not None:
        d.rectangle([9, 4, 22, 9], fill=hat + (255,), outline=ol)
    im.resize((64, 64), Image.Resampling.NEAREST).save(out_path)


def main() -> None:
    PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)
    CHAR_DIR.mkdir(parents=True, exist_ok=True)

    _process_cynthia_portrait()
    _process_cynthia_overworld()

    # Remaining 6 Superboss Trainers (clean 96x96 pixel portraits + 64x64 overworld sprites)
    specs = {
        "red": dict(
            bg_top=(46, 56, 84), bg_bot=(24, 28, 42),
            skin=(244, 204, 174), hair=(28, 28, 36), coat=(196, 36, 42),
            accent=(242, 242, 246), hat=(204, 34, 40), hat_accent=(248, 248, 250),
        ),
        "ash": dict(
            bg_top=(44, 88, 140), bg_bot=(26, 44, 72),
            skin=(242, 198, 166), hair=(26, 28, 38), coat=(46, 108, 196),
            accent=(246, 216, 62), hat=(212, 36, 44), hat_accent=(246, 246, 248),
            spiky_hair=True,
        ),
        "steven": dict(
            bg_top=(52, 62, 82), bg_bot=(24, 28, 40),
            skin=(248, 216, 192), hair=(168, 198, 224), coat=(42, 48, 66),
            accent=(192, 46, 54), spiky_hair=True,
        ),
        "n": dict(
            bg_top=(38, 72, 62), bg_bot=(20, 34, 34),
            skin=(246, 212, 186), hair=(92, 194, 128), coat=(232, 232, 236),
            accent=(42, 46, 56), hat=(34, 38, 46), hat_accent=(240, 240, 244),
            long_hair=True,
        ),
        "blue": dict(
            bg_top=(74, 58, 46), bg_bot=(32, 26, 24),
            skin=(242, 200, 170), hair=(152, 98, 56), coat=(64, 96, 146),
            accent=(42, 44, 52), spiky_hair=True,
        ),
        "lance": dict(
            bg_top=(86, 36, 44), bg_bot=(28, 18, 28),
            skin=(244, 206, 178), hair=(194, 48, 44), coat=(36, 40, 56),
            accent=(226, 184, 62), spiky_hair=True, cape=(178, 32, 38),
        ),
    }

    for key, cfg in specs.items():
        _draw_pixel_portrait(PORTRAIT_DIR / f"{key}_portrait.png", **cfg)
        _draw_overworld_sprite(
            CHAR_DIR / f"{key}_overworld.png",
            skin=cfg["skin"],
            hair=cfg["hair"],
            coat=cfg["coat"],
            accent=cfg["accent"],
            hat=cfg.get("hat"),
        )

    print("Generated all 7 Superboss portraits & overworld sprites:")
    for p in sorted(PORTRAIT_DIR.glob("*.png")):
        im = Image.open(p)
        print(f"  portrait: {p.name} {im.size}")
    for p in sorted(CHAR_DIR.glob("*.png")):
        im = Image.open(p)
        print(f"  overworld: {p.name} {im.size}")


if __name__ == "__main__":
    main()
