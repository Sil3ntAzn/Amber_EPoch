#!/usr/bin/env python3
"""
Amber Epoch Importer for Infinite Fusion 2 (D:\\InfiniteFusion2)
and existing PokemonAmberEpoch (F:\\PokemonAmberEpoch).

Why index instead of copying everything?
Infinite Fusion 2 can have 150,000–300,000+ fusion PNGs (several GBs).
By default this script:
  1. Indexes ALL IF2 base & custom fusion sprites ({head}.{body}.png) into
     `data/if2_sprite_index.json` so Godot loads them instantaneously with zero lag.
  2. Optionally copies a curated subset (or all sprites if --copy-if2 is passed)
     into `assets/if2_sprites/`.
  3. Imports your custom sprites & battle scripts from `F:\\PokemonAmberEpoch` into
     `assets/imported_amber_epoch/` and `imported_legacy_battle/` for direct integration.

Usage on Windows (PowerShell / CMD):
  python tools/import_if2_and_amber_epoch.py ^
      --if2 "D:\\InfiniteFusion2" ^
      --amber "F:\\PokemonAmberEpoch"
"""

import argparse
import json
import re
import shutil
from pathlib import Path

FUSION_RE = re.compile(r"^(\d+)\.(\d+)([a-z]?)\.png$", re.IGNORECASE)
BASE_RE = re.compile(r"^(\d+)\.png$", re.IGNORECASE)


def scan_if2_sprites(if2_root: Path, copy_dest: Path | None = None) -> dict:
    index = {"if2_root": str(if2_root), "base": {}, "fusions": {}, "alts": {}}
    if not if2_root.exists():
        print(f"[WARN] Infinite Fusion 2 path not found: {if2_root}")
        return index

    search_dirs = [
        if2_root / "Graphics" / "CustomBattlers",
        if2_root / "Graphics" / "Battlers",
        if2_root / "Graphics" / "Pokemon" / "Front",
        if2_root / "Graphics",
    ]
    seen_dirs = [d for d in search_dirs if d.exists()]
    if not seen_dirs:
        seen_dirs = [if2_root]

    seen_files: set[str] = set()
    for root in seen_dirs:
        for png in root.rglob("*.png"):
            resolved = str(png.resolve())
            if resolved in seen_files:
                continue
            seen_files.add(resolved)
            name = png.name
            m_fuse = FUSION_RE.match(name)
            if m_fuse:
                head_id, body_id, alt = m_fuse.groups()
                key = f"{head_id}.{body_id}"
                if alt:
                    index["alts"].setdefault(key, []).append(resolved)
                elif key not in index["fusions"]:
                    index["fusions"][key] = resolved
                if copy_dest is not None:
                    out = copy_dest / "CustomBattlers" / name
                    out.parent.mkdir(parents=True, exist_ok=True)
                    if not out.exists():
                        shutil.copy2(png, out)
                continue

            m_base = BASE_RE.match(name)
            if m_base:
                dex_id = m_base.group(1)
                if dex_id not in index["base"]:
                    index["base"][dex_id] = resolved
                if copy_dest is not None:
                    out = copy_dest / "Front" / name
                    out.parent.mkdir(parents=True, exist_ok=True)
                    if not out.exists():
                        shutil.copy2(png, out)

    print(
        f"[IF2] Indexed {len(index['base'])} base sprites, "
        f"{len(index['fusions'])} fusion sprites, "
        f"{sum(len(v) for v in index['alts'].values())} alt variants."
    )
    return index


def import_amber_epoch(amber_root: Path, project_root: Path) -> dict:
    report = {"amber_root": str(amber_root), "sprites_copied": 0, "scripts_copied": 0}
    if not amber_root.exists():
        print(f"[WARN] PokemonAmberEpoch path not found: {amber_root}")
        return report

    sprite_out = project_root / "assets" / "imported_amber_epoch"
    script_out = project_root / "imported_legacy_battle"
    sprite_out.mkdir(parents=True, exist_ok=True)
    script_out.mkdir(parents=True, exist_ok=True)

    code_exts = {".rb", ".gd", ".cs", ".js", ".ts", ".py", ".json", ".pbs"}
    img_exts = {".png", ".gif", ".webp"}

    for f in amber_root.rglob("*"):
        if not f.is_file():
            continue
        rel = f.relative_to(amber_root)
        ext = f.suffix.lower()
        if ext in img_exts:
            dst = sprite_out / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(f, dst)
            report["sprites_copied"] += 1
        elif ext in code_exts and any(
            k in str(rel).lower() for k in ("battle", "combat", "move", "fusion", "pbs", "script", "plugin")
        ):
            dst = script_out / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(f, dst)
            report["scripts_copied"] += 1

    print(
        f"[AmberEpoch] Copied {report['sprites_copied']} custom sprites "
        f"and {report['scripts_copied']} battle/data scripts."
    )
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Import Infinite Fusion 2 & PokemonAmberEpoch assets into Godot 4.")
    parser.add_argument("--if2", type=Path, default=Path(r"D:\InfiniteFusion2"), help="Path to InfiniteFusion2 folder")
    parser.add_argument("--amber", type=Path, default=Path(r"F:\PokemonAmberEpoch"), help="Path to PokemonAmberEpoch folder")
    parser.add_argument("--copy-if2", action="store_true", help="Copy all IF2 PNGs into assets/if2_sprites/ (uses several GB)")
    args = parser.parse_args()

    project_root = Path(__file__).resolve().parent.parent
    copy_dest = (project_root / "assets" / "if2_sprites") if args.copy_if2 else None

    if2_index = scan_if2_sprites(args.if2, copy_dest)
    index_path = project_root / "data" / "if2_sprite_index.json"
    index_path.parent.mkdir(parents=True, exist_ok=True)
    index_path.write_text(json.dumps(if2_index, indent=2), encoding="utf-8")
    print(f"[OK] Wrote {index_path}")

    amber_report = import_amber_epoch(args.amber, project_root)
    report_path = project_root / "data" / "amber_import_report.json"
    report_path.write_text(json.dumps(amber_report, indent=2), encoding="utf-8")
    print(f"[OK] Wrote {report_path}")


if __name__ == "__main__":
    main()
