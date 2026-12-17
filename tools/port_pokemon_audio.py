#!/usr/bin/env python3
"""
Amber Epoch — Scenario-Aware Pokémon Audio Importer (tools/port_pokemon_audio.py).

Scans D:\\AudioPacks, Downloads, D:\\SpritePacks, D:\\Amber Epoch, and local Pokémon
game Audio/ libraries (BGM/, SE/, ME/) recursively for .ogg, .wav, and .mp3 files,
uses a BW2 + Classic Pokémon Scenario Keyword Matcher to map each scenario slot
(Front-End, Overworld/Interiors, Battles, PB Ranked Combat, Catching/Progression,
and UI/Overworld SFX), validates container magic bytes, and prints a full
Scenario Coverage Report.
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

SLUG_OVERRIDES: dict[str, str] = {
    "nidoran_f": "nidoran-f", "nidoranf": "nidoran-f",
    "nidoran_m": "nidoran-m", "nidoranm": "nidoran-m",
    "farfetchd": "farfetchd", "farfetch_d": "farfetchd",
    "mr_mime": "mr-mime", "mrmime": "mr-mime",
    "ho_oh": "ho-oh", "hooh": "ho-oh",
    "mime_jr": "mime-jr", "mimejr": "mime-jr",
    "porygon_z": "porygon-z", "porygonz": "porygon-z",
    "flabebe": "flabebe", "type_null": "type-null",
    "jangmo_o": "jangmo-o", "hakamo_o": "hakamo-o", "kommo_o": "kommo-o",
    "tapu_koko": "tapu-koko", "tapu_lele": "tapu-lele",
    "tapu_bulu": "tapu-bulu", "tapu_fini": "tapu-fini",
    "mr_rime": "mr-rime", "sirfetchd": "sirfetchd",
    "great_tusk": "great-tusk", "scream_tail": "scream-tail",
    "brute_bonnet": "brute-bonnet", "flutter_mane": "flutter-mane",
    "slither_wing": "slither-wing", "sandy_shocks": "sandy-shocks",
    "iron_treads": "iron-treads", "iron_bundle": "iron-bundle",
    "iron_hands": "iron-hands", "iron_jugulis": "iron-jugulis",
    "iron_moth": "iron-moth", "iron_thorns": "iron-thorns",
    "iron_valiant": "iron-valiant", "roaring_moon": "roaring-moon",
    "wo_chien": "wo-chien", "chien_pao": "chien-pao",
    "ting_lu": "ting-lu", "chi_yu": "chi-yu",
    "walking_wake": "walking-wake", "iron_leaves": "iron-leaves",
    "gouging_fire": "gouging-fire", "raging_bolt": "raging-bolt",
    "iron_boulder": "iron-boulder", "iron_crown": "iron-crown",
    "oricorio_1": "oricorio-baile", "oricorio_2": "oricorio-pom-pom",
    "oricorio_3": "oricorio-pau", "oricorio_4": "oricorio-sensu",
    "lycanroc_d": "lycanroc-midday", "lycanroc_n": "lycanroc-midnight",
    "meloetta_a": "meloetta-aria", "meloetta_p": "meloetta-pirouette",
    "u_necrozma": "necrozma-ultra",
    "minior_m": "minior-red-meteor", "minior_c": "minior-red",
}

# Scenario Label -> (slot_id, keyword priority list including BW2 & classic Pokémon names)
BGM_SCENARIO_SPECS: list[tuple[str, str, list[str]]] = [
    ("OPENING_CINEMATIC", "bgm_opening_cinematic", ["intro_part1", "game_introduction", "intro_origin", "pokemon opening", "opening"]),
    ("TITLE_SCREEN",      "title_theme",           ["title_bw", "bw2 title", "title_screen", "pif_title", "title"]),
    ("PROFESSOR_INTRO",   "bgm_professor_intro",   ["adventure is beginning", "introduction", "juniper", "elm", "oak", "birch_lab"]),
    ("HOMETOWN / HOUSE",  "basalt_haven",          ["aspertia", "nuvema", "city_littleroot", "city_verdanturf", "city_oldale", "pallet", "town"]),
    ("PALEO LAB",         "valencius_lab",         ["juniper lab", "birch_lab", "pu-lab", "pu-larkspurr lab", "professor", "lab"]),
    ("MED-BAY / CENTER",  "bgm_med_bay",           ["pokemon center", "pokemon_center", "poke center", "pokecenter", "med_bay"]),
    ("TECH MART / SHOP",  "bgm_tech_mart",         ["pokemart", "poke mart", "shopping mall", "mart", "boutique"]),
    ("ROUTE_EARLY (R1)",  "route_1",               ["route 19", "route 20", "route_101", "route_104", "pu-route 01", "route 1", "bgm_route"]),
    ("CITY_HUB",          "sparkcrag_city",        ["castelia", "nimbasa", "virbank", "city_rustboro", "city_petalburg", "city_slateport", "city"]),
    ("VOLCANIC_DANGER",   "caldera_flats",         ["reversal mountain", "stark mountain", "route_mtchimney", "route_113", "volcano", "lava park"]),
    ("JURASSIC CANOPY",   "fernwood_canopy",       ["pinwheel forest", "lostlorn", "route_119", "route_120", "lush forest", "forest"]),
    ("STORM-GLASS CITY",  "storm_glass_lattice",   ["mistralton", "opelucid", "city_sootopolis", "city_lilycove", "city_fortree"]),
    ("AMBER PRESERVE",    "amber_preserve",        ["nature preserve", "route_safari", "safari"]),
    ("HIDDEN GROTTO",     "hidden_grotto",         ["hidden grotto", "dungeon_petalburg_woods", "dungeon_origin_cave", "mystery ruins"]),
    ("ARCADE",            "bgm_amber_arcade",      ["game corner", "game_corner", "join avenue", "casino", "arcade"]),
    ("CITADEL / LEAGUE",  "epoch_citadel",         ["city_evergrande", "pokemon league", "dungeon_peak_mount_pyre", "victory road", "citadel"]),
    ("FUSION_REGION",     "bgm_fusion_region",     ["undella", "humilau", "marine_museum", "city_coumarine", "route_123", "pwt"]),
    ("TRAINER_SIGHT",     "bgm_trainer_eyes_meet", ["eyes meet", "encounter (youngster)", "encounter (cynthia)", "encounter (lass)", "spotted_team_magma", "encounter"]),
    ("BATTLE_WILD",       "battle_wild",           ["battle_wild", "bw2 wild", "wild battle", "battle! wild", "wild pokemon"]),
    ("BATTLE_TRAINER",    "battle_trainer",        ["battle_trainer", "bw2 trainer", "trainer battle"]),
    ("BATTLE_RIVAL",      "battle_rival",          ["battle_rival", "hugh", "cheren", "bianca", "rival battle", "rival"]),
    ("BATTLE_TRIAL_BOSS", "battle_apex_warden",    ["battle_gymleader", "bw2 gym leader", "pu-gymbattle", "battle gym", "gym leader"]),
    ("BATTLE_FINAL_MON",  "bgm_warden_final",      ["victory lies", "victory is right before", "last pokemon", "battle_frontierbrain", "battle! ultra necrozma"]),
    ("BATTLE_FINAL_ALIAS","battle_final_creature", ["victory lies", "victory is right before", "last pokemon", "battle_frontierbrain", "battle_elitefour"]),
    ("BATTLE_SYNDICATE",  "battle_syndicate",      ["ghetsis", "colress", "neo team plasma", "plasma", "battle_magma_boss", "battle (archie maxie)", "ma boss"]),
    ("BATTLE_SYND_GRUNT", "battle_syndicate_grunt",["plasma grunt", "battle_grunt", "ma grunt"]),
    ("BATTLE_LEGENDARY",  "battle_legendary",      ["kyurem", "zekrom", "reshiram", "battle_weathertrio", "battle_spearpillar", "battle_deoxys", "dpplegendary", "legendary"]),
    ("BATTLE_CHAMPION",   "battle_champion",       ["iris", "alder", "champion", "battle_champion", "battle_elitefour"]),
    ("BATTLE_CHAMP_VEX",  "bgm_champion_vex",      ["champion iris", "cynthia", "battle_cynthia", "battle_champion"]),
    ("BATTLE_LOW_HP",     "bgm_low_hp",            ["low hp battle", "lowhpbattle", "low_hp_battle", "critical hp"]),
]

SFX_SCENARIO_SPECS: list[tuple[str, str, list[str]]] = [
    # Overworld & UI
    ("UI_MENU_OPEN",      "menu_open",              ["gui menu open", "bw_open", "menu open"]),
    ("UI_MENU_CLOSE",     "menu_close",             ["gui menu close", "pc close", "menu close"]),
    ("UI_CONFIRM",        "ui_confirm",             ["gui sel decision", "gui naming confirm", "decision", "confirm"]),
    ("UI_CANCEL",         "ui_cancel",              ["bw2_cancel", "gui sel cancel", "cancel"]),
    ("UI_CURSOR",         "ui_cursor",              ["gui sel cursor", "tile game cursor", "cursor", "choose"]),
    ("UI_SELECT",         "ui_select",              ["se_select1", "dexselect", "gui summary change page", "se_select2"]),
    ("UI_DIALOGUE_BLIP",  "dialogue_blip",          ["speech", "se_select3", "choose", "gui sel cursor"]),
    ("OW_WALL_BUMP",      "wall_bump",              ["player bump", "bump"]),
    ("OW_DOOR_WARP",      "door_slide",             ["entering door", "door enter", "exit door", "door exit"]),
    ("OW_LEDGE_HOP",      "ledge_hop",              ["player jump", "jump"]),
    ("OW_GRASS_RUSTLE",   "grass_rustle",           ["endfootstep2", "sand", "pollen", "cut"]),
    ("OW_TRAINER_EXCLAIM","exclamation_alert",      ["exclaim", "gen8- exclaim", "exclamation"]),
    ("OW_PC_BOOT",        "pc_boot",                ["pc_boot", "pc open", "pc access", "accesspc", "computeropen"]),
    # PB Ranked & Classic Battle
    ("COMBAT_HIT_NORMAL", "hit_normal",             ["battle damage normal", "damage1", "hit"]),
    ("COMBAT_HIT_SUPER",  "hit_super_effective",    ["battle damage super", "super", "blow6", "explosion1"]),
    ("COMBAT_HIT_WEAK",   "hit_not_very_effective", ["battle damage weak", "not very", "blow1", "knock"]),
    ("COMBAT_HIT_CRIT",   "hit_crit",               ["blow6", "vs sword", "crash", "battle damage super"]),
    ("COMBAT_DODGE_DASH", "dodge_dash",             ["bw_flee", "battle flee", "wind1", "swift"]),
    ("COMBAT_GUARD_BLOCK","guard_block",            ["protect", "harden", "defense curl", "barrier"]),
    ("COMBAT_PARRY",      "parry",                  ["protect", "vs sword", "metalslam", "harden"]),
    ("COMBAT_BEAM_CLASH", "beam_clash",             ["thunder4", "vs flash", "thunder1", "explosion3"]),
    ("COMBAT_PRIMAL",     "primal_awaken",          ["megastone", "explosion3", "thunder9", "vs flash"]),
    ("COMBAT_FAINT",      "faint_drop",             ["pkmn faint", "faint", "collapse1"]),
    ("COMBAT_STAT_UP",    "stat_up",                ["increase", "up", "swords dance", "work up"]),
    ("COMBAT_STAT_DOWN",  "stat_down",              ["decrease", "scary face", "statchange"]),
    ("COMBAT_LOW_HP_BEEP","low_hp_beep",            ["bw_ability", "itemfinder", "buzzer"]),
    # Catching & Conduit
    ("CATCH_ORB_THROW",   "orb_throw",              ["battle throw", "ball throw"]),
    ("CATCH_ORB_BOUNCE",  "orb_bounce",             ["battle ball drop", "balldrop", "drop"]),
    ("CATCH_ORB_SHAKE",   "orb_shake",              ["battle ball shake", "ballshake"]),
    ("CATCH_ORB_CLICK",   "orb_click",              ["battle catch click", "battle ball hit", "battle jump to ball"]),
    ("CATCH_ORB_POP",     "orb_pop",                ["open pokeball", "battle ball hit", "bw_open"]),
    ("MISC_HIT",          "hit",                    ["hit", "battle damage normal", "blow3"]),
    ("MISC_SONIC_RING",   "sonic_ring",             ["sound2", "uproar", "bw_ability"]),
    ("MISC_HEAL_SFX",     "heal",                   ["recovery", "heal4", "present - heal", "recover"]),
    ("MISC_GLITCH",       "glitch",                 ["thunder3", "bw_open", "flash2"]),
    ("CONDUIT_RECALL",    "conduit_recall",         ["battle recall", "battle jump to ball", "jumptoball"]),
    ("CONDUIT_ARRIVE",    "conduit_arrive",         ["teleport", "flash2", "se_zoom"]),
    ("BLACKOUT_ALARM",    "blackout_alarm",         ["podiumalarm", "gui sel buzzer", "buzzer"]),
    ("INTENSITY_STINGER", "intensity_stinger",      ["vs flash", "vs sword", "thunder4"]),
    ("LOW_HP_PULSE",      "low_hp_pulse",           ["itemfinder", "bw_ability", "miningping"]),
]

JINGLE_SCENARIO_SPECS: list[tuple[str, str, list[str]]] = [
    ("HEAL_PARTY (5-NOTE)", "heal_party",         ["pokemon healing", "pkmn healing", "healing pokemon", "heal"]),
    ("HEAL_JINGLE ALIAS",   "heal_jingle",        ["pokemon healing", "pkmn healing", "healing pokemon", "heal"]),
    ("CATCH_SUCCESS",       "catch_success",      ["bw_captured", "battle capture success", "capture", "caught_pokemon", "pokemon caught"]),
    ("LEVEL_UP",            "level_up",           ["bw_lvup", "level up", "gen8- levelup bw"]),
    ("EVOLUTION_COMPLETE",  "evolution_complete", ["evolution success", "evolutionsuccess"]),
    ("ITEM_GET",            "item_get",           ["item get", "key item get", "item"]),
    ("BADGE_GET",           "badge_get",          ["badge get", "badge obtained", "getbadge"]),
    ("VICTORY_WILD",        "victory_wild",       ["battle victory wild", "victory (wild pokemon)"]),
    ("VICTORY_TRAINER",     "victory_trainer",    ["battle victory trainer", "victory (trainer)"]),
    ("VICTORY_BOSS",        "victory_boss",       ["battle victory leader", "victory (gym leader)"]),
]


def normalize_key(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def detect_real_audio_ext(path: Path) -> str:
    try:
        head = path.read_bytes()[:16]
    except Exception:
        return path.suffix.lower()
    if head.startswith(b"OggS"):
        return ".ogg"
    if head.startswith(b"RIFF") and b"WAVE" in head[:16]:
        return ".wav"
    if head.startswith(b"ID3") or (len(head) >= 2 and head[0] == 0xFF and (head[1] & 0xE0) == 0xE0):
        return ".mp3"
    return path.suffix.lower()


def fetch_pokeapi_species_map() -> dict[str, int]:
    mapping: dict[str, int] = {}
    for url in ("https://pokeapi.co/api/v2/pokemon-species?limit=1500", "https://pokeapi.co/api/v2/pokemon?limit=1500"):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AmberEpochAudioPorter/3.0"})
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            for row in data.get("results", []):
                name = str(row.get("name", "")).strip().lower()
                item_url = str(row.get("url", "")).rstrip("/")
                m = re.search(r"/(\d+)$", item_url)
                if not name or not m:
                    continue
                dex_num = int(m.group(1))
                mapping.setdefault(name, dex_num)
                mapping.setdefault(normalize_key(name), dex_num)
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
    for k, v in pokeapi_map.items():
        if k.startswith(hyphenated + "-") and v <= 1025:
            return v
    return if_dex_id if 1 <= if_dex_id <= 251 else 0


def port_cries(cries_repo_dir: Path) -> tuple[int, list[str], int]:
    CRIES_DIR.mkdir(parents=True, exist_ok=True)
    latest_dir = cries_repo_dir / "cries" / "pokemon" / "latest"
    legacy_dir = cries_repo_dir / "cries" / "pokemon" / "legacy"
    if not latest_dir.exists():
        raise FileNotFoundError(f"PokeAPI cries latest/ folder not found at {latest_dir}")

    species_list = json.loads(PORTED_SPECIES_DB.read_text(encoding="utf-8"))
    pokeapi_map = fetch_pokeapi_species_map()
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
            for cand in (latest_dir / f"{nat_id}.ogg", legacy_dir / f"{nat_id}.ogg"):
                if cand.is_file():
                    src = cand
                    break
        if src is None:
            unmapped.append(f"{sp_id} (if_dex={if_dex}, nat_id={nat_id})")
            continue
        real_ext = detect_real_audio_ext(src)
        dst = CRIES_DIR / f"{sp_id}{real_ext}"
        shutil.copy2(src, dst)
        ported_count += 1
        total_bytes += dst.stat().st_size
    return ported_count, unmapped, total_bytes


def discover_default_search_roots() -> list[Path]:
    """Highest-priority first: explicit D:\\AudioPacks, Downloads, then local Pokémon game libraries."""
    roots: list[Path] = [
        Path(r"D:\AudioPacks"),
        Path.home() / "Downloads",
        Path(r"D:\InfiniteFusion2\Audio"),
        Path(r"D:\Pokemon Void 1.9\Audio"),
        Path(r"D:\Pokemon Pathways 8.5.3 Alpha Release\Audio"),
        Path(r"D:\Pokemon Uranium\Audio"),
        Path(r"D:\SpritePacks"),
        Path(r"D:\Amber Epoch"),
    ]
    d_root = Path("D:/")
    if d_root.exists():
        for child in sorted(d_root.iterdir()):
            if child.is_dir():
                aud = child / "Audio"
                if aud.is_dir() and aud not in roots:
                    nl = child.name.lower()
                    if any(k in nl for k in ("pokemon", "fusion", "essentials")):
                        roots.append(aud)
    return roots


def scan_and_port_scenarios(search_roots: list[Path], overwrite: bool = False) -> tuple[int, dict[str, list[str]]]:
    for d in (BGM_DIR, SFX_DIR, JINGLES_DIR):
        d.mkdir(parents=True, exist_ok=True)

    discovered_files: list[tuple[int, Path]] = []
    skip_dir_names = {".godot", ".git", "ported_dex", "_tmp_cries", "node_modules", "Cries", "cries"}

    for prio, root in enumerate(search_roots):
        if not root.exists():
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in skip_dir_names]
            dp = Path(dirpath)
            if AUDIO_ROOT in dp.parents or dp == AUDIO_ROOT:
                continue
            for fn in filenames:
                p = dp / fn
                if p.suffix.lower() in AUDIO_EXTS and not fn.startswith(".") and not p.stem.isdigit():
                    discovered_files.append((prio, p))

    imported: dict[str, list[str]] = {"bgm": [], "sfx": [], "jingles": []}
    if not discovered_files:
        return 0, imported

    def ext_rank(category: str, path: Path) -> int:
        ext = path.suffix.lower()
        return {".ogg": 0, ".mp3": 1, ".wav": 2}.get(ext, 9) if category == "bgm" else {".ogg": 0, ".wav": 1, ".mp3": 2}.get(ext, 9)

    def folder_ok(category: str, path: Path) -> bool:
        parts_lower = {pt.lower() for pt in path.parts}
        if category == "bgm":
            return not bool(parts_lower & {"se", "sfx", "me", "anim"})
        if category == "sfx":
            return not bool(parts_lower & {"bgm"})
        if category == "jingles":
            return not bool(parts_lower & {"se", "sfx", "anim"})
        return True

    def port_category(category: str, dest_dir: Path, specs: list[tuple[str, str, list[str]]]) -> None:
        non_pokemon_skip = ("tekken", "mario", "mii channel", "dead or alive", "pumpkin hill", "london bridge", "deltarune", "chao karate")
        for _scenario_lbl, slot_id, kws in specs:
            existing = [dest_dir / f"{slot_id}{ext}" for ext in AUDIO_EXTS if (dest_dir / f"{slot_id}{ext}").is_file()]
            if existing and not overwrite:
                continue

            best_cand: Path | None = None
            best_score: tuple[int, int, int, int] = (999, 999, 999, 999)

            for prio, cand in discovered_files:
                if not folder_ok(category, cand):
                    continue
                stem_lower = cand.stem.lower().strip()
                if any(bad in stem_lower for bad in non_pokemon_skip):
                    continue
                if category == "bgm" and slot_id.startswith("battle_") and "victory" in stem_lower:
                    continue
                if category == "bgm" and "chased_" in stem_lower:
                    continue
                stem_space = re.sub(r"[^a-z0-9]+", " ", stem_lower).strip()
                stem_compact = normalize_key(stem_lower)

                for kw_idx, kw in enumerate(kws):
                    kw_lower = kw.lower().strip()
                    kw_space = re.sub(r"[^a-z0-9]+", " ", kw_lower).strip()
                    kw_compact = normalize_key(kw_lower)

                    match_tier = -1
                    if stem_lower == kw_lower or stem_space == kw_space or stem_compact == kw_compact:
                        match_tier = 0
                    elif kw_space and kw_space in stem_space:
                        match_tier = 1
                    elif kw_compact and len(kw_compact) >= 5 and kw_compact in stem_compact:
                        match_tier = 2

                    if match_tier >= 0:
                        score = (kw_idx, match_tier, ext_rank(category, cand), prio)
                        if score < best_score:
                            best_score = score
                            best_cand = cand
                        break

            if best_cand is not None:
                for old_p in existing:
                    old_p.unlink(missing_ok=True)
                real_ext = detect_real_audio_ext(best_cand)
                if real_ext not in AUDIO_EXTS:
                    real_ext = best_cand.suffix.lower()
                dst = dest_dir / f"{slot_id}{real_ext}"
                shutil.copy2(best_cand, dst)
                imported[category].append(f"{slot_id}{real_ext} <- {best_cand.parent.parent.name}/{best_cand.parent.name}/{best_cand.name}")

    port_category("bgm", BGM_DIR, BGM_SCENARIO_SPECS)
    port_category("sfx", SFX_DIR, SFX_SCENARIO_SPECS)
    port_category("jingles", JINGLES_DIR, JINGLE_SCENARIO_SPECS)
    return len(discovered_files), imported


def print_scenario_coverage_report() -> tuple[int, int]:
    total_filled = 0
    total_slots = 0

    print("\n============================================================")
    print("  AMBER EPOCH — SCENARIO AUDIO COVERAGE REPORT")
    print("============================================================")
    for title, dest_dir, specs in (
        ("BGM SCENARIOS", BGM_DIR, BGM_SCENARIO_SPECS),
        ("JINGLE SCENARIOS", JINGLES_DIR, JINGLE_SCENARIO_SPECS),
        ("SFX SCENARIOS", SFX_DIR, SFX_SCENARIO_SPECS),
    ):
        filled = 0
        print(f"\n--- {title} ---")
        for scen_lbl, slot_id, _kws in specs:
            found = next((f"{slot_id}{ext}" for ext in (".ogg", ".wav", ".mp3") if (dest_dir / f"{slot_id}{ext}").is_file()), None)
            total_slots += 1
            if found:
                filled += 1
                total_filled += 1
                print(f"  [REAL]     {scen_lbl:22s} -> {found}")
            else:
                print(f"  [FALLBACK] {scen_lbl:22s} -> (missing: {slot_id})")
        print(f"  Subtotal {title}: {filled}/{len(specs)} real Pokémon audio files")

    cry_count = sum(1 for f in CRIES_DIR.iterdir() if f.is_file() and f.suffix.lower() in AUDIO_EXTS) if CRIES_DIR.exists() else 0
    print("\n------------------------------------------------------------")
    print(f"TOTAL SCENARIO SLOTS: {total_filled}/{total_slots} REAL | {total_slots - total_filled} FALLBACK | {cry_count} CRIES")
    print("============================================================")
    return total_filled, total_slots


def main() -> int:
    parser = argparse.ArgumentParser(description="Scenario-Aware Pokémon Audio Importer for Amber Epoch.")
    parser.add_argument("--cries-repo", type=Path, default=Path(r"D:\Amber Epoch\_tmp_cries"))
    parser.add_argument("--skip-cries", action="store_true")
    parser.add_argument("--overwrite", action="store_true")
    parser.add_argument("--keep-tmp", action="store_true")
    args = parser.parse_args()

    for d in (BGM_DIR, SFX_DIR, JINGLES_DIR, CRIES_DIR):
        d.mkdir(parents=True, exist_ok=True)

    if not args.skip_cries and args.cries_repo.exists():
        ported_cries, unmapped_cries, cry_bytes = port_cries(args.cries_repo)
        print(f"[CRIES] Ported {ported_cries} real Pokémon .ogg cries ({cry_bytes / (1024 * 1024):.2f} MB)")
        if unmapped_cries:
            print(f"[WARN] Unmapped cries ({len(unmapped_cries)}): {', '.join(unmapped_cries[:10])}")
        if not args.keep_tmp and "_tmp_cries" in args.cries_repo.name:
            def _rm_readonly(func, path, _exc_info):
                os.chmod(path, 0o777)
                func(path)
            shutil.rmtree(args.cries_repo, onerror=_rm_readonly)

    search_roots = discover_default_search_roots()
    cand_count, imported = scan_and_port_scenarios(search_roots, overwrite=args.overwrite)
    if cand_count == 0:
        print("\n[NO EXTERNAL POKEMON AUDIO PACK FOUND]")
        print(r"Drop your Pokémon Audio pack (BGM/, SE/, ME/) into: D:\AudioPacks\PokemonAudio\ ")
        return 2

    print(f"[SCAN] Inspected {cand_count} candidate audio file(s). Newly ported: BGM={len(imported['bgm'])}, SFX={len(imported['sfx'])}, Jingles={len(imported['jingles'])}")
    for cat in ("bgm", "jingles", "sfx"):
        for line in imported[cat]:
            print(f"  + [{cat.upper()}] {line}")

    print_scenario_coverage_report()
    return 0


if __name__ == "__main__":
    sys.exit(main())
