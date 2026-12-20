#!/usr/bin/env python3
"""
Builds the 16-bit HD-2D Legendary Biome & Boss Encounter Asset Pack
into res://assets/tiles/legendary_domains/ with lossless nearest-neighbor
Godot 4 .import sidecars (compress/mode=0, mipmaps/generate=false).
"""

from __future__ import annotations

import math
import random
from collections import deque
from pathlib import Path
from typing import List, Tuple

from PIL import Image, ImageDraw, ImageEnhance

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "assets" / "tiles" / "legendary_domains"
ARTIFACT_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")

BACKDROP_SOURCES = {
    "bg_sky_pillar_summit.png": ARTIFACT_DIR / "bg_sky_pillar_summit_1797767985856.jpg",
    "bg_distortion_world.png": ARTIFACT_DIR / "bg_distortion_world_1797768005965.jpg",
    "bg_hall_of_origin.png": ARTIFACT_DIR / "bg_hall_of_origin_1797767989497.jpg",
    "bg_cerulean_cave.png": ARTIFACT_DIR / "bg_cerulean_cave_1797767992768.jpg",
}
RAYQUAZA_SOURCE = ARTIFACT_DIR / "sprite_rayquaza_serpentine_coil_1797767989510.jpg"

BAYER_4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


def bayer(x: int, y: int) -> float:
    return (BAYER_4[y & 3][x & 3] + 0.5) / 16.0


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def lerp_col(a: Tuple[int, int, int], b: Tuple[int, int, int], t: float) -> Tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        clamp_u8(a[0] + (b[0] - a[0]) * t),
        clamp_u8(a[1] + (b[1] - a[1]) * t),
        clamp_u8(a[2] + (b[2] - a[2]) * t),
    )


def write_png_import(png_path: Path) -> None:
    rel = png_path.resolve().relative_to(PROJECT_ROOT.resolve()).as_posix()
    res_p = f"res://{rel}"
    content = (
        "[remap]\n\n"
        'importer="texture"\n'
        'type="CompressedTexture2D"\n'
        "metadata={\n"
        '"vram_texture": false\n'
        "}\n\n"
        "[deps]\n\n"
        f'source_file="{res_p}"\n\n'
        "[params]\n\n"
        "compress/mode=0\n"
        "compress/high_quality=false\n"
        "compress/lossy_quality=0.7\n"
        "compress/uastc_level=0\n"
        "compress/rdo_quality_loss=0.0\n"
        "compress/hdr_compression=1\n"
        "compress/normal_map=0\n"
        "compress/channel_pack=0\n"
        "mipmaps/generate=false\n"
        "mipmaps/limit=-1\n"
        "roughness/mode=0\n"
        'roughness/src_normal=""\n'
        "process/channel_remap/red=0\n"
        "process/channel_remap/green=1\n"
        "process/channel_remap/blue=2\n"
        "process/channel_remap/alpha=3\n"
        "process/fix_alpha_border=true\n"
        "process/premult_alpha=false\n"
        "process/normal_map_invert_y=false\n"
        "process/hdr_as_srgb=false\n"
        "process/hdr_clamp_exposure=false\n"
        "process/size_limit=0\n"
        "detect_3d/compress_to=1\n"
    )
    Path(str(png_path) + ".import").write_text(content, encoding="utf-8")


def save_asset(img: Image.Image, name: str) -> Path:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    dst = OUT_DIR / name
    img.save(dst, "PNG", optimize=True)
    write_png_import(dst)
    return dst


def add_pixel_outline(img: Image.Image, outline_col: Tuple[int, int, int, int]) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 128:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    dst[x, y] = outline_col
                    break
    return out


# ==============================================================================
# 1. PROCESS 4 PANORAMIC 16-BIT HD-2D BACKDROPS (480x270 LOSSLESS PIXEL GRID)
# ==============================================================================

def process_backdrops() -> None:
    for fname, src_path in BACKDROP_SOURCES.items():
        if not src_path.is_file():
            print(f"[WARN] Missing backdrop source: {src_path}")
            continue
        raw = Image.open(src_path).convert("RGB")
        # Downsample sharply onto crisp 480x270 HD-2D pixel grid & quantize to rich 96-color 16-bit palette
        small = raw.resize((480, 270), Image.Resampling.LANCZOS)
        if fname == "bg_hall_of_origin.png":
            # Gently balance top-center brightness so golden Shiny Aura banners remain razor-readable
            px = small.load()
            for y in range(62):
                fade = (1.0 - y / 62.0) ** 1.35
                for x in range(480):
                    r, g, b = px[x, y]
                    lum = (r * 0.299 + g * 0.587 + b * 0.114) / 255.0
                    if lum > 0.62:
                        k = 1.0 - fade * 0.24 * ((lum - 0.62) / 0.38)
                        px[x, y] = (clamp_u8(r * k), clamp_u8(g * k * 0.98), clamp_u8(b * k * 0.94))
        small = ImageEnhance.Contrast(small).enhance(1.06)
        small = ImageEnhance.Color(small).enhance(1.08)
        quant = small.quantize(colors=112, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).convert("RGBA")
        save_asset(quant, fname)
        print(f"[OK] Backdrop: {fname} ({quant.size[0]}x{quant.size[1]})")


# ==============================================================================
# 2. CHROMA-KEY EXTRACT SERPENTINE COIL RAYQUAZA (+ SHINY BLACK-GOLD VARIANT!)
# ==============================================================================

