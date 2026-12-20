"""Process generated legendary sprites, portraits, and polar aurora shrine assets
into crisp TEXTURE_FILTER_NEAREST game PNGs.
"""
from __future__ import annotations

import shutil
from collections import deque
from pathlib import Path
from PIL import Image

BRAIN = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")
PROJ = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")

SRC_GROUDON_REARING = BRAIN / "groudon_gen5_roaring_sprite_pixel_1797674928938.jpg"
SRC_GROUDON_PORTRAIT = BRAIN / "groudon_dialogue_portrait_1797674868175.jpg"
SRC_KYUREM_PORTRAIT = BRAIN / "kyurem_roaring_portrait_1797674870565.jpg"
SRC_AURORA_SKYBOX = BRAIN / "polar_aurora_shrine_skybox_final_1797674926962.jpg"

OUT_LEG_DIR = PROJ / "assets" / "sprites" / "legendaries"
OUT_CUTOUT_DIR = PROJ / "assets" / "sprites" / "cutouts"
OUT_SHRINE_TILES = PROJ / "assets" / "tiles" / "legendary_shrines"
PREVIEW_PATH = PROJ / "_visual_check" / "80_legendary_art_preview.png"


def is_magenta_bg(r: int, g: int, b: int) -> bool:
    # Solid magenta (#FF00FF) plus JPEG compression ring variants near magenta
    return (r > 165 and b > 155 and g < 110 and (r - g) > 85 and (b - g) > 75)


def is_magenta_fringe(r: int, g: int, b: int) -> bool:
    # Subtle JPEG pink/purple edge halo bordering magenta
    return (b > g + 35 and r > g + 35 and b > 105 and r > 110 and g < 130)


