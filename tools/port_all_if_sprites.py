#!/usr/bin/env python3
"""
Universal Pokemon Infinite Fusion Sprite Batch Importer & Texel Normalizer for Amber Epoch (Godot 4).

Uses strictly `PIL` (Pillow) and `numpy` (zero OpenCV / zero skimage).

Supported Input Layouts (default staging: D:/Amber Epoch/amber_epoch_bw2_godot/_sprite_staging/infinite_fusion/):
  - Battlers/       : Base species sprites (<dex_id>.png or nested <dex_id>/<dex_id>.png + alt suffixes)
  - CustomBattlers/ : 2-way fusion sprites (<head_id>.<body_id>.png + custom alts a/b/c...)
  - triples/        : Triple Fusion sprites (zekyushiram, zapmolcuno, paldiatina, kyodonquaza,
                      enraicune, regiregi, mewdeosect, mewlebichi, starter/legendary triples,
                      numeric IDs like 349.350.351.png, and alt suffixes)

Pixel-Grid Normalization:
  - Auto-detects 288x288 (3x) Infinite Fusion PNGs (and 192x192 / 384x384 integer sheets) and
    downscales to native 96x96 using `Image.Resampling.NEAREST` (preserving 128x128 for oversized
    Triple Fusion bosses).
  - Trims excess transparent borders and re-anchors each sprite with its lowest opaque pixel
    aligned exactly 4px above the bottom edge.
  - Auto-generates crisp 32x32 nearest-neighbor party/box menu icons (*_icon.png) cropped around
    the upper silhouette / head center of mass.
  - Enforces Lossless texture import presets (compress/mode=0, mipmaps/generate=false).

Modes:
  --manifest-only  (default) Ports only species, fusions, and triples referenced across res://data/*.json
                   to keep the exported .pck lean and fast.
  --port-all       Ports every sprite present in the staging directory.

Usage:
  python tools/port_all_if_sprites.py --manifest-only
  python tools/port_all_if_sprites.py --port-all
  python tools/port_all_if_sprites.py --staging "D:/Infinite Fusion/InfiniteFusion/Graphics" --triples-dir "_sprite_staging/infinite_fusion_triples" --manifest-only
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Set, Tuple

import numpy as np
from PIL import Image


PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
DEFAULT_STAGING_DIR = PROJECT_ROOT / "_sprite_staging" / "infinite_fusion"
LEGACY_TRIPLES_STAGING_DIR = PROJECT_ROOT / "_sprite_staging" / "infinite_fusion_triples"
OUTPUT_ROOT = PROJECT_ROOT / "assets" / "sprites" / "infinite_fusion"
OUT_BASE_DIR = OUTPUT_ROOT / "base"
OUT_FUSIONS_DIR = OUTPUT_ROOT / "fusions"
OUT_TRIPLES_DIR = OUTPUT_ROOT / "triples"
DATA_DIR = PROJECT_ROOT / "data"
SPECIES_DB_PATH = PROJECT_ROOT / "assets" / "ported_dex" / "species_db.json"
MANIFEST_OUT_PATH = DATA_DIR / "if_sprite_manifest.json"

BOTTOM_FLOOR_MARGIN_PX = 4
ICON_SIZE_PX = 32

# Canonical Triple Fusion specs (supports both slug names and IF numeric triple IDs)
TRIPLE_SPECS: Dict[str, Dict[str, Any]] = {
    "zekyushiram": {
        "canonical_id": "zekyushiram",
        "numeric_key": "349.350.351",
        "parents": ["reshiram", "zekrom", "kyurem"],
        "aliases": ["kyurem_original", "kyuzekram", "kyureshikrom", "tao_trio"],
        "preferred_canvas": 128,
        "head_crop": (0.00, 0.38, -0.22),
    },
    "zapmolcuno": {
        "canonical_id": "zapmolcuno",
        "numeric_key": "144.145.146",
        "parents": ["articuno", "zapdos", "moltres"],
        "aliases": ["thu_fi_zer", "legendary_birds"],
        "preferred_canvas": 96,
        "head_crop": (0.06, 0.62, -0.06),
    },
    "paldiatina": {
        "canonical_id": "paldiatina",
        "numeric_key": "343.344.345",
        "parents": ["dialga", "palkia", "giratina"],
        "aliases": ["dialpalkatina", "creation_trio"],
        "preferred_canvas": 128,
        "head_crop": (0.00, 0.44, -0.18),
    },
    "kyodonquaza": {
        "canonical_id": "kyodonquaza",
        "numeric_key": "340.341.342",
        "parents": ["kyogre", "groudon", "rayquaza"],
        "aliases": ["kyoudon_quaza", "raykyodon", "weather_trio"],
        "preferred_canvas": 128,
        "head_crop": (0.02, 0.50, -0.18),
    },
    "enraicune": {
        "canonical_id": "enraicune",
        "numeric_key": "243.244.245",
        "parents": ["raikou", "entei", "suicune"],
        "aliases": ["suiraitei", "legendary_beasts"],
        "preferred_canvas": 96,
        "head_crop": (0.00, 0.54, -0.22),
    },
    "regiregi": {
        "canonical_id": "regiregi",
        "numeric_key": "447.448.449",
        "parents": ["regirock", "regice", "registeel"],
        "aliases": ["regitrio", "legendary_titans"],
        "preferred_canvas": 128,
        "head_crop": (0.00, 0.46, -0.14),
    },
    "mewdeosect": {
        "canonical_id": "mewdeosect",
        "numeric_key": "150.348.380",
        "parents": ["mewtwo", "deoxys", "genesect"],
        "aliases": ["deomewsect", "bio_anomaly_trio"],
        "preferred_canvas": 128,
        "head_crop": (0.00, 0.48, -0.14),
    },
    "mewlebichi": {
        "canonical_id": "mewlebichi",
        "numeric_key": "151.251.381",
        "parents": ["mew", "celebi", "jirachi"],
        "aliases": ["mewlebachi", "mythical_trio"],
        "preferred_canvas": 96,
        "head_crop": (0.02, 0.56, 0.00),
    },
    "venuzardoise": {
        "canonical_id": "venuzardoise",
        "numeric_key": "3.6.9",
        "parents": ["venusaur", "charizard", "blastoise"],
        "aliases": ["kanto_starters_final"],
        "preferred_canvas": 128,
        "head_crop": (0.04, 0.52, 0.00),
    },
    "bulcharmtle": {
        "canonical_id": "bulcharmtle",
        "numeric_key": "1.4.7",
        "parents": ["bulbasaur", "charmander", "squirtle"],
        "aliases": ["kanto_starters_base"],
        "preferred_canvas": 96,
        "head_crop": (0.04, 0.56, 0.00),
    },
}

# Curated showcase / story-relevant 2-way fusion pairs included under --manifest-only
# (guarantees rich multi-alt Infinite Fusion coverage for iconic pairs while keeping .pck lean)
CURATED_MANIFEST_FUSION_PAIRS: List[Tuple[str, str]] = [
    ("charizard", "mewtwo"),
    ("mewtwo", "charizard"),
    ("pikachu", "charizard"),
    ("charizard", "pikachu"),
    ("blastoise", "charizard"),
    ("venusaur", "charizard"),
    ("gyarados", "dragonite"),
    ("gengar", "alakazam"),
    ("lucario", "zoroark"),
    ("garchomp", "tyranitar"),
    ("metagross", "rayquaza"),
    ("groudon", "kyogre"),
    ("kyogre", "groudon"),
    ("dialga", "palkia"),
    ("palkia", "dialga"),
    ("reshiram", "zekrom"),
    ("zekrom", "reshiram"),
    ("articuno", "zapdos"),
    ("zapdos", "moltres"),
    ("raikou", "entei"),
    ("entei", "suicune"),
    ("mew", "celebi"),
    ("jirachi", "mew"),
    ("tyranitar", "aerodactyl"),
    ("bulbasaur", "charmander"),
    ("charmander", "squirtle"),
    ("squirtle", "bulbasaur"),
    ("eevee", "pikachu"),
    ("snorlax", "gengar"),
    ("scizor", "tyranitar"),
]

# Regexes for parsing Infinite Fusion filenames
RE_BASE_NUM = re.compile(r"^(\d+)(?:_?([a-zA-Z]\d?))?$")
RE_FUSION_NUM = re.compile(r"^(\d+)\.(\d+)(?:_?([a-zA-Z]\d?))?$")
RE_TRIPLE_NUM = re.compile(r"^(\d+)\.(\d+)\.(\d+)(?:_?([a-zA-Z]\d?))?$")
RE_SLUG_ALT = re.compile(r"^([a-z0-9_]+?)(?:_alt_([a-z0-9]+)|_([a-z]))?$")


def to_res_path(abs_path: Path) -> str:
    rel = abs_path.resolve().relative_to(PROJECT_ROOT.resolve()).as_posix()
    return f"res://{rel}"


def load_species_dex_maps() -> Tuple[Dict[int, str], Dict[str, int]]:
    dex_to_sp: Dict[int, str] = {}
    sp_to_dex: Dict[str, int] = {}
    if SPECIES_DB_PATH.exists():
        raw = json.loads(SPECIES_DB_PATH.read_text(encoding="utf-8"))
        entries = raw if isinstance(raw, list) else raw.get("species", [])
        for row in entries:
            if not isinstance(row, dict):
                continue
            sid = str(row.get("species_id", "")).strip().lower()
            dex = int(row.get("dex_id", 0) or 0)
            if sid and dex > 0:
                dex_to_sp[dex] = sid
                sp_to_dex[sid] = dex
    return dex_to_sp, sp_to_dex


def collect_referenced_manifest_targets(
    dex_to_sp: Dict[int, str], sp_to_dex: Dict[str, int]
) -> Tuple[Set[str], Set[Tuple[int, int]], Set[str]]:
    """
    Scans all res://data/*.json files to collect every referenced base species slug,
    2-way fusion pair (head_dex, body_dex), and triple fusion key for --manifest-only mode.
    """
    ref_species: Set[str] = set()
    ref_fusions: Set[Tuple[int, int]] = set()
    ref_triples: Set[str] = set(TRIPLE_SPECS.keys())

    known_species = set(sp_to_dex.keys())

    def _walk_json(obj: Any) -> None:
        if isinstance(obj, str):
            s = obj.strip().lower()
            if s in known_species:
                ref_species.add(s)
            elif "." in s:
                m = RE_FUSION_NUM.match(s)
                if m:
                    hd, bd = int(m.group(1)), int(m.group(2))
                    if hd in dex_to_sp and bd in dex_to_sp:
                        ref_fusions.add((hd, bd))
                        ref_species.add(dex_to_sp[hd])
                        ref_species.add(dex_to_sp[bd])
                else:
                    parts = s.split(".")
                    if len(parts) == 2 and parts[0] in sp_to_dex and parts[1] in sp_to_dex:
                        ref_fusions.add((sp_to_dex[parts[0]], sp_to_dex[parts[1]]))
                        ref_species.add(parts[0])
                        ref_species.add(parts[1])
        elif isinstance(obj, list):
            for it in obj:
                _walk_json(it)
        elif isinstance(obj, dict):
            # Explicitly capture head/body fusion entries if present
            h_raw = str(obj.get("head_species_id", obj.get("head_id", ""))).strip().lower()
            b_raw = str(obj.get("body_species_id", obj.get("body_id", ""))).strip().lower()
            if h_raw in sp_to_dex and b_raw in sp_to_dex:
                ref_fusions.add((sp_to_dex[h_raw], sp_to_dex[b_raw]))
            for k, v in obj.items():
                ks = str(k).strip().lower()
                if ks in known_species:
                    ref_species.add(ks)
                _walk_json(v)

    if DATA_DIR.exists():
        for jp in sorted(DATA_DIR.glob("*.json")):
            if jp.name == MANIFEST_OUT_PATH.name:
                continue
            try:
                parsed = json.loads(jp.read_text(encoding="utf-8"))
                _walk_json(parsed)
            except Exception:
                continue

    # Ensure all curated showcase pairs & triple parents are included in manifest-only mode
    for h_sp, b_sp in CURATED_MANIFEST_FUSION_PAIRS:
        if h_sp in sp_to_dex and b_sp in sp_to_dex:
            ref_species.add(h_sp)
            ref_species.add(b_sp)
            ref_fusions.add((sp_to_dex[h_sp], sp_to_dex[b_sp]))
    for tspec in TRIPLE_SPECS.values():
        for p_sp in tspec.get("parents", []):
            if p_sp in sp_to_dex:
                ref_species.add(p_sp)

    return ref_species, ref_fusions, ref_triples


def detect_and_downscale_to_native(img: Image.Image) -> Tuple[Image.Image, int]:
    """
    Auto-detects 288x288 (3x) Infinite Fusion PNGs (or 192x192 / 384x384 integer-upscaled sheets)
    and downscales cleanly to native 96x96 using `Image.Resampling.NEAREST`.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size
    if w == 288 and h == 288:
        return rgba.resize((96, 96), Image.Resampling.NEAREST), 3

    if w >= 192 and h >= 192 and w == h and w % 96 == 0:
        factor = w // 96
        arr = np.asarray(rgba, dtype=np.uint8)
        reshaped = arr.reshape(96, factor, 96, factor, 4)
        diffs = np.any(reshaped != reshaped[:, :1, :, :1, :], axis=-1)
        uniform_ratio = 1.0 - float(np.mean(diffs))
        if factor == 3 or uniform_ratio >= 0.85:
            return rgba.resize((96, 96), Image.Resampling.NEAREST), factor

    return rgba, 1


