#!/usr/bin/env python3
"""
Offline Porting & Infinite Fusion 2 Sprite Manifest Builder for Amber Epoch (Godot 4).

Usage:
    python tools/port_infinite_fusion.py --input <raw_dir> --output <godot_project_dir>
    python tools/port_infinite_fusion.py --input ./raw_if2 --output . --sprite-size 96

Capabilities:
  1. Merges raw Pokemon CSV/JSON datasets alongside original Mesozoic species JSON into
     <output>/assets/ported_dex/species_db.json, validating every move ID against the
     live Godot MoveDatabase (scripts/core/move_database.gd) and flagging missing moves.
  2. Scans raw Infinite Fusion / custom sprite packs (123.456.png, 123.456a.png,
     123.456_ref.png, kindlony.charizard_badass.png, charizard.kindlony_ref2.png, etc.),
     validates/normalizes PNGs (via Pillow Image.NEAREST when installed, else stdlib PNG
     header validation), copies them to <output>/assets/ported_dex/sprites/fusions/ with
     clean <head_id>.<body_id>_badass.png and <head_id>.<body_id>_ref.png naming, and
     writes <output>/assets/ported_dex/fusion_manifest.json (O(1) Godot lookup).
  3. Prints a structured summary report covering Total Species, Forward/Reversed Custom
     Badass Sprites, Custom Reference Sprites, Missing/Invalid Filenames, and Flagged Moves.
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import shutil
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Set, Tuple

try:
    from PIL import Image  # type: ignore

    HAS_PILLOW = True
except ImportError:
    Image = None  # type: ignore
    HAS_PILLOW = False


PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

TAG_SUFFIX_RE = re.compile(r"^(?P<base>.+?)_(?P<tag>badass|apex|ref|reference)(?P<tag_num>\d+)?$", re.IGNORECASE)
TOKEN_RE = re.compile(r"^[a-z0-9_]+$", re.IGNORECASE)
NUMERIC_ALT_RE = re.compile(r"^(?P<num>\d+)(?P<alt>[a-z]{1,2}\d*)$", re.IGNORECASE)

MOVE_REG_RE = re.compile(r'_reg\(\s*"([a-z0-9_]+)"')


def extract_valid_move_ids(project_dir: Path) -> Set[str]:
    """Parse MoveDatabase (scripts/core/move_database.gd) for all registered move IDs."""
    move_db_path = project_dir / "scripts" / "core" / "move_database.gd"
    if not move_db_path.is_file():
        return set()
    content = move_db_path.read_text(encoding="utf-8", errors="replace")
    return {m.group(1).strip().lower() for m in MOVE_REG_RE.finditer(content)}


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9_]+", "_", text.strip().lower()).strip("_")


def parse_learnset_cell(raw_value: Any) -> List[Dict[str, Any]]:
    """Accept JSON arrays, '1:ember;16:flamethrower' strings, or comma-separated lists."""
    out: List[Dict[str, Any]] = []
    if isinstance(raw_value, list):
        for item in raw_value:
            if isinstance(item, dict):
                mv = slugify(str(item.get("move_id", item.get("move", ""))))
                if mv:
                    out.append({"level": max(1, int(item.get("level", 1))), "move_id": mv})
            elif isinstance(item, str) and ":" in item:
                lvl_s, mv_s = item.split(":", 1)
                mv = slugify(mv_s)
                if mv:
                    out.append({"level": max(1, int(lvl_s.strip() or "1")), "move_id": mv})
    elif isinstance(raw_value, str) and raw_value.strip():
        s = raw_value.strip()
        if s.startswith("["):
            try:
                return parse_learnset_cell(json.loads(s))
            except json.JSONDecodeError:
                pass
        for token in re.split(r"[;|,]", s):
            token = token.strip()
            if not token:
                continue
            if ":" in token:
                lvl_s, mv_s = token.split(":", 1)
                mv = slugify(mv_s)
                lvl = int(lvl_s.strip()) if lvl_s.strip().isdigit() else 1
                if mv:
                    out.append({"level": max(1, lvl), "move_id": mv})
            else:
                mv = slugify(token)
                if mv:
                    out.append({"level": 1, "move_id": mv})
    return out or [{"level": 1, "move_id": "tackle"}]


def parse_str_list(raw_value: Any) -> List[str]:
    if isinstance(raw_value, list):
        return [str(x).strip() for x in raw_value if str(x).strip()]
    if isinstance(raw_value, str) and raw_value.strip():
        s = raw_value.strip()
        if s.startswith("["):
            try:
                parsed = json.loads(s)
                if isinstance(parsed, list):
                    return [str(x).strip() for x in parsed if str(x).strip()]
            except json.JSONDecodeError:
                pass
        return [part.strip() for part in re.split(r"[|/,;]", s) if part.strip()]
    return []


def normalize_species_record(raw: Dict[str, Any]) -> Optional[Dict[str, Any]]:
    sp_id = slugify(str(raw.get("species_id") or raw.get("id") or raw.get("name") or ""))
    if not sp_id:
        return None

    dex_id_raw = raw.get("dex_id", raw.get("dex_no", raw.get("national_id", 0)))
    try:
        dex_id = int(dex_id_raw)
    except (TypeError, ValueError):
        dex_id = 0

    display_name = str(raw.get("display_name") or raw.get("name") or sp_id.capitalize()).strip()

    types = parse_str_list(raw.get("types"))
    if not types:
        t1 = str(raw.get("type1") or raw.get("type_1") or "").strip()
        t2 = str(raw.get("type2") or raw.get("type_2") or "").strip()
        types = [t for t in (t1, t2) if t]
    types = [t.capitalize() for t in types] or ["Normal"]

    raw_stats = raw.get("base_stats") if isinstance(raw.get("base_stats"), dict) else {}
    def _stat(keys: Tuple[str, ...], default: int = 70) -> int:
        for k in keys:
            val = raw_stats.get(k, raw.get(k))
            if val is not None and str(val).strip() != "":
                try:
                    return max(1, int(float(val)))
                except (TypeError, ValueError):
                    pass
        return default

    base_stats = {
        "hp": _stat(("hp",)),
        "atk": _stat(("atk", "attack")),
        "def": _stat(("def", "defense")),
        "sp_atk": _stat(("sp_atk", "spa", "special_attack")),
        "sp_def": _stat(("sp_def", "spd_def", "special_defense")),
        "spd": _stat(("spd", "spe", "speed")),
    }

    abilities = [slugify(a) for a in parse_str_list(raw.get("abilities")) if slugify(a)]
    hidden_ability = slugify(str(raw.get("hidden_ability", "")))
    learnset = parse_learnset_cell(raw.get("learnset"))
    egg_moves = [slugify(m) for m in parse_str_list(raw.get("egg_moves")) if slugify(m)]

    record: Dict[str, Any] = {
        "dex_id": dex_id,
        "species_id": sp_id,
        "display_name": display_name,
        "types": types,
        "base_stats": base_stats,
        "abilities": abilities,
        "hidden_ability": hidden_ability,
        "learnset": learnset,
        "egg_moves": egg_moves,
        "era_tag": str(raw.get("era_tag", "Post-Game")).strip() or "Post-Game",
        "is_legendary": str(raw.get("is_legendary", False)).strip().lower() in ("true", "1", "yes"),
        "is_mythical": str(raw.get("is_mythical", False)).strip().lower() in ("true", "1", "yes"),
        "blurb": str(raw.get("blurb", "Discovered across the Fusion Archipelago.")).strip(),
    }

    evo_raw = raw.get("evolution")
    if isinstance(evo_raw, dict) and evo_raw.get("into"):
        record["evolution"] = {
            "level": max(1, int(evo_raw.get("level", 16))),
            "into": slugify(str(evo_raw["into"])),
            "display_name": str(evo_raw.get("display_name", str(evo_raw["into"]).capitalize())),
        }
    elif raw.get("evolves_to"):
        into_sp = slugify(str(raw["evolves_to"]))
        if into_sp:
            record["evolution"] = {
                "level": max(1, int(raw.get("evolution_level", 16) or 16)),
                "into": into_sp,
                "display_name": into_sp.capitalize(),
            }

    return record


def load_species_file(path: Path) -> List[Dict[str, Any]]:
    records: List[Dict[str, Any]] = []
    if not path.is_file():
        return records
    suffix = path.suffix.lower()
    if suffix == ".json":
        parsed = json.loads(path.read_text(encoding="utf-8"))
        raw_items: List[Any] = []
        if isinstance(parsed, list):
            raw_items = parsed
        elif isinstance(parsed, dict):
            if isinstance(parsed.get("species"), list):
                raw_items = parsed["species"]
            else:
                for k, v in parsed.items():
                    if isinstance(v, dict):
                        copy = dict(v)
                        copy.setdefault("species_id", k)
                        raw_items.append(copy)
        for item in raw_items:
            if isinstance(item, dict):
                norm = normalize_species_record(item)
                if norm:
                    records.append(norm)
    elif suffix == ".csv":
        with path.open("r", encoding="utf-8-sig", newline="") as fh:
            reader = csv.DictReader(fh)
            for row in reader:
                norm = normalize_species_record(dict(row))
                if norm:
                    records.append(norm)
    return records


def build_unified_species_db(
    input_dir: Path,
    output_project: Path,
    mesozoic_json: Optional[Path],
    valid_move_ids: Set[str],
    dry_run: bool,
) -> Tuple[Dict[str, Dict[str, Any]], Dict[int, str], List[str]]:
    merged: Dict[str, Dict[str, Any]] = {}
    dex_to_slug: Dict[int, str] = {}
    flagged_moves: List[str] = []

    # 1. Seed with existing ported species_db.json if present (non-destructive merge)
    existing_db = output_project / "assets" / "ported_dex" / "species_db.json"
    for rec in load_species_file(existing_db):
        merged[rec["species_id"]] = rec

    # 2. Load raw CSV / JSON species sources inside input_dir and input_dir/data
    candidate_data_dirs = [input_dir, input_dir / "data"]
    seen_files: Set[Path] = set()
    for d in candidate_data_dirs:
        if not d.is_dir():
            continue
        for f in sorted(d.iterdir()):
            if not f.is_file() or f.resolve() in seen_files:
                continue
            if f.suffix.lower() in (".csv", ".json") and "manifest" not in f.name.lower() and "habitat" not in f.name.lower():
                seen_files.add(f.resolve())
                for rec in load_species_file(f):
                    merged[rec["species_id"]] = rec

    # 3. Merge explicit Mesozoic species JSON if provided
    if mesozoic_json and mesozoic_json.is_file():
        for rec in load_species_file(mesozoic_json):
            merged[rec["species_id"]] = rec

    # 4. Validate all move IDs against live MoveDatabase
    for sp_id, rec in sorted(merged.items()):
        if rec["dex_id"] > 0:
            dex_to_slug[rec["dex_id"]] = sp_id
        if valid_move_ids:
            for ls in rec.get("learnset", []):
                mv = ls.get("move_id", "")
                if mv and mv not in valid_move_ids:
                    flagged_moves.append(f"{sp_id}:learnset:{mv}")
            for em in rec.get("egg_moves", []):
                if em and em not in valid_move_ids:
                    flagged_moves.append(f"{sp_id}:egg_move:{em}")

    ordered_list = sorted(merged.values(), key=lambda r: (r["dex_id"] if r["dex_id"] > 0 else 99999, r["species_id"]))
    if not dry_run:
        existing_db.parent.mkdir(parents=True, exist_ok=True)
        existing_db.write_text(json.dumps(ordered_list, indent=2) + "\n", encoding="utf-8")

    return merged, dex_to_slug, flagged_moves


def is_valid_png(path: Path) -> bool:
    try:
        with path.open("rb") as fh:
            return fh.read(8) == PNG_SIGNATURE
    except OSError:
        return False


def copy_or_normalize_png(src: Path, dst: Path, sprite_size: Optional[int], dry_run: bool) -> bool:
    if not is_valid_png(src):
        return False
    if dry_run:
        return True
    dst.parent.mkdir(parents=True, exist_ok=True)
    if HAS_PILLOW and Image is not None:
        with Image.open(src) as img:
            rgba = img.convert("RGBA")
            if sprite_size and sprite_size > 0 and rgba.size != (sprite_size, sprite_size):
                rgba = rgba.resize((sprite_size, sprite_size), Image.Resampling.NEAREST)
            rgba.save(dst, format="PNG")
    else:
        shutil.copy2(src, dst)
    return True


def parse_fusion_sprite_filename(
    stem: str,
    dex_to_slug: Dict[int, str],
) -> Optional[Tuple[str, str, str, str]]:
    """
    Returns (head_token, body_token, variant_slot, alt_key) or None if invalid.
    variant_slot is 'badass' or 'reference'.
    Handles species IDs containing underscores (e.g. ignition_fossil.charizard_ref2).
    """
    base = stem.strip()
    tag = ""
    tag_num = ""
    tag_match = TAG_SUFFIX_RE.match(base)
    if tag_match:
        base = tag_match.group("base")
        tag = tag_match.group("tag").lower()
        tag_num = tag_match.group("tag_num") or ""

    parts = base.split(".")
    if len(parts) != 2:
        return None
    raw_h, raw_b = parts[0].lower(), parts[1].lower()
    if not raw_h or not raw_b or not TOKEN_RE.match(raw_h) or not TOKEN_RE.match(raw_b):
        return None

    alt_letters = ""
    num_alt = NUMERIC_ALT_RE.match(raw_b)
    if num_alt:
        raw_b = num_alt.group("num")
        alt_letters = num_alt.group("alt").lower()

    def _resolve_token(tok: str) -> str:
        if tok.isdigit() and int(tok) in dex_to_slug:
            return dex_to_slug[int(tok)]
        return tok

    head_tok = _resolve_token(raw_h)
    body_tok = _resolve_token(raw_b)

    if tag in ("ref", "reference"):
        slot = "reference"
        alt_key = f"ref{tag_num}" if tag_num else "ref"
    else:
        slot = "badass"
        alt_key = f"{tag}{tag_num}" if tag else (alt_letters or "0")

    return head_tok, body_tok, slot, alt_key


def organize_sprites_and_manifest(
    input_dir: Path,
    output_project: Path,
    merged_species: Dict[str, Dict[str, Any]],
    dex_to_slug: Dict[int, str],
    sprite_size: Optional[int],
    dry_run: bool,
) -> Dict[str, Any]:
    out_base_dir = output_project / "assets" / "ported_dex" / "sprites" / "base"
    out_fusion_dir = output_project / "assets" / "ported_dex" / "sprites" / "fusions"
    manifest_path = output_project / "assets" / "ported_dex" / "fusion_manifest.json"

    base_copied = 0
    badass_count = 0
    reference_count = 0
    invalid_files: List[str] = []

    # 1. Copy base sprites (<input>/sprites/base or <input>/base or <input>/Battlers)
    for bdir in (input_dir / "sprites" / "base", input_dir / "base", input_dir / "Battlers"):
        if not bdir.is_dir():
            continue
        for png in sorted(bdir.glob("*.png")):
            if copy_or_normalize_png(png, out_base_dir / png.name.lower(), sprite_size, dry_run):
                base_copied += 1
            else:
                invalid_files.append(str(png.relative_to(input_dir)))

    # 2. Discover raw fusion sprite files across common IF2 & custom folders
    fusion_sources: List[Path] = []
    candidate_fusion_dirs = [
        input_dir / "sprites" / "fusions",
        input_dir / "fusions",
        input_dir / "CustomBattlers",
        input_dir / "custom_battlers",
    ]
    found_subdir = False
    for fdir in candidate_fusion_dirs:
        if fdir.is_dir():
            found_subdir = True
            fusion_sources.extend(sorted(fdir.rglob("*.png")))
    if not found_subdir:
        # Support flat folder containing fusion PNGs directly
        for png in sorted(input_dir.glob("*.png")):
            fusion_sources.append(png)

    # Group parsed sprites per (head, body, variant) to assign clean sequential filenames
    grouped: Dict[Tuple[str, str, str], List[Tuple[str, Path]]] = {}
    for src in fusion_sources:
        parsed = parse_fusion_sprite_filename(src.stem, dex_to_slug)
        if parsed is None:
            invalid_files.append(str(src.relative_to(input_dir)))
            continue
        head_tok, body_tok, slot, alt_key = parsed
        grouped.setdefault((head_tok, body_tok, slot), []).append((alt_key, src))

    pairs_manifest: Dict[str, Dict[str, List[str]]] = {}

    def _register_manifest_path(h_tok: str, b_tok: str, slot: str, res_path: str) -> None:
        slug_key = f"{h_tok}.{b_tok}"
        entry = pairs_manifest.setdefault(slug_key, {"badass": [], "reference": []})
        if res_path not in entry[slot]:
            entry[slot].append(res_path)

        # Also alias numeric <head_dex>.<body_dex> key when both species have Dex IDs
        h_dex = int(merged_species.get(h_tok, {}).get("dex_id", 0))
        b_dex = int(merged_species.get(b_tok, {}).get("dex_id", 0))
        if h_dex > 0 and b_dex > 0:
            dex_key = f"{h_dex}.{b_dex}"
            if dex_key != slug_key:
                d_entry = pairs_manifest.setdefault(dex_key, {"badass": [], "reference": []})
                if res_path not in d_entry[slot]:
                    d_entry[slot].append(res_path)

    for (head_tok, body_tok, slot), items in sorted(grouped.items()):
        items.sort(key=lambda tup: (tup[0], tup[1].name.lower()))
        for idx, (_alt_key, src) in enumerate(items):
            if slot == "reference":
                suffix = "_ref" if idx == 0 else f"_ref{idx + 1}"
            else:
                suffix = "_badass" if idx == 0 else f"_badass{idx + 1}"
            dest_name = f"{head_tok}.{body_tok}{suffix}.png"
            dest_path = out_fusion_dir / dest_name
            if not copy_or_normalize_png(src, dest_path, sprite_size, dry_run):
                invalid_files.append(str(src.relative_to(input_dir)))
                continue

            res_path = f"res://assets/ported_dex/sprites/fusions/{dest_name}"
            _register_manifest_path(head_tok, body_tok, slot, res_path)
            if slot == "reference":
                reference_count += 1
            else:
                badass_count += 1

    # Count bidirectional (Forward + Reversed) coverage across canonical slug pairs
    slug_pairs = [k for k in pairs_manifest.keys() if not all(part.isdigit() for part in k.split("."))]
    bidirectional_pairs = sum(
        1 for k in slug_pairs if ".".join(reversed(k.split("."))) in pairs_manifest
    )

    manifest_payload = {
        "schema_version": 1,
        "generated_by": "tools/port_infinite_fusion.py",
        "summary": {
            "total_indexed_keys": len(pairs_manifest),
            "custom_badass_sprites": badass_count,
            "custom_reference_sprites": reference_count,
            "bidirectional_pairs": bidirectional_pairs,
        },
        "pairs": dict(sorted(pairs_manifest.items())),
    }

    if not dry_run:
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps(manifest_payload, indent=2) + "\n", encoding="utf-8")

    return {
        "base_copied": base_copied,
        "badass_count": badass_count,
        "reference_count": reference_count,
        "indexed_keys": len(pairs_manifest),
        "bidirectional_pairs": bidirectional_pairs,
        "invalid_files": invalid_files,
        "manifest_path": manifest_path,
    }


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(
        description="Port Pokemon CSV/JSON species data and Infinite Fusion 2 sprites into Amber Epoch (Godot 4)."
    )
    parser.add_argument("--input", required=True, type=Path, help="Raw input folder containing CSV/JSON data & sprite packs.")
    parser.add_argument("--output", required=True, type=Path, help="Target Godot project root directory.")
    parser.add_argument("--mesozoic-json", type=Path, default=None, help="Optional original Mesozoic species JSON to merge.")
    parser.add_argument("--sprite-size", type=int, default=0, help="Optional target square pixel size (requires Pillow, uses NEAREST).")
    parser.add_argument("--dry-run", action="store_true", help="Validate and report without copying or writing files.")
    args = parser.parse_args(argv)

    input_dir: Path = args.input.resolve()
    output_project: Path = args.output.resolve()
    if not input_dir.is_dir():
        print(f"[ERROR] Input directory does not exist: {input_dir}", file=sys.stderr)
        return 2

    valid_moves = extract_valid_move_ids(output_project)
    merged_species, dex_to_slug, flagged_moves = build_unified_species_db(
        input_dir, output_project, args.mesozoic_json, valid_moves, args.dry_run
    )
    sprite_stats = organize_sprites_and_manifest(
        input_dir, output_project, merged_species, dex_to_slug, args.sprite_size or None, args.dry_run
    )

    print("============================================================")
    print(" AMBER EPOCH // INFINITE FUSION PORTING & MANIFEST REPORT")
    print("============================================================")
    print(f" Pillow Normalization            : {'ENABLED' if HAS_PILLOW else 'STDLIB FALLBACK (Pillow not installed)'}")
    print(f" Valid MoveDatabase Moves Found  : {len(valid_moves)}")
    print(f" Total Species                   : {len(merged_species)}")
    print(f" Base Sprites Copied             : {sprite_stats['base_copied']}")
    print(f" Forward/Reversed Custom Badass  : {sprite_stats['badass_count']}")
    print(f" Custom Reference Sprites        : {sprite_stats['reference_count']}")
    print(f" Indexed Manifest Keys           : {sprite_stats['indexed_keys']} (Bidirectional: {sprite_stats['bidirectional_pairs']})")
    print(f" Missing/Invalid Filenames       : {len(sprite_stats['invalid_files'])}")
    print(f" Flagged Invalid Move IDs        : {len(flagged_moves)}")
    if sprite_stats["invalid_files"]:
        print("\n[WARN] Missing/Invalid Filenames:")
        for inv in sprite_stats["invalid_files"][:25]:
            print(f"  - {inv}")
    if flagged_moves:
        print("\n[WARN] Move IDs missing from MoveDatabase:")
        for fm in flagged_moves[:25]:
            print(f"  - {fm}")
    print("============================================================")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
