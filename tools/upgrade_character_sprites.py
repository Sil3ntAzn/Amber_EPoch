#!/usr/bin/env python3
"""
Amber Epoch HD-2D Character Sprite Upgrade & Outline Cleanup Pipeline.
- Converts all 20 newly generated 4x4 walk sheets from chroma-keyed high-res JPGs into
  razor-sharp 320x320 (80x80/cell) lossless PNGs with zero chroma spill, uniform 72px height,
  3px foot baseline, sheet-wide 32-color cel quantization, and clean 1px dark-ink outlines.
- Sharpens, strips stray 1px outline bumps, cel-quantizes (<=32 flat colors/sheet), and
  unifies clean 1px dark-ink outlines across ALL existing overworld walk/bike sheets.
- Cleans semi-transparent alpha fringes on character portraits & trainer sprites.
- Ensures lossless / no-mipmap Godot .import sidecars across assets/characters/.
"""
import glob
import os
import shutil
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

PROJECT_ROOT = r"d:\Amber Epoch\amber_epoch_bw2_godot"
BRAIN_ROOT = r"C:\Users\hermb\.gemini\antigravity\brain"
MAIN_BRAIN = os.path.join(BRAIN_ROOT, "227908f9-bef2-4cf4-9652-f324d9d72630")
BW2_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "bw2")
MAIN_OW_DIR = os.path.join(PROJECT_ROOT, "assets", "characters", "main_characters", "overworld")

OUTLINE_INK = (24, 18, 30)

NEW_SHEETS = [
    "med_nurse",
    "nursery_caretaker",
    "mart_clerk",
    "guild_clerk",
    "relic_appraiser",
    "dojo_master",
    "tea_master",
    "apricorn_artisan",
    "archetype_splicer_geek",
    "archetype_trial_guide",
    "archetype_campfire_lorekeeper",
    "archetype_youngster",
    "archetype_ruin_maniac",
    "archetype_reef_diver",
    "archetype_paleo_tech_guy",
    "syndicate_grunt",
    "villager_botanist",
    "arcade_host",
    "villager_lass",
    "villager_elder_f",
]


def find_latest_generated(key: str) -> str:
    cands = []
    search_dirs = [MAIN_BRAIN] + [
        os.path.join(BRAIN_ROOT, d)
        for d in os.listdir(BRAIN_ROOT)
        if os.path.isdir(os.path.join(BRAIN_ROOT, d))
    ]
    for d in search_dirs:
        for p in glob.glob(os.path.join(d, f"gen_{key}*.jpg")):
            cands.append((os.path.getmtime(p), p))
    if not cands:
        raise FileNotFoundError(f"Missing generated sheet for {key}")
    cands.sort()
    return cands[-1][1]


