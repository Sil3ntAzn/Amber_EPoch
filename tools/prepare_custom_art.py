#!/usr/bin/env python3
"""
Amber Epoch — Custom Art Preparation Pipeline (tools/prepare_custom_art.py)

1. Extracts crisp 96x96 transparent cutouts from all 20 standalone Mesozoic
   creature artworks in assets/sprites/ into assets/sprites/cutouts/<species>.png
   (preserving the original showcase PNGs untouched).
2. Cleans tiny detached sheet-crop edge specks (< 0.5% area) from transparent
   building cutouts in assets/buildings/.
"""

from collections import deque
import os
import sys
from PIL import Image

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SPRITES_DIR = os.path.join(PROJECT_ROOT, "assets", "sprites")
CUTOUTS_DIR = os.path.join(SPRITES_DIR, "cutouts")
BUILDINGS_DIR = os.path.join(PROJECT_ROOT, "assets", "buildings")
DINO_ATLAS_PATH = os.path.join(PROJECT_ROOT, "assets", "atlases", "real_dinos_atlas.png")

TARGET_SIZE = 96
MAX_CONTENT_W = 86
MAX_CONTENT_H = 86
BOTTOM_MARGIN = 4

# Non-species auxiliary files in assets/sprites/ to skip
SKIP_STEMS = {
    "quetzalquaza_overworld",
    "quetzalquaza_shiny",
    "quetzalquaza_showcase_bw2",
}

# Species with full scenic backdrops that already have a crisp transparent cutout in real_dinos_atlas.png
ATLAS_FALLBACK_SLOTS = {
    "quetzalquaza": 7,
}


