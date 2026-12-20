#!/usr/bin/env python3
"""
Full-Roster HD-2D Sprite Normalization, Fringe Cleanup, 1px Tinted Outline,
Lossless .import Enforcement & Split Day/Night Visual Contact Sheet Generator
for Amber Epoch (res://assets/sprites/cutouts/).
"""

import math
import os
import re
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot"
CUTOUTS_DIR = os.path.join(PROJECT_ROOT, "assets", "sprites", "cutouts")
CONTACT_SHEET_PATH = os.path.join(PROJECT_ROOT, "_visual_check", "04_roster_sprite_sheet.png")

CANVAS_SIZE = 96
BASELINE_Y = 92  # Lowest opaque foot pixel aligned here (1px dark outline sits at y=93)

# Species visual height tiers inside the 96x96 canvas (consistent ecological scale!)
SMALL_SPECIES = {
    "kindlony", "finnyx", "cycylo", "microrapt", "trilobug", "sapshell",
    "amberglow", "archaoplume", "velorix", "nautilore", "ambershell",
}
HEAVY_APEX_SPECIES = {
    "pyrodon", "tidalyx", "verdalo", "spinosurge", "tricerock", "ankylith",
    "ankylosteel", "cryodon", "gildodon", "monsoodon", "fulgurops", "ashenmaw",
    "resinmaw", "ignition_fossil", "conduit_fossil", "extinction_fossil",
    "calderex", "chicxulith", "chronofossil", "glaciomast", "gondwaroot",
    "quetzalquaza", "rexolith", "solatitan", "thalassor", "triceroot",
}

WHITE_INTENTIONAL_SPECIES = {
    "cryodon", "glaciomast", "archaoplume", "aetheronyx", "nautilore", "solatitan",
}


def compute_dark_tinted_outline(img: Image.Image) -> tuple[int, int, int, int]:
    """Sample the darkest opaque chromatic pixels of a species to create a cohesive 1px dark-tinted outline."""
    w, h = img.size
    px = img.load()
    samples = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a >= 220:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if lum > 14.0:
                    samples.append((lum, r, g, b))
    if not samples:
        return (20, 22, 28, 255)
    samples.sort(key=lambda t: t[0])
    # Average darkest 18% of non-black palette pixels and pull down to rich dark ink
    take = max(4, int(len(samples) * 0.18))
    chunk = samples[:take]
    ar = sum(t[1] for t in chunk) / take
    ag = sum(t[2] for t in chunk) / take
    ab = sum(t[3] for t in chunk) / take
    # Target crisp dark ink luminance ~26..34 while preserving warm/cool chromatic tint
    cur_lum = max(1.0, 0.299 * ar + 0.587 * ag + 0.114 * ab)
    scale = min(0.42, 30.0 / cur_lum)
    or_ = int(max(12, min(46, round(ar * scale))))
    og_ = int(max(12, min(46, round(ag * scale))))
    ob_ = int(max(14, min(52, round(ab * scale))))
    return (or_, og_, ob_, 255)