def normalize_sprite_image(
    src_path: Path,
    preferred_canvas: int = 96,
    bottom_margin: int = BOTTOM_FLOOR_MARGIN_PX,
    allow_128_upgrade: bool = False,
) -> Tuple[Image.Image, Dict[str, Any]]:
    """
    Normalizes an Infinite Fusion sprite PNG onto a centered 96x96 (or 128x128 for oversized
    triple bosses) RGBA canvas with its lowest opaque pixel aligned exactly 4px above the bottom.
    Uses strictly PIL + numpy.
    """
    raw = Image.open(src_path).convert("RGBA")
    orig_size = raw.size
    native, downscale_factor = detect_and_downscale_to_native(raw)

    arr = np.asarray(native, dtype=np.uint8).copy()
    alpha = arr[:, :, 3]
    dust_mask = alpha < 16
    if np.any(dust_mask):
        arr[dust_mask] = 0

    opaque_ys, opaque_xs = np.where(arr[:, :, 3] > 0)
    if opaque_ys.size == 0:
        raise ValueError(f"Sprite {src_path} has zero opaque pixels")

    y_min = int(opaque_ys.min())
    y_max = int(opaque_ys.max()) + 1
    x_min = int(opaque_xs.min())
    x_max = int(opaque_xs.max()) + 1
    crop_w = x_max - x_min
    crop_h = y_max - y_min

    cropped_img = Image.fromarray(arr[y_min:y_max, x_min:x_max], mode="RGBA")

    canvas_size = max(96, int(preferred_canvas))
    if crop_w > canvas_size or (crop_h + bottom_margin) > canvas_size:
        if allow_128_upgrade:
            canvas_size = 128
            if crop_w > canvas_size or (crop_h + bottom_margin) > canvas_size:
                scale = min(
                    float(canvas_size) / float(crop_w),
                    float(canvas_size - bottom_margin) / float(crop_h),
                )
                crop_w = max(1, int(round(crop_w * scale)))
                crop_h = max(1, int(round(crop_h * scale)))
                cropped_img = cropped_img.resize((crop_w, crop_h), Image.Resampling.NEAREST)
        else:
            # Keep base & 2-way fusions strictly within native 96x96 texel footprint without clipping
            max_h = canvas_size - bottom_margin
            scale = min(float(canvas_size) / float(crop_w), float(max_h) / float(crop_h))
            if scale < 1.0:
                crop_w = max(1, int(round(crop_w * scale)))
                crop_h = max(1, int(round(crop_h * scale)))
                cropped_img = cropped_img.resize((crop_w, crop_h), Image.Resampling.NEAREST)

    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    paste_x = (canvas_size - crop_w) // 2
    paste_y = max(0, (canvas_size - bottom_margin) - crop_h)
    canvas.paste(cropped_img, (paste_x, paste_y))

    out_arr = np.asarray(canvas, dtype=np.uint8)
    out_ys = np.where(out_arr[:, :, 3] > 0)[0]
    actual_bottom_gap = (canvas_size - 1) - int(out_ys.max()) if out_ys.size > 0 else bottom_margin

    return canvas, {
        "orig_size": list(orig_size),
        "downscale_factor": downscale_factor,
        "trimmed_bbox": [crop_w, crop_h],
        "canvas_size": [canvas_size, canvas_size],
        "bottom_margin_px": actual_bottom_gap,
    }


