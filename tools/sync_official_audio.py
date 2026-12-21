#!/usr/bin/env python3
"""
Amber Epoch — Official BGM & Species Cry Sync Tool
Downloads official Showdown BGM tracks and missing PokéAPI/Showdown cries into:
  - assets/audio/bgm/
  - assets/audio/cries/
Never overwrites existing custom Amber Epoch cries or non-empty audio files.
"""

import argparse
import json
import urllib.request
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = PROJECT_ROOT / "data"
CRIES_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
POKEMON_CRIES_DIR = CRIES_DIR / "pokemon"
BGM_DIR = PROJECT_ROOT / "assets" / "audio" / "bgm"
JINGLES_DIR = PROJECT_ROOT / "assets" / "audio" / "jingles"
CRIES_DIR.mkdir(parents=True, exist_ok=True)
BGM_DIR.mkdir(parents=True, exist_ok=True)
JINGLES_DIR.mkdir(parents=True, exist_ok=True)

SHOWDOWN_CRY_BASE = "https://play.pokemonshowdown.com/audio/cries/"
POKEAPI_CRY_BASE = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/"
SHOWDOWN_BGM_BASE = "https://play.pokemonshowdown.com/audio/"

# Official battle tracks available directly on Showdown's audio mirror
BGM_MAP = {
    "legendary_battle_default.ogg": "bw2-kanto-gym-leader.ogg",
    "legendary_domain_default.ogg": "bw-trainer.ogg",
    "rival_battle.ogg":             "bw2-rival.ogg",
    "johto_legend_battle.ogg":      "hgss-kanto-trainer.ogg",
}

# Custom Amber Epoch species that must never be overwritten
PROTECTED_ORIGINALS = {
    "kindlony", "finnyx", "cycylo",
    "ignition_fossil", "conduit_fossil", "extinction_fossil",
    "pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur", "fulguiraptor",
    "mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
    "ambrix", "chicxulux", "accordia", "ambree", "chonk_2_0",
}


def is_valid_audio_bytes(data: bytes, ext: str) -> bool:
    if not data or len(data) < 64:
        return False
    # Guard against HTML 404/error pages served with HTTP 200
    head = data[:32].lstrip()
    if head.startswith(b"<") or head.startswith(b"<!DOCTYPE") or head.startswith(b"<html"):
        return False
    if ext == ".ogg" and not data.startswith(b"OggS"):
        return False
    return True


def download(url: str, dest: Path, force: bool = False) -> bool:
    if not force and dest.exists() and dest.stat().st_size > 0:
        return True
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "AmberEpochAssetSync/1.0"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = resp.read()
        if not is_valid_audio_bytes(data, dest.suffix.lower()):
            return False
        dest.write_bytes(data)
        return True
    except Exception:
        return False


def has_existing_cry(sid: str) -> bool:
    for d in (CRIES_DIR, POKEMON_CRIES_DIR):
        for ext in (".ogg", ".mp3", ".wav"):
            p = d / f"{sid}{ext}"
            if p.exists() and p.stat().st_size > 0:
                return True
    return False


def main():
    parser = argparse.ArgumentParser(description="Sync official Showdown BGM & Pokémon cries.")
    parser.add_argument("--force", action="store_true", help="Re-download existing files.")
    args = parser.parse_args()

    # 1. Auto-fetch Official BGM tracks
    print("Fetching official BGM tracks...")
    bgm_ok = 0
    for local_name, remote_name in BGM_MAP.items():
        ok = download(SHOWDOWN_BGM_BASE + remote_name, BGM_DIR / local_name, force=args.force)
        if ok:
            bgm_ok += 1
        print(f"  {'OK' if ok else 'SKIP'} -> {local_name}")

    # 2. Gather all species from legendary_canon_domains.json, imported_official_species.json & data/pokemon/*.json
    species: dict[str, int | None] = {}
    domains_path = DATA_DIR / "legendary_canon_domains.json"
    if domains_path.exists():
        for sid in json.loads(domains_path.read_text(encoding="utf-8")).keys():
            species[sid.lower()] = None

    imp_path = DATA_DIR / "imported_official_species.json"
    if imp_path.exists():
        imp_data = json.loads(imp_path.read_text(encoding="utf-8"))
        for sid, d in (imp_data.get("species", {}) if isinstance(imp_data, dict) else {}).items():
            if isinstance(d, dict):
                low = sid.lower()
                dx = d.get("dex_id") or d.get("national_dex_id") or d.get("id")
                if low in species or dx:
                    species[low] = int(dx) if dx else species.get(low)

    poke_dir = DATA_DIR / "pokemon"
    if poke_dir.exists():
        for p in poke_dir.glob("*.json"):
            d = json.loads(p.read_text(encoding="utf-8"))
            sid = str(d.get("species_id") or p.stem).lower()
            dx = d.get("national_dex_id") or d.get("id")
            species[sid] = int(dx) if dx else species.get(sid)

    # 3. Auto-fetch Official Cries (Showdown .ogg -> Showdown .mp3 -> PokeAPI ID .ogg)
    print(f"Checking/fetching cries for {len(species)} species...")
    ready = 0
    downloaded_new = 0
    for sid, dex_id in sorted(species.items()):
        if not args.force and has_existing_cry(sid):
            ready += 1
            continue
        if sid in PROTECTED_ORIGINALS:
            continue
        clean = sid.replace("_", "").replace("-", "")
        if download(f"{SHOWDOWN_CRY_BASE}{clean}.ogg", CRIES_DIR / f"{sid}.ogg", force=args.force):
            ready += 1
            downloaded_new += 1
        elif download(f"{SHOWDOWN_CRY_BASE}{clean}.mp3", CRIES_DIR / f"{sid}.mp3", force=args.force):
            ready += 1
            downloaded_new += 1
        elif dex_id and download(f"{POKEAPI_CRY_BASE}{dex_id}.ogg", CRIES_DIR / f"{sid}.ogg", force=args.force):
            ready += 1
            downloaded_new += 1

    print(f"Done! BGM: {bgm_ok}/{len(BGM_MAP)} | Cries ready: {ready}/{len(species)} (+{downloaded_new} newly fetched) in {CRIES_DIR}")

    # 4. Verify ported Pokémon Victory Themes in assets/audio/jingles/ (with local PIF victory fallback)
    victory_checks = [
        ("victory_wild.ogg",    BGM_DIR / "pif_wild_victory.mp3"),
        ("victory_trainer.ogg", BGM_DIR / "pif_trainer_victory.mp3"),
        ("victory_boss.ogg",    BGM_DIR / "pif_trainer_victory.mp3"),
    ]
    v_ready = 0
    for v_name, fallback_src in victory_checks:
        dest = JINGLES_DIR / v_name
        if dest.exists() and dest.stat().st_size > 10000:
            v_ready += 1
        elif fallback_src.exists() and fallback_src.stat().st_size > 10000:
            (JINGLES_DIR / f"{dest.stem}{fallback_src.suffix}").write_bytes(fallback_src.read_bytes())
            v_ready += 1
            print(f"  SYNCED fallback Pokémon victory track -> {dest.stem}{fallback_src.suffix}")
    print(f"Victory themes ready: {v_ready}/{len(victory_checks)} in {JINGLES_DIR}")


if __name__ == "__main__":
    main()