def cleanup_and_normalize_sprite(png_path: str, species_id: str) -> Image.Image:
    raw = Image.open(png_path).convert("RGBA")
    rw, rh = raw.size
    rpx = raw.load()

    # 1. Strip semi-transparent alpha halos (alpha < 180 -> 0, alpha >= 180 -> 255)
    # Also peel bright desaturated white/grey fringe pixels that had partial alpha (< 245)
    cleaned = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    cpx = cleaned.load()
    keep_whites = species_id in WHITE_INTENTIONAL_SPECIES

    for y in range(rh):
        for x in range(rw):
            r, g, b, a = rpx[x, y]
            if a < 180:
                continue
            sat = max(r, g, b) - min(r, g, b)
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if (not keep_whites) and a < 245 and lum > 175 and sat < 34:
                continue
            cpx[x, y] = (r, g, b, 255)

    # Peel 1-pass bright white/grey anti-aliased edge bleed directly touching transparency
    if not keep_whites:
        to_erase = []
        for y in range(rh):
            for x in range(rw):
                if cpx[x, y][3] == 0:
                    continue
                r, g, b, _ = cpx[x, y]
                sat = max(r, g, b) - min(r, g, b)
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if lum > 224 and sat < 22:
                    # Check if on outer boundary touching transparent pixel
                    on_edge = False
                    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = x + ox, y + oy
                        if nx < 0 or nx >= rw or ny < 0 or ny >= rh or cpx[nx, ny][3] == 0:
                            on_edge = True
                            break
                    if on_edge:
                        to_erase.append((x, y))
        for ex, ey in to_erase:
            cpx[ex, ey] = (0, 0, 0, 0)

    # Remove isolated 1px stray dust specks (opaque pixels with 0 opaque 4-neighbors)
    specks = []
    for y in range(rh):
        for x in range(rw):
            if cpx[x, y][3] == 0:
                continue
            nb = 0
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < rw and 0 <= ny < rh and cpx[nx, ny][3] > 0:
                    nb += 1
            if nb == 0:
                specks.append((x, y))
    for sx, sy in specks:
        cpx[sx, sy] = (0, 0, 0, 0)

    # 2. Crop to tight bounding box & normalize scale + exact bottom-center baseline
    bbox = cleaned.getbbox()
    if bbox is None:
        return cleaned
    cropped = cleaned.crop(bbox)
    cw, ch = cropped.size

    if species_id in SMALL_SPECIES:
        target_h = 68
        max_w = 78
    elif species_id in HEAVY_APEX_SPECIES:
        target_h = 82
        max_w = 88
    else:
        target_h = 75
        max_w = 84

    scale = min(target_h / max(1.0, float(ch)), max_w / max(1.0, float(cw)))
    # Avoid tiny redundant 1px resizes if already within 4% of target and fits cleanly
    if abs(scale - 1.0) > 0.04 or cw > max_w or ch > target_h + 2:
        nw = max(12, min(max_w, int(round(cw * scale))))
        nh = max(12, min(86, int(round(ch * scale))))
        cropped = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    nw, nh = cropped.size

    # Paste centered horizontally with feet aligned squarely to BASELINE_Y
    canvas = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
    paste_x = (CANVAS_SIZE - nw) // 2
    paste_y = max(2, BASELINE_Y - nh + 1)
    canvas.paste(cropped, (paste_x, paste_y))

    # 3. Apply crisp unified 1px dark-tinted outline sampled from species palette
    outline_col = compute_dark_tinted_outline(canvas)
    src_px = canvas.load()
    outlined = canvas.copy()
    out_px = outlined.load()
    for y in range(CANVAS_SIZE):
        for x in range(CANVAS_SIZE):
            if src_px[x, y][3] > 0:
                continue
            touch = False
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + ox, y + oy
                if 0 <= nx < CANVAS_SIZE and 0 <= ny < CANVAS_SIZE and src_px[nx, ny][3] == 255:
                    touch = True
                    break
            if touch:
                out_px[x, y] = outline_col

    outlined.save(png_path)
    return outlined


