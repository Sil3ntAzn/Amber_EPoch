#!/usr/bin/env python3
"""
Authentic Pokémon Cries Importer & -6 dB Normalizer (tools/CryImporter.py)

Idempotent importer for all canon Pokémon species cries in res://assets/ported_dex/species_db.json:
  - Strictly preserves all original Amber Epoch Mesozoic species (.wav cries in res://assets/audio/cries/).
  - Imports canon Pokémon cries from local sources (existing res://assets/audio/cries/*.ogg/*.mp3,
    PokeAPI/cries latest/<dex_id>.ogg & legacy/<dex_id>.ogg, or Pokémon Showdown <species>.ogg)
    with optional --fetch-missing support from PokeAPI/cries GitHub raw URLs.
  - Peak-normalizes every canon Pokémon cry to -6.0 dB (44.1 kHz mono Vorbis .ogg via ffmpeg)
    and saves cleanly into res://assets/audio/cries/pokemon/<species_id>.ogg.
  - Records res://assets/audio/cries/pokemon/_cry_manifest.json with dex_id -> species_id mapping
    so subsequent runs are O(1) idempotent.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path
from typing import Dict, List, Optional, Set, Tuple

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SPECIES_DB_PATH = PROJECT_ROOT / "assets" / "ported_dex" / "species_db.json"
CUTOUTS_DIR = PROJECT_ROOT / "assets" / "sprites" / "cutouts"
CRIES_ROOT_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
POKEMON_CRIES_DIR = CRIES_ROOT_DIR / "pokemon"
MANIFEST_PATH = POKEMON_CRIES_DIR / "_cry_manifest.json"

TARGET_PEAK_DB = -6.0
POKEAPI_LATEST_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/{dex_id}.ogg"
POKEAPI_LEGACY_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/legacy/{dex_id}.ogg"
MAX_VOL_RE = re.compile(r"max_volume:\s*([-\d.]+)\s*dB")


def get_protected_mesozoic_ids() -> Set[str]:
    """Return all original Amber Epoch Mesozoic species IDs whose custom .wav cries must never be touched."""
    protected: Set[str] = set()
    if CUTOUTS_DIR.exists():
        for p in CUTOUTS_DIR.glob("*.png"):
            protected.add(p.stem.strip().lower())
    # Always protect any existing .wav in top-level cries/
    if CRIES_ROOT_DIR.exists():
        for p in CRIES_ROOT_DIR.glob("*.wav"):
            protected.add(p.stem.strip().lower())
    return protected


def load_canon_species() -> List[Dict[str, object]]:
    if not SPECIES_DB_PATH.exists():
        return []
    data = json.loads(SPECIES_DB_PATH.read_text(encoding="utf-8"))
    out: List[Dict[str, object]] = []
    seen: Set[str] = set()
    for row in data:
        sid = str(row.get("species_id", "")).strip().lower()
        did = int(row.get("national_dex_id", row.get("dex_id", 0)) or 0)
        if sid and sid not in seen:
            seen.add(sid)
            out.append({"species_id": sid, "dex_id": did})
    return out


def find_local_cry_source(
    species_id: str,
    dex_id: int,
    extra_sources: List[Path],
) -> Optional[Path]:
    """Find a local cry matching species_id or dex_id across Showdown/PokeAPI/existing layouts."""
    clean_showdown = re.sub(r"[^a-z0-9]", "", species_id)
    candidates: List[Path] = []

    for ext in (".ogg", ".mp3", ".wav"):
        candidates.append(CRIES_ROOT_DIR / f"{species_id}{ext}")
    if dex_id > 0:
        candidates.append(CRIES_ROOT_DIR / f"{dex_id}.ogg")
    candidates.append(POKEMON_CRIES_DIR / f"{species_id}.ogg")

    for src in extra_sources:
        if dex_id > 0:
            candidates.append(src / "latest" / f"{dex_id}.ogg")
            candidates.append(src / "legacy" / f"{dex_id}.ogg")
            candidates.append(src / f"{dex_id}.ogg")
        candidates.append(src / f"{species_id}.ogg")
        candidates.append(src / f"{clean_showdown}.ogg")
        candidates.append(src / f"{species_id}.mp3")

    for cand in candidates:
        if cand.is_file() and cand.stat().st_size > 128:
            return cand
    return None


def download_pokeapi_cry(dex_id: int, dst_tmp: Path) -> Optional[Path]:
    if dex_id <= 0:
        return None
    for tmpl in (POKEAPI_LATEST_URL, POKEAPI_LEGACY_URL):
        url = tmpl.format(dex_id=dex_id)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AmberEpochCryImporter/1.0"})
            with urllib.request.urlopen(req, timeout=15) as resp:
                data = resp.read()
                if len(data) > 256:
                    dst_tmp.write_bytes(data)
                    return dst_tmp
        except Exception:
            continue
    return None


def detect_max_volume_db(audio_path: Path, ffmpeg_bin: str) -> Optional[float]:
    proc = subprocess.run(
        [ffmpeg_bin, "-hide_banner", "-nostats", "-i", str(audio_path), "-af", "volumedetect", "-f", "null", os.devnull],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=False,
    )
    m = MAX_VOL_RE.search(proc.stderr or "")
    if not m:
        return None
    try:
        return float(m.group(1))
    except ValueError:
        return None


def normalize_to_ogg_minus6db(src_path: Path, dst_ogg: Path, ffmpeg_bin: str) -> Tuple[bool, float]:
    """Two-pass ffmpeg peak normalization to -6.0 dB mono 44.1 kHz Vorbis .ogg."""
    peak_db = detect_max_volume_db(src_path, ffmpeg_bin)
    if peak_db is None or peak_db < -60.0:
        gain_db = 0.0
    else:
        gain_db = TARGET_PEAK_DB - peak_db

    tmp_out = dst_ogg.with_suffix(".tmp.ogg")
    af = f"volume={gain_db:.2f}dB,alimiter=level=disabled:limit=0.5012:attack=2:release=25"
    cmd = [
        ffmpeg_bin,
        "-y",
        "-hide_banner",
        "-loglevel",
        "error",
        "-i",
        str(src_path),
        "-ac",
        "1",
        "-ar",
        "44100",
        "-af",
        af,
        "-c:a",
        "libvorbis",
        "-q:a",
        "4",
        str(tmp_out),
    ]
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, check=False)
    if proc.returncode != 0 or not tmp_out.is_file() or tmp_out.stat().st_size < 256:
        if tmp_out.exists():
            tmp_out.unlink(missing_ok=True)
        return False, 0.0

    tmp_out.replace(dst_ogg)
    return True, round(peak_db if peak_db is not None else 0.0, 2)


def process_one_species(
    row: Dict[str, object],
    protected: Set[str],
    extra_sources: List[Path],
    existing_entries: Dict[str, dict],
    ffmpeg_bin: str,
    force: bool,
    fetch_missing: bool,
    cleanup_root_dupes: bool,
) -> Tuple[str, str, Optional[dict]]:
    sid = str(row["species_id"])
    did = int(row["dex_id"])
    if sid in protected:
        return sid, "protected_mesozoic", None

    dst_ogg = POKEMON_CRIES_DIR / f"{sid}.ogg"
    prev = existing_entries.get(sid)
    if (
        not force
        and dst_ogg.is_file()
        and dst_ogg.stat().st_size > 256
        and isinstance(prev, dict)
        and abs(float(prev.get("target_peak_db", 0.0)) - TARGET_PEAK_DB) < 0.05
    ):
        if cleanup_root_dupes:
            _remove_root_pokemon_dupe(sid)
        return sid, "skipped", prev

    src = find_local_cry_source(sid, did, extra_sources)
    downloaded_tmp: Optional[Path] = None
    if src is None and fetch_missing and did > 0:
        downloaded_tmp = POKEMON_CRIES_DIR / f".dl_{sid}.ogg"
        src = download_pokeapi_cry(did, downloaded_tmp)
    if src is None:
        return sid, "missing", None

    ok, orig_peak = normalize_to_ogg_minus6db(src, dst_ogg, ffmpeg_bin)
    if downloaded_tmp is not None and downloaded_tmp.exists():
        downloaded_tmp.unlink(missing_ok=True)
    if not ok:
        return sid, "failed", None

    if cleanup_root_dupes and src.parent == CRIES_ROOT_DIR and src.suffix.lower() in (".ogg", ".mp3"):
        _remove_root_pokemon_dupe(sid)

    entry = {
        "species_id": sid,
        "dex_id": did,
        "res_path": f"res://assets/audio/cries/pokemon/{sid}.ogg",
        "orig_peak_db": orig_peak,
        "target_peak_db": TARGET_PEAK_DB,
        "source": src.name,
    }
    return sid, "imported", entry


def _remove_root_pokemon_dupe(sid: str) -> None:
    """Remove superseded un-normalized canon .ogg/.mp3 duplicates from root cries/ (never .wav!)."""
    for ext in (".ogg", ".mp3"):
        p = CRIES_ROOT_DIR / f"{sid}{ext}"
        if p.is_file():
            p.unlink(missing_ok=True)
        imp = CRIES_ROOT_DIR / f"{sid}{ext}.import"
        if imp.is_file():
            imp.unlink(missing_ok=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="Authentic Pokémon Cry Importer & -6 dB Normalizer")
    parser.add_argument("--source", type=str, default=None, help="Optional local PokeAPI/Showdown cries directory")
    parser.add_argument("--force", action="store_true", help="Re-normalize already imported .ogg cries")
    parser.add_argument("--fetch-missing", action="store_true", help="Download missing cries from PokeAPI/cries GitHub")
    parser.add_argument("--keep-root-dupes", action="store_true", help="Keep un-normalized .ogg/.mp3 copies in root cries/")
    parser.add_argument("--workers", type=int, default=10, help="Parallel ffmpeg worker count")
    parser.add_argument("--audit", action="store_true", help="Audit cry coverage without modifying files")
    args = parser.parse_args()

    protected = get_protected_mesozoic_ids()
    species = load_canon_species()
    extra_sources: List[Path] = []
    if args.source:
        sp = Path(args.source)
        if sp.exists():
            extra_sources.append(sp)

    if args.audit:
        pok_count = len(list(POKEMON_CRIES_DIR.glob("*.ogg"))) if POKEMON_CRIES_DIR.exists() else 0
        root_wav = len(list(CRIES_ROOT_DIR.glob("*.wav"))) if CRIES_ROOT_DIR.exists() else 0
        root_ogg = len(list(CRIES_ROOT_DIR.glob("*.ogg"))) if CRIES_ROOT_DIR.exists() else 0
        root_mp3 = len(list(CRIES_ROOT_DIR.glob("*.mp3"))) if CRIES_ROOT_DIR.exists() else 0
        print(
            f"[CryImporter] Audit: canon_species={len(species)} protected_mesozoic={len(protected)} | "
            f"cries/ wav={root_wav} ogg={root_ogg} mp3={root_mp3} | cries/pokemon/ ogg={pok_count}"
        )
        return 0

    ffmpeg_bin = shutil.which("ffmpeg")
    if not ffmpeg_bin:
        print("[CryImporter] ERROR: ffmpeg not found on PATH.", file=sys.stderr)
        return 1

    POKEMON_CRIES_DIR.mkdir(parents=True, exist_ok=True)
    existing_entries: Dict[str, dict] = {}
    if MANIFEST_PATH.exists():
        try:
            raw_m = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
            if isinstance(raw_m.get("entries"), dict):
                existing_entries = dict(raw_m["entries"])
        except Exception:
            existing_entries = {}

    imported = 0
    skipped = 0
    missing: List[str] = []
    failed: List[str] = []
    protected_cnt = 0
    new_entries: Dict[str, dict] = {}
    dex_to_species: Dict[str, str] = {}

    cleanup_root_dupes = not args.keep_root_dupes

    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        futs = [
            pool.submit(
                process_one_species,
                row,
                protected,
                extra_sources,
                existing_entries,
                ffmpeg_bin,
                args.force,
                args.fetch_missing,
                cleanup_root_dupes,
            )
            for row in species
        ]
        for fut in concurrent.futures.as_completed(futs):
            sid, status, entry = fut.result()
            if status == "imported" and entry is not None:
                imported += 1
                new_entries[sid] = entry
            elif status == "skipped" and entry is not None:
                skipped += 1
                new_entries[sid] = entry
            elif status == "protected_mesozoic":
                protected_cnt += 1
            elif status == "missing":
                missing.append(sid)
            else:
                failed.append(sid)

    # Also clean up any stray non-Mesozoic root .ogg/.mp3 files if already present in pokemon/
    if cleanup_root_dupes:
        for ext in ("*.ogg", "*.mp3"):
            for p in CRIES_ROOT_DIR.glob(ext):
                stem = p.stem.strip().lower()
                if stem not in protected and (POKEMON_CRIES_DIR / f"{stem}.ogg").is_file():
                    _remove_root_pokemon_dupe(stem)

    for sid in sorted(new_entries.keys()):
        did = int(new_entries[sid].get("dex_id", 0) or 0)
        if did > 0 and str(did) not in dex_to_species:
            dex_to_species[str(did)] = sid

    manifest_out = {
        "schema_version": 1,
        "generator": "tools/CryImporter.py",
        "target_peak_db": TARGET_PEAK_DB,
        "bus": "SFX_CRY",
        "count": len(new_entries),
        "protected_mesozoic_count": len(protected),
        "dex_to_species": dex_to_species,
        "entries": dict(sorted(new_entries.items())),
    }
    MANIFEST_PATH.write_text(json.dumps(manifest_out, indent=2) + "\n", encoding="utf-8")

    print(
        f"[CryImporter] Done: imported={imported} skipped={skipped} missing={len(missing)} "
        f"failed={len(failed)} protected_mesozoic={protected_cnt} total_pokemon_ogg={len(new_entries)}"
    )
    if missing:
        print(f"  Missing species: {missing[:20]}")
    if failed:
        print(f"  Failed species: {failed[:20]}")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