def generate_menu_icon(
    norm_img: Image.Image,
    head_crop: Tuple[float, float, float] = (0.02, 0.56, 0.0),
    icon_size: int = ICON_SIZE_PX,
) -> Image.Image:
    """
    Auto-generates a crisp 32x32 nearest-neighbor party/box menu icon cropped tightly
    around the upper silhouette / head center of mass using PIL + numpy.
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
    band_y1 = min(y1, max(band_y0 + 12, y0 + int(round(full_h * bot_r))))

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

    band_h = band_y1 - band_y0
    side = int(round(max(band_h * 1.12, min(full_w, band_span_x) * 0.65, 32.0)))
    side = min(side, norm_img.size[0], norm_img.size[1])

    cx = int(round(com_x))
    cy = int(round(com_y))
    crop_x0 = max(0, min(norm_img.size[0] - side, cx - side // 2))
    crop_y0 = max(0, min(norm_img.size[1] - side, cy - side // 2))
    if crop_y0 > y0 and (crop_y0 - y0) < 6:
        crop_y0 = max(0, y0 - 2)

    patch = norm_img.crop((crop_x0, crop_y0, crop_x0 + side, crop_y0 + side))
    p_arr = np.asarray(patch, dtype=np.uint8)
    pys, pxs = np.where(p_arr[:, :, 3] > 0)
    if pys.size > 0:
        patch = patch.crop((int(pxs.min()), int(pys.min()), int(pxs.max()) + 1, int(pys.max()) + 1))

    inner_max = icon_size - 2
    pw, ph = patch.size
    scale = min(float(inner_max) / max(1, pw), float(inner_max) / max(1, ph))
    new_w = max(1, int(round(pw * scale)))
    new_h = max(1, int(round(ph * scale)))
    resized = patch.resize((new_w, new_h), Image.Resampling.NEAREST)

    canvas = Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))
    canvas.paste(resized, ((icon_size - new_w) // 2, (icon_size - new_h) // 2))
    return canvas


def enforce_lossless_import_preset(png_path: Path) -> bool:
    """
    Ensures accompanying Godot 4 .import sidecar enforces Lossless compression:
      compress/mode=0, mipmaps/generate=false, process/fix_alpha_border=false
    """
    imp_path = Path(str(png_path) + ".import")
    if not imp_path.exists():
        return False
    text = imp_path.read_text(encoding="utf-8")
    updated = text
    replacements = [
        (r"(?m)^compress/mode\s*=.*$", "compress/mode=0"),
        (r"(?m)^mipmaps/generate\s*=.*$", "mipmaps/generate=false"),
        (r"(?m)^process/fix_alpha_border\s*=.*$", "process/fix_alpha_border=false"),
    ]
    for pattern, repl in replacements:
        if re.search(pattern, updated):
            updated = re.sub(pattern, repl, updated)
    if updated != text:
        imp_path.write_text(updated, encoding="utf-8")
        return True
    return False


def ensure_staging_skeleton(staging_dir: Path) -> None:
    staging_dir.mkdir(parents=True, exist_ok=True)
    for sub in ("Battlers", "CustomBattlers", "triples"):
        (staging_dir / sub).mkdir(parents=True, exist_ok=True)
    gdignore = PROJECT_ROOT / "_sprite_staging" / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("# Ignore unnormalized staging sprites from Godot import\n", encoding="utf-8")
    readme = staging_dir / "README_STAGING.txt"
    if not readme.exists():
        readme.write_text(
            "Infinite Fusion Sprite Staging Layout\n"
            "=====================================\n"
            "  Battlers/        Base species PNGs (<dex_id>.png or <dex_id>/<dex_id>.png)\n"
            "  CustomBattlers/  2-way fusion PNGs (<head_id>.<body_id>.png + a/b/c alt suffixes)\n"
            "  triples/         Triple Fusion PNGs (zekyushiram.png or 349.350.351.png + alts)\n\n"
            "Run:\n"
            "  python tools/port_all_if_sprites.py --manifest-only\n"
            "  python tools/port_all_if_sprites.py --port-all\n",
            encoding="utf-8",
        )


def _discover_base_sources(battlers_dir: Path) -> Dict[int, Dict[str, Any]]:
    """Scans Battlers/ supporting both flat <dex>.png and nested <dex>/<dex>.png (+ alt suffixes)."""
    found: Dict[int, Dict[str, Any]] = {}
    if not battlers_dir.exists():
        return found

    def _register(p: Path) -> None:
        m = RE_BASE_NUM.match(p.stem)
        if not m:
            return
        dex = int(m.group(1))
        suf = (m.group(2) or "").lower()
        entry = found.setdefault(dex, {"primary": None, "alts": {}})
        if not suf:
            if entry["primary"] is None:
                entry["primary"] = p
        else:
            entry["alts"].setdefault(suf, p)

    for item in sorted(battlers_dir.iterdir()):
        if item.is_file() and item.suffix.lower() == ".png":
            _register(item)
        elif item.is_dir() and item.name.isdigit():
            for p in sorted(item.glob("*.png")):
                _register(p)
    return found


def _discover_fusion_sources(custom_dir: Path) -> Dict[Tuple[int, int], Dict[str, Any]]:
    """Scans CustomBattlers/ for <head>.<body>.png plus custom alts <head>.<body>a.png, b.png, c.png."""
    found: Dict[Tuple[int, int], Dict[str, Any]] = {}
    if not custom_dir.exists():
        return found

    scan_dirs: List[Path] = [custom_dir]
    for sub in ("indexed", "local_sprites"):
        sd = custom_dir / sub
        if sd.exists() and sd.is_dir():
            scan_dirs.append(sd)

    for sdir in scan_dirs:
        for p in sorted(sdir.glob("*.png")):
            m = RE_FUSION_NUM.match(p.stem)
            if not m:
                continue
            hd, bd = int(m.group(1)), int(m.group(2))
            suf = (m.group(3) or "").lower()
            entry = found.setdefault((hd, bd), {"primary": None, "alts": {}})
            if not suf:
                if entry["primary"] is None:
                    entry["primary"] = p
            else:
                entry["alts"].setdefault(suf, p)
    return found


def _sorted_num_sig(a: int, b: int, c: int) -> Tuple[int, int, int]:
    return tuple(sorted((a, b, c)))


def _discover_triple_sources(triples_dirs: List[Path]) -> Dict[str, Dict[str, Any]]:
    """Scans triples/ directories supporting both slug filenames and numeric triple IDs + alt suffixes."""
    sig_to_id: Dict[Tuple[int, int, int], str] = {}
    slug_to_id: Dict[str, str] = {}
    for tid, spec in TRIPLE_SPECS.items():
        slug_to_id[tid] = tid
        for al in spec.get("aliases", []):
            slug_to_id[al.lower()] = tid
        nk = str(spec.get("numeric_key", ""))
        m = RE_TRIPLE_NUM.match(nk)
        if m:
            sig_to_id[_sorted_num_sig(int(m.group(1)), int(m.group(2)), int(m.group(3)))] = tid

    found: Dict[str, Dict[str, Any]] = {}
    for tdir in triples_dirs:
        if not tdir.exists():
            continue
        for p in sorted(tdir.glob("*.png")):
            stem = p.stem.lower()
            if stem.endswith("_icon"):
                continue
            is_shiny = stem.endswith("_shiny")
            clean_stem = stem[:-6] if is_shiny else stem

            tid: Optional[str] = None
            suf = ""
            m_num = RE_TRIPLE_NUM.match(clean_stem)
            if m_num:
                sig = _sorted_num_sig(int(m_num.group(1)), int(m_num.group(2)), int(m_num.group(3)))
                tid = sig_to_id.get(sig, f"{sig[0]}.{sig[1]}.{sig[2]}")
                suf = (m_num.group(4) or "").lower()
            else:
                if clean_stem in slug_to_id:
                    tid = slug_to_id[clean_stem]
                else:
                    m_sl = RE_SLUG_ALT.match(clean_stem)
                    if m_sl and m_sl.group(1) in slug_to_id:
                        tid = slug_to_id[m_sl.group(1)]
                        suf = (m_sl.group(2) or m_sl.group(3) or "").lower()
                    else:
                        tid = clean_stem

            entry = found.setdefault(tid, {"primary": None, "shiny": None, "alts": {}})
            if is_shiny:
                if entry["shiny"] is None:
                    entry["shiny"] = p
            elif not suf:
                if entry["primary"] is None:
                    entry["primary"] = p
            else:
                entry["alts"].setdefault(suf, p)
    return found


def seed_staging_from_source(
    source_graphics_dir: Path,
    staging_dir: Path,
    ref_species: Set[str],
    ref_fusions: Set[Tuple[int, int]],
    dex_to_sp: Dict[int, str],
    sp_to_dex: Dict[str, int],
    extra_triples_dir: Optional[Path] = None,
) -> Dict[str, int]:
    """
    Copies the referenced subset of official Infinite Fusion sprites from a local Infinite Fusion
    Graphics directory into `_sprite_staging/infinite_fusion/` so the workspace staging folder is
    self-contained and reproducible.
    """
    ensure_staging_skeleton(staging_dir)
    copied = {"base": 0, "fusions": 0, "triples": 0}

    # 1. Base Battlers
    src_bat = source_graphics_dir / "Battlers"
    if src_bat.exists():
        base_map = _discover_base_sources(src_bat)
        for sp in sorted(ref_species):
            dex = sp_to_dex.get(sp, 0)
            if dex <= 0 or dex not in base_map:
                continue
            info = base_map[dex]
            if info["primary"] is not None:
                dst = staging_dir / "Battlers" / f"{dex}.png"
                if not dst.exists():
                    shutil.copy2(info["primary"], dst)
                    copied["base"] += 1
            for suf, ap in sorted(info["alts"].items())[:2]:
                dst_a = staging_dir / "Battlers" / f"{dex}{suf}.png"
                if not dst_a.exists():
                    shutil.copy2(ap, dst_a)

    # 2. CustomBattlers (2-way fusions + a/b/c custom alts)
    src_cb = source_graphics_dir / "CustomBattlers"
    if src_cb.exists():
        for hd, bd in sorted(ref_fusions):
            primary = src_cb / f"{hd}.{bd}.png"
            if primary.exists():
                dst = staging_dir / "CustomBattlers" / primary.name
                if not dst.exists():
                    shutil.copy2(primary, dst)
                    copied["fusions"] += 1
            # Copy custom alt suffixes a..d
            for suf in ("a", "b", "c", "d"):
                alt_p = src_cb / f"{hd}.{bd}{suf}.png"
                if alt_p.exists():
                    dst_a = staging_dir / "CustomBattlers" / alt_p.name
                    if not dst_a.exists():
                        shutil.copy2(alt_p, dst_a)
                        copied["fusions"] += 1

    # 3. Triples
    for td in [d for d in [extra_triples_dir, source_graphics_dir / "triples", LEGACY_TRIPLES_STAGING_DIR] if d and d.exists()]:
        for p in sorted(td.glob("*.png")):
            dst = staging_dir / "triples" / p.name
            if not dst.exists():
                shutil.copy2(p, dst)
                copied["triples"] += 1

    return copied


def main() -> int:
    parser = argparse.ArgumentParser(description="Universal Infinite Fusion sprite batch importer for Amber Epoch.")
    parser.add_argument("--staging", type=Path, default=DEFAULT_STAGING_DIR, help="Staging root with Battlers/, CustomBattlers/, triples/")
    parser.add_argument("--triples-dir", type=Path, default=LEGACY_TRIPLES_STAGING_DIR, help="Optional extra triples staging directory")
    parser.add_argument("--seed-from", type=Path, default=None, help="Optional local Infinite Fusion Graphics/ dir to populate _sprite_staging/infinite_fusion/ before porting")
    mode_grp = parser.add_mutually_exclusive_group()
    mode_grp.add_argument("--manifest-only", action="store_true", help="Port only species/fusions/triples referenced in res://data/*.json (default)")
    mode_grp.add_argument("--port-all", action="store_true", help="Port every sprite present in the staging directory")
    parser.add_argument("--workers", type=int, default=8, help="Parallel worker threads for PIL/numpy batch normalization")
    parser.add_argument("--dry-run", action="store_true", help="Report planned ports without writing PNGs or manifest")
    args = parser.parse_args()

    port_all = bool(args.port_all)
    mode_label = "port-all" if port_all else "manifest-only"
    staging_dir: Path = args.staging

    dex_to_sp, sp_to_dex = load_species_dex_maps()
    ref_species, ref_fusions, ref_triples = collect_referenced_manifest_targets(dex_to_sp, sp_to_dex)

    ensure_staging_skeleton(DEFAULT_STAGING_DIR)
    if args.seed_from is not None and args.seed_from.exists():
        seeded = seed_staging_from_source(
            args.seed_from, staging_dir, ref_species, ref_fusions, dex_to_sp, sp_to_dex, args.triples_dir
        )
        print(f"[SEED] Copied into {staging_dir}: base={seeded['base']}, fusions+alts={seeded['fusions']}, triples={seeded['triples']}")

    battlers_dir = staging_dir / "Battlers"
    custom_dir = staging_dir / "CustomBattlers"
    triples_dirs = [staging_dir / "triples"]
    if args.triples_dir and args.triples_dir.resolve() != (staging_dir / "triples").resolve():
        triples_dirs.append(args.triples_dir)

    base_sources = _discover_base_sources(battlers_dir)
    fusion_sources = _discover_fusion_sources(custom_dir)
    triple_sources = _discover_triple_sources(triples_dirs)

    # Filter according to --manifest-only vs --port-all
    selected_base: List[Tuple[int, str, Dict[str, Any]]] = []
    for dex, info in sorted(base_sources.items()):
        sp = dex_to_sp.get(dex, f"dex_{dex}")
        if not port_all and sp not in ref_species:
            continue
        if info["primary"] is None and not info["alts"]:
            continue
        selected_base.append((dex, sp, info))

    selected_fusions: List[Tuple[int, int, str, str, Dict[str, Any]]] = []
    for (hd, bd), info in sorted(fusion_sources.items()):
        if not port_all and (hd, bd) not in ref_fusions:
            continue
        if info["primary"] is None and not info["alts"]:
            continue
        h_sp = dex_to_sp.get(hd, f"dex_{hd}")
        b_sp = dex_to_sp.get(bd, f"dex_{bd}")
        selected_fusions.append((hd, bd, h_sp, b_sp, info))

    selected_triples: List[Tuple[str, Dict[str, Any]]] = []
    for tid, info in sorted(triple_sources.items()):
        if not port_all and tid not in ref_triples and tid not in TRIPLE_SPECS:
            continue
        if info["primary"] is None and not info["alts"]:
            continue
        selected_triples.append((tid, info))

    print(
        f"[IF SPRITE IMPORTER] Mode={mode_label} | Staging={staging_dir}\n"
        f"  Selected: base={len(selected_base)} (found {len(base_sources)}), "
        f"fusions={len(selected_fusions)} (found {len(fusion_sources)}), "
        f"triples={len(selected_triples)} (found {len(triple_sources)})"
    )

    if args.dry_run:
        print("[DRY-RUN] No files written.")
        return 0

    OUT_BASE_DIR.mkdir(parents=True, exist_ok=True)
    OUT_FUSIONS_DIR.mkdir(parents=True, exist_ok=True)
    OUT_TRIPLES_DIR.mkdir(parents=True, exist_ok=True)

    manifest_base: Dict[str, Any] = {}
    manifest_fusions: Dict[str, Any] = {}
    manifest_triples: Dict[str, Any] = {}
    stats = {"base": 0, "fusions": 0, "triples": 0, "alts": 0, "icons": 0, "imports_fixed": 0, "errors": 0}

    def _port_single_base(item: Tuple[int, str, Dict[str, Any]]) -> Tuple[str, Optional[Dict[str, Any]], int, int]:
        dex, sp, info = item
        prim_src: Optional[Path] = info["primary"] or (next(iter(info["alts"].values())) if info["alts"] else None)
        if prim_src is None:
            return sp, None, 0, 0
        norm_img, tel = normalize_sprite_image(prim_src, preferred_canvas=96, allow_128_upgrade=False)
        out_png = OUT_BASE_DIR / f"{sp}.png"
        norm_img.save(out_png, format="PNG", optimize=True)
        imp_fixes = 1 if enforce_lossless_import_preset(out_png) else 0

        icon_img = generate_menu_icon(norm_img)
        icon_png = OUT_BASE_DIR / f"{sp}_icon.png"
        icon_img.save(icon_png, format="PNG", optimize=True)
        imp_fixes += 1 if enforce_lossless_import_preset(icon_png) else 0

        alts_out: List[Dict[str, Any]] = []
        for suf, alt_src in sorted(info["alts"].items()):
            if alt_src == prim_src:
                continue
            a_img, a_tel = normalize_sprite_image(alt_src, preferred_canvas=96, allow_128_upgrade=False)
            a_png = OUT_BASE_DIR / f"{sp}_alt_{suf}.png"
            a_img.save(a_png, format="PNG", optimize=True)
            imp_fixes += 1 if enforce_lossless_import_preset(a_png) else 0
            alts_out.append({
                "suffix": suf,
                "sprite": to_res_path(a_png),
                "canvas_size": a_tel["canvas_size"],
                "bottom_margin_px": a_tel["bottom_margin_px"],
            })

        return sp, {
            "dex_id": dex,
            "species_id": sp,
            "sprite": to_res_path(out_png),
            "icon": to_res_path(icon_png),
            "shiny_sprite": "",
            "canvas_size": tel["canvas_size"],
            "bottom_margin_px": tel["bottom_margin_px"],
            "downscale_factor": tel["downscale_factor"],
            "alts": alts_out,
        }, len(alts_out), imp_fixes

    def _port_single_fusion(item: Tuple[int, int, str, str, Dict[str, Any]]) -> Tuple[str, Optional[Dict[str, Any]], int, int]:
        hd, bd, h_sp, b_sp, info = item
        key = f"{h_sp}.{b_sp}"
        file_stem = f"{h_sp}_{b_sp}"
        prim_src: Optional[Path] = info["primary"] or (next(iter(info["alts"].values())) if info["alts"] else None)
        if prim_src is None:
            return key, None, 0, 0
        norm_img, tel = normalize_sprite_image(prim_src, preferred_canvas=96, allow_128_upgrade=False)
        out_png = OUT_FUSIONS_DIR / f"{file_stem}.png"
        norm_img.save(out_png, format="PNG", optimize=True)
        imp_fixes = 1 if enforce_lossless_import_preset(out_png) else 0

        icon_img = generate_menu_icon(norm_img)
        icon_png = OUT_FUSIONS_DIR / f"{file_stem}_icon.png"
        icon_img.save(icon_png, format="PNG", optimize=True)
        imp_fixes += 1 if enforce_lossless_import_preset(icon_png) else 0

        alts_out: List[Dict[str, Any]] = []
        for suf, alt_src in sorted(info["alts"].items()):
            if alt_src == prim_src:
                continue
            a_img, a_tel = normalize_sprite_image(alt_src, preferred_canvas=96, allow_128_upgrade=False)
            a_png = OUT_FUSIONS_DIR / f"{file_stem}_alt_{suf}.png"
            a_img.save(a_png, format="PNG", optimize=True)
            imp_fixes += 1 if enforce_lossless_import_preset(a_png) else 0
            alts_out.append({
                "suffix": suf,
                "sprite": to_res_path(a_png),
                "canvas_size": a_tel["canvas_size"],
                "bottom_margin_px": a_tel["bottom_margin_px"],
            })

        return key, {
            "fusion_key": key,
            "numeric_key": f"{hd}.{bd}",
            "head_id": h_sp,
            "body_id": b_sp,
            "head_dex": hd,
            "body_dex": bd,
            "sprite": to_res_path(out_png),
            "icon": to_res_path(icon_png),
            "shiny_sprite": "",
            "canvas_size": tel["canvas_size"],
            "bottom_margin_px": tel["bottom_margin_px"],
            "downscale_factor": tel["downscale_factor"],
            "alts": alts_out,
        }, len(alts_out), imp_fixes

    def _port_single_triple(item: Tuple[str, Dict[str, Any]]) -> Tuple[str, Optional[Dict[str, Any]], int, int]:
        tid, info = item
        spec = TRIPLE_SPECS.get(tid, {})
        pref_canvas = int(spec.get("preferred_canvas", 128))
        head_crop = tuple(spec.get("head_crop", (0.02, 0.52, 0.0)))
        prim_src: Optional[Path] = info["primary"] or (next(iter(info["alts"].values())) if info["alts"] else None)
        if prim_src is None:
            return tid, None, 0, 0
        norm_img, tel = normalize_sprite_image(prim_src, preferred_canvas=pref_canvas, allow_128_upgrade=True)
        out_png = OUT_TRIPLES_DIR / f"{tid}.png"
        norm_img.save(out_png, format="PNG", optimize=True)
        imp_fixes = 1 if enforce_lossless_import_preset(out_png) else 0

        icon_img = generate_menu_icon(norm_img, head_crop=head_crop)
        icon_png = OUT_TRIPLES_DIR / f"{tid}_icon.png"
        icon_img.save(icon_png, format="PNG", optimize=True)
        imp_fixes += 1 if enforce_lossless_import_preset(icon_png) else 0

        shiny_res = ""
        if info.get("shiny") is not None:
            sh_img, _ = normalize_sprite_image(info["shiny"], preferred_canvas=pref_canvas, allow_128_upgrade=True)
            sh_png = OUT_TRIPLES_DIR / f"{tid}_shiny.png"
            sh_img.save(sh_png, format="PNG", optimize=True)
            imp_fixes += 1 if enforce_lossless_import_preset(sh_png) else 0
            shiny_res = to_res_path(sh_png)

        alts_out: List[Dict[str, Any]] = []
        for suf, alt_src in sorted(info["alts"].items()):
            if alt_src == prim_src:
                continue
            a_img, a_tel = normalize_sprite_image(alt_src, preferred_canvas=pref_canvas, allow_128_upgrade=True)
            a_png = OUT_TRIPLES_DIR / f"{tid}_alt_{suf}.png"
            a_img.save(a_png, format="PNG", optimize=True)
            imp_fixes += 1 if enforce_lossless_import_preset(a_png) else 0
            alts_out.append({
                "suffix": suf,
                "sprite": to_res_path(a_png),
                "canvas_size": a_tel["canvas_size"],
                "bottom_margin_px": a_tel["bottom_margin_px"],
            })

        return tid, {
            "triple_id": tid,
            "canonical_id": str(spec.get("canonical_id", tid)),
            "numeric_key": str(spec.get("numeric_key", "")),
            "parents": list(spec.get("parents", [])),
            "aliases": list(spec.get("aliases", [])),
            "sprite": to_res_path(out_png),
            "icon": to_res_path(icon_png),
            "shiny_sprite": shiny_res,
            "canvas_size": tel["canvas_size"],
            "bottom_margin_px": tel["bottom_margin_px"],
            "downscale_factor": tel["downscale_factor"],
            "alts": alts_out,
        }, len(alts_out), imp_fixes

    with ThreadPoolExecutor(max_workers=max(1, int(args.workers))) as pool:
        for sp, entry, alt_c, imp_c in pool.map(_port_single_base, selected_base):
            if entry is not None:
                manifest_base[sp] = entry
                stats["base"] += 1
                stats["icons"] += 1
                stats["alts"] += alt_c
                stats["imports_fixed"] += imp_c
        for fk, entry, alt_c, imp_c in pool.map(_port_single_fusion, selected_fusions):
            if entry is not None:
                manifest_fusions[fk] = entry
                stats["fusions"] += 1
                stats["icons"] += 1
                stats["alts"] += alt_c
                stats["imports_fixed"] += imp_c
        for tid, entry, alt_c, imp_c in pool.map(_port_single_triple, selected_triples):
            if entry is not None:
                manifest_triples[tid] = entry
                stats["triples"] += 1
                stats["icons"] += 1
                stats["alts"] += alt_c
                stats["imports_fixed"] += imp_c

    manifest_doc = {
        "schema_version": 1,
        "generated_by": "tools/port_all_if_sprites.py",
        "mode": mode_label,
        "bottom_margin_px": BOTTOM_FLOOR_MARGIN_PX,
        "icon_size_px": ICON_SIZE_PX,
        "counts": {
            "base": len(manifest_base),
            "fusions": len(manifest_fusions),
            "triples": len(manifest_triples),
            "custom_alts": stats["alts"],
            "menu_icons": stats["icons"],
        },
        "dex_to_species": {str(k): v for k, v in sorted(dex_to_sp.items())},
        "base": manifest_base,
        "fusions": manifest_fusions,
        "triples": manifest_triples,
    }
    MANIFEST_OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_OUT_PATH.write_text(json.dumps(manifest_doc, indent=2), encoding="utf-8")

    print(
        f"[DONE] Ported base={stats['base']}, fusions={stats['fusions']}, triples={stats['triples']}, "
        f"custom_alts={stats['alts']}, menu_icons={stats['icons']}, imports_fixed={stats['imports_fixed']}\n"
        f"       Manifest written: {MANIFEST_OUT_PATH}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
