#!/usr/bin/env python3
"""
Pokémon Infinite Fusion Sprite Importer & HD-2D Normalizer (tools/FusionSpriteImporter.py)

Idempotent pipeline for importing Infinite Fusion (<head_dex_id>.<body_dex_id>.png)
sprites into res://assets/sprites/fusions/<head>.<body>.png:
  - Auto-detects local Infinite Fusion sprite packs (including flat CustomBattlers/ and
    Graphics/CustomBattlers/indexed/<head>/<head>.<body>.png) as well as the existing
    assets/ported_dex/sprites/fusions/ store.
  - Cleanly downscales 288x288 (3x upscaled) Infinite Fusion battlers to 96x96 using
    strict PIL.Image.NEAREST (zero blurry bilinear smoothing).
  - Strips semi-transparent white/grey alpha halos (alpha < 180 -> 0, >= 180 -> 255)
    for razor-sharp Godot 4 ALPHA_CUT_OPAQUE_PREPASS Sprite3D rendering.
  - Aligns sprite feet to the exact bottom-center baseline (y = 92 on 96x96 canvas).
  - Writes lossless, no-mipmaps, TEXTURE_FILTER_NEAREST Godot .import sidecars.

Never touches original Amber Epoch Mesozoic sprites in res://assets/sprites/cutouts/.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SPECIES_DB_PATH = PROJECT_ROOT / "assets" / "ported_dex" / "species_db.json"
FUSIONS_OUT_DIR = PROJECT_ROOT / "assets" / "sprites" / "fusions"
PORTED_FUSIONS_DIR = PROJECT_ROOT / "assets" / "ported_dex" / "sprites" / "fusions"
MANIFEST_PATH = FUSIONS_OUT_DIR / "_fusion_cache_manifest.json"

TARGET_SIZE = 96
FOOT_BASELINE_Y = 92
MAX_CONTENT_H = 88
MAX_CONTENT_W = 90
ALPHA_CUTOFF = 180

DEFAULT_LOCAL_SOURCES: List[Path] = [
    Path(r"D:\SpritePacks\InfiniteFusion\CustomBattlers"),
    Path(r"D:\SpritePacks\InfiniteFusion\Graphics\CustomBattlers\indexed"),
    Path(r"D:\SpritePacks\InfiniteFusion\Graphics\CustomBattlers"),
    PORTED_FUSIONS_DIR,
]

# Iconic Infinite Fusion pairs (species_id pairs resolved cleanly via species_db.json)
CURATED_ICONIC_PAIRS: List[Tuple[str, str]] = [
    ("charizard", "blastoise"),
    ("blastoise", "charizard"),
    ("charizard", "pikachu"),
    ("pikachu", "charizard"),
    ("venusaur", "charizard"),
    ("bulbasaur", "squirtle"),
    ("mewtwo", "charizard"),
    ("aerodactyl", "charizard"),
    ("tyranitar", "aerodactyl"),
    ("gengar", "alakazam"),
    ("dragonite", "gyarados"),
    ("arcanine", "ninetales"),
    ("umbreon", "espeon"),
    ("snorlax", "pikachu"),
    ("lapras", "dragonite"),
    ("kabutops", "scyther"),
    ("omastar", "blastoise"),
    ("articuno", "zapdos"),
    ("zapdos", "moltres"),
    ("scizor", "tyranitar"),
    ("raichu", "gyarados"),
    ("eevee", "pikachu"),
    ("ditto", "mew"),
    ("gengar", "mimikyu"),
]


def load_species_maps() -> Tuple[Dict[str, int], Dict[int, str]]:
    slug_to_dex: Dict[str, int] = {}
    dex_to_slug: Dict[int, str] = {}
    if not SPECIES_DB_PATH.exists():
        return slug_to_dex, dex_to_slug
    data = json.loads(SPECIES_DB_PATH.read_text(encoding="utf-8"))
    for entry in data:
        sid = str(entry.get("species_id", "")).strip().lower()
        did = int(entry.get("dex_id", 0) or 0)
        if sid and did > 0:
            slug_to_dex[sid] = did
            if did not in dex_to_slug:
                dex_to_slug[did] = sid
    return slug_to_dex, dex_to_slug


def resolve_ref_to_dex(ref: str, slug_to_dex: Dict[str, int]) -> int:
    s = str(ref).strip().lower()
    if s.isdigit():
        return int(s)
    return slug_to_dex.get(s, 0)


def detect_sources(explicit_source: Optional[str] = None) -> List[Path]:
    found: List[Path] = []
    if explicit_source:
        p = Path(explicit_source)
        if p.exists():
            found.append(p)
    for cand in DEFAULT_LOCAL_SOURCES:
        if cand.exists() and cand not in found:
            found.append(cand)
    return found


def find_source_fusion_png(head_dex: int, body_dex: int, sources: List[Path]) -> Optional[Path]:
    """Locate <head>.<body>.png across flat, indexed/<head>/, and _badass layouts."""
    pair = f"{head_dex}.{body_dex}"
    rel_candidates = [
        f"indexed/{head_dex}/{pair}.png",
        f"{head_dex}/{pair}.png",
        f"{pair}.png",
        f"{pair}_badass.png",
        f"{pair}a.png",
    ]
    for src in sources:
        for rel in rel_candidates:
            cand = src / rel
            if cand.is_file():
                return cand
    return None


def normalize_if_sprite(src_path: Path) -> Tuple[Image.Image, Dict[str, int]]:
    """Downscale 3x (288x288) -> 96x96 NEAREST, strip alpha halos, ground feet at y=92."""
    im = Image.open(src_path).convert("RGBA")
    src_w, src_h = im.size

    # Infinite Fusion CustomBattlers are 288x288 (exact 3x nearest upscale of 96x96).
    if (src_w, src_h) == (288, 288) or (src_w, src_h) == (192, 192):
        im = im.resize((TARGET_SIZE, TARGET_SIZE), Image.Resampling.NEAREST)
    elif src_w > TARGET_SIZE or src_h > TARGET_SIZE:
        scale = min(TARGET_SIZE / float(src_w), TARGET_SIZE / float(src_h))
        nw = max(1, int(round(src_w * scale)))
        nh = max(1, int(round(src_h * scale)))
        im = im.resize((nw, nh), Image.Resampling.NEAREST)

    w, h = im.size
    px = im.load()

    # 1. Hard-key alpha: zero semi-transparent white/grey halo fringe
    stripped_halo = 0
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < ALPHA_CUTOFF:
                if a > 0:
                    stripped_halo += 1
                px[x, y] = (0, 0, 0, 0)
            else:
                if a < 255:
                    stripped_halo += 1
                px[x, y] = (r, g, b, 255)
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y

    out = Image.new("RGBA", (TARGET_SIZE, TARGET_SIZE), (0, 0, 0, 0))
    if max_x < min_x or max_y < min_y:
        return out, {"src_w": src_w, "src_h": src_h, "stripped_halo": stripped_halo}

    crop = im.crop((min_x, min_y, max_x + 1, max_y + 1))
    cw, ch = crop.size
    if cw > MAX_CONTENT_W or ch > MAX_CONTENT_H:
        sc = min(MAX_CONTENT_W / float(cw), MAX_CONTENT_H / float(ch))
        crop = crop.resize((max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))), Image.Resampling.NEAREST)
        cw, ch = crop.size

    # 2. Exact bottom-center foot alignment on FOOT_BASELINE_Y = 92
    dst_x = (TARGET_SIZE - cw) // 2
    dst_y = max(2, FOOT_BASELINE_Y - ch + 1)
    if dst_y + ch > TARGET_SIZE:
        dst_y = TARGET_SIZE - ch
    out.paste(crop, (dst_x, dst_y), crop)

    return out, {
        "src_w": src_w,
        "src_h": src_h,
        "out_w": cw,
        "out_h": ch,
        "foot_y": dst_y + ch - 1,
        "stripped_halo": stripped_halo,
    }


def write_nearest_import_sidecar(png_path: Path) -> None:
    """Write lossless, no-mipmaps, TEXTURE_FILTER_NEAREST Godot .import settings."""
    rel_res = "res://" + png_path.relative_to(PROJECT_ROOT).as_posix()
    imp_path = png_path.with_suffix(png_path.suffix + ".import")
    if imp_path.exists():
        text = imp_path.read_text(encoding="utf-8")
        replacements = {
            "compress/mode=": "compress/mode=0",
            "mipmaps/generate=": "mipmaps/generate=false",
            "process/fix_alpha_border=": "process/fix_alpha_border=false",
            "detect_3d/compress_to=": "detect_3d/compress_to=0",
        }
        lines = text.splitlines()
        new_lines = []
        seen = set()
        for ln in lines:
            replaced = False
            for k, v in replacements.items():
                if ln.startswith(k):
                    new_lines.append(v)
                    seen.add(k)
                    replaced = True
                    break
            if not replaced:
                new_lines.append(ln)
        for k, v in replacements.items():
            if k not in seen:
                new_lines.append(v)
        imp_path.write_text("\n".join(new_lines) + "\n", encoding="utf-8")
        return

    content = f"""[remap]

