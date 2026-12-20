#!/usr/bin/env python3
"""
Pokémon Infinite Fusion Triple Fusion Sprite Porter & Texel Normalizer for Amber Epoch (Godot 4).

Uses strictly `PIL` (Pillow) and `numpy` (zero OpenCV / zero skimage).

Usage:
    python tools/port_if_triple_sprites.py
    python tools/port_if_triple_sprites.py --staging "D:/Amber Epoch/amber_epoch_bw2_godot/_sprite_staging/infinite_fusion_triples"
    python tools/port_if_triple_sprites.py --dry-run

Capabilities:
  1. Reads official Pokémon Infinite Fusion Triple Fusion PNGs from
     `_sprite_staging/infinite_fusion_triples/` (supporting both standard species slugs
     like `zekyushiram.png`, Infinite Fusion numeric IDs like `349.350.351.png`, and
     `triples/*.png` subdirectories, plus optional `*_shiny.png` / `shiny/*.png` variants).
  2. Gracefully reports exact missing filenames and expected target paths without crashing
     if any of the 8 Triple Fusion PNGs are absent from staging.
  3. Detects 288x288 (3x) or integer-upscaled pixel sheets and downscales cleanly to
     native 96x96 using `Image.Resampling.NEAREST`.
  4. Trims excess transparent margins using `numpy` and re-anchors each sprite on a
     centered 96x96 or 128x128 canvas (oversized bosses like `zekyushiram`, `kyodonquaza`,
     `paldiatina`, `regiregi`, `mewdeosect` automatically receive 128x128 so zero pixels
     are clipped) with its lowest opaque pixel aligned exactly 4px above the bottom edge.
  5. Generates crisp 32x32 nearest-neighbor party/box menu icons (`<species_id>_icon.png`)
     cropped around each creature's head / upper silhouette center of mass.
  6. Writes normalized assets to `res://assets/sprites/triple_fusions/<species_id>.png`
     and `<species_id>_icon.png`, updates `res://data/triple_fusions.json` sprite/icon
     metadata, and enforces Lossless `.import` presets (`compress/mode=0`,
     `mipmaps/generate=false`, `process/fix_alpha_border=false`).
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import Image


PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
DEFAULT_STAGING_DIR = PROJECT_ROOT / "_sprite_staging" / "infinite_fusion_triples"
OUTPUT_SPRITES_DIR = PROJECT_ROOT / "assets" / "sprites" / "triple_fusions"
TRIPLE_FUSIONS_JSON = PROJECT_ROOT / "data" / "triple_fusions.json"
MANIFEST_JSON = PROJECT_ROOT / "assets" / "ported_dex" / "fusion_manifest.json"
BOTTOM_FLOOR_MARGIN_PX = 4
ICON_SIZE_PX = 32


# Canonical specification for all 8 official Pokémon Infinite Fusion Legendary/Mythical Triple Fusions.
# Note: `head_focus` tunes the upper-silhouette vertical crop window (y_top_ratio, y_bot_ratio, x_bias)
# so every 32x32 party/box icon frames the creature's iconic face/crest dead-center.
IF_TRIPLE_SPECS: List[Dict[str, Any]] = [
    {
        "species_id": "zekyushiram",
        "trio_id": "tao_trio",
        "display_name": "Zekyushiram",
        "subtitle": "Unova Tao Trio · Original Dragon",
        "if_numeric_id": "349.350.351",
        "aliases": ["kyurem_original", "kyuzekram", "kyureshikrom"],
        "parents": ["reshiram", "zekrom", "kyurem"],
        "types": ["Dragon", "Ice", "Fire", "Electric"],
        "preferred_canvas": 128,
        "artist": "jorylls",
        "alt_artists": ["kanguin", "vinnyruby"],
        "head_crop": (0.00, 0.38, -0.22),
        "accent_color": "#62ECFF",
        "secondary_color": "#FFE066",
    },
    {
        "species_id": "zapmolcuno",
        "trio_id": "legendary_birds",
        "display_name": "Zapmolcuno",
        "subtitle": "Kanto Legendary Bird Trio",
        "if_numeric_id": "144.145.146",
        "aliases": ["thu_fi_zer"],
        "parents": ["articuno", "zapdos", "moltres"],
        "types": ["Electric", "Fire", "Ice", "Flying"],
        "preferred_canvas": 96,
        "artist": "universez_",
        "alt_artists": ["patricknevermore", "aquaticpanic"],
        "head_crop": (0.06, 0.62, -0.06),
        "accent_color": "#FFDC42",
        "secondary_color": "#5CE4FF",
    },
    {
        "species_id": "paldiatina",
        "trio_id": "creation_trio",
        "display_name": "Paldiatina",
        "subtitle": "Sinnoh Creation Trio",
        "if_numeric_id": "343.344.345",
        "aliases": ["dialpalkatina"],
        "parents": ["dialga", "palkia", "giratina"],
        "types": ["Dragon", "Steel", "Water", "Ghost"],
        "preferred_canvas": 128,
        "artist": "ohok3441 & Anonymous",
        "alt_artists": ["theblackboots", "silverperseus"],
        "head_crop": (0.00, 0.44, -0.18),
        "accent_color": "#C27CFF",
        "secondary_color": "#48ECFF",
    },
    {
        "species_id": "kyodonquaza",
        "trio_id": "weather_trio",
        "display_name": "Kyodonquaza",
        "subtitle": "Hoenn Weather Trio",
        "if_numeric_id": "340.341.342",
        "aliases": ["kyoudon_quaza", "raykyodon"],
        "parents": ["kyogre", "groudon", "rayquaza"],
        "types": ["Dragon", "Water", "Ground", "Flying"],
        "preferred_canvas": 128,
        "artist": "mrpaul.",
        "alt_artists": ["theblackboots", "universez_"],
        "head_crop": (0.02, 0.50, -0.18),
        "accent_color": "#44F28A",
        "secondary_color": "#FF6A42",
    },
    {
        "species_id": "enraicune",
        "trio_id": "legendary_beasts",
        "display_name": "Enraicune",
        "subtitle": "Johto Legendary Beast Trio",
        "if_numeric_id": "243.244.245",
        "aliases": ["suiraitei"],
        "parents": ["raikou", "entei", "suicune"],
        "types": ["Electric", "Fire", "Water"],
        "preferred_canvas": 96,
        "artist": "aplastic",
        "alt_artists": ["milchik", "vinnyruby"],
        "head_crop": (0.00, 0.54, -0.22),
        "accent_color": "#FFC83D",
        "secondary_color": "#48E0FF",
    },
    {
        "species_id": "regiregi",
        "trio_id": "legendary_titans",
        "display_name": "Regiregi",
        "subtitle": "Hoenn Legendary Titan Trio",
        "if_numeric_id": "447.448.449",
        "aliases": ["regitrio"],
        "parents": ["regirock", "regice", "registeel"],
        "types": ["Rock", "Ice", "Steel"],
        "preferred_canvas": 128,
        "artist": "vinnyruby",
        "alt_artists": ["kattenkg", "pixelterm"],
        "head_crop": (0.00, 0.46, -0.14),
        "accent_color": "#A8D6FA",
        "secondary_color": "#EB8A44",
    },
    {
        "species_id": "mewdeosect",
        "trio_id": "bio_anomaly_trio",
        "display_name": "Mewdeosect",
        "subtitle": "Apex Bio-Construct Trio",
        "if_numeric_id": "150.348.380",
        "aliases": ["deomewsect"],
        "parents": ["mewtwo", "genesect", "deoxys"],
        "types": ["Psychic", "Bug", "Steel"],
        "preferred_canvas": 128,
        "artist": "kattenkg",
        "alt_artists": ["xoto.", "vinnyruby"],
        "head_crop": (0.00, 0.42, 0.06),
        "accent_color": "#C674FF",
        "secondary_color": "#FF7648",
    },
    {
        "species_id": "mewlebichi",
        "trio_id": "mythical_trio",
        "display_name": "Mewlebichi",
        "subtitle": "Astral Mythical Trio",
        "if_numeric_id": "151.251.381",
        "aliases": ["mewlebachi"],
        "parents": ["mew", "celebi", "jirachi"],
        "types": ["Psychic", "Grass", "Steel"],
        "preferred_canvas": 96,
        "artist": "Pokémon Infinite Fusion Community (Unknown primary; alt by follygee)",
        "alt_artists": ["follygee", "allseeing"],
        "head_crop": (0.00, 0.62, -0.02),
        "accent_color": "#F59EFF",
        "secondary_color": "#FFE05C",
    },
]


def _numeric_triple_key(stem: str) -> Optional[Tuple[str, str, str]]:
    """Extracts a sorted 3-number key from filenames like `349.350.351` or `144.145.146`."""
    m = re.match(r"^(\d+)\.(\d+)\.(\d+)$", stem.strip())
    if not m:
        return None
    parts = sorted([m.group(1), m.group(2), m.group(3)])
    return (parts[0], parts[1], parts[2])


def _find_staged_sprite(staging_dir: Path, spec: Dict[str, Any]) -> Tuple[Optional[Path], Optional[Path]]:
    """
    Searches `staging_dir` (and `staging_dir/triples/`, `staging_dir/shiny/`) for:
      - primary PNG matching `<species_id>.png`, any alias, or the Infinite Fusion numeric ID
        (in any permutation of `a.b.c.png`)
      - optional shiny variant PNG matching `<species_id>_shiny.png`, `<num>_shiny.png`,
        or `shiny/<species_id>.png` / `shiny/<num>.png`.
    """
    if not staging_dir.exists():
        return None, None

    slug = spec["species_id"].lower()
    num_id = spec["if_numeric_id"]
    target_num_key = _numeric_triple_key(num_id)
    name_candidates = {slug, num_id} | {a.lower() for a in spec.get("aliases", [])}
    shiny_candidates = {f"{n}_shiny" for n in name_candidates} | {f"shiny_{n}" for n in name_candidates}

    search_dirs = [staging_dir, staging_dir / "triples", staging_dir / "Triples"]
    shiny_dirs = [staging_dir, staging_dir / "shiny", staging_dir / "Shiny", staging_dir / "triples" / "shiny"]

    primary_path: Optional[Path] = None
    for sdir in search_dirs:
        if not sdir.exists():
            continue
        # Pass 1: exact name or numeric ID
        for p in sorted(sdir.glob("*.png")):
            stem = p.stem.lower()
            if stem in name_candidates:
                primary_path = p
                break
            nk = _numeric_triple_key(stem)
            if nk is not None and nk == target_num_key:
                primary_path = p
                break
        if primary_path is not None:
            break

    shiny_path: Optional[Path] = None
    for sdir in shiny_dirs:
        if not sdir.exists():
            continue
        in_shiny_subdir = sdir.name.lower() == "shiny"
        for p in sorted(sdir.glob("*.png")):
            stem = p.stem.lower()
            if stem in shiny_candidates:
                shiny_path = p
                break
            if in_shiny_subdir and (stem in name_candidates or _numeric_triple_key(stem) == target_num_key):
                shiny_path = p
                break
        if shiny_path is not None:
            break

    return primary_path, shiny_path


def _detect_and_downscale_to_native(img: Image.Image) -> Tuple[Image.Image, int]:
    """
    Detects 288x288 (3x) Infinite Fusion battlers (or 192x192 2x / 384x384 4x integer-scaled sheets)
    and downscales cleanly to native 96x96 texel grid using `Image.Resampling.NEAREST`.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size

    # Canonical Infinite Fusion 3x format is 288x288 -> native 96x96
    if w == 288 and h == 288:
        return rgba.resize((96, 96), Image.Resampling.NEAREST), 3

    # General integer-scale detector for 192x192 (2x), 384x384 (4x), or 3x non-square canvases
    if w >= 192 and h >= 192 and w == h and w % 96 == 0:
        factor = w // 96
        arr = np.asarray(rgba, dtype=np.uint8)
        # Verify texel-block uniformity (or accept exact 3x Infinite Fusion standard)
        reshaped = arr.reshape(96, factor, 96, factor, 4)
        diffs = np.any(reshaped != reshaped[:, :1, :, :1, :], axis=-1)
        uniform_ratio = 1.0 - float(np.mean(diffs))
        if factor == 3 or uniform_ratio >= 0.85:
            return rgba.resize((96, 96), Image.Resampling.NEAREST), factor

    return rgba, 1