def build_rayquaza_sprites() -> None:
    if not RAYQUAZA_SOURCE.is_file():
        print(f"[WARN] Missing Rayquaza source: {RAYQUAZA_SOURCE}")
        return
    src = Image.open(RAYQUAZA_SOURCE).convert("RGBA")
    # Downscale to crisp 160x160 pixel canvas first using BOX/NEAREST blend, then flood-fill remove magenta BG
    w0, h0 = src.size
    # Flood-fill chroma key on full-res before crisp pixel downsample for surgical edges
    px = src.load()
    visited = [[False] * h0 for _ in range(w0)]
    q: deque[Tuple[int, int]] = deque()

    def is_magenta_bg(r: int, g: int, b: int) -> bool:
        return (r > 155 and b > 155 and g < 130 and (r - g) > 55 and (b - g) > 55)

    for x in range(w0):
        for y in (0, h0 - 1):
            r, g, b, _ = px[x, y]
            if is_magenta_bg(r, g, b) and not visited[x][y]:
                visited[x][y] = True
                q.append((x, y))
    for y in range(h0):
        for x in (0, w0 - 1):
            r, g, b, _ = px[x, y]
            if is_magenta_bg(r, g, b) and not visited[x][y]:
                visited[x][y] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w0 and 0 <= ny < h0 and not visited[nx][ny]:
                r, g, b, _ = px[nx, ny]
                if is_magenta_bg(r, g, b):
                    visited[nx][ny] = True
                    q.append((nx, ny))

    # Also remove enclosed magenta loops inside Rayquaza's coils (strict high-saturation magenta only)
    for y in range(h0):
        for x in range(w0):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r > 195 and b > 195 and g < 95 and abs(r - b) < 48:
                px[x, y] = (0, 0, 0, 0)

    # Despill residual magenta fringe along silhouette
    for _ in range(2):
        to_clear = []
        for y in range(1, h0 - 1):
            for x in range(1, w0 - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if px[x - 1, y][3] == 0 or px[x + 1, y][3] == 0 or px[x, y - 1][3] == 0 or px[x, y + 1][3] == 0:
                    if r > 135 and b > 135 and g < 115 and (r + b) > g * 2 + 95:
                        to_clear.append((x, y))
                    elif b > g + 35 and r > g + 35:
                        px[x, y] = (clamp_u8(r * 0.55), clamp_u8(g), clamp_u8(b * 0.45), a)
        for cx, cy in to_clear:
            px[cx, cy] = (0, 0, 0, 0)

    bbox = src.getbbox()
    if bbox:
        src = src.crop(bbox)
    # Fit neatly into 144x144 crisp Gen 5 battle/overworld boss sprite with 4px bottom margin
    canvas = Image.new("RGBA", (144, 144), (0, 0, 0, 0))
    scale = min(136.0 / max(1, src.width), 136.0 / max(1, src.height))
    nw = max(1, int(round(src.width * scale)))
    nh = max(1, int(round(src.height * scale)))
    resized = src.resize((nw, nh), Image.Resampling.BILINEAR)
    # Hard alpha threshold for crisp nearest-neighbor pixel silhouette + dark emerald outline
    rpx = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            if a < 140:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                # Final magenta fringe guard
                if r > 140 and b > 140 and g < 95:
                    rpx[x, y] = (20, 48, 36, 255)
                else:
                    rpx[x, y] = (r, g, b, 255)
    ox = (144 - nw) // 2
    oy = 142 - nh
    canvas.paste(resized, (ox, oy), resized)
    canvas = add_pixel_outline(canvas, (10, 24, 20, 255))
    save_asset(canvas, "boss_rayquaza_coil.png")

    # Build authentic Shiny Black-and-Gold Rayquaza variant!
    shiny = canvas.copy()
    spx = shiny.load()
    for y in range(144):
        for x in range(144):
            r, g, b, a = spx[x, y]
            if a == 0:
                continue
            # Emerald/jade scales (green dominant) -> obsidian-charcoal with subtle slate-teal sheen
            if g > r + 14 and g > b + 6:
                lum = (0.25 * r + 0.60 * g + 0.15 * b) / 255.0
                spx[x, y] = (
                    clamp_u8(20 + lum * 54),
                    clamp_u8(22 + lum * 56),
                    clamp_u8(28 + lum * 64),
                    255,
                )
            # Yellow-gold rings -> radiant gleaming gold
            elif r > 170 and g > 140 and b < 110:
                spx[x, y] = (clamp_u8(min(255, r * 1.06)), clamp_u8(min(255, g * 1.02)), clamp_u8(b * 0.78), 255)
            # Deep crimson fins -> vivid vermilion-crimson
            elif r > g + 35 and r > b + 20:
                spx[x, y] = (clamp_u8(min(255, r * 1.10)), clamp_u8(g * 0.90), clamp_u8(b * 0.90), 255)
    save_asset(shiny, "boss_rayquaza_coil_shiny.png")
    print("[OK] Boss Sprites: boss_rayquaza_coil.png & boss_rayquaza_coil_shiny.png (144x144)")


# ==============================================================================
# 3. FOUR ORGANIC CIRCULAR ANCIENT ALTAR DISCS (256x256, ZERO SQUARE GRIDS!)
# ==============================================================================

def build_circular_altar(
    fname: str,
    stone_dark: Tuple[int, int, int],
    stone_mid: Tuple[int, int, int],
    stone_light: Tuple[int, int, int],
    rune_glow: Tuple[int, int, int],
    rune_core: Tuple[int, int, int],
    accent_moss: Tuple[int, int, int],
    seed: int,
    eroded_rim: bool = True,
    cracked_void: bool = False,
    marble_gold: bool = False,
) -> None:
    size = 256
    cx = cy = size / 2.0
    rng = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    # Precompute organic rim radius bumps so edges feel weathered and carved (zero sharp polygon edges)
    rim_harmonics = [(rng.uniform(0.0, math.tau), rng.uniform(0.8, 2.4), k) for k in (3, 5, 7, 11, 17)]
    ring_radii = [122.0, 108.0, 86.0, 62.0, 38.0, 18.0]
    radial_counts = [24, 20, 16, 12, 8]
    ring_offsets = [rng.uniform(0.0, math.tau) for _ in radial_counts]

    # Precompute cracks / fissures
    cracks: List[Tuple[float, float, float, float]] = []
    for _ in range(14 if cracked_void else 9):
        a0 = rng.uniform(0.0, math.tau)
        r0 = rng.uniform(22.0, 68.0)
        r1 = rng.uniform(82.0, 119.0)
        wobble = rng.uniform(-0.22, 0.22)
        cracks.append((a0, r0, r1, wobble))

    for y in range(size):
        for x in range(size):
            dx = x - cx
            dy = y - cy
            dist = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if ang < 0:
                ang += math.tau

            # Organic weathered outer silhouette
            rim_r = 122.0
            if eroded_rim:
                for ph, amp, freq in rim_harmonics:
                    rim_r += math.sin(ang * freq + ph) * (amp * (1.45 if cracked_void else 0.72))
            if dist > rim_r:
                continue

            # Determine concentric masonry tier + curved block index
            tier = 0
            for ti, rr in enumerate(ring_radii):
                if dist <= rr:
                    tier = ti
            # Curved concentric ring groove
            on_ring_seam = False
            for rr in ring_radii[1:]:
                if abs(dist - rr) < (1.45 if not marble_gold else 1.25):
                    on_ring_seam = True
                    break

            # Radial curved slab seam (staggered per ring — strictly concentric, never rectangular!)
            on_radial_seam = False
            slab_hash = 0.5
            if tier < len(radial_counts):
                n_slabs = radial_counts[tier]
                a_shift = (ang + ring_offsets[tier]) % math.tau
                slab_f = (a_shift / math.tau) * n_slabs
                slab_idx = int(slab_f)
                frac = slab_f - slab_idx
                seam_w = 0.045 * (70.0 / max(24.0, dist))
                if frac < seam_w or frac > (1.0 - seam_w):
                    on_radial_seam = True
                slab_hash = ((slab_idx * 73 + tier * 31 + seed * 13) % 97) / 97.0

            # Top-left directional HD-2D shading across stone disc + subtle Bayer grain
            light_n = (-dx * 0.55 - dy * 0.72) / 135.0
            grain = math.sin(x * 0.37 + y * 0.23 + seed) * 0.06 + math.cos(x * 0.19 - y * 0.41) * 0.05
            shade = 0.52 + light_n * 0.26 + (slab_hash - 0.5) * 0.16 + grain
            # Outer rim bevel shadow
            if dist > rim_r - 4.5:
                shade -= 0.28 * ((dist - (rim_r - 4.5)) / 4.5)
            elif dist > rim_r - 9.0:
                shade += 0.14

            # Quantized 4-tone Bayer dithered stone color
            b_val = bayer(x, y)
            t_col = shade + (b_val - 0.5) * 0.12
            if t_col < 0.36:
                col = stone_dark
            elif t_col < 0.62:
                col = lerp_col(stone_dark, stone_mid, (t_col - 0.36) / 0.26)
            else:
                col = lerp_col(stone_mid, stone_light, (t_col - 0.62) / 0.38)

            # Dark mortar / marble gold inlay in concentric seams
            if on_ring_seam or on_radial_seam:
                if marble_gold and on_ring_seam and abs(dist - 86.0) < 2.2 or (marble_gold and abs(dist - 108.0) < 2.2):
                    col = lerp_col(rune_glow, rune_core, 0.55)
                else:
                    col = lerp_col(stone_dark, (10, 12, 18), 0.55)

            # Luminous ancient rune ring band between r=66..82 and inner ring r=39..45
            is_rune = False
            if 67.0 <= dist <= 81.0:
                # 16 geometric ancient draconic/arcane rune glyphs along the ring
                g_pos = (ang / math.tau) * 18.0
                g_idx = int(g_pos)
                gu = (g_pos - g_idx) * 2.0 - 1.0  # -1..1
                gv = ((dist - 67.0) / 14.0) * 2.0 - 1.0  # -1..1
                # Outer thin glowing border rings
                if abs(abs(gv) - 0.84) < 0.16:
                    is_rune = True
                elif abs(gu) < 0.62 and abs(gv) < 0.62:
                    pat = (g_idx + seed) % 5
                    if pat == 0 and (abs(gu) < 0.16 or abs(gv) < 0.16):
                        is_rune = True
                    elif pat == 1 and abs(abs(gu) + abs(gv) - 0.52) < 0.15:
                        is_rune = True
                    elif pat == 2 and (abs(gu - gv) < 0.16 or abs(gu + gv) < 0.16):
                        is_rune = True
                    elif pat == 3 and (abs(gv + 0.35) < 0.14 or abs(abs(gu) - 0.35) < 0.14):
                        is_rune = True
                    elif pat == 4 and abs(math.hypot(gu, gv) - 0.38) < 0.14:
                        is_rune = True
            elif 40.0 <= dist <= 44.5 or 19.0 <= dist <= 22.0:
                if abs(math.sin(ang * 12.0)) > 0.25 or marble_gold:
                    is_rune = True
            elif dist < 17.0:
                # Central crest star / sigil
                star = abs(math.cos(ang * 4.0)) * 13.0 + 3.0
                if abs(dist - star) < 1.9 or dist < 4.0:
                    is_rune = True

            if is_rune:
                glow_t = 0.65 if b_val > 0.45 else 1.0
                col = lerp_col(rune_glow, rune_core, glow_t)

            # Organic fissures / cracks (either glowing crimson void cracks or lush moss fissures!)
            for a0, r0, r1, wob in cracks:
                if r0 <= dist <= r1:
                    u = (dist - r0) / max(1.0, r1 - r0)
                    ca = (a0 + math.sin(u * 4.5) * wob) % math.tau
                    da = abs(((ang - ca + math.pi) % math.tau) - math.pi)
                    arc_px = da * dist
                    if arc_px < 1.5:
                        col = lerp_col(rune_glow, rune_core, 0.7) if cracked_void else lerp_col(stone_dark, accent_moss, 0.78)
                    elif arc_px < 3.4 and not cracked_void and not marble_gold:
                        if b_val > 0.38:
                            col = lerp_col(col, accent_moss, 0.65)

            # Creeping moss tufts around eroded outer perimeter (Sky Pillar & Cerulean Cave)
            if not marble_gold and not cracked_void and dist > rim_r - 18.0:
                moss_n = math.sin(ang * 9.0 + seed) * math.cos(dist * 0.22 + ang * 4.0)
                if moss_n > 0.34 and b_val > 0.28:
                    col = lerp_col(accent_moss, stone_light, 0.18 if b_val > 0.7 else 0.0)

            # Crisp outer dark stone rim outline
            if dist > rim_r - 1.8:
                col = (12, 16, 20)

            px[x, y] = (col[0], col[1], col[2], 255)

    save_asset(img, fname)
    print(f"[OK] Circular Altar: {fname} (256x256)")


# ==============================================================================
# 4. ORGANIC HD-2D FOREGROUND PILLARS, BALUSTRADES, CRAGS, CRYSTALS & 18 PLATES
# ==============================================================================

def build_sky_pillar_column() -> None:
    """Tall weathered carved jade-and-stone dragon pillar with ancient reliefs, moss & creeping vines."""
    w, h = 76, 224
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w / 2.0
    c_dark = (22, 42, 40)
    c_mid = (52, 86, 76)
    c_hi = (108, 140, 120)
    c_gold = (182, 162, 98)
    c_moss = (44, 114, 62)
    c_moss_hi = (92, 164, 88)
    c_rune = (104, 242, 198)

    # Sparse realistic edge chips (not wavy scallops)
    chips = [(38, 12, -3.5), (96, 14, 3.0), (154, 10, -3.0)]

    for y in range(6, h - 6):
        v = (y - 6) / float(h - 12)
        is_cap = v < 0.11
        is_base = v > 0.89
        half_w = 27.0 if (v < 0.045 or v > 0.955) else (23.5 if (is_cap or is_base) else 19.5)
        for x in range(w):
            dx = x - cx
            # Apply subtle realistic chipped notches only at sparse heights
            edge_l = -half_w
            edge_r = half_w
            for cy0, span, depth in chips:
                if abs(y - cy0) < span:
                    cfrac = 1.0 - abs(y - cy0) / float(span)
                    if depth < 0:
                        edge_l -= depth * cfrac
                    else:
                        edge_r -= depth * cfrac
            if dx < edge_l or dx > edge_r:
                continue

            nx = dx / max(1.0, half_w)
            cyl = math.sqrt(max(0.0, 1.0 - min(0.99, nx * nx)))
            flute = math.cos(nx * math.pi * 5.0) * 0.09 if (not is_cap and not is_base) else 0.0
            shade = 0.24 + cyl * 0.54 - nx * 0.24 + flute

            # Horizontal weathered stone drum joints
            if y in (36, 72, 108, 144, 180):
                shade -= 0.28
            elif y in (37, 73, 109, 145, 181):
                shade += 0.12

            # Carved relief frieze bands with ancient draconic glyphs
            in_band = (abs(v - 0.14) < 0.032 or abs(v - 0.48) < 0.036 or abs(v - 0.84) < 0.032)
            bv = bayer(x, y)
            t = shade + (bv - 0.5) * 0.10
            if t < 0.35:
                col = c_dark
            elif t < 0.66:
                col = lerp_col(c_dark, c_mid, (t - 0.35) / 0.31)
            else:
                col = lerp_col(c_mid, c_hi, (t - 0.66) / 0.34)

            if in_band:
                col = lerp_col(col, c_gold, 0.34)
                # Recessed carved square-spiral key-fret & glowing jade runes
                gx = int((nx + 1.0) * 10.0) % 4
                gy = (y // 2) % 4
                if (gx == 1 and gy in (1, 2)) or (gy == 1 and gx in (1, 2)):
                    col = lerp_col(c_mid, c_rune, 0.72) if abs(nx) < 0.62 else c_dark
            elif abs(v - 0.11) < 0.012 or abs(v - 0.89) < 0.012:
                col = lerp_col(c_mid, c_gold, 0.48)

            # Natural creeping moss only clinging to top crown & stone ledges
            if (v < 0.085 and math.sin(x * 0.25 + y * 0.1) > -0.1) or (v > 0.915 and math.cos(x * 0.22) > 0.05):
                col = c_moss_hi if bv > 0.52 else c_moss
            elif y in (35, 36, 143, 144) and math.sin(x * 0.31 + y) > 0.35:
                col = c_moss

            px[x, y] = (col[0], col[1], col[2], 255)

    # Diagonal organic creeping vine tendrils wrapping gently across the stone shaft
    drw = ImageDraw.Draw(img)
    for start_y, dir_x, length in [(24, 1, 78), (112, -1, 72)]:
        for i in range(length):
            u = i / float(length)
            vx = int(round(cx + dir_x * (-16.0 + u * 32.0) + math.sin(i * 0.26) * 2.5))
            vy = start_y + i
            if 0 <= vx < w and 0 <= vy < h and px[vx, vy][3] > 0:
                col = c_moss_hi if (i % 4 == 0) else c_moss
                drw.point((vx, vy), fill=(col[0], col[1], col[2], 255))
                if vx + 1 < w and px[vx + 1, vy][3] > 0:
                    drw.point((vx + 1, vy), fill=(c_dark[0], c_dark[1], c_dark[2], 255))
                if i % 9 == 4 and 0 <= vx + dir_x * 2 < w and vy + 1 < h:
                    x0, x1 = sorted((vx + dir_x, vx + dir_x * 2))
                    drw.rectangle((x0, vy, x1, vy + 1), fill=(c_moss_hi[0], c_moss_hi[1], c_moss_hi[2], 255))

    # Sparse dangling vines off the capital rim
    for vx0, vy0, vlen in [(15, 24, 34), (60, 26, 44)]:
        for i in range(vlen):
            ox = int(round(math.sin(i * 0.22 + vx0) * 1.6))
            col = c_moss_hi if (i % 4 == 0) else c_moss
            drw.point((vx0 + ox, vy0 + i), fill=(col[0], col[1], col[2], 255))

    img = add_pixel_outline(img, (12, 22, 22, 255))
    save_asset(img, "prop_sky_pillar_col.png")
    print("[OK] Prop: prop_sky_pillar_col.png")


def build_sky_floating_crag() -> None:
    """Organic floating weathered circular stone terrace atop a jagged mossy rock crag + hanging vines."""
    w, h = 104, 88
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w / 2.0
    r_dark = (36, 48, 52)
    r_mid = (72, 92, 90)
    r_hi = (132, 152, 136)
    m_dark = (34, 92, 54)
    m_hi = (88, 168, 90)

    # Top weathered circular disc (ellipse y=14..32) + organic jagged rock underside tapering to y=74
    for y in range(10, 78):
        for x in range(8, w - 8):
            dx = x - cx
            # Top terrace ellipse
            in_top = ((dx / 38.0) ** 2 + ((y - 22.0) / 10.5) ** 2) <= 1.0
            # Underside crag tapering organically
            in_body = False
            if y >= 22:
                u = max(0.0, min(1.0, (y - 22.0) / 55.0))
                max_hw = 37.0 * ((1.0 - u) ** 0.85)
                jagged = math.sin(y * 0.35 + dx * 0.14) * 5.0 + math.cos(dx * 0.25) * 4.5
                if abs(dx) <= max_hw + jagged * (1.0 - u * 0.6):
                    in_body = True
            if not in_top and not in_body:
                continue

            bv = bayer(x, y)
            if in_top:
                # Curved concentric stone terrace top with moss overhang
                rd = math.hypot(dx / 38.0, (y - 22.0) / 10.5)
                shade = 0.72 - rd * 0.24 - (dx / 85.0) * 0.16 + (bv - 0.5) * 0.12
                col = lerp_col(r_mid, r_hi, max(0.0, min(1.0, shade)))
                if abs(rd - 0.62) < 0.08:
                    col = lerp_col(r_dark, (104, 240, 198), 0.55)
                if rd > 0.78 and math.sin(dx * 0.35 + y) > 0.05:
                    col = m_hi if bv > 0.5 else m_dark
            else:
                u = (y - 22.0) / 52.0
                facet = math.sin(dx * 0.22 + y * 0.12) * 0.22 - (dx / 45.0) * 0.25 - u * 0.28
                t = 0.45 + facet + (bv - 0.5) * 0.14
                col = lerp_col(r_dark, r_mid, max(0.0, min(1.0, t * 1.4))) if t < 0.58 else lerp_col(r_mid, r_hi, (t - 0.58) / 0.42)
                if y < 31 and math.sin(dx * 0.42) > -0.15:
                    col = m_hi if bv > 0.55 else m_dark
            px[x, y] = (col[0], col[1], col[2], 255)

    # Hanging roots and trailing moss vines beneath the floating island
    drw = ImageDraw.Draw(img)
    for vx, vy0, vlen in [(24, 34, 34), (36, 46, 36), (52, 62, 22), (68, 44, 38), (78, 34, 30)]:
        for i in range(vlen):
            ox = int(round(math.sin(i * 0.28 + vx) * 1.8))
            col = m_hi if (i % 4 == 0) else m_dark
            if 0 <= vx + ox < w and 0 <= vy0 + i < h:
                drw.point((vx + ox, vy0 + i), fill=(col[0], col[1], col[2], 255))

    img = add_pixel_outline(img, (14, 22, 24, 255))
    save_asset(img, "prop_sky_floating_crag.png")
    print("[OK] Prop: prop_sky_floating_crag.png")


def build_curved_balustrade(
    fname: str,
    stone_dark: Tuple[int, int, int],
    stone_mid: Tuple[int, int, int],
    stone_hi: Tuple[int, int, int],
    trim_col: Tuple[int, int, int],
    moss_col: Tuple[int, int, int],
    dragon_finials: bool = False,
    shattered: bool = False,
) -> None:
    """Curved low stone parapet/balustrade arc framing the rear crescent of the circular altar."""
    w, h = 240, 72
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w / 2.0

    for x in range(10, w - 10):
        u = (x - cx) / (w * 0.44)  # -1..1
        if abs(u) > 1.0:
            continue
        # Leave central doorway/opening at back OR gentle horseshoe curve arching upward in center
        # Horseshoe crescent curving around rear of circular altar
        arc_y = 26.0 + (u * u) * 26.0
        # Optional shattered gaps for Distortion World
        if shattered and ((0.22 < abs(u) < 0.36) or (0.64 < abs(u) < 0.74)):
            continue
        if dragon_finials and abs(u) < 0.22:
            # Open central altar vista framed by twin dragon head finials!
            continue

        top_y = int(round(arc_y))
        bot_y = int(round(arc_y + 18.0))
        for y in range(max(4, top_y), min(h - 2, bot_y)):
            local_v = (y - top_y) / 18.0
            # Carved balustrade cutout arches every 14px
            bal_phase = ((x % 14) / 14.0)
            in_rail = (local_v < 0.26 or local_v > 0.78)
            in_post = (bal_phase < 0.34 or bal_phase > 0.78)
            if not in_rail and not in_post:
                continue
            bv = bayer(x, y)
            shade = 0.78 - local_v * 0.42 - abs(u) * 0.14 + (bv - 0.5) * 0.12
            if shattered and local_v < 0.35 and math.sin(x * 0.7) > 0.45:
                continue
            col = lerp_col(stone_dark, stone_mid, max(0.0, min(1.0, shade * 1.4))) if shade < 0.55 else lerp_col(stone_mid, stone_hi, (shade - 0.55) / 0.45)
            if abs(local_v - 0.16) < 0.10:
                col = lerp_col(col, trim_col, 0.55)
            if not shattered and moss_col != (0, 0, 0) and math.sin(x * 0.19 + y * 0.25) > 0.55:
                col = moss_col
            px[x, y] = (col[0], col[1], col[2], 255)

    # Sculpted twin stone dragon head finials on Sky Pillar balustrade!
    if dragon_finials:
        drw = ImageDraw.Draw(img)
        for side in (-1, 1):
            hx = int(cx + side * 29)
            hy = 23
            # Sculpted shadowed neck & curved dragon silhouette
            neck_pts = [(hx - side * 2, hy + 19), (hx + side * 8, hy + 19), (hx + side * 6, hy + 2), (hx - side * 1, hy + 2)]
            drw.polygon(neck_pts, fill=(stone_mid[0], stone_mid[1], stone_mid[2], 255))
            # Upper snout + brow ridge + swept horns
            head_pts = [
                (hx - side * 12, hy - 3), (hx - side * 5, hy - 8), (hx + side * 4, hy - 9),
                (hx + side * 10, hy - 4), (hx + side * 6, hy + 3), (hx - side * 2, hy + 4),
                (hx - side * 10, hy + 1),
            ]
            drw.polygon(head_pts, fill=(stone_hi[0], stone_hi[1], stone_hi[2], 255))
            # Shadowed lower jaw
            drw.polygon([(hx - side * 10, hy + 1), (hx - side * 2, hy + 4), (hx + side * 5, hy + 3), (hx - side * 4, hy - 1)], fill=(stone_dark[0], stone_dark[1], stone_dark[2], 255))
            # Swept dragon antler horns & glowing emerald eye
            drw.line([(hx + side * 3, hy - 8), (hx + side * 14, hy - 15)], fill=(stone_hi[0], stone_hi[1], stone_hi[2], 255), width=2)
            drw.line([(hx + side * 6, hy - 5), (hx + side * 15, hy - 9)], fill=(stone_mid[0], stone_mid[1], stone_mid[2], 255), width=2)
            ex0, ex1 = sorted((hx - side * 5, hx - side * 4))
            drw.rectangle((ex0, hy - 5, ex1, hy - 4), fill=(trim_col[0], trim_col[1], trim_col[2], 255))

    img = add_pixel_outline(img, (12, 16, 20, 255))
    save_asset(img, fname)
    print(f"[OK] Balustrade: {fname}")


def build_distortion_props() -> None:
    """Twisted jagged obsidian fang monolith veined with branching crimson cracks + floating upside-down waterfall crag."""
    # 1. Foreground jagged obsidian monolith (sharp asymmetric faceted basalt fang!)
    w, h = 88, 196
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    drw = ImageDraw.Draw(img)
    obs_d = (14, 10, 24)
    obs_m = (38, 24, 56)
    obs_h = (82, 54, 104)
    crim = (232, 48, 84)
    crim_hi = (255, 156, 182)

    # Three overlapping jagged asymmetric obsidian spires forming a dramatic broken monolith silhouette
    main_l = [(44, 8), (22, 62), (16, 128), (20, 188), (44, 188), (48, 92)]
    main_r = [(44, 8), (48, 92), (44, 188), (68, 188), (72, 134), (62, 68)]
    sub_l = [(22, 58), (8, 98), (16, 166), (32, 174), (30, 102)]
    sub_r = [(66, 76), (80, 114), (72, 172), (56, 178), (58, 116)]

    drw.polygon(sub_l, fill=(obs_m[0], obs_m[1], obs_m[2], 255))
    drw.polygon(sub_r, fill=(obs_d[0], obs_d[1], obs_d[2], 255))
    drw.polygon(main_l, fill=(obs_m[0], obs_m[1], obs_m[2], 255))
    drw.polygon(main_r, fill=(obs_d[0], obs_d[1], obs_d[2], 255))
    # Lit left ridge highlight bevel
    drw.polygon([(44, 8), (34, 48), (28, 112), (34, 172), (46, 92)], fill=(obs_h[0], obs_h[1], obs_h[2], 255))

    # Organic jagged crimson lightning-fissure veins cracking through the obsidian
    veins = [
        [(44, 24), (38, 52), (48, 78), (34, 108), (44, 142), (38, 176)],
        [(48, 78), (60, 96), (54, 124)],
        [(34, 108), (22, 122), (26, 148)],
        [(44, 142), (58, 156), (62, 174)],
    ]
    for vpts in veins:
        drw.line(vpts, fill=(crim[0], crim[1], crim[2], 255), width=3)
        drw.line(vpts, fill=(crim_hi[0], crim_hi[1], crim_hi[2], 255), width=1)

    # Erupting faceted crimson crystal shards jutting out of the fissures
    for bx, by, tx, ty in [(24, 92, 6, 70), (64, 104, 82, 82), (22, 144, 8, 130), (60, 62, 76, 44)]:
        drw.polygon([(bx, by - 7), (bx, by + 7), (tx, ty)], fill=(crim[0], crim[1], crim[2], 255))
        drw.line([(bx, by - 2), (tx, ty)], fill=(crim_hi[0], crim_hi[1], crim_hi[2], 255), width=2)

    img = add_pixel_outline(img, (8, 5, 16, 255))
    save_asset(img, "prop_distortion_monolith.png")

    # 2. Floating gravity-defying obsidian crag with upside-down mist waterfall!
    cw, ch = 96, 104
    cimg = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    cpx = cimg.load()
    ccx = cw / 2.0
    for y in range(28, 88):
        u = (y - 28.0) / 60.0
        hw = 34.0 * math.sin(u * math.pi) ** 0.65
        for x in range(8, cw - 8):
            dx = x - ccx
            jag = math.sin(y * 0.32 + dx * 0.15) * 5.0
            if abs(dx) > hw + jag:
                continue
            bv = bayer(x, y)
            shade = 0.44 - (dx / 40.0) * 0.28 + (0.25 if u < 0.35 else -0.12) + (bv - 0.5) * 0.12
            col = lerp_col(obs_d, obs_m, max(0.0, min(1.0, shade * 1.4))) if shade < 0.58 else lerp_col(obs_m, obs_h, (shade - 0.58) / 0.42)
            if abs(math.sin(x * 0.18 + y * 0.12)) < 0.11:
                col = crim
            cpx[x, y] = (col[0], col[1], col[2], 255)
    # Upside-down silver-lavender mist waterfall streaming UPWARD from the crag!
    for y in range(2, 46):
        alpha = int(195 * (y / 46.0))
        for x in range(int(ccx) - 6, int(ccx) + 7):
            streak = math.sin(x * 1.1 + y * 0.25)
            if streak > -0.25:
                wcol = (210, 218, 248) if streak > 0.45 else (142, 132, 196)
                cpx[x, y] = (wcol[0], wcol[1], wcol[2], alpha)
    cimg = add_pixel_outline(cimg, (10, 6, 20, 255))
    save_asset(cimg, "prop_distortion_crag.png")
    print("[OK] Props: prop_distortion_monolith.png & prop_distortion_crag.png")


def build_hall_of_origin_props() -> None:
    """Fluted ivory white-marble & gold-inlaid foreground pillar + 18 beveled luminous Elemental Plates!"""
    w, h = 76, 224
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w / 2.0
    m_dark = (146, 138, 130)
    m_mid = (216, 208, 196)
    m_hi = (252, 248, 238)
    g_dark = (166, 118, 38)
    g_hi = (255, 228, 124)

    for y in range(6, h - 6):
        v = (y - 6) / float(h - 12)
        is_cap = v < 0.11
        is_base = v > 0.89
        half_w = 27.0 if (v < 0.045 or v > 0.955) else (23.5 if (is_cap or is_base) else 19.5)
        for x in range(w):
            dx = x - cx
            if abs(dx) > half_w:
                continue
            nx = dx / max(1.0, half_w)
            cyl = math.sqrt(max(0.0, 1.0 - min(0.99, nx * nx)))
            flute = math.cos(nx * math.pi * 6.0) * 0.14 if (not is_cap and not is_base) else 0.0
            shade = 0.28 + cyl * 0.55 - nx * 0.22 + flute
            bv = bayer(x, y)
            t = shade + (bv - 0.5) * 0.10
            # Gold inlaid capital bands, necking rings & base trim
            in_gold = (
                abs(v - 0.05) < 0.016 or abs(v - 0.11) < 0.016 or abs(v - 0.89) < 0.016
                or abs(v - 0.50) < 0.014 or (is_cap and abs(math.sin(nx * 5.0)) > 0.72)
            )
            if in_gold:
                col = lerp_col(g_dark, g_hi, max(0.0, min(1.0, t)))
            else:
                col = lerp_col(m_dark, m_mid, max(0.0, min(1.0, t * 1.45))) if t < 0.58 else lerp_col(m_mid, m_hi, (t - 0.58) / 0.42)
            px[x, y] = (col[0], col[1], col[2], 255)

    img = add_pixel_outline(img, (54, 46, 40, 255))
    save_asset(img, "prop_marble_pillar.png")

    # 18 Beveled Luminous Elemental Plates (24x32 RGBA each!)
    plate_palette = [
        ("flame",    (235, 72, 46),  (255, 206, 128)),
        ("splash",   (44, 152, 238), (186, 242, 255)),
        ("zap",      (246, 204, 42), (255, 252, 186)),
        ("meadow",   (54, 198, 92),  (196, 255, 178)),
        ("icicle",   (96, 220, 248), (234, 254, 255)),
        ("fist",     (198, 62, 48),  (255, 172, 134)),
        ("toxic",    (168, 64, 214), (242, 182, 255)),
        ("earth",    (194, 132, 56), (250, 222, 152)),
        ("sky",      (108, 196, 246),(224, 248, 255)),
        ("mind",     (244, 86, 168), (255, 204, 236)),
        ("insect",   (144, 202, 44), (232, 255, 164)),
        ("stone",    (166, 140, 96), (238, 224, 186)),
        ("spooky",   (104, 72, 188), (206, 184, 255)),
        ("draco",    (76, 98, 238),  (174, 236, 255)),
        ("dread",    (74, 58, 96),   (174, 162, 206)),
        ("iron",     (154, 172, 190),(236, 244, 252)),
        ("pixie",    (248, 146, 212),(255, 232, 248)),
        ("blank",    (234, 218, 162),(255, 252, 234)),
    ]
    pw, ph = 24, 32
    for idx, (_pname, c_main, c_hi) in enumerate(plate_palette):
        pimg = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        ppx = pimg.load()
        for y in range(2, ph - 2):
            for x in range(2, pw - 2):
                # Chamfered octagonal tablet silhouette
                corner = (x < 5 and y < 5 and (5 - x) + (5 - y) > 3) or \
                         (x >= pw - 5 and y < 5 and (x - (pw - 6)) + (5 - y) > 3) or \
                         (x < 5 and y >= ph - 5 and (5 - x) + (y - (ph - 6)) > 3) or \
                         (x >= pw - 5 and y >= ph - 5 and (x - (pw - 6)) + (y - (ph - 6)) > 3)
                if corner:
                    continue
                edge = (x in (2, 3, pw - 3, pw - 4) or y in (2, 3, ph - 3, ph - 4))
                if edge:
                    # Ornate beveled gold rim!
                    top_left = (x < pw // 2 and y < ph // 2)
                    ppx[x, y] = (255, 232, 134, 255) if top_left else (188, 138, 48, 255)
                else:
                    dx = (x - pw / 2.0) / 8.0
                    dy = (y - ph / 2.0) / 11.0
                    rad = math.hypot(dx, dy)
                    col = lerp_col(c_hi, c_main, min(1.0, rad * 0.95))
                    # Central radiant rune diamond sigil
                    if abs(abs(x - pw / 2.0) + abs(y - ph / 2.0) - 4.0) < 1.1 or (abs(x - pw / 2.0) < 1.2 and abs(y - ph / 2.0) < 1.2):
                        col = (255, 255, 245)
                    ppx[x, y] = (col[0], col[1], col[2], 255)
        pimg = add_pixel_outline(pimg, (42, 32, 22, 255))
        save_asset(pimg, f"plate_{idx:02d}.png")
    print("[OK] Props: prop_marble_pillar.png + 18 beveled Elemental Plates (plate_00..17.png)")


def build_cerulean_cave_props() -> None:
    """Towering organic amethyst crystal cluster + jagged psychic floating rock shard + crackling psychic arc."""
    # 1. Towering Amethyst/Magenta Crystal Cluster (96x152 RGBA)
    w, h = 96, 152
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    drw = ImageDraw.Draw(img)
    # Multi-pronged hexagonal crystal prisms (dark, mid, bright facet halves for crisp 16-bit crystal luster)
    spires = [
        (48, 132, 46, 14, 17, (112, 26, 174), (194, 68, 244), (250, 206, 255)),
        (30, 136, 14, 48, 13, (88, 20, 144), (168, 52, 222), (242, 178, 255)),
        (66, 136, 82, 54, 12, (94, 22, 152), (178, 56, 230), (246, 192, 255)),
        (38, 138, 26, 86, 10, (124, 34, 188), (212, 86, 252), (255, 224, 255)),
        (58, 138, 72, 92, 10, (118, 30, 182), (206, 78, 248), (255, 218, 255)),
    ]
    for bx, by, tx, ty, hw, c_dk, c_md, c_hi in spires:
        ang = math.atan2(ty - by, tx - bx)
        px_v = -math.sin(ang) * hw
        py_v = math.cos(ang) * hw
        sh_x = bx + (tx - bx) * 0.78
        sh_y = by + (ty - by) * 0.78
        # Left bright facet
        drw.polygon([(bx, by), (bx + px_v, by + py_v), (sh_x + px_v * 0.75, sh_y + py_v * 0.75), (tx, ty)], fill=(c_md[0], c_md[1], c_md[2], 255))
        # Right shadowed facet
        drw.polygon([(bx, by), (bx - px_v, by - py_v), (sh_x - px_v * 0.75, sh_y - py_v * 0.75), (tx, ty)], fill=(c_dk[0], c_dk[1], c_dk[2], 255))
        # Specular crystal ridge highlight
        drw.line([(bx + px_v * 0.25, by + py_v * 0.25), (tx, ty)], fill=(c_hi[0], c_hi[1], c_hi[2], 255), width=2)
        drw.line([(sh_x + px_v * 0.72, sh_y + py_v * 0.72), (tx, ty)], fill=(255, 244, 255, 255), width=1)

    # Organic jagged dark-slate cavern stone base
    rock_pts = [(12, 144), (20, 124), (36, 128), (50, 120), (66, 128), (82, 124), (88, 144)]
    drw.polygon(rock_pts, fill=(38, 34, 62, 255))
    drw.polygon([(16, 144), (24, 130), (46, 132), (62, 136), (82, 144)], fill=(22, 18, 38, 255))
    img = add_pixel_outline(img, (12, 6, 26, 255))
    save_asset(img, "prop_amethyst_cluster.png")

    # 2. Telekinetically Suspended Jagged Rock Shard (64x64 RGBA — sharp jagged basalt shard + subtle violet glow, NOT an orb!)
    rw, rh = 64, 64
    rimg = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    rdrw = ImageDraw.Draw(rimg)
    # Soft diamond/jagged psychic aura glint behind shard
    rdrw.polygon([(32, 4), (54, 24), (44, 58), (18, 54), (10, 26)], fill=(196, 68, 255, 68))
    # Main jagged irregular faceted basalt rock shard + smaller orbiting splinter
    rdrw.polygon([(30, 8), (48, 18), (52, 36), (38, 54), (20, 48), (12, 30), (19, 16)], fill=(48, 42, 78, 255))
    rdrw.polygon([(30, 8), (48, 18), (34, 32), (19, 16)], fill=(96, 86, 144, 255))
    rdrw.polygon([(34, 32), (52, 36), (38, 54), (20, 48)], fill=(24, 20, 46, 255))
    # Small floating jagged splinter off to side
    rdrw.polygon([(52, 12), (60, 18), (55, 25), (49, 20)], fill=(74, 66, 114, 255))
    # Glowing psychic fracture vein
    rdrw.line([(22, 22), (34, 32), (44, 26)], fill=(238, 132, 255, 255), width=2)
    rimg = add_pixel_outline(rimg, (14, 8, 28, 255))
    save_asset(rimg, "prop_psychic_rock_shard.png")

    # 3. Crackling Electric-Violet Psychic Energy Arc (96x48 RGBA)
    aw, ah = 96, 48
    aimg = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    adrw = ImageDraw.Draw(aimg)
    pts1 = [(4, 26), (18, 16), (30, 28), (46, 10), (62, 26), (76, 14), (92, 24)]
    pts2 = [(8, 34), (24, 22), (42, 36), (58, 18), (74, 34), (88, 20)]
    adrw.line(pts1, fill=(182, 44, 244, 175), width=5)
    adrw.line(pts1, fill=(238, 136, 255, 235), width=3)
    adrw.line(pts1, fill=(255, 244, 255, 255), width=1)
    adrw.line(pts2, fill=(164, 38, 236, 140), width=3)
    adrw.line(pts2, fill=(246, 188, 255, 220), width=1)
    save_asset(aimg, "prop_psychic_arc.png")
    print("[OK] Props: prop_amethyst_cluster.png, prop_psychic_rock_shard.png, prop_psychic_arc.png")


def build_vfx_and_generic_organic_props() -> None:
    """Volumetric god-ray shaft, mist wisps, shiny stars, and generic non-blocky organic domain props."""
    # 1. Volumetric Celestial Light Shaft (64x192 RGBA)
    bw, bh = 64, 192
    beam = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    bpx = beam.load()
    for y in range(bh):
        v = y / float(bh - 1)
        half_w = 10.0 + v * 20.0
        for x in range(bw):
            dx = abs(x - bw / 2.0)
            if dx > half_w:
                continue
            lat = max(0.0, 1.0 - (dx / half_w) ** 1.6)
            vert = (1.0 - v * 0.72) * min(1.0, v * 5.0 + 0.35)
            ray_band = 0.75 + 0.25 * math.cos((x - bw / 2.0) * 0.45)
            a = clamp_u8(lat * vert * ray_band * 155.0)
            if a > 8:
                bpx[x, y] = (255, 250, 224, a)
    save_asset(beam, "vfx_volumetric_beam.png")

    # 2. Organic Cloud / Storm Mist Wisp (64x32 RGBA — replaces blocky BoxMesh clouds everywhere!)
    mw, mh = 64, 32
    mist = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    mdrw = ImageDraw.Draw(mist)
    puffs = [(18, 18, 12), (30, 14, 14), (44, 17, 12), (24, 21, 10), (38, 21, 10)]
    for cx, cy, rad in puffs:
        mdrw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(216, 232, 238, 195))
    for cx, cy, rad in [(28, 13, 10), (40, 15, 9), (18, 16, 8)]:
        mdrw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(244, 250, 252, 220))
    save_asset(mist, "prop_organic_cloud.png")

    # 3. Organic Foliage Canopy (64x56 RGBA — replaces blocky BoxMesh tree canopies!)
    fw, fh = 64, 56
    fol = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    fdrw = ImageDraw.Draw(fol)
    for cx, cy, rad, col in [
        (32, 32, 22, (112, 138, 118, 255)),
        (18, 30, 14, (132, 156, 136, 255)),
        (46, 30, 14, (124, 148, 128, 255)),
        (32, 20, 16, (176, 198, 178, 255)),
        (24, 24, 12, (204, 224, 206, 255)),
        (40, 24, 11, (192, 212, 194, 255)),
    ]:
        fdrw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=col)
    fol = add_pixel_outline(fol, (22, 28, 26, 255))
    save_asset(fol, "prop_organic_canopy.png")

    # 4. Crisp 4pt & 8pt Pixel Shiny Sparkle Stars (16x16 RGBA)
    for fname, c_core, c_edge in [
        ("vfx_shiny_star_gold.png", (255, 254, 224), (255, 212, 68)),
        ("vfx_shiny_star_cyan.png", (236, 254, 255), (104, 236, 255)),
    ]:
        st = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        spx = st.load()
        for i in range(16):
            for w_off in (7, 8):
                dist = abs(i - 7.5)
                if dist < 7.0:
                    col = c_core if dist < 2.6 else c_edge
                    spx[w_off, i] = (col[0], col[1], col[2], 255)
                    spx[i, w_off] = (col[0], col[1], col[2], 255)
        for d in (-3, -2, 2, 3):
            spx[7 + d, 7 + d] = (c_edge[0], c_edge[1], c_edge[2], 210)
            spx[8 - d, 7 + d] = (c_edge[0], c_edge[1], c_edge[2], 210)
        save_asset(st, fname)
    print("[OK] VFX & Generic Organic Props generated.")