importer="texture"
type="CompressedTexture2D"
path=""
metadata={{
"vram_texture": false
}}

[deps]

source_file="{rel_res}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
    imp_path.write_text(content, encoding="utf-8")


def import_pairs(
    pairs: List[Tuple[int, int]],
    sources: List[Path],
    force: bool = False,
) -> Dict[str, object]:
    FUSIONS_OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest: Dict[str, object] = {}
    if MANIFEST_PATH.exists():
        try:
            manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        except Exception:
            manifest = {}
    entries: Dict[str, dict] = dict(manifest.get("entries", {})) if isinstance(manifest.get("entries"), dict) else {}

    imported = 0
    skipped = 0
    missing: List[str] = []

    for h_dex, b_dex in pairs:
        if h_dex <= 0 or b_dex <= 0:
            continue
        pair_key = f"{h_dex}.{b_dex}"
        dst_png = FUSIONS_OUT_DIR / f"{pair_key}.png"
        if dst_png.exists() and not force and pair_key in entries:
            write_nearest_import_sidecar(dst_png)
            skipped += 1
            continue

        src_png = find_source_fusion_png(h_dex, b_dex, sources)
        if src_png is None:
            missing.append(pair_key)
            continue

        norm_img, meta = normalize_if_sprite(src_png)
        norm_img.save(dst_png, format="PNG", optimize=True)
        write_nearest_import_sidecar(dst_png)
        entries[pair_key] = {
            "head_dex": h_dex,
            "body_dex": b_dex,
            "res_path": f"res://assets/sprites/fusions/{pair_key}.png",
            "source_file": src_png.name,
            "src_size": [meta["src_w"], meta["src_h"]],
            "foot_y": meta.get("foot_y", FOOT_BASELINE_Y),
            "stripped_halo_px": meta.get("stripped_halo", 0),
        }
        imported += 1

    manifest_out = {
        "schema_version": 1,
        "generator": "tools/FusionSpriteImporter.py",
        "target_size": TARGET_SIZE,
        "foot_baseline_y": FOOT_BASELINE_Y,
        "alpha_cutoff": ALPHA_CUTOFF,
        "detected_sources": [str(s) for s in sources],
        "count": len(entries),
        "entries": entries,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest_out, indent=2) + "\n", encoding="utf-8")
    return {"imported": imported, "skipped": skipped, "missing": missing, "total_cached": len(entries)}