def normalize_triple_sprite(
    src_path: Path,
    preferred_canvas: int = 96,
    bottom_margin: int = BOTTOM_FLOOR_MARGIN_PX,
) -> Tuple[Image.Image, Dict[str, Any]]:
    """
    Normalizes an official Infinite Fusion Triple Fusion PNG onto a centered 96x96 or 128x128
    RGBA canvas with its lowest opaque pixel aligned `bottom_margin` (4px) above the bottom edge.
    Returns `(normalized_image, telemetry_dict)`.
    """
    raw = Image.open(src_path).convert("RGBA")
    orig_size = raw.size
    native, downscale_factor = _detect_and_downscale_to_native(raw)

    arr = np.asarray(native, dtype=np.uint8).copy()
    # Zero out invisible near-transparent stray alpha noise (< 16) so bbox & anchoring stay razor sharp
    alpha = arr[:, :, 3]
    dust_mask = alpha < 16
    if np.any(dust_mask):
        arr[dust_mask] = 0
    opaque_ys, opaque_xs = np.where(arr[:, :, 3] > 0)
    if opaque_ys.size == 0:
        raise ValueError(f"Sprite {src_path} contains zero opaque pixels!")

    y_min = int(opaque_ys.min())
    y_max = int(opaque_ys.max()) + 1  # exclusive
    x_min = int(opaque_xs.min())
    x_max = int(opaque_xs.max()) + 1  # exclusive
    crop_w = x_max - x_min
    crop_h = y_max - y_min

    cropped_arr = arr[y_min:y_max, x_min:x_max]
    cropped_img = Image.fromarray(cropped_arr, mode="RGBA")

    # Select 96x96 or 128x128 canvas: never clip a single pixel while preserving exact 1:1 texels!
    canvas_size = max(96, int(preferred_canvas))
    if crop_w > canvas_size or (crop_h + bottom_margin) > canvas_size:
        canvas_size = 128
    if crop_w > canvas_size or (crop_h + bottom_margin) > canvas_size:
        # Rare extreme fallback (still integer-aligned)
        canvas_size = max(crop_w, crop_h + bottom_margin)

    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    paste_x = (canvas_size - crop_w) // 2
    # Lowest opaque pixel sits at y = canvas_size - 1 - bottom_margin (exactly `bottom_margin` transparent rows below!)
    paste_y = (canvas_size - bottom_margin) - crop_h
    if paste_y < 0:
        paste_y = 0

    canvas.paste(cropped_img, (paste_x, paste_y))

    # Double-check exact floor alignment with numpy
    out_arr = np.asarray(canvas, dtype=np.uint8)
    out_ys = np.where(out_arr[:, :, 3] > 0)[0]
    actual_bottom_gap = (canvas_size - 1) - int(out_ys.max())

    telemetry = {
        "orig_size": list(orig_size),
        "downscale_factor": downscale_factor,
        "trimmed_bbox": [crop_w, crop_h],
        "canvas_size": [canvas_size, canvas_size],
        "bottom_margin_px": actual_bottom_gap,
    }
    return canvas, telemetry