def main() -> int:
    print("=== BUILDING 16-BIT HD-2D LEGENDARY BIOME ASSET PACK ===")
    process_backdrops()
    build_rayquaza_sprites()

    # 4 Circular Handcrafted Altars
    build_circular_altar(
        "altar_sky_pillar.png",
        stone_dark=(46, 56, 56), stone_mid=(96, 108, 98), stone_light=(154, 162, 144),
        rune_glow=(76, 232, 174), rune_core=(236, 255, 198), accent_moss=(48, 124, 68),
        seed=384, eroded_rim=True,
    )
    build_circular_altar(
        "altar_distortion_world.png",
        stone_dark=(18, 12, 28), stone_mid=(42, 28, 56), stone_light=(76, 50, 94),
        rune_glow=(232, 48, 86), rune_core=(255, 152, 182), accent_moss=(140, 26, 54),
        seed=487, eroded_rim=True, cracked_void=True,
    )
    build_circular_altar(
        "altar_hall_of_origin.png",
        stone_dark=(158, 148, 136), stone_mid=(224, 216, 202), stone_light=(252, 248, 238),
        rune_glow=(228, 178, 66), rune_core=(255, 246, 184), accent_moss=(0, 0, 0),
        seed=493, eroded_rim=False, marble_gold=True,
    )
    build_circular_altar(
        "altar_cerulean_cave.png",
        stone_dark=(22, 18, 40), stone_mid=(46, 40, 76), stone_light=(82, 72, 120),
        rune_glow=(212, 68, 248), rune_core=(255, 196, 255), accent_moss=(92, 42, 134),
        seed=150, eroded_rim=True,
    )

    # Pillars, Balustrades, Crags, Crystals, 18 Plates & VFX
    build_sky_pillar_column()
    build_sky_floating_crag()
    build_curved_balustrade(
        "prop_sky_dragon_balustrade.png",
        stone_dark=(42, 54, 52), stone_mid=(92, 106, 96), stone_hi=(150, 160, 140),
        trim_col=(104, 240, 188), moss_col=(52, 128, 70), dragon_finials=True,
    )
    build_curved_balustrade(
        "prop_distortion_parapet.png",
        stone_dark=(18, 12, 30), stone_mid=(46, 30, 64), stone_hi=(86, 58, 108),
        trim_col=(244, 68, 104), moss_col=(0, 0, 0), shattered=True,
    )
    build_curved_balustrade(
        "prop_marble_balustrade.png",
        stone_dark=(156, 146, 134), stone_mid=(222, 214, 200), stone_hi=(252, 248, 240),
        trim_col=(246, 202, 92), moss_col=(0, 0, 0),
    )
    build_distortion_props()
    build_hall_of_origin_props()
    build_cerulean_cave_props()
    build_vfx_and_generic_organic_props()

    print(f"=== COMPLETE: {len(list(OUT_DIR.glob('*.png')))} PNG assets written to {OUT_DIR} ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