def parse_pair_arg(raw: str, slug_to_dex: Dict[str, int]) -> Optional[Tuple[int, int]]:
    parts = raw.strip().replace(":", ".").replace(",", ".").split(".")
    if len(parts) != 2:
        return None
    h = resolve_ref_to_dex(parts[0], slug_to_dex)
    b = resolve_ref_to_dex(parts[1], slug_to_dex)
    if h > 0 and b > 0:
        return (h, b)
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Pokémon Infinite Fusion HD-2D Sprite Importer")
    parser.add_argument("--source", type=str, default=None, help="Explicit Infinite Fusion CustomBattlers directory")
    parser.add_argument("--pair", type=str, default=None, help="Single fusion pair to import (e.g. 6.25 or charizard.pikachu)")
    parser.add_argument("--pairs", type=str, default=None, help="Comma-separated list of pairs (e.g. 6.9,6.25,150.6)")
    parser.add_argument("--seed-curated", action="store_true", help="Import curated iconic fusions into res://assets/sprites/fusions/")
    parser.add_argument("--force", action="store_true", help="Re-import and re-normalize existing cached PNGs")
    parser.add_argument("--audit", action="store_true", help="Audit local sources and existing caches without writing")
    args = parser.parse_args()

    slug_to_dex, _ = load_species_maps()
    sources = detect_sources(args.source)

    if args.audit:
        existing = len(list(FUSIONS_OUT_DIR.glob("*.png"))) if FUSIONS_OUT_DIR.exists() else 0
        print(f"[FusionSpriteImporter] Detected sources: {[str(s) for s in sources]}")
        print(f"[FusionSpriteImporter] res://assets/sprites/fusions/ cached PNGs: {existing}")
        print(f"[FusionSpriteImporter] ported_dex/sprites/fusions exists: {PORTED_FUSIONS_DIR.exists()}")
        return 0

    req_pairs: List[Tuple[int, int]] = []
    if args.pair:
        p = parse_pair_arg(args.pair, slug_to_dex)
        if p:
            req_pairs.append(p)
    if args.pairs:
        for item in args.pairs.split(","):
            p = parse_pair_arg(item, slug_to_dex)
            if p and p not in req_pairs:
                req_pairs.append(p)
    if args.seed_curated or not req_pairs:
        for h_slug, b_slug in CURATED_ICONIC_PAIRS:
            h_dex = resolve_ref_to_dex(h_slug, slug_to_dex)
            b_dex = resolve_ref_to_dex(b_slug, slug_to_dex)
            if h_dex > 0 and b_dex > 0 and (h_dex, b_dex) not in req_pairs:
                req_pairs.append((h_dex, b_dex))

    if not sources:
        print("[FusionSpriteImporter] WARNING: No local Infinite Fusion sprite folder detected.")
        print("  Drop CustomBattlers/ into D:\\SpritePacks\\InfiniteFusion\\CustomBattlers or pass --source <dir>.")
        return 0

    res = import_pairs(req_pairs, sources, force=args.force)
    print(
        f"[FusionSpriteImporter] Done: imported={res['imported']} skipped={res['skipped']} "
        f"missing={len(res['missing'])} total_cached={res['total_cached']} sources={[str(s) for s in sources]}"
    )
    if res["missing"]:
        print(f"  Missing pairs (fallback to base head/body): {res['missing']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