def generate_menu_icon(
    norm_img: Image.Image,
    head_crop: Tuple[float, float, float] = (0.0, 0.56, 0.0),
    icon_size: int = ICON_SIZE_PX,
) -> Image.Image:
    """
    Generates a crisp 32x32 nearest-neighbor party/box menu icon cropped tightly around
    the creature's head / upper silhouette center of mass using `PIL` + `numpy`.
    """
    arr = np.asarray(norm_img.convert("RGBA"), dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 0)
    if ys.size == 0:
        return Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))

    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    full_w = x1 - x0
    full_h = y1 - y0

    top_r, bot_r, x_bias = head_crop
    band_y0 = y0 + int(round(full_h * top_r))
    band_y1 = max(band_y0 + 12, y0 + int(round(full_h * bot_r)))
    band_y1 = min(y1, band_y1)

    # Locate the horizontal center of mass inside the upper head/chest silhouette band
    band_alpha = arr[band_y0:band_y1, x0:x1, 3]
    b_ys, b_xs = np.where(band_alpha > 0)
    if b_xs.size > 0:
        com_x = x0 + float(np.mean(b_xs)) + x_bias * float(full_w)
        com_y = band_y0 + float(np.mean(b_ys))
        band_span_x = int(b_xs.max() - b_xs.min()) + 1
    else:
        com_x = x0 + full_w * 0.5 + x_bias * float(full_w)
        com_y = (band_y0 + band_y1) * 0.5
        band_span_x = full_w

    # Square crop side sized cleanly to frame the full head & shoulders without clipping
    band_h = band_y1 - band_y0
    side = int(round(max(band_h * 1.14, min(full_w, band_span_x) * 0.62, 34.0)))
    side = min(side, norm_img.size[0], norm_img.size[1])

    cx = int(round(com_x))
    cy = int(round(com_y))
    crop_x0 = max(0, min(norm_img.size[0] - side, cx - side // 2))
    crop_y0 = max(0, min(norm_img.size[1] - side, cy - side // 2))
    # Never crop above the creature's top silhouette
    if crop_y0 > y0 and (crop_y0 - y0) < 6:
        crop_y0 = max(0, y0 - 2)

    head_patch = norm_img.crop((crop_x0, crop_y0, crop_x0 + side, crop_y0 + side))

    # Trim transparent border inside the head patch, then fit cleanly inside (icon_size - 2) using NEAREST
    hp_arr = np.asarray(head_patch, dtype=np.uint8)
    hys, hxs = np.where(hp_arr[:, :, 3] > 0)
    if hys.size > 0:
        head_patch = head_patch.crop((int(hxs.min()), int(hys.min()), int(hxs.max()) + 1, int(hys.max()) + 1))

    inner_max = icon_size - 2  # 1px crisp breathing margin on all sides -> 30x30 inside 32x32
    pw, ph = head_patch.size
    scale = min(float(inner_max) / max(1, pw), float(inner_max) / max(1, ph))
    new_w = max(1, int(round(pw * scale)))
    new_h = max(1, int(round(ph * scale)))
    resized = head_patch.resize((new_w, new_h), Image.Resampling.NEAREST)

    icon_canvas = Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))
    ix = (icon_size - new_w) // 2
    iy = (icon_size - new_h) // 2
    icon_canvas.paste(resized, (ix, iy))
    return icon_canvas


def enforce_lossless_import_preset(png_path: Path) -> bool:
    """
    Ensures the accompanying `.import` file (if already created by Godot) enforces:
      - `compress/mode=0` (Lossless)
      - `mipmaps/generate=false`
      - `process/fix_alpha_border=false`
    Returns True if modified or already compliant, False if `.import` does not yet exist.
    """
    imp_path = png_path.with_name(png_path.name + ".import")
    if not imp_path.exists():
        return False
    txt = imp_path.read_text(encoding="utf-8")
    replacements = {
        "compress/mode": "0",
        "mipmaps/generate": "false",
        "process/fix_alpha_border": "false",
    }
    new_txt = txt
    for key, val in replacements.items():
        pattern = re.compile(rf"^({re.escape(key)}\s*=\s*).*$", re.MULTILINE)
        if pattern.search(new_txt):
            new_txt = pattern.sub(rf"\g<1>{val}", new_txt)
        else:
            new_txt += f"\n{key}={val}\n"
    if new_txt != txt:
        imp_path.write_text(new_txt, encoding="utf-8")
    return True


def _load_manifest_artist_override(if_numeric_id: str, fallback: str) -> str:
    if not MANIFEST_JSON.exists():
        return fallback
    try:
        data = json.loads(MANIFEST_JSON.read_text(encoding="utf-8"))
        tf = data.get("triple_fusions", {}).get(if_numeric_id, {})
        prim_list = tf.get("primary", [])
        if prim_list:
            credit = tf.get("credits", {}).get(prim_list[0], "")
            if credit and credit.lower() != "unknown":
                return str(credit)
    except Exception:
        pass
    return fallback


def build_triple_fusions_registry(
    ported_records: Dict[str, Dict[str, Any]],
    out_json_path: Path,
) -> Dict[str, Any]:
    """Writes/updates `res://data/triple_fusions.json` with all 8 Infinite Fusion Triple Fusions."""
    existing: Dict[str, Any] = {}
    if out_json_path.exists():
        try:
            existing = json.loads(out_json_path.read_text(encoding="utf-8"))
        except Exception:
            existing = {}

    fusions_map: Dict[str, Any] = existing.get("triple_fusions", {}) if isinstance(existing.get("triple_fusions"), dict) else {}

    for spec in IF_TRIPLE_SPECS:
        sp_id = spec["species_id"]
        rec = ported_records.get(sp_id, {})
        artist = _load_manifest_artist_override(spec["if_numeric_id"], spec["artist"])
        sprite_res = f"res://assets/sprites/triple_fusions/{sp_id}.png"
        icon_res = f"res://assets/sprites/triple_fusions/{sp_id}_icon.png"
        shiny_res = rec.get("shiny_sprite_path", "")

        entry = fusions_map.get(sp_id, {}) if isinstance(fusions_map.get(sp_id), dict) else {}
        entry.update({
            "species_id": sp_id,
            "trio_id": spec["trio_id"],
            "display_name": spec["display_name"],
            "subtitle": spec["subtitle"],
            "if_numeric_id": spec["if_numeric_id"],
            "aliases": spec["aliases"],
            "parents": spec["parents"],
            "types": spec["types"],
            "sprite_path": sprite_res,
            "icon_path": icon_res,
            "shiny_sprite_path": shiny_res,
            "shiny_fallback_shader": "res://shaders/shiny_palette_swap_2d.gdshader",
            "shiny_fallback_shader_3d": "res://shaders/ShinyPaletteSwap.gdshader",
            "canvas_size": rec.get("canvas_size", [spec["preferred_canvas"], spec["preferred_canvas"]]),
            "bottom_margin_px": rec.get("bottom_margin_px", BOTTOM_FLOOR_MARGIN_PX),
            "texture_filter": "NEAREST",
            "artist": artist,
            "alt_artists": spec.get("alt_artists", []),
            "source_pack": "Pokemon Infinite Fusion",
            "accent_color": spec["accent_color"],
            "secondary_color": spec["secondary_color"],
        })
        fusions_map[sp_id] = entry

    payload = {
        "schema_version": 1,
        "generated_by": "tools/port_if_triple_sprites.py",
        "texture_standards": {
            "filter": "TEXTURE_FILTER_NEAREST",
            "compress_mode": 0,
            "mipmaps_generate": False,
            "fix_alpha_border": False,
            "floor_margin_px": BOTTOM_FLOOR_MARGIN_PX,
            "icon_size_px": ICON_SIZE_PX,
        },
        "triple_fusions": fusions_map,
    }
    out_json_path.parent.mkdir(parents=True, exist_ok=True)
    out_json_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return payload


def main() -> int:
    parser = argparse.ArgumentParser(description="Port & normalize official Pokémon Infinite Fusion Triple Fusion sprites.")
    parser.add_argument("--staging", type=Path, default=DEFAULT_STAGING_DIR, help="Staging directory containing official IF triple PNGs")
    parser.add_argument("--output", type=Path, default=OUTPUT_SPRITES_DIR, help="Output directory (res://assets/sprites/triple_fusions)")
    parser.add_argument("--registry", type=Path, default=TRIPLE_FUSIONS_JSON, help="Output registry JSON (res://data/triple_fusions.json)")
    parser.add_argument("--dry-run", action="store_true", help="Inspect staging without writing files")
    parser.add_argument("--enforce-imports-only", action="store_true", help="Only enforce Lossless/.import presets on existing output PNGs")
    args = parser.parse_args()

    staging_dir: Path = args.staging
    output_dir: Path = args.output
    registry_path: Path = args.registry

    if args.enforce_imports_only:
        touched = 0
        for png in sorted(output_dir.glob("*.png")):
            if enforce_lossless_import_preset(png):
                touched += 1
        print(f"[PORT IF TRIPLES] Enforced Lossless + fix_alpha_border=false presets on {touched} .import file(s).")
        return 0

    print("=" * 72)
    print("[PORT IF TRIPLES] Pokémon Infinite Fusion Triple Fusion Sprite Pipeline")
    print(f"  Staging Dir : {staging_dir}")
    print(f"  Output Dir  : {output_dir}")
    print(f"  Registry    : {registry_path}")
    print("=" * 72)

    if not args.dry_run:
        output_dir.mkdir(parents=True, exist_ok=True)

    missing_entries: List[Dict[str, str]] = []
    ported_records: Dict[str, Dict[str, Any]] = {}
    ported_count = 0

    for spec in IF_TRIPLE_SPECS:
        sp_id = spec["species_id"]
        num_id = spec["if_numeric_id"]
        target_sprite = output_dir / f"{sp_id}.png"
        target_icon = output_dir / f"{sp_id}_icon.png"

        src_primary, src_shiny = _find_staged_sprite(staging_dir, spec)
        if src_primary is None:
            missing_entries.append({
                "species_id": sp_id,
                "expected_named": str(staging_dir / f"{sp_id}.png"),
                "expected_numeric": str(staging_dir / f"{num_id}.png"),
                "target_sprite": str(target_sprite),
                "target_icon": str(target_icon),
            })
            print(f"  [MISSING] {sp_id:<12} -> Drop '{sp_id}.png' or '{num_id}.png' into {staging_dir}")
            print(f"            Target Sprite: {target_sprite}")
            print(f"            Target Icon  : {target_icon}")
            continue

        norm_img, telem = normalize_triple_sprite(
            src_primary,
            preferred_canvas=int(spec["preferred_canvas"]),
            bottom_margin=BOTTOM_FLOOR_MARGIN_PX,
        )
        icon_img = generate_menu_icon(norm_img, head_crop=spec["head_crop"], icon_size=ICON_SIZE_PX)

        shiny_res_path = ""
        if src_shiny is not None:
            shiny_norm, _ = normalize_triple_sprite(
                src_shiny,
                preferred_canvas=int(telem["canvas_size"][0]),
                bottom_margin=BOTTOM_FLOOR_MARGIN_PX,
            )
            shiny_out = output_dir / f"{sp_id}_shiny.png"
            if not args.dry_run:
                shiny_norm.save(shiny_out, format="PNG", optimize=True)
                enforce_lossless_import_preset(shiny_out)
            shiny_res_path = f"res://assets/sprites/triple_fusions/{sp_id}_shiny.png"

        if not args.dry_run:
            norm_img.save(target_sprite, format="PNG", optimize=True)
            icon_img.save(target_icon, format="PNG", optimize=True)
            enforce_lossless_import_preset(target_sprite)
            enforce_lossless_import_preset(target_icon)

        telem["shiny_sprite_path"] = shiny_res_path
        ported_records[sp_id] = telem
        ported_count += 1
        print(
            f"  [OK] {sp_id:<12} ({src_primary.name:<15}) "
            f"orig={telem['orig_size'][0]}x{telem['orig_size'][1]} "
            f"scale=1/{telem['downscale_factor']} "
            f"trim={telem['trimmed_bbox'][0]}x{telem['trimmed_bbox'][1]} "
            f"-> {telem['canvas_size'][0]}x{telem['canvas_size'][1]} (floor={telem['bottom_margin_px']}px) "
            f"+ 32x32 icon | shiny={'PNG' if shiny_res_path else 'SHADER'}"
        )

    if not args.dry_run:
        build_triple_fusions_registry(ported_records, registry_path)
        print(f"\n[REGISTRY] Updated {registry_path} ({len(IF_TRIPLE_SPECS)} Triple Fusions registered).")

    print("-" * 72)
    print(f"[SUMMARY] Ported: {ported_count}/{len(IF_TRIPLE_SPECS)} | Missing: {len(missing_entries)}")
    if missing_entries:
        print("\n[ACTION REQUIRED] Missing staged Triple Fusion PNGs:")
        for m in missing_entries:
            print(f"  - {m['species_id']}: place {Path(m['expected_named']).name} (or {Path(m['expected_numeric']).name}) -> outputs {m['target_sprite']}")
    print("=" * 72)
    return 0


if __name__ == "__main__":
    sys.exit(main())