def detect_chroma_mode(im_rgb: np.ndarray):
    h, w = im_rgb.shape[:2]
    samples = np.array([
        im_rgb[4, 4], im_rgb[4, w - 5], im_rgb[h - 5, 4], im_rgb[h - 5, w - 5],
        im_rgb[4, w // 2], im_rgb[h // 2, 4],
    ], dtype=np.int16)
    med = np.median(samples, axis=0)
    if med[1] > med[0] + 40 and med[1] > med[2] + 40:
        return "green", med
    if med[0] > med[1] + 40 and med[2] > med[1] + 40:
        return "magenta", med
    return "solid", med


def remove_chroma_bg(cell_rgba: Image.Image, mode: str, bg_med: np.ndarray) -> Image.Image:
    arr = np.array(cell_rgba, dtype=np.int16)
    h, w = arr.shape[:2]

    def is_bg(r, g, b):
        if mode == "green":
            return g > 115 and (g - max(r, b)) > 36
        if mode == "magenta":
            return r > 115 and b > 115 and (min(r, b) - g) > 36
        return abs(r - bg_med[0]) + abs(g - bg_med[1]) + abs(b - bg_med[2]) < 45

    visited = np.zeros((h, w), dtype=bool)
    bg_mask = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*arr[y, x, :3]):
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y, x] and is_bg(*arr[y, x, :3]):
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                if is_bg(*arr[ny, nx, :3]):
                    visited[ny, nx] = True
                    bg_mask[ny, nx] = True
                    q.append((ny, nx))

    # Also catch interior enclosed pockets (e.g. between legs/arms) that are strong pure chroma key
    r_c, g_c, b_c = arr[..., 0], arr[..., 1], arr[..., 2]
    if mode == "green":
        pure_pocket = (g_c > 175) & ((g_c - np.maximum(r_c, b_c)) > 85)
    elif mode == "magenta":
        pure_pocket = (r_c > 175) & (b_c > 175) & ((np.minimum(r_c, b_c) - g_c) > 85)
    else:
        pure_pocket = np.zeros((h, w), dtype=bool)
    bg_mask |= pure_pocket

    out = arr.copy()
    out[bg_mask, 3] = 0

    # Strip 2-pass chroma halo along silhouette + despill any faint remaining border tint
    for _ in range(3):
        alpha = out[..., 3] > 0
        pad = np.pad(alpha, 1, mode="constant", constant_values=False)
        touching = alpha & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        ys, xs = np.where(touching)
        for y, x in zip(ys, xs):
            r, g, b = out[y, x, :3]
            if mode == "green":
                if g - max(r, b) > 16 or (g > 95 and g > r + 10 and g > b + 10):
                    # If dark-ish border pixel with green spill, clamp to dark ink; if bright green, erase
                    if max(r, b) < 75 and g < 135:
                        out[y, x, 1] = max(r, b)
                    else:
                        out[y, x, 3] = 0
            elif mode == "magenta":
                if min(r, b) - g > 16 or (r > 95 and b > 95 and min(r, b) > g + 10):
                    if g < 75 and max(r, b) < 135:
                        out[y, x, 0] = min(out[y, x, 0], g + 10)
                        out[y, x, 2] = min(out[y, x, 2], g + 10)
                    else:
                        out[y, x, 3] = 0

    # Final despill sweep on boundary 2px band: clamp chroma channel to never exceed non-chroma channels
    alpha = out[..., 3] > 0
    pad = np.pad(alpha, 2, mode="constant", constant_values=False)
    band = alpha & ~(
        pad[0:-4, 2:-2] & pad[4:, 2:-2] & pad[2:-2, 0:-4] & pad[2:-2, 4:]
        & pad[1:-3, 2:-2] & pad[3:-1, 2:-2] & pad[2:-2, 1:-3] & pad[2:-2, 3:-1]
    )
    ys, xs = np.where(band)
    for y, x in zip(ys, xs):
        r, g, b = out[y, x, :3]
        if mode == "green" and g > max(r, b) + 6:
            out[y, x, 1] = max(r, b)
        elif mode == "magenta" and min(r, b) > g + 10:
            # Only neutralize if very neon-pink/magenta near dark border
            if g < 90 and (r + b) > g * 2 + 40:
                avg = (int(r) + int(g) + int(b)) // 3
                out[y, x, 0] = min(r, avg)
                out[y, x, 2] = min(b, avg)

    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def strip_small_islands_and_spurs(arr: np.ndarray, min_comp: int = 12) -> np.ndarray:
    out = arr.copy()
    mask = out[..., 3] > 0
    H, W = mask.shape
    vis = np.zeros_like(mask)
    for y in range(H):
        for x in range(W):
            if mask[y, x] and not vis[y, x]:
                comp = []
                q = deque([(y, x)])
                vis[y, x] = True
                while q:
                    cy, cx = q.popleft()
                    comp.append((cy, cx))
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < H and 0 <= nx < W and mask[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                if len(comp) < min_comp:
                    for cy, cx in comp:
                        out[cy, cx] = (0, 0, 0, 0)

    # Remove single-pixel jagged spurs (opaque pixel with <= 1 opaque 4-neighbor)
    mask = out[..., 3] > 0
    pad = np.pad(mask.astype(np.int8), 1, mode="constant", constant_values=0)
    nbrs = pad[:-2, 1:-1] + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]
    spurs = mask & (nbrs <= 1)
    out[spurs] = (0, 0, 0, 0)
    return out


def unify_outline_cell(arr: np.ndarray, outline_col=OUTLINE_INK) -> np.ndarray:
    """Ensure a crisp, continuous, non-blotchy 1px dark-ink silhouette outline inside an 80x80 cell."""
    out = strip_small_islands_and_spurs(arr, min_comp=12)
    mask = out[..., 3] > 0
    if not mask.any():
        return out
    pad = np.pad(mask, 1, mode="constant", constant_values=False)
    inner_edge = mask & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    luma = 0.299 * out[..., 0] + 0.587 * out[..., 1] + 0.114 * out[..., 2]
    # Unify existing dark-ish muddy border pixels to clean crisp dark ink
    dark_edge = inner_edge & (luma < 78)
    out[dark_edge, :3] = outline_col

    # Add 1px dark ink outside any non-dark boundary pixel so outline has ZERO gaps
    bright_edge_src = mask & ~dark_edge
    bpad = np.pad(bright_edge_src, 1, mode="constant", constant_values=False)
    need_ink = (~mask) & (bpad[:-2, 1:-1] | bpad[2:, 1:-1] | bpad[1:-1, :-2] | bpad[1:-1, 2:])
    # Keep 1px inside cell boundary so adjacent frames never bleed
    need_ink[0, :] = False
    need_ink[-1, :] = False
    need_ink[:, 0] = False
    need_ink[:, -1] = False
    out[need_ink, :3] = outline_col
    out[need_ink, 3] = 255
    return out