def enforce_import_flags(png_path: str) -> bool:
    imp_path = png_path + ".import"
    if not os.path.exists(imp_path):
        return False
    with open(imp_path, "r", encoding="utf-8") as f:
        text = f.read()

    replacements = [
        (r"^compress/mode=.*$", "compress/mode=0"),
        (r"^mipmaps/generate=.*$", "mipmaps/generate=false"),
        (r"^process/fix_alpha_border=.*$", "process/fix_alpha_border=false"),
        (r"^detect_3d/compress_to=.*$", "detect_3d/compress_to=0"),
    ]
    updated = text
    for pat, rep in replacements:
        if re.search(pat, updated, flags=re.MULTILINE):
            updated = re.sub(pat, rep, updated, flags=re.MULTILINE)
        else:
            updated = updated.rstrip() + "\n" + rep + "\n"

    if updated != text:
        with open(imp_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(updated)
        return True
    return False


def build_contact_sheet(sprites: list[tuple[str, Image.Image]]) -> None:
    os.makedirs(os.path.dirname(CONTACT_SHEET_PATH), exist_ok=True)
    cols = 8
    rows = math.ceil(len(sprites) / cols)
    cell_w = 136
    cell_h = 148
    pad = 12
    hdr_h = 44

    sheet_w = cols * cell_w + pad * 2
    sheet_h = hdr_h + rows * cell_h + pad * 2
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (18, 20, 28, 255))
    draw = ImageDraw.Draw(sheet)

    try:
        font_hdr = ImageFont.truetype("consola.ttf", 18)
        font_lbl = ImageFont.truetype("consola.ttf", 12)
    except Exception:
        font_hdr = ImageFont.load_default()
        font_lbl = ImageFont.load_default()

    # Header bar
    draw.rectangle((0, 0, sheet_w, hdr_h), fill=(20, 22, 29, 255))
    draw.line((0, hdr_h - 1, sheet_w, hdr_h - 1), fill=(200, 155, 75, 255), width=2)
    draw.text(
        (16, 12),
        f"AMBER EPOCH — FULL MESOZOIC ROSTER CONTACT SHEET ({len(sprites)} SPECIES | LEFT: DAY SANDSTONE | RIGHT: NIGHT OBSIDIAN)",
        fill=(245, 239, 230, 255),
        font=font_hdr,
    )

    for idx, (sp_id, spr) in enumerate(sprites):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * cell_w + 4
        y0 = hdr_h + pad + r * cell_h + 4
        cw = cell_w - 8
        ch = cell_h - 8
        mid_x = x0 + cw // 2
        label_y = y0 + ch - 22

        # Split Day (warm sunlit sandstone) / Night (deep twilight obsidian-indigo) backdrop
        draw.rectangle((x0, y0, mid_x, label_y), fill=(214, 198, 166, 255))
        draw.rectangle((mid_x, y0, x0 + cw, label_y), fill=(24, 30, 48, 255))
        # Subtle emerald grass & dark slate ground band below baseline
        ground_y = y0 + 106
        draw.rectangle((x0, ground_y, mid_x, label_y), fill=(112, 152, 82, 255))
        draw.rectangle((mid_x, ground_y, x0 + cw, label_y), fill=(34, 46, 56, 255))
        # Crisp baseline tick so bottom-center foot alignment is immediately verifiable
        draw.line((x0 + 4, ground_y, x0 + cw - 4, ground_y), fill=(200, 155, 75, 180), width=1)

        # Grounded soft elliptical contact shadow centered under sprite feet
        draw.ellipse((x0 + 34, ground_y - 4, x0 + cw - 34, ground_y + 7), fill=(12, 16, 22, 110))

        # Paste crisp 96x96 normalized sprite (feet sit cleanly on ground_y!)
        sx = x0 + (cw - CANVAS_SIZE) // 2
        sy = ground_y - BASELINE_Y
        sheet.alpha_composite(spr, (sx, sy))

        # Label footer strip
        draw.rectangle((x0, label_y, x0 + cw, y0 + ch), fill=(20, 22, 29, 255))
        draw.rectangle((x0, y0, x0 + cw, y0 + ch), outline=(140, 112, 60, 220), width=1)
        draw.text((x0 + 6, label_y + 4), sp_id, fill=(245, 239, 230, 255), font=font_lbl)

    sheet.save(CONTACT_SHEET_PATH)
    print(f"CONTACT_SHEET_SAVED {CONTACT_SHEET_PATH} ({sheet_w}x{sheet_h}, {len(sprites)} species)")


def main():
    pngs = sorted(f for f in os.listdir(CUTOUTS_DIR) if f.lower().endswith(".png"))
    normalized_list = []
    imp_updated = 0
    for fn in pngs:
        sp_id = os.path.splitext(fn)[0].lower()
        full = os.path.join(CUTOUTS_DIR, fn)
        img = cleanup_and_normalize_sprite(full, sp_id)
        if enforce_import_flags(full):
            imp_updated += 1
        normalized_list.append((sp_id, img))

    build_contact_sheet(normalized_list)
    print(f"NORMALIZED_COUNT={len(normalized_list)} IMPORT_SIDECARS_UPDATED={imp_updated}")


if __name__ == "__main__":
    main()
