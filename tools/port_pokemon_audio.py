#!/usr/bin/env python3
"""
Amber Epoch — Autonomous Pokémon Audio Importer (tools/port_pokemon_audio.py).

Ports real Gen 1-9 Pokémon cries (.ogg) from PokeAPI/cries into
res://assets/audio/cries/<species_id>.ogg using accurate National Pokédex ID
resolution (handling Infinite Fusion custom Dex IDs >= 252 cleanly), and
auto-discovers any local Pokémon/Infinite Fusion BGM, SFX, or Jingle packs on disk.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import sys
import urllib.request
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
PORTED_SPECIES_DB = PROJECT_ROOT / "assets" / "ported_dex" / "species_db.json"
AUDIO_ROOT = PROJECT_ROOT / "assets" / "audio"
BGM_DIR = AUDIO_ROOT / "bgm"
SFX_DIR = AUDIO_ROOT / "sfx"
JINGLES_DIR = AUDIO_ROOT / "jingles"
CRIES_DIR = AUDIO_ROOT / "cries"

AUDIO_EXTS = {".ogg", ".wav", ".mp3"}

# Explicit normalization overrides for species_id -> PokeAPI pokemon-species slug
SLUG_OVERRIDES: dict[str, str] = {
    "nidoran_f": "nidoran-f",
    "nidoranf": "nidoran-f",
    "nidoran_m": "nidoran-m",
    "nidoranm": "nidoran-m",
    "farfetchd": "farfetchd",
    "farfetch_d": "farfetchd",
    "mr_mime": "mr-mime",
    "mrmime": "mr-mime",
    "ho_oh": "ho-oh",
    "hooh": "ho-oh",
    "mime_jr": "mime-jr",
    "mimejr": "mime-jr",
    "porygon_z": "porygon-z",
    "porygonz": "porygon-z",
    "flabebe": "flabebe",
    "type_null": "type-null",
    "jangmo_o": "jangmo-o",
    "hakamo_o": "hakamo-o",
    "kommo_o": "kommo-o",
    "tapu_koko": "tapu-koko",
    "tapu_lele": "tapu-lele",
    "tapu_bulu": "tapu-bulu",
    "tapu_fini": "tapu-fini",
    "mr_rime": "mr-rime",
    "sirfetchd": "sirfetchd",
    "great_tusk": "great-tusk",
    "scream_tail": "scream-tail",
    "brute_bonnet": "brute-bonnet",
    "flutter_mane": "flutter-mane",
    "slither_wing": "slither-wing",
    "sandy_shocks": "sandy-shocks",
    "iron_treads": "iron-treads",
    "iron_bundle": "iron-bundle",
    "iron_hands": "iron-hands",
    "iron_jugulis": "iron-jugulis",
    "iron_moth": "iron-moth",
    "iron_thorns": "iron-thorns",
    "iron_valiant": "iron-valiant",
    "roaring_moon": "roaring-moon",
    "wo_chien": "wo-chien",
    "chien_pao": "chien-pao",
    "ting_lu": "ting-lu",
    "chi_yu": "chi-yu",
    "walking_wake": "walking-wake",
    "iron_leaves": "iron-leaves",
    "gouging_fire": "gouging-fire",
    "raging_bolt": "raging-bolt",
    "iron_boulder": "iron-boulder",
    "iron_crown": "iron-crown",
    # Infinite Fusion form-suffixed species -> exact PokeAPI form slugs
    "oricorio_1": "oricorio-baile",
    "oricorio_2": "oricorio-pom-pom",
    "oricorio_3": "oricorio-pau",
    "oricorio_4": "oricorio-sensu",
    "lycanroc_d": "lycanroc-midday",
    "lycanroc_n": "lycanroc-midnight",
    "meloetta_a": "meloetta-aria",
    "meloetta_p": "meloetta-pirouette",
    "u_necrozma": "necrozma-ultra",
    "minior_m": "minior-red-meteor",
    "minior_c": "minior-red",
}

EXPECTED_SFX_PATTERNS: dict[str, list[str]] = {
    "ui_confirm": ["gui sel decision", "confirm", "ui_confirm", "decision", "select_ok"],
    "ui_cancel": ["gui sel cancel", "cancel", "ui_cancel", "buzzer"],
    "ui_cursor": ["gui sel cursor", "cursor", "ui_cursor", "choose"],
    "hit_normal": ["hit normal", "normal damage", "hit_normal"],
    "hit_super_effective": ["hit super", "super damage", "super_effective", "hit_super_effective"],
    "hit_not_very_effective": ["hit weak", "not very", "not_very_effective", "hit_not_very_effective"],
    "orb_throw": ["battle throw", "ball throw", "orb_throw"],
    "orb_bounce": ["battle ball drop", "ball drop", "orb_bounce"],
    "orb_shake": ["battle ball shake", "ball shake", "orb_shake"],
    "orb_click": ["battle ball hit", "catch click", "orb_click"],
    "heal": ["pkmn heal", "heal", "recover"],
    "stat_up": ["stat raise", "stat up", "stat_up"],
    "stat_down": ["stat fall", "stat down", "stat_down"],
    "faint_drop": ["faint", "faint_drop"],
    "door_slide": ["door enter", "door exit", "door_slide", "warp"],
    "wall_bump": ["bump", "wall_bump"],
    "exclamation_alert": ["exclaim", "exclamation", "alert"],
    "pc_boot": ["pc access", "pc open", "pc_boot"],
    "low_hp_beep": ["low hp", "low_hp_beep"],
}

EXPECTED_JINGLE_PATTERNS: dict[str, list[str]] = {
    "catch_success": ["battle capture", "catch success", "catch_success", "caught"],
    "level_up": ["pkmn level up", "level up", "level_up"],
    "evolution_complete": ["evolution", "evolution_complete", "evolved"],
    "item_get": ["item get", "item_get", "key item"],
    "badge_get": ["badge get", "badge_get", "gym badge"],
    "heal_jingle": ["pkmn healing", "heal_party", "heal_jingle", "pokecenter heal"],
    "victory_wild": ["battle victory wild", "victory_wild", "wild victory"],
    "victory_trainer": ["battle victory trainer", "victory_trainer", "trainer victory"],
    "victory_boss": ["battle victory leader", "victory_boss", "gym victory", "champion victory"],
}

EXPECTED_BGM_PATTERNS: dict[str, list[str]] = {
    "title_theme": ["title", "bgm_title", "opening"],
    "basalt_haven": ["town", "bgm_town", "pallet", "nuvema", "aspertia"],
    "sparkcrag_city": ["city", "castelia", "nimbasa", "virbank"],
    "caldera_flats": ["route", "bgm_route", "desert", "volcano"],
    "bgm_amber_arcade": ["game corner", "arcade", "casino", "bgm_amber_arcade"],
    "battle_wild": ["battle wild", "wild battle", "bgm_wild_battle"],
    "battle_trainer": ["battle trainer", "trainer battle", "bgm_trainer_battle"],
    "battle_apex_warden": ["battle gym", "gym leader", "bgm_trial_boss", "battle_apex_warden"],
    "battle_legendary": ["battle legendary", "legendary", "bgm_legendary"],
    "epoch_citadel": ["victory road", "elite four", "citadel", "bgm_citadel"],
    "battle_champion": ["battle champion", "champion", "bgm_champion"],
}


def normalize_key(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def fetch_pokeapi_species_map() -> dict[str, int]:
    """Build slug -> National Dex ID map from PokéAPI (single lightweight JSON call)."""
    mapping: dict[str, int] = {}
    urls = [
        "https://pokeapi.co/api/v2/pokemon-species?limit=1500",
        "https://pokeapi.co/api/v2/pokemon?limit=1500",
    ]
    for url in urls:
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AmberEpochAudioPorter/1.0"})
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            for row in data.get("results", []):
                name = str(row.get("name", "")).strip().lower()
                item_url = str(row.get("url", "")).rstrip("/")
                m = re.search(r"/(\d+)$", item_url)
                if not name or not m:
                    continue
                dex_num = int(m.group(1))
                if name not in mapping:
                    mapping[name] = dex_num
                compact = normalize_key(name)
                if compact not in mapping:
                    mapping[compact] = dex_num
        except Exception as exc:
            print(f"[WARN] PokéAPI fetch failed for {url}: {exc}")
    return mapping


def resolve_national_dex_id(species_id: str, if_dex_id: int, pokeapi_map: dict[str, int]) -> int:
    sp = species_id.strip().lower()
    if sp in SLUG_OVERRIDES and SLUG_OVERRIDES[sp] in pokeapi_map:
        return pokeapi_map[SLUG_OVERRIDES[sp]]
    hyphenated = sp.replace("_", "-")
    if hyphenated in pokeapi_map:
        return pokeapi_map[hyphenated]
    compact = normalize_key(sp)
    if compact in pokeapi_map:
        return pokeapi_map[compact]
    # Try prefix match for form-suffixed entries like deoxys-normal, giratina-altered, aegislash-shield
    for k, v in pokeapi_map.items():
        if k.startswith(hyphenated + "-") and v <= 1025:
            return v
    # Gen 1-2 (1..251) match National Dex 1:1 in Infinite Fusion
    if 1 <= if_dex_id <= 251:
        return if_dex_id
    return 0


def port_cries(cries_repo_dir: Path) -> tuple[int, list[str], int]:
    CRIES_DIR.mkdir(parents=True, exist_ok=True)
    latest_dir = cries_repo_dir / "cries" / "pokemon" / "latest"
    legacy_dir = cries_repo_dir / "cries" / "pokemon" / "legacy"
    if not latest_dir.exists():
        raise FileNotFoundError(f"PokeAPI cries latest/ folder not found at {latest_dir}")

    species_list = json.loads(PORTED_SPECIES_DB.read_text(encoding="utf-8"))
    pokeapi_map = fetch_pokeapi_species_map()
    print(f"[INFO] Loaded {len(species_list)} ported species and {len(pokeapi_map)} PokéAPI slug keys.")

    ported_count = 0
    total_bytes = 0
    unmapped: list[str] = []

    for entry in species_list:
        sp_id = str(entry.get("species_id", "")).strip().lower()
        if_dex = int(entry.get("dex_id", 0))
        if not sp_id:
            continue
        nat_id = resolve_national_dex_id(sp_id, if_dex, pokeapi_map)
        src: Path | None = None
        if nat_id > 0:
            cand_latest = latest_dir / f"{nat_id}.ogg"
            cand_legacy = legacy_dir / f"{nat_id}.ogg"
            if cand_latest.is_file():
                src = cand_latest
            elif cand_legacy.is_file():
                src = cand_legacy
        if src is None:
            unmapped.append(f"{sp_id} (if_dex={if_dex}, nat_id={nat_id})")
            continue
        # Detect real container by magic bytes (PokeAPI/cries has a couple MP3 files misnamed .ogg)
        head = src.read_bytes()[:12]
        if head.startswith(b"OggS"):
            real_ext = ".ogg"
        elif head.startswith(b"RIFF"):
            real_ext = ".wav"
        elif head.startswith(b"ID3") or (len(head) >= 2 and head[0] == 0xFF and (head[1] & 0xE0) == 0xE0):
            real_ext = ".mp3"
        else:
            real_ext = src.suffix.lower()
        dst = CRIES_DIR / f"{sp_id}{real_ext}"
        shutil.copy2(src, dst)
        ported_count += 1
        total_bytes += dst.stat().st_size

    return ported_count, unmapped, total_bytes


def scan_and_port_local_audio(search_roots: list[Path]) -> dict[str, list[str]]:
    BGM_DIR.mkdir(parents=True, exist_ok=True)
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    JINGLES_DIR.mkdir(parents=True, exist_ok=True)

    discovered_files: list[Path] = []
    skip_dir_names = {".godot", ".git", "ported_dex", "_tmp_cries", "node_modules"}

    for root in search_roots:
        if not root.exists():
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in skip_dir_names]
            # Avoid scanning our own destination assets/audio directory
            dp = Path(dirpath)
            if AUDIO_ROOT in dp.parents or dp == AUDIO_ROOT:
                continue
            for fn in filenames:
                p = dp / fn
                if p.suffix.lower() in AUDIO_EXTS:
                    discovered_files.append(p)

    print(f"[INFO] Local audio scan found {len(discovered_files)} candidate audio file(s) outside project.")
    imported: dict[str, list[str]] = {"sfx": [], "jingles": [], "bgm": []}
    if not discovered_files:
        return imported

    def match_and_copy(category: str, dest_dir: Path, patterns: dict[str, list[str]]) -> None:
        for slot_id, kws in patterns.items():
            # Skip if already present in dest_dir
            if any((dest_dir / f"{slot_id}{ext}").is_file() for ext in AUDIO_EXTS):
                continue
            best: Path | None = None
            for cand in discovered_files:
                stem_norm = re.sub(r"[^a-z0-9]+", " ", cand.stem.lower()).strip()
                parent_lower = cand.parent.name.lower()
                if category == "bgm" and parent_lower in {"se", "sfx", "me", "cries"}:
                    continue
                if category == "sfx" and parent_lower in {"bgm", "cries"}:
                    continue
                if any(kw in stem_norm for kw in kws):
                    best = cand
                    break
            if best is not None:
                dst = dest_dir / f"{slot_id}{best.suffix.lower()}"
                shutil.copy2(best, dst)
                imported[category].append(f"{slot_id}{best.suffix.lower()}")

    match_and_copy("sfx", SFX_DIR, EXPECTED_SFX_PATTERNS)
    match_and_copy("jingles", JINGLES_DIR, EXPECTED_JINGLE_PATTERNS)
    match_and_copy("bgm", BGM_DIR, EXPECTED_BGM_PATTERNS)
    return imported


def list_missing_slots(dest_dir: Path, slot_names: list[str]) -> list[str]:
    missing: list[str] = []
    for s in slot_names:
        if not any((dest_dir / f"{s}{ext}").is_file() for ext in AUDIO_EXTS):
            missing.append(s)
    return missing


def main() -> int:
    parser = argparse.ArgumentParser(description="Port Gen 1-9 Pokémon cries and local SFX/Jingles/BGM into Amber Epoch.")
    parser.add_argument("--cries-repo", type=Path, default=Path(r"D:\Amber Epoch\_tmp_cries"))
    parser.add_argument("--keep-tmp", action="store_true", help="Do not delete temporary cries clone after import.")
    args = parser.parse_args()

    for d in (BGM_DIR, SFX_DIR, JINGLES_DIR, CRIES_DIR):
        d.mkdir(parents=True, exist_ok=True)

    ported_cries, unmapped_cries, cry_bytes = port_cries(args.cries_repo)
    print(f"[CRIES] Ported {ported_cries} real Pokémon .ogg cries ({cry_bytes / (1024 * 1024):.2f} MB) into {CRIES_DIR}")
    if unmapped_cries:
        print(f"[WARN] Unmapped cries ({len(unmapped_cries)}): {', '.join(unmapped_cries[:15])}")
    else:
        print("[CRIES] 100% of ported species matched with real .ogg cries (0 unmapped)!")

    downloads_dir = Path.home() / "Downloads"
    search_roots = [
        Path(r"D:\AudioPacks"),
        Path(r"D:\SpritePacks"),
        Path(r"D:\Amber Epoch"),
        downloads_dir,
    ]
    imported_local = scan_and_port_local_audio(search_roots)
    print(f"[LOCAL] Ported SFX={len(imported_local['sfx'])} | Jingles={len(imported_local['jingles'])} | BGM={len(imported_local['bgm'])}")

    if not args.keep_tmp and args.cries_repo.exists() and "_tmp_cries" in args.cries_repo.name:
        def _rm_readonly(func, path, _exc_info):
            os.chmod(path, 0o777)
            func(path)
        shutil.rmtree(args.cries_repo, onerror=_rm_readonly)
        print(f"[CLEANUP] Removed temporary clone folder: {args.cries_repo}")

    missing_bgm = list_missing_slots(BGM_DIR, list(EXPECTED_BGM_PATTERNS.keys()))
    missing_sfx = list_missing_slots(SFX_DIR, list(EXPECTED_SFX_PATTERNS.keys()))
    missing_jingles = list_missing_slots(JINGLES_DIR, list(EXPECTED_JINGLE_PATTERNS.keys()))
    print("\n=== MISSING OPTIONAL TRACKS (Procedural Synth Active) ===")
    print(f"  BGM ({len(missing_bgm)}): {', '.join(missing_bgm) if missing_bgm else 'NONE'}")
    print(f"  SFX ({len(missing_sfx)}): {', '.join(missing_sfx) if missing_sfx else 'NONE'}")
    print(f"  JINGLES ({len(missing_jingles)}): {', '.join(missing_jingles) if missing_jingles else 'NONE'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