def quantize_sheet_shared_palette(sheet_arr: np.ndarray, n_colors: int = 32, sharpen: bool = True) -> np.ndarray:
    """Apply subtle crispness enhancement + shared sheet-wide cel-shaded quantization (0 flicker!)."""
    out = sheet_arr.copy()
    mask = out[..., 3] >= 128
    out[~mask] = (0, 0, 0, 0)
    out[mask, 3] = 255

    if sharpen:
        # Crisp contrast + light unsharp on RGB ONLY inside opaque cells (using premult-safe neutral fill)
        h, w = out.shape[:2]
        cw, ch = w // 4, h // 4
        for r in range(4):
            for c in range(4):
                cell = out[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
                cm = cell[..., 3] > 0
                if not cm.any():
                    continue
                rgb = Image.fromarray(cell[..., :3], "RGB")
                # Very gentle unsharp (radius=1.0, percent=70, threshold=4) keeps eyes & hair crisp without halos
                rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.0, percent=65, threshold=4))
                rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
                rgb = ImageEnhance.Color(rgb).enhance(1.05)
                sharp_rgb = np.array(rgb)
                cell[cm, :3] = sharp_rgb[cm]
                out[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] = cell

    # Pack all opaque pixels across the ENTIRE 16-frame sheet into one strip -> shared palette!
    pix = out[mask, :3]
    if len(pix) > 0:
        strip = Image.fromarray(pix.reshape(1, -1, 3), "RGB")
        q = strip.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
        out[mask, :3] = np.array(q).reshape(-1, 3)

    # Clean & unify 1px dark-ink outline per 80x80 cell
    h, w = out.shape[:2]
    cw, ch = w // 4, h // 4
    for r in range(4):
        for c in range(4):
            cell = out[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
            out[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] = unify_outline_cell(cell, OUTLINE_INK)
    return out


def convert_generated_sheet(src_jpg: str, dst_png: str) -> None:
    im = Image.open(src_jpg).convert("RGBA")
    arr_rgb = np.array(im.convert("RGB"))
    mode, bg_med = detect_chroma_mode(arr_rgb)
    w, h = im.size
    fw, fh = w // 4, h // 4

    # Step 1: Cut out all 16 cells cleanly & measure uniform reference height across idle frames
    cut_cells = []
    heights = []
    for r in range(4):
        row_cells = []
        for c in range(4):
            cell = im.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
            clean = remove_chroma_bg(cell, mode, bg_med)
            bb = clean.getbbox()
            if bb:
                heights.append(bb[3] - bb[1])
            row_cells.append((clean, bb))
        cut_cells.append(row_cells)

    ref_h = float(np.median(heights)) if heights else float(fh)
    # Match player_male_walk.png / mom_walk.png / professor_walk.png exact height (71px core + 1px ink = 72px, bot_pad=3)
    target_h = 71.0
    uniform_scale = target_h / max(1.0, ref_h)

    sheet = np.zeros((320, 320, 4), dtype=np.uint8)
    for r in range(4):
        for c in range(4):
            clean, bb = cut_cells[r][c]
            if not bb:
                continue
            crop = clean.crop(bb)
            cw, ch = crop.size
            nw = max(1, int(round(cw * uniform_scale)))
            nh = max(1, int(round(ch * uniform_scale)))
            # Cap width/height inside 76x75 so outline has room inside 80x80 cell
            if nw > 74 or nh > 74:
                s2 = min(74.0 / nw, 74.0 / nh)
                nw = max(1, int(round(nw * s2)))
                nh = max(1, int(round(nh * s2)))
            carr = np.array(crop, dtype=np.uint8)
            # Premultiply-safe resize: fill transparent pixels with dark ink before BOX/LANCZOS resize so zero bright/green halo bleeds!
            rgb_safe = carr[..., :3].copy()
            trans = carr[..., 3] < 128
            rgb_safe[trans] = OUTLINE_INK
            rgb_res = np.array(Image.fromarray(rgb_safe, "RGB").resize((nw, nh), Image.Resampling.BOX))
            a_res = np.array(Image.fromarray(carr[..., 3], "L").resize((nw, nh), Image.Resampling.BOX))
            ox = (80 - nw) // 2
            oy = 77 - nh  # bottom at y=77 (bot_pad=3, matching player_male/mom/professor!)
            oy = max(2, min(77 - nh, oy))
            cell_out = np.zeros((80, 80, 4), dtype=np.uint8)
            cell_out[oy:oy + nh, ox:ox + nw, :3] = rgb_res
            cell_out[oy:oy + nh, ox:ox + nw, 3] = np.where(a_res >= 120, 255, 0)
            sheet[r * 80:(r + 1) * 80, c * 80:(c + 1) * 80] = cell_out

    final_arr = quantize_sheet_shared_palette(sheet, n_colors=32, sharpen=True)
    Image.fromarray(final_arr, "RGBA").save(dst_png, optimize=True)


def upgrade_existing_walk_sheet(path: str) -> None:
    im = Image.open(path).convert("RGBA")
    if im.size != (320, 320):
        return
    arr = np.array(im, dtype=np.uint8)
    final_arr = quantize_sheet_shared_palette(arr, n_colors=32, sharpen=True)
    Image.fromarray(final_arr, "RGBA").save(path, optimize=True)


def clean_portrait_or_trainer(path: str) -> bool:
    """Remove fuzzy semi-transparent alpha halos & crisp-quantize portraits/trainer sprites."""
    im = Image.open(path).convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    semi = int(np.sum((arr[..., 3] > 0) & (arr[..., 3] < 255)))
    # Check color count too
    mask = arr[..., 3] >= 128
    if not mask.any():
        return False
    if semi == 0 and len(set(map(tuple, arr[mask, :3].tolist()))) <= 64:
        return False
    out = arr.copy()
    out[~mask] = (0, 0, 0, 0)
    out[mask, 3] = 255
    # Crisp 48-color cel quantization on opaque pixels (preserves rich portrait shading while removing painterly blur!)
    pix = out[mask, :3]
    strip = Image.fromarray(pix.reshape(1, -1, 3), "RGB")
    q = strip.quantize(colors=48, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out[mask, :3] = np.array(q).reshape(-1, 3)
    # Clean 1px dark-ink outline around outer edge (only where transparent touches sprite, preserving portrait crop edges!)
    h, w = out.shape[:2]
    m = out[..., 3] > 0
    pad = np.pad(m, 1, mode="constant", constant_values=True)  # True outside canvas so frame border doesn't get inked
    inner_edge = m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    luma = 0.299 * out[..., 0] + 0.587 * out[..., 1] + 0.114 * out[..., 2]
    dark_edge = inner_edge & (luma < 72)
    out[dark_edge, :3] = OUTLINE_INK
    Image.fromarray(out, "RGBA").save(path, optimize=True)
    return True


def ensure_lossless_import_sidecar(png_path: str) -> None:
    imp_path = png_path + ".import"
    if not os.path.isfile(imp_path):
        return
    txt = open(imp_path, encoding="utf-8", errors="ignore").read()
    changed = False
    if "compress/mode=" in txt and "compress/mode=0" not in txt:
        import re
        txt = re.sub(r"compress/mode=\d+", "compress/mode=0", txt)
        changed = True
    if "mipmaps/generate=true" in txt:
        txt = txt.replace("mipmaps/generate=true", "mipmaps/generate=false")
        changed = True
    if changed:
        open(imp_path, "w", encoding="utf-8").write(txt)


def main():
    print("=== 1. INSTALLING 20 BRAND-NEW CRISP WALK SHEETS ===")
    installed_names = set()
    for key in NEW_SHEETS:
        src = find_latest_generated(key)
        dst_fn = f"{key}_walk.png"
        dst = os.path.join(BW2_DIR, dst_fn)
        convert_generated_sheet(src, dst)
        installed_names.add(dst_fn)
        print(f"  [NEW] {dst_fn:42s} <- {os.path.basename(src)}")

    # Mirror crisp med_nurse & syndicate_grunt into main_characters/overworld too
    shutil.copy2(os.path.join(BW2_DIR, "med_nurse_walk.png"), os.path.join(MAIN_OW_DIR, "nurse_joy_walk.png"))
    shutil.copy2(os.path.join(BW2_DIR, "syndicate_grunt_walk.png"), os.path.join(MAIN_OW_DIR, "talon_grunt_walk.png"))

    print("\n=== 2. SHARPENING & CLEANING ALL EXISTING WALK/BIKE SHEETS ===")
    for folder in [BW2_DIR, MAIN_OW_DIR]:
        for fn in sorted(os.listdir(folder)):
            if not (fn.endswith("_walk.png") or fn.endswith("_bike.png")):
                continue
            if folder == BW2_DIR and fn in installed_names:
                continue
            if folder == MAIN_OW_DIR and fn in ("nurse_joy_walk.png", "talon_grunt_walk.png"):
                continue
            fp = os.path.join(folder, fn)
            upgrade_existing_walk_sheet(fp)
            print(f"  [SHARPENED] {os.path.relpath(fp, PROJECT_ROOT)}")

    print("\n=== 3. REPLACING 6 BROKEN MS-PAINT RECOLOR SPECTATOR SHEETS ===")
    spectator_replacements = {
        "spectator_lass_walk.png": os.path.join(BW2_DIR, "villager_lass_walk.png"),
        "spectator_elder_walk.png": os.path.join(BW2_DIR, "villager_elder_f_walk.png"),
        "spectator_hiker_walk.png": os.path.join(BW2_DIR, "apricorn_artisan_walk.png"),
        "spectator_youngster_walk.png": os.path.join(BW2_DIR, "archetype_youngster_walk.png"),
        "spectator_scholar_walk.png": os.path.join(MAIN_OW_DIR, "aurora_walk.png"),
        "spectator_cyclist_walk.png": os.path.join(MAIN_OW_DIR, "flint_walk.png"),
    }
    for spec_fn, src_fp in spectator_replacements.items():
        shutil.copy2(src_fp, os.path.join(BW2_DIR, spec_fn))
        print(f"  [REPLACED] {spec_fn:34s} <- {os.path.basename(src_fp)}")

    print("\n=== 4. CLEANING ALPHA HALOS ON PORTRAITS & TRAINERS ===")
    cleaned_p = 0
    for rel_dir in [
        "assets/characters/main_characters/portraits",
        "assets/characters/main_characters/trainers",
        "assets/characters/bw2/portraits",
        "assets/characters/bw2/portraits/archetypes",
    ]:
        full = os.path.join(PROJECT_ROOT, rel_dir)
        if not os.path.isdir(full):
            continue
        for fn in sorted(os.listdir(full)):
            if fn.endswith(".png"):
                if clean_portrait_or_trainer(os.path.join(full, fn)):
                    cleaned_p += 1
    print(f"  Cleaned & sharpened {cleaned_p} portrait/trainer PNGs.")

    print("\n=== 5. VERIFYING LOSSLESS .IMPORT SIDECARS ===")
    for dp, _, fns in os.walk(os.path.join(PROJECT_ROOT, "assets", "characters")):
        for fn in fns:
            if fn.endswith(".png"):
                ensure_lossless_import_sidecar(os.path.join(dp, fn))

    print("\n=== 6. GENERATING POST-UPGRADE CONTACT SHEET ===")
    entries = []
    for folder, tag in [(BW2_DIR, "bw2"), (MAIN_OW_DIR, "main")]:
        for fn in sorted(os.listdir(folder)):
            if fn.endswith("_walk.png") or fn.endswith("_bike.png"):
                entries.append((tag, fn, os.path.join(folder, fn)))
    cols = 8
    cell_w, cell_h = 160, 178
    rows = (len(entries) + cols - 1) // cols
    canvas = Image.new("RGBA", (cols * cell_w, rows * cell_h), (24, 28, 38, 255))
    draw = ImageDraw.Draw(canvas)
    for idx, (tag, fn, fp) in enumerate(entries):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_w, r * cell_h
        draw.rectangle([x0 + 8, y0 + 6, x0 + 151, y0 + 149], fill=(225, 198, 152, 255))
        im = Image.open(fp).convert("RGBA")
        w, h = im.size
        fw, fh = w // 4, h // 4
        f0 = im.crop((0, 0, fw, fh)).resize((144, 144), Image.Resampling.NEAREST)
        canvas.alpha_composite(f0, (x0 + 8, y0 + 6))
        arr = np.array(im)
        m = arr[..., 3] > 0
        uniq = len(set(map(tuple, arr[m, :3].tolist()))) if m.any() else 0
        semi = int(np.sum((arr[..., 3] > 0) & (arr[..., 3] < 255)))
        label = f"[{tag}] {fn.replace('_walk.png','').replace('_bike.png','(b)')}"
        draw.text((x0 + 6, y0 + 153), label[:24], fill=(255, 240, 200, 255))
        draw.text((x0 + 6, y0 + 165), f"{w}x{h} col={uniq} sa={semi}", fill=(150, 235, 175, 255))

    out_sheet = os.path.join(MAIN_BRAIN, "scratch", "all_walk_sheets_upgraded.png")
    canvas.save(out_sheet)
    print(f"Saved upgraded contact sheet ({len(entries)} sheets) -> {out_sheet}")


if __name__ == "__main__":
    main()