def extract_groudon_rearing() -> Image.Image:
    im = Image.open(SRC_GROUDON_REARING).convert("RGBA")
    # Downsample cleanly to crisp 128x128 pixel grid BEFORE flood-fill so JPEG ringing collapses cleanly,
    # Wait: better to remove magenta at high-res first, THEN downsample cleanly via mode/nearest so fire embers stay vivid!
    w, h = im.size
    pix = im.load()

    # 1. Flood-fill from all 4 edges through magenta pixels so interior sprite pixels stay 100% protected
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = pix[x, y]
            if is_magenta_bg(r, g, b):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x]:
                r, g, b, _ = pix[x, y]
                if is_magenta_bg(r, g, b):
                    visited[y][x] = True
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        pix[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = pix[nx, ny]
                if is_magenta_bg(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Also clear any enclosed magenta pockets (e.g., between claws/legs/embers)
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if a > 0 and is_magenta_bg(r, g, b):
                pix[x, y] = (0, 0, 0, 0)

    # 2. 2-pass morphological fringe cleanup along transparent boundary
    for _pass in range(3):
        to_clear = []
        to_despill = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = pix[x, y]
                if a == 0:
                    continue
                # Check if adjacent to transparency
                adj_trans = (
                    pix[x - 1, y][3] == 0
                    or pix[x + 1, y][3] == 0
                    or pix[x, y - 1][3] == 0
                    or pix[x, y + 1][3] == 0
                )
                if adj_trans and is_magenta_fringe(r, g, b):
                    to_clear.append((x, y))
                elif adj_trans and (b > r * 0.72 and b > g + 24 and b > 70):
                    # Convert slight purple-dark outline spill into crisp dark obsidian ink
                    to_despill.append((x, y, (min(r, 42), min(g, 24), min(b, 28), 255)))
        for x, y in to_clear:
            pix[x, y] = (0, 0, 0, 0)
        for x, y, col in to_despill:
            pix[x, y] = col

    # 3. Tight crop opaque bbox and resample cleanly onto a crisp 128x128 pixel-art canvas (bottom-grounded)
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    cw, ch = im.size
    target_max = 122
    scale = target_max / float(max(cw, ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    # Use BOX/NEAREST hybrid: NEAREST preserves hard pixel edges; threshold alpha strictly to 0/255!
    small = im.resize((nw, nh), Image.Resampling.NEAREST)
    spix = small.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = spix[x, y]
            if a < 140 or is_magenta_fringe(r, g, b):
                spix[x, y] = (0, 0, 0, 0)
            else:
                spix[x, y] = (r, g, b, 255)

    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    ox = (128 - nw) // 2
    oy = 128 - nh - 2  # bottom-aligned cleanly so claws plant firmly on the circular altar!
    canvas.alpha_composite(small, (ox, max(1, oy)))
    return canvas


def extract_portrait(src: Path, size: int = 64) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    # Crisp nearest-neighbor sampling preserves pixel-art blockiness cleanly
    return im.resize((size, size), Image.Resampling.NEAREST)


def extract_aurora_skybox() -> Image.Image:
    im = Image.open(SRC_AURORA_SKYBOX).convert("RGBA")
    return im.resize((512, 288), Image.Resampling.NEAREST)


def make_faceted_ice_monolith_tex() -> Image.Image:
    """64x64 crisp pixel-art faceted glacial crystal rock texture for Kyurem's shrine."""
    W, H = 64, 64
    img = Image.new("RGBA", (W, H), (22, 54, 86, 255))
    pix = img.load()
    pal = [
        (16, 40, 68, 255),
        (28, 68, 108, 255),
        (48, 114, 166, 255),
        (92, 178, 224, 255),
        (164, 228, 252, 255),
        (224, 248, 255, 255),
    ]
    for y in range(H):
        for x in range(W):
            # Angular crystal facet bands (no noisy static!)
            band = ((x // 8) + ((y + (x % 16) // 2) // 12)) % 4
            edge = ((x % 16 == 0) or ((y + x // 2) % 16 == 0))
            if edge:
                col = pal[5] if (x + y) % 3 == 0 else pal[0]
            else:
                # Specular vertical crystal gleam on left side of each facet
                sub_x = x % 16
                if sub_x in (1, 2):
                    col = pal[4]
                elif sub_x in (3, 4, 5):
                    col = pal[3]
                elif sub_x >= 13:
                    col = pal[0]
                else:
                    col = pal[1 + (band % 2)]
            pix[x, y] = col
    return img


def make_frosted_bronze_pillar_tex() -> Image.Image:
    """64x64 pixel-art frosted aged-bronze & carved glacial basalt brazier column texture."""
    W, H = 64, 64
    img = Image.new("RGBA", (W, H), (30, 40, 56, 255))
    pix = img.load()
    for y in range(H):
        for x in range(W):
            # Fluted dark glacial-slate shaft with frosted bronze bands & spiral runes
            flute = x % 8
            if y < 6 or y >= 58:
                # Frosted aged-bronze collar bands
                if y in (0, 5, 58, 63):
                    col = (18, 24, 34, 255)
                elif y in (1, 59):
                    col = (176, 212, 226, 255)  # frost specular highlight on bronze
                elif y in (2, 60):
                    col = (146, 116, 82, 255)   # weathered bronze
                else:
                    col = (94, 72, 48, 255)     # shaded bronze
            elif 8 <= y <= 16:
                # Etched spiral frost-bronze frieze band (echoing Groudon's spiral braziers!)
                rx = x % 16
                ry = y - 8
                is_spiral = (
                    (ry in (1, 7) and 3 <= rx <= 12)
                    or (rx in (3, 12) and 1 <= ry <= 7)
                    or (ry in (3, 5) and 5 <= rx <= 10)
                    or (rx == 5 and 3 <= ry <= 5)
                    or (rx == 10 and 3 <= ry <= 6)
                )
                col = (140, 224, 255, 255) if is_spiral else (42, 54, 72, 255)
            else:
                # Fluted frosted basalt stone with icy cyan seam highlights
                if flute == 0:
                    col = (18, 26, 38, 255)
                elif flute == 1:
                    col = (88, 126, 154, 255)
                elif flute == 2:
                    col = (56, 78, 102, 255)
                elif flute == 7:
                    col = (24, 34, 48, 255)
                else:
                    col = (38, 52, 70, 255)
            pix[x, y] = col
    return img


def main() -> None:
    OUT_LEG_DIR.mkdir(parents=True, exist_ok=True)
    OUT_CUTOUT_DIR.mkdir(parents=True, exist_ok=True)
    OUT_SHRINE_TILES.mkdir(parents=True, exist_ok=True)

    g_rear = extract_groudon_rearing()
    g_rear.save(OUT_LEG_DIR / "groudon_rearing_roar.png", "PNG")
    print(f"Saved groudon_rearing_roar.png ({g_rear.size})")

    g_port = extract_portrait(SRC_GROUDON_PORTRAIT, 64)
    g_port.save(OUT_LEG_DIR / "groudon_portrait_roar.png", "PNG")
    print(f"Saved groudon_portrait_roar.png ({g_port.size})")

    k_port = extract_portrait(SRC_KYUREM_PORTRAIT, 64)
    k_port.save(OUT_LEG_DIR / "kyurem_portrait_roar.png", "PNG")
    print(f"Saved kyurem_portrait_roar.png ({k_port.size})")

    sky = extract_aurora_skybox()
    sky.save(OUT_SHRINE_TILES / "skybox_polar_aurora_chasm.png", "PNG")
    print(f"Saved skybox_polar_aurora_chasm.png ({sky.size})")

    ice_tex = make_faceted_ice_monolith_tex()
    ice_tex.save(OUT_SHRINE_TILES / "ice_monolith_faceted.png", "PNG")
    fb_tex = make_frosted_bronze_pillar_tex()
    fb_tex.save(OUT_SHRINE_TILES / "pillar_frosted_bronze.png", "PNG")
    print("Saved ice_monolith_faceted.png & pillar_frosted_bronze.png")

    # Copy official Gen 5 resting-forearms Groudon (341_b.png) & clean grounded Kyurem (351_a.png) into cutouts!
    src_341b = PROJ / "assets" / "ported_dex" / "sprites" / "base" / "341_b.png"
    src_351a = PROJ / "assets" / "ported_dex" / "sprites" / "base" / "351_a.png"
    shutil.copyfile(src_341b, OUT_CUTOUT_DIR / "groudon.png")
    shutil.copyfile(src_351a, OUT_CUTOUT_DIR / "kyurem.png")
    print(f"Copied grounded battle sprites: {OUT_CUTOUT_DIR / 'groudon.png'} & {OUT_CUTOUT_DIR / 'kyurem.png'}")

    # Build quick inspection composite on dark obsidian canvas to verify zero magenta fringe!
    comp = Image.new("RGBA", (640, 320), (22, 16, 20, 255))
    comp.alpha_composite(g_rear.resize((256, 256), Image.Resampling.NEAREST), (16, 32))
    comp.alpha_composite(g_port.resize((128, 128), Image.Resampling.NEAREST), (288, 32))
    comp.alpha_composite(k_port.resize((128, 128), Image.Resampling.NEAREST), (432, 32))
    g_rest = Image.open(OUT_CUTOUT_DIR / "groudon.png").convert("RGBA")
    comp.alpha_composite(g_rest.resize((128, 128), Image.Resampling.NEAREST), (288, 176))
    k_rest = Image.open(OUT_CUTOUT_DIR / "kyurem.png").convert("RGBA")
    comp.alpha_composite(k_rest.resize((128, 128), Image.Resampling.NEAREST), (432, 176))
    comp.save(PREVIEW_PATH, "PNG")
    print(f"Saved preview {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