def sample_border_stats(px, w: int, h: int):
    """Collect border color distribution (median/percentiles & bounds) from outer margin."""
    samples = []
    margin = 6
    for y in range(h):
        for x in range(w):
            if x < margin or x >= w - margin or y < margin or y >= h - margin:
                r, g, b, _ = px[x, y]
                samples.append((r, g, b))
    rs = sorted(c[0] for c in samples)
    gs = sorted(c[1] for c in samples)
    bs = sorted(c[2] for c in samples)
    n = len(samples)
    lo_i = int(n * 0.01)
    hi_i = int(n * 0.99)
    med_r = rs[n // 2]
    med_g = gs[n // 2]
    med_b = bs[n // 2]
    # Max chroma observed in border
    chromas = sorted(max(c) - min(c) for c in samples)
    max_chroma = chromas[hi_i]
    return {
        "r_min": rs[lo_i], "r_max": rs[hi_i],
        "g_min": gs[lo_i], "g_max": gs[hi_i],
        "b_min": bs[lo_i], "b_max": bs[hi_i],
        "med": (med_r, med_g, med_b),
        "max_chroma": max_chroma,
    }


def is_bg_pixel(r: int, g: int, b: int, stats: dict, is_brick: bool) -> bool:
    """Check if an RGB pixel belongs to the slate-grid or stone-brick backdrop."""
    chroma = max(r, g, b) - min(r, g, b)
    # Reject warm/saturated creature colors (orange, gold, green, pink, vivid cyan/blue)
    if r > b + 6:
        return False
    if g > b + 6:
        return False
    chroma_cap = max(stats["max_chroma"] + 12, 34 if not is_brick else 26)
    if chroma > chroma_cap:
        return False

    pad_lo = 12 if not is_brick else 14
    pad_hi = 14 if not is_brick else 18

    # Stop at true dark creature outlines (very low brightness) unless brick mortar is similar
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    if lum < (20 if not is_brick else 22):
        return False

    if (
        stats["r_min"] - pad_lo <= r <= stats["r_max"] + pad_hi
        and stats["g_min"] - pad_lo <= g <= stats["g_max"] + pad_hi
        and stats["b_min"] - pad_lo <= b <= stats["b_max"] + pad_hi
    ):
        return True

    # Also match muted grid/mortar lines slightly darker or brighter along the same cool-grey hue
    mr, mg, mb = stats["med"]
    dr, dg, db = r - mr, g - mg, b - mb
    # Allow scaling along luminance axis (uniform shift in r,g,b)
    avg_shift = (dr + dg + db) / 3.0
    dev = max(abs(dr - avg_shift), abs(dg - avg_shift), abs(db - avg_shift))
    if dev <= (9 if not is_brick else 10) and (-28 if not is_brick else -24) <= avg_shift <= (26 if not is_brick else 36):
        return True
    return False


def remove_background_flood(img: Image.Image, stem: str) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    stats = sample_border_stats(px, w, h)
    spread = max(
        stats["r_max"] - stats["r_min"],
        stats["g_max"] - stats["g_min"],
        stats["b_max"] - stats["b_min"],
    )
    is_brick = spread >= 40

    visited = bytearray(w * h)
    is_bg = bytearray(w * h)
    q = deque()

    def seed(x: int, y: int):
        idx = y * w + x
        if not visited[idx]:
            r, g, b, a = px[x, y]
            if a < 10 or is_bg_pixel(r, g, b, stats, is_brick):
                visited[idx] = 1
                is_bg[idx] = 1
                q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    visited[idx] = 1
                    r, g, b, a = px[nx, ny]
                    if a < 10 or is_bg_pixel(r, g, b, stats, is_brick):
                        is_bg[idx] = 1
                        q.append((nx, ny))

    # Second pass: catch only unmistakable enclosed background pockets (e.g. gaps between legs/tail)
    # strictly matching the exact border median slate color (never touching creature armor!)
    mr, mg, mb = stats["med"]
    fg_visited = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if is_bg[idx] or fg_visited[idx]:
                continue
            r, g, b, _ = px[x, y]
            if abs(r - mr) > 10 or abs(g - mg) > 10 or abs(b - mb) > 10:
                continue
            pocket = []
            pq = deque([(x, y)])
            fg_visited[idx] = 1
            while pq:
                px_x, px_y = pq.popleft()
                pocket.append((px_x, px_y))
                for nx, ny in ((px_x - 1, px_y), (px_x + 1, px_y), (px_x, px_y - 1), (px_x, px_y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not is_bg[nidx] and not fg_visited[nidx]:
                            nr, ng, nb, _ = px[nx, ny]
                            if abs(nr - mr) <= 12 and abs(ng - mg) <= 12 and abs(nb - mb) <= 12:
                                fg_visited[nidx] = 1
                                pq.append((nx, ny))
            if len(pocket) >= 320:
                for bx, by in pocket:
                    is_bg[by * w + bx] = 1

    # Softly clean 1px anti-aliased fringe pixels right next to removed background
    fringe = bytearray(w * h)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            idx = y * w + x
            if is_bg[idx]:
                continue
            if is_bg[idx - 1] or is_bg[idx + 1] or is_bg[idx - w] or is_bg[idx + w]:
                r, g, b, _ = px[x, y]
                chroma = max(r, g, b) - min(r, g, b)
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if chroma <= 18 and 30 <= lum <= 85 and b >= r:
                    fringe[idx] = 1

    out = rgba.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if is_bg[idx] or fringe[idx]:
                opx[x, y] = (0, 0, 0, 0)

    # Remove tiny stray detached speckles (< 0.12% of foreground area, e.g. stray brick dust)
    out = remove_tiny_components(out, min_ratio=0.0025, keep_glows=True)
    return out


def remove_tiny_components(rgba: Image.Image, min_ratio: float = 0.004, keep_glows: bool = False) -> Image.Image:
    w, h = rgba.size
    px = rgba.load()
    visited = bytearray(w * h)
    components = []

    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if visited[idx] or px[x, y][3] < 20:
                continue
            comp = []
            q = deque([(x, y)])
            visited[idx] = 1
            max_sat = 0
            touches_border = False
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cx <= 2 or cy <= 2 or cx >= w - 3 or cy >= h - 3:
                    touches_border = True
                r, g, b, _ = px[cx, cy]
                sat = max(r, g, b) - min(r, g, b)
                if sat > max_sat:
                    max_sat = sat
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not visited[nidx] and px[nx, ny][3] >= 20:
                            visited[nidx] = 1
                            q.append((nx, ny))
            components.append((comp, max_sat, touches_border))

    if not components:
        return rgba

    largest_comp = max(components, key=lambda c: len(c[0]))[0]
    largest = len(largest_comp)
    main_x0 = min(p[0] for p in largest_comp)
    main_y0 = min(p[1] for p in largest_comp)
    main_x1 = max(p[0] for p in largest_comp)
    main_y1 = max(p[1] for p in largest_comp)
    min_pixels = max(24, int(largest * min_ratio))
    out = rgba.copy()
    opx = out.load()
    for comp, max_sat, touches_border in components:
        if len(comp) == largest:
            continue
        cx0 = min(p[0] for p in comp)
        cy0 = min(p[1] for p in comp)
        cx1 = max(p[0] for p in comp)
        cy1 = max(p[1] for p in comp)
        # Distance from main body bounding box
        dx = max(0, main_x0 - cx1, cx0 - main_x1)
        dy = max(0, main_y0 - cy1, cy0 - main_y1)
        dist = max(dx, dy)
        # Remove border-touching detached artifacts or distant stray sparks/embers
        if touches_border and len(comp) < largest * 0.08:
            for cx, cy in comp:
                opx[cx, cy] = (0, 0, 0, 0)
        elif dist > 36 and len(comp) < largest * 0.015:
            for cx, cy in comp:
                opx[cx, cy] = (0, 0, 0, 0)
        elif len(comp) < min_pixels:
            # Keep intentional vivid floating stars/crystals close to the creature
            if keep_glows and max_sat >= 65 and len(comp) >= 14 and dist <= 28:
                continue
            for cx, cy in comp:
                opx[cx, cy] = (0, 0, 0, 0)
    return out


def pack_to_96(rgba: Image.Image) -> Image.Image:
    bbox = rgba.getbbox()
    if bbox is None:
        return Image.new("RGBA", (TARGET_SIZE, TARGET_SIZE), (0, 0, 0, 0))
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size
    scale = min(MAX_CONTENT_W / float(cw), MAX_CONTENT_H / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    # Crisp pixel-art downscale: Lanczos RGB + crisp alpha threshold to keep sharp pixel outlines
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    rpx = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            if a < 115:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)

    canvas = Image.new("RGBA", (TARGET_SIZE, TARGET_SIZE), (0, 0, 0, 0))
    ox = (TARGET_SIZE - nw) // 2
    oy = TARGET_SIZE - BOTTOM_MARGIN - nh
    oy = max(2, oy)
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def extract_atlas_slot(slot_idx: int) -> Image.Image:
    atlas = Image.open(DINO_ATLAS_PATH).convert("RGBA")
    cell = atlas.crop((slot_idx * 64, 0, (slot_idx + 1) * 64, 64))
    bbox = cell.getbbox()
    if bbox is None:
        return Image.new("RGBA", (TARGET_SIZE, TARGET_SIZE), (0, 0, 0, 0))
    cropped = cell.crop(bbox)
    cw, ch = cropped.size
    # Upscale 1x or crisp nearest to fit cleanly inside 96x96
    scale = min(78.0 / float(cw), 78.0 / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (TARGET_SIZE, TARGET_SIZE), (0, 0, 0, 0))
    ox = (TARGET_SIZE - nw) // 2
    oy = max(2, TARGET_SIZE - BOTTOM_MARGIN - nh)
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def clean_building_cutouts():
    targets = [
        "bw2_paleo_lab.png",
        "bw2_pokecenter.png",
        "bw2_caldera_gym.png",
        "bw2_town_house.png",
    ]
    cleaned = 0
    for fn in targets:
        p = os.path.join(BUILDINGS_DIR, fn)
        if not os.path.isfile(p):
            continue
        im = Image.open(p).convert("RGBA")
        before_bbox = im.getbbox()
        out = remove_tiny_components(im, min_ratio=0.015, keep_glows=False)
        after_bbox = out.getbbox()
        if after_bbox != before_bbox and after_bbox is not None:
            out = out.crop(after_bbox)
            out.save(p, "PNG")
            print(f"  [CLEANED BUILDING] {fn}: {im.size} -> {out.size}")
            cleaned += 1
        else:
            print(f"  [OK BUILDING]      {fn}: {im.size}")
    return cleaned


def main() -> int:
    os.makedirs(CUTOUTS_DIR, exist_ok=True)
    count = 0
    print("=== GENERATING 96x96 TRANSPARENT MESOZOIC CUTOUTS ===")
    for fn in sorted(os.listdir(SPRITES_DIR)):
        if not fn.endswith(".png"):
            continue
        stem = fn[:-4].lower()
        if stem in SKIP_STEMS:
            continue
        out_path = os.path.join(CUTOUTS_DIR, f"{stem}.png")
        if stem in ATLAS_FALLBACK_SLOTS:
            cut = extract_atlas_slot(ATLAS_FALLBACK_SLOTS[stem])
            cut.save(out_path, "PNG")
            print(f"  [ATLAS CUTOUT] {stem}.png -> 96x96 (slot {ATLAS_FALLBACK_SLOTS[stem]})")
            count += 1
            continue

        src_path = os.path.join(SPRITES_DIR, fn)
        im = Image.open(src_path)
        cut_full = remove_background_flood(im, stem)
        cut_96 = pack_to_96(cut_full)
        cut_96.save(out_path, "PNG")
        # Compute foreground coverage % for sanity checking
        alpha_px = sum(1 for px in cut_96.get_flattened_data() if px[3] > 0) if hasattr(cut_96, "get_flattened_data") else sum(1 for px in cut_96.getdata() if px[3] > 0)
        pct = 100.0 * alpha_px / float(TARGET_SIZE * TARGET_SIZE)
        print(f"  [CUTOUT]       {stem}.png -> 96x96 (coverage={pct:.1f}%)")
        count += 1

    print(f"Generated {count} Mesozoic cutouts in {CUTOUTS_DIR}")
    print("=== CHECKING BUILDING CUTOUTS ===")
    clean_building_cutouts()
    return 0


if __name__ == "__main__":
    sys.exit(main())
