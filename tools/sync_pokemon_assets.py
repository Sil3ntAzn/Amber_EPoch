#!/usr/bin/env python3
"""
Amber Epoch — External Pokemon Asset & Data Bulk Importer
(tools/sync_pokemon_assets.py)

Pulls:
  1. Official Pokemon stats, types, abilities, moves, Gen 1-9 .ogg cries, and optional
     front/shiny sprites from PokeAPI.
  2. Official SFX (including mapping Infinite Fusion's Shiny.* -> shiny_sparkle_chime.<ext>),
     BGM tracks, fallback Cries, and PBS pokemon.txt / moves.txt overrides from a local
     Pokemon Infinite Fusion (or infinitefusion-e18) folder.
  3. Generates valid Godot 4 .import configs automatically:
       - Pixel-art PNGs: lossless compress/mode=0, mipmaps/generate=false (nearest-neighbor).
       - SFX, cries, shiny_sparkle_chime: loop=false (WAV edit/loop_mode=0).
       - BGM tracks: loop=true (WAV edit/loop_mode=1).
  4. Strictly protects all custom Amber Epoch originals (kindlony, finnyx, cycylo,
     evolutions, and all 16 Original/Fossil Legendaries in data/original_legendaries.json).

Dependencies: Standard Python 3 library ONLY (urllib, json, shutil, pathlib, argparse, re, subprocess).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Set, Tuple

DEFAULT_PROJECT_ROOT = Path(__file__).resolve().parent.parent
POKEAPI_POKEMON_URL = "https://pokeapi.co/api/v2/pokemon/{dex_id}/"
POKEAPI_CRY_LATEST_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/{dex_id}.ogg"
POKEAPI_CRY_LEGACY_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/legacy/{dex_id}.ogg"
POKEAPI_SPRITE_FRONT_URL = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/{dex_id}.png"
POKEAPI_SPRITE_SHINY_URL = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/shiny/{dex_id}.png"

USER_AGENT = "AmberEpochAssetSync/1.0 (+Godot4-Tools)"
AUDIO_EXTS = (".ogg", ".wav", ".mp3")

ROTOM_BASE_ID = 479
ROTOM_FORM_IDS = [
    10008,  # rotom-heat
    10009,  # rotom-wash
    10010,  # rotom-frost
    10011,  # rotom-fan
    10012,  # rotom-mow
]

NECROZMA_BASE_ID = 800
NECROZMA_FORM_SPECS: Dict[int, Dict[str, str]] = {
    10155: {"cry_stem": "cry_800_dusk",  "slug": "necrozma_dusk_mane",  "showdown_slug": "necrozma-duskmane"},
    10156: {"cry_stem": "cry_800_dawn",  "slug": "necrozma_dawn_wings", "showdown_slug": "necrozma-dawnwings"},
    10157: {"cry_stem": "cry_800_ultra", "slug": "necrozma_ultra",      "showdown_slug": "necrozma-ultra"},
}

# Distinct Regional & Alternate Form official .ogg cries (Galarian Birds + Urshifu Rapid Strike)
WAVE4_REGIONAL_FORM_SPECS: Dict[int, Dict[str, object]] = {
    10169: {"cry_stem": "cry_144_galar", "slug": "articuno_galar",       "showdown_slug": "articuno-galar",      "fallback_dex": 144, "display_name": "Galarian Articuno"},
    10170: {"cry_stem": "cry_145_galar", "slug": "zapdos_galar",         "showdown_slug": "zapdos-galar",        "fallback_dex": 145, "display_name": "Galarian Zapdos"},
    10171: {"cry_stem": "cry_146_galar", "slug": "moltres_galar",        "showdown_slug": "moltres-galar",       "fallback_dex": 146, "display_name": "Galarian Moltres"},
    10191: {"cry_stem": "cry_892_rapid", "slug": "urshifu_rapid_strike", "showdown_slug": "urshifu-rapidstrike", "fallback_dex": 892, "display_name": "Urshifu (Rapid Strike)"},
}

# Wave 5 Major Alternate, Primal, Origin & Fusion Form official .ogg cries & Gen 5 sprites
WAVE5_ALTERNATE_FORM_SPECS: Dict[int, Dict[str, object]] = {
    10007: {"cry_stem": "cry_487_origin",   "slug": "giratina_origin",  "showdown_slug": "giratina-origin",  "fallback_dex": 487, "display_name": "Giratina (Origin Forme)"},
    10022: {"cry_stem": "cry_646_black",    "slug": "kyurem_black",     "showdown_slug": "kyurem-black",     "fallback_dex": 646, "display_name": "Black Kyurem"},
    10023: {"cry_stem": "cry_646_white",    "slug": "kyurem_white",     "showdown_slug": "kyurem-white",     "fallback_dex": 646, "display_name": "White Kyurem"},
    10077: {"cry_stem": "cry_382_primal",   "slug": "kyogre_primal",    "showdown_slug": "kyogre-primal",    "fallback_dex": 382, "display_name": "Primal Kyogre"},
    10078: {"cry_stem": "cry_383_primal",   "slug": "groudon_primal",   "showdown_slug": "groudon-primal",   "fallback_dex": 383, "display_name": "Primal Groudon"},
    10086: {"cry_stem": "cry_720_unbound",  "slug": "hoopa_unbound",    "showdown_slug": "hoopa-unbound",    "fallback_dex": 720, "display_name": "Hoopa Unbound"},
    10120: {"cry_stem": "cry_718_complete", "slug": "zygarde_complete", "showdown_slug": "zygarde-complete", "fallback_dex": 718, "display_name": "Zygarde (Complete Forme)"},
    10193: {"cry_stem": "cry_898_ice",      "slug": "calyrex_ice",      "showdown_slug": "calyrex-ice",      "fallback_dex": 898, "display_name": "Calyrex (Ice Rider)"},
    10194: {"cry_stem": "cry_898_shadow",   "slug": "calyrex_shadow",   "showdown_slug": "calyrex-shadow",   "fallback_dex": 898, "display_name": "Calyrex (Shadow Rider)"},
    10245: {"cry_stem": "cry_483_origin",   "slug": "dialga_origin",    "showdown_slug": "dialga-origin",    "fallback_dex": 483, "display_name": "Dialga (Origin Forme)"},
    10246: {"cry_stem": "cry_484_origin",   "slug": "palkia_origin",    "showdown_slug": "palkia-origin",    "fallback_dex": 484, "display_name": "Palkia (Origin Forme)"},
}

# Wave 5 Remaining Mythical / Special / Pre-Evolution Species (9)
WAVE5_SPECIES_SPECS: Dict[str, Dict[str, object]] = {
    "phione":    {"dex_id": 489, "pokeapi_id": 489, "showdown_slug": "phione",    "display_name": "Phione"},
    "type_null": {"dex_id": 772, "pokeapi_id": 772, "showdown_slug": "typenull",  "display_name": "Type: Null"},
    "silvally":  {"dex_id": 773, "pokeapi_id": 773, "showdown_slug": "silvally",  "display_name": "Silvally"},
    "cosmog":    {"dex_id": 789, "pokeapi_id": 789, "showdown_slug": "cosmog",    "display_name": "Cosmog"},
    "cosmoem":   {"dex_id": 790, "pokeapi_id": 790, "showdown_slug": "cosmoem",   "display_name": "Cosmoem"},
    "magearna":  {"dex_id": 801, "pokeapi_id": 801, "showdown_slug": "magearna",  "display_name": "Magearna"},
    "meltan":    {"dex_id": 808, "pokeapi_id": 808, "showdown_slug": "meltan",    "display_name": "Meltan"},
    "melmetal":  {"dex_id": 809, "pokeapi_id": 809, "showdown_slug": "melmetal",  "display_name": "Melmetal"},
    "zarude":    {"dex_id": 893, "pokeapi_id": 893, "showdown_slug": "zarude",    "display_name": "Zarude"},
}

# Wave 4 Completionist Roster (all 40 species -> PokéAPI id + Showdown Gen 5 sprite slug)
WAVE4_ROSTER_SPECS: Dict[str, Dict[str, object]] = {
    "raikou":         {"dex_id": 243,  "pokeapi_id": 243,   "showdown_slug": "raikou",         "display_name": "Raikou"},
    "entei":          {"dex_id": 244,  "pokeapi_id": 244,   "showdown_slug": "entei",          "display_name": "Entei"},
    "tornadus":       {"dex_id": 641,  "pokeapi_id": 641,   "showdown_slug": "tornadus",       "display_name": "Tornadus"},
    "thundurus":      {"dex_id": 642,  "pokeapi_id": 642,   "showdown_slug": "thundurus",      "display_name": "Thundurus"},
    "articuno_galar": {"dex_id": 144,  "pokeapi_id": 10169, "showdown_slug": "articuno-galar", "display_name": "Galarian Articuno"},
    "zapdos_galar":   {"dex_id": 145,  "pokeapi_id": 10170, "showdown_slug": "zapdos-galar",   "display_name": "Galarian Zapdos"},
    "moltres_galar":  {"dex_id": 146,  "pokeapi_id": 10171, "showdown_slug": "moltres-galar",  "display_name": "Galarian Moltres"},
    "mew":            {"dex_id": 151,  "pokeapi_id": 151,   "showdown_slug": "mew",            "display_name": "Mew"},
    "manaphy":        {"dex_id": 490,  "pokeapi_id": 490,   "showdown_slug": "manaphy",        "display_name": "Manaphy"},
    "keldeo":         {"dex_id": 647,  "pokeapi_id": 647,   "showdown_slug": "keldeo",         "display_name": "Keldeo"},
    "genesect":       {"dex_id": 649,  "pokeapi_id": 649,   "showdown_slug": "genesect",       "display_name": "Genesect"},
    "jirachi":        {"dex_id": 385,  "pokeapi_id": 385,   "showdown_slug": "jirachi",        "display_name": "Jirachi"},
    "meloetta":       {"dex_id": 648,  "pokeapi_id": 648,   "showdown_slug": "meloetta",       "display_name": "Meloetta"},
    "hoopa":          {"dex_id": 720,  "pokeapi_id": 720,   "showdown_slug": "hoopa",          "display_name": "Hoopa"},
    "volcanion":      {"dex_id": 721,  "pokeapi_id": 721,   "showdown_slug": "volcanion",      "display_name": "Volcanion"},
    "marshadow":      {"dex_id": 802,  "pokeapi_id": 802,   "showdown_slug": "marshadow",      "display_name": "Marshadow"},
    "zeraora":        {"dex_id": 807,  "pokeapi_id": 807,   "showdown_slug": "zeraora",        "display_name": "Zeraora"},
    "nihilego":       {"dex_id": 793,  "pokeapi_id": 793,   "showdown_slug": "nihilego",       "display_name": "Nihilego"},
    "buzzwole":       {"dex_id": 794,  "pokeapi_id": 794,   "showdown_slug": "buzzwole",       "display_name": "Buzzwole"},
    "pheromosa":      {"dex_id": 795,  "pokeapi_id": 795,   "showdown_slug": "pheromosa",      "display_name": "Pheromosa"},
    "xurkitree":      {"dex_id": 796,  "pokeapi_id": 796,   "showdown_slug": "xurkitree",      "display_name": "Xurkitree"},
    "celesteela":     {"dex_id": 797,  "pokeapi_id": 797,   "showdown_slug": "celesteela",     "display_name": "Celesteela"},
    "kartana":        {"dex_id": 798,  "pokeapi_id": 798,   "showdown_slug": "kartana",        "display_name": "Kartana"},
    "guzzlord":       {"dex_id": 799,  "pokeapi_id": 799,   "showdown_slug": "guzzlord",       "display_name": "Guzzlord"},
    "stakataka":      {"dex_id": 805,  "pokeapi_id": 805,   "showdown_slug": "stakataka",      "display_name": "Stakataka"},
    "blacephalon":    {"dex_id": 806,  "pokeapi_id": 806,   "showdown_slug": "blacephalon",    "display_name": "Blacephalon"},
    "poipole":        {"dex_id": 803,  "pokeapi_id": 803,   "showdown_slug": "poipole",        "display_name": "Poipole"},
    "naganadel":      {"dex_id": 804,  "pokeapi_id": 804,   "showdown_slug": "naganadel",      "display_name": "Naganadel"},
    "kubfu":          {"dex_id": 891,  "pokeapi_id": 891,   "showdown_slug": "kubfu",          "display_name": "Kubfu"},
    "urshifu":        {"dex_id": 892,  "pokeapi_id": 892,   "showdown_slug": "urshifu",        "display_name": "Urshifu"},
    "okidogi":        {"dex_id": 1014, "pokeapi_id": 1014,  "showdown_slug": "okidogi",        "display_name": "Okidogi"},
    "munkidori":      {"dex_id": 1015, "pokeapi_id": 1015,  "showdown_slug": "munkidori",      "display_name": "Munkidori"},
    "fezandipiti":    {"dex_id": 1016, "pokeapi_id": 1016,  "showdown_slug": "fezandipiti",    "display_name": "Fezandipiti"},
    "pecharunt":      {"dex_id": 1025, "pokeapi_id": 1025,  "showdown_slug": "pecharunt",      "display_name": "Pecharunt"},
    "walking_wake":   {"dex_id": 1009, "pokeapi_id": 1009,  "showdown_slug": "walkingwake",    "display_name": "Walking Wake"},
    "iron_leaves":    {"dex_id": 1010, "pokeapi_id": 1010,  "showdown_slug": "ironleaves",     "display_name": "Iron Leaves"},
    "gouging_fire":   {"dex_id": 1020, "pokeapi_id": 1020,  "showdown_slug": "gougingfire",    "display_name": "Gouging Fire"},
    "raging_bolt":    {"dex_id": 1021, "pokeapi_id": 1021,  "showdown_slug": "ragingbolt",     "display_name": "Raging Bolt"},
    "iron_boulder":   {"dex_id": 1022, "pokeapi_id": 1022,  "showdown_slug": "ironboulder",    "display_name": "Iron Boulder"},
    "iron_crown":     {"dex_id": 1023, "pokeapi_id": 1023,  "showdown_slug": "ironcrown",      "display_name": "Iron Crown"},
}

# Core & Canon Legendary National Dex IDs automatically synced when sync_pokemon_assets.py runs
CORE_LEGENDARY_DEX_IDS: Dict[int, str] = {
    144: "articuno",
    145: "zapdos",
    146: "moltres",
    150: "mewtwo",
    151: "mew",
    243: "raikou",
    244: "entei",
    245: "suicune",
    249: "lugia",
    250: "ho_oh",
    251: "celebi",
    377: "regirock",
    378: "regice",
    379: "registeel",
    380: "latias",
    381: "latios",
    382: "kyogre",
    383: "groudon",
    384: "rayquaza",
    385: "jirachi",
    386: "deoxys",
    479: "rotom",
    480: "uxie",
    481: "mesprit",
    482: "azelf",
    483: "dialga",
    484: "palkia",
    485: "heatran",
    486: "regigigas",
    487: "giratina",
    488: "cresselia",
    489: "phione",
    490: "manaphy",
    491: "darkrai",
    492: "shaymin",
    493: "arceus",
    494: "victini",
    637: "volcarona",
    638: "cobalion",
    639: "terrakion",
    640: "virizion",
    641: "tornadus",
    642: "thundurus",
    643: "reshiram",
    644: "zekrom",
    645: "landorus",
    646: "kyurem",
    647: "keldeo",
    648: "meloetta",
    649: "genesect",
    716: "xerneas",
    717: "yveltal",
    718: "zygarde",
    719: "diancie",
    720: "hoopa",
    721: "volcanion",
    772: "type_null",
    773: "silvally",
    785: "tapu_koko",
    786: "tapu_lele",
    787: "tapu_bulu",
    788: "tapu_fini",
    789: "cosmog",
    790: "cosmoem",
    791: "solgaleo",
    792: "lunala",
    793: "nihilego",
    794: "buzzwole",
    795: "pheromosa",
    796: "xurkitree",
    797: "celesteela",
    798: "kartana",
    799: "guzzlord",
    800: "necrozma",
    801: "magearna",
    802: "marshadow",
    803: "poipole",
    804: "naganadel",
    805: "stakataka",
    806: "blacephalon",
    807: "zeraora",
    808: "meltan",
    809: "melmetal",
    888: "zacian",
    889: "zamazenta",
    890: "eternatus",
    891: "kubfu",
    892: "urshifu",
    893: "zarude",
    894: "regieleki",
    895: "regidrago",
    896: "glastrier",
    897: "spectrier",
    898: "calyrex",
    905: "enamorus",
    1001: "wo_chien",
    1002: "chien_pao",
    1003: "ting_lu",
    1004: "chi_yu",
    1007: "koraidon",
    1008: "miraidon",
    1009: "walking_wake",
    1010: "iron_leaves",
    1014: "okidogi",
    1015: "munkidori",
    1016: "fezandipiti",
    1017: "ogerpon",
    1020: "gouging_fire",
    1021: "raging_bolt",
    1022: "iron_boulder",
    1023: "iron_crown",
    1024: "terapagos",
    1025: "pecharunt",
}

# Protected Amber Epoch originals that MUST NEVER be overwritten
BASE_PROTECTED_ORIGINALS: Set[str] = {
    "kindlony", "pyrodon", "calderex",
    "finnyx", "tidalyx", "spinosurge",
    "cycylo", "verdalo", "tricerock",
    "microrapt", "velorix", "trilobug", "archaoplume", "ankylith", "nautilore",
    "sapshell", "amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon",
    "ashenmaw", "monsoodon", "fulgurops", "thalassor", "pteravolt", "cryodon",
    "ignition_fossil", "conduit_fossil", "extinction_fossil",
    "fossil_apex_triassic", "fossil_apex_jurassic", "fossil_apex_cretaceous",
    "fossil_tricore_sovereign", "fossil_triple_apex", "kindle_tri_starter",
    "pyrotitan", "pyrotitan_primal", "zephyrodon", "zephyrodon_primal",
    "kretaclaw", "kretaclaw_primal", "glaciopleur", "fulguiraptor",
    "mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
    "ambrix", "chicxulux", "accordia", "accordia_primal",
    "pyrotyrannus", "thalassodon", "terrakylos", "cryopleurodon",
    "ferroceratops", "aetheropteryx", "umbraraptor", "solarchaeon",
    "ignisuchus", "chronosaur", "magmalith",
}

# Exact PIF Audio/SE filename stem -> normalized Amber Epoch SFX stem
PIF_CORE_SFX_MAP: Dict[str, str] = {
    "shiny": "shiny_sparkle_chime",
    "pkmn exp full": "pkmn_exp_full",
    "pkmn exp gain": "pkmn_exp_gain",
    "battle damage": "pif_battle_damage",
    "battle damage normal": "pif_battle_damage_normal",
    "battle damage super": "pif_battle_damage_super",
    "battle damage weak": "pif_battle_damage_weak",
    "battle ball throw": "pif_battle_ball_throw",
    "battle throw": "pif_battle_ball_throw",
    "battle ball hit": "pif_battle_ball_hit",
    "battle ball shake": "pif_battle_ball_shake",
    "battle ball drop": "pif_battle_ball_drop",
    "battle catch click": "pif_battle_catch_click",
    "battle recall": "pif_battle_recall",
    "gui sel decision": "pif_gui_sel_decision",
    "gui sel cursor": "pif_gui_sel_cursor",
    "gui sel cancel": "pif_gui_sel_cancel",
    "gui sel buzzer": "pif_gui_sel_buzzer",
    "gui menu open": "pif_gui_menu_open",
    "gui menu close": "pif_gui_menu_close",
}

# Core battle & UI sound keywords to copy from Infinite Fusion's Audio/SE/
PIF_SFX_KEYWORDS = (
    "battle",
    "ball",
    "exp",
    "faint",
    "damage",
    "recall",
    "stat",
    "heal",
    "gui",
    "sel",
    "buzzer",
    "level",
    "hit",
)

# BGM filename keywords to select battle/wild/legendary/trainer tracks from PIF Audio/BGM
PIF_BGM_KEYWORDS = (
    "battle", "wild", "legend", "boss", "champion", "gym", "rival",
    "trainer", "elite", "rocket", "victory", "encounter", "tower",
)


def normalize_id(raw: str) -> str:
    s = raw.strip().lower().replace("-", "_").replace(" ", "_")
    s = re.sub(r"[^a-z0-9_]+", "", s)
    s = re.sub(r"_+", "_", s).strip("_")
    return s


def load_protected_originals(project_root: Path) -> Set[str]:
    protected = set(BASE_PROTECTED_ORIGINALS)
    orig_json = project_root / "data" / "original_legendaries.json"
    if orig_json.is_file():
        try:
            data = json.loads(orig_json.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                for raw_id in data.get("legendary_order", []):
                    protected.add(normalize_id(str(raw_id)))
                for raw_id in (data.get("legendaries", {}) or {}).keys():
                    protected.add(normalize_id(str(raw_id)))
                fossils = data.get("preserved_story_fossil_legendaries", {}) or {}
                for raw_id in fossils.get("species_ids", []):
                    protected.add(normalize_id(str(raw_id)))
            elif isinstance(data, list):
                for entry in data:
                    if isinstance(entry, dict) and entry.get("species_id"):
                        protected.add(normalize_id(str(entry["species_id"])))
        except Exception as exc:
            print(f"[WARN] Could not read {orig_json}: {exc}", file=sys.stderr)
    return protected


def to_res_path(project_root: Path, abs_path: Path) -> str:
    rel = abs_path.resolve().relative_to(project_root.resolve())
    return "res://" + rel.as_posix()


def write_png_import(project_root: Path, png_path: Path) -> None:
    """Writes a Godot 4 lossless, zero-mipmap .import sidecar for pixel-art sprites."""
    res_p = to_res_path(project_root, png_path)
    content = (
        "[remap]\n\n"
        'importer="texture"\n'
        'type="CompressedTexture2D"\n'
        "metadata={\n"
        '"vram_texture": false\n'
        "}\n\n"
        "[deps]\n\n"
        f'source_file="{res_p}"\n\n'
        "[params]\n\n"
        "compress/mode=0\n"
        "compress/high_quality=false\n"
        "compress/lossy_quality=0.7\n"
        "compress/uastc_level=0\n"
        "compress/rdo_quality_loss=0.0\n"
        "compress/hdr_compression=1\n"
        "compress/normal_map=0\n"
        "compress/channel_pack=0\n"
        "mipmaps/generate=false\n"
        "mipmaps/limit=-1\n"
        "roughness/mode=0\n"
        'roughness/src_normal=""\n'
        "process/channel_remap/red=0\n"
        "process/channel_remap/green=1\n"
        "process/channel_remap/blue=2\n"
        "process/channel_remap/alpha=3\n"
        "process/fix_alpha_border=true\n"
        "process/premult_alpha=false\n"
        "process/normal_map_invert_y=false\n"
        "process/hdr_as_srgb=false\n"
        "process/hdr_clamp_exposure=false\n"
        "process/size_limit=0\n"
        "detect_3d/compress_to=1\n"
    )
    import_path = Path(str(png_path) + ".import")
    import_path.write_text(content, encoding="utf-8")


def write_audio_import(project_root: Path, audio_path: Path, loop: bool) -> None:
    """Writes or updates a Godot 4 .import sidecar enforcing loop=false on SFX/cries and loop=true on BGM.
    Preserves existing Godot remap uid/path/dest_files when already imported so ResourceLoader never breaks."""
    ext = audio_path.suffix.lower()
    res_p = to_res_path(project_root, audio_path)
    loop_bool = "true" if loop else "false"
    wav_loop_mode = 1 if loop else 0
    import_path = Path(str(audio_path) + ".import")

    if import_path.is_file():
        existing = import_path.read_text(encoding="utf-8", errors="replace")
        if 'path="res://.godot/imported/' in existing:
            if ext in (".ogg", ".mp3"):
                desired = f"loop={loop_bool}"
                if re.search(r"(?m)^loop=(true|false)\s*$", existing):
                    updated = re.sub(r"(?m)^loop=(true|false)\s*$", desired, existing)
                    if updated != existing:
                        import_path.write_text(updated, encoding="utf-8")
                    return
            elif ext == ".wav":
                desired = f"edit/loop_mode={wav_loop_mode}"
                if re.search(r"(?m)^edit/loop_mode=\d+\s*$", existing):
                    updated = re.sub(r"(?m)^edit/loop_mode=\d+\s*$", desired, existing)
                    if updated != existing:
                        import_path.write_text(updated, encoding="utf-8")
                    return

    if ext == ".ogg":
        content = (
            "[remap]\n\n"
            'importer="oggvorbisstr"\n'
            'type="AudioStreamOggVorbis"\n\n'
            "[deps]\n\n"
            f'source_file="{res_p}"\n\n'
            "[params]\n\n"
            f"loop={loop_bool}\n"
            "loop_offset=0\n"
            "bpm=0\n"
            "beat_count=0\n"
            "bar_beats=4\n"
        )
    elif ext == ".mp3":
        content = (
            "[remap]\n\n"
            'importer="mp3"\n'
            'type="AudioStreamMP3"\n\n'
            "[deps]\n\n"
            f'source_file="{res_p}"\n\n'
            "[params]\n\n"
            f"loop={loop_bool}\n"
            "loop_offset=0\n"
            "bpm=0\n"
            "beat_count=0\n"
            "bar_beats=4\n"
        )
    elif ext == ".wav":
        content = (
            "[remap]\n\n"
            'importer="wav"\n'
            'type="AudioStreamWAV"\n\n'
            "[deps]\n\n"
            f'source_file="{res_p}"\n\n'
            "[params]\n\n"
            "force/8_bit=false\n"
            "force/mono=false\n"
            "force/max_rate=false\n"
            "force/max_rate_hz=44100\n"
            "edit/trim=false\n"
            "edit/normalize=false\n"
            f"edit/loop_mode={wav_loop_mode}\n"
            "edit/loop_begin=0\n"
            "edit/loop_end=-1\n"
            "compress/mode=2\n"
        )
    else:
        return
    import_path.write_text(content, encoding="utf-8")


def parse_dex_ids(expr: str) -> List[int]:
    ids: List[int] = []
    seen: Set[int] = set()
    for part in expr.split(","):
        tok = part.strip()
        if not tok:
            continue
        if "-" in tok:
            bounds = tok.split("-", 1)
            try:
                lo, hi = int(bounds[0].strip()), int(bounds[1].strip())
                if lo > hi:
                    lo, hi = hi, lo
                for n in range(max(1, lo), hi + 1):
                    if n not in seen:
                        seen.add(n)
                        ids.append(n)
            except ValueError:
                print(f"[WARN] Ignoring invalid dex range token: {tok}", file=sys.stderr)
        else:
            try:
                n = int(tok)
                if n > 0 and n not in seen:
                    seen.add(n)
                    ids.append(n)
            except ValueError:
                print(f"[WARN] Ignoring invalid dex ID token: {tok}", file=sys.stderr)
    return ids


def parse_roster_manifest(project_root: Path, roster_arg: str) -> List[int]:
    resolved = roster_arg
    if resolved.startswith("res://"):
        resolved = str(project_root / resolved[len("res://"):])
    rpath = Path(resolved)
    if not rpath.is_file():
        print(f"[WARN] Roster manifest not found: {rpath}", file=sys.stderr)
        return []
    raw = json.loads(rpath.read_text(encoding="utf-8"))
    found: List[int] = []
    seen: Set[int] = set()

    def _collect(obj: object) -> None:
        if isinstance(obj, dict):
            for k in ("dex_id", "national_dex_id", "pokedex_id"):
                v = obj.get(k)
                if isinstance(v, int) and v > 0 and v not in seen:
                    seen.add(v)
                    found.append(v)
            for v in obj.values():
                _collect(v)
        elif isinstance(obj, list):
            for it in obj:
                if isinstance(it, int) and it > 0 and it not in seen:
                    seen.add(it)
                    found.append(it)
                else:
                    _collect(it)

    _collect(raw)
    return found


def is_valid_ogg_vorbis(data: Optional[bytes]) -> bool:
    """Returns True only if raw bytes are a real Ogg Vorbis stream compatible with Godot AudioStreamOggVorbis."""
    return bool(data) and len(data) > 128 and (b"OggS" in data[:16]) and (b"vorbis" in data[:64])


def _file_is_valid_ogg_vorbis(path: Path) -> bool:
    if not path.is_file() or path.stat().st_size <= 128:
        return False
    try:
        with path.open("rb") as fh:
            head = fh.read(64)
        return (b"OggS" in head[:16]) and (b"vorbis" in head)
    except Exception:
        return False


def http_get_bytes(url: str, timeout: float = 15.0) -> Optional[bytes]:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.status == 200:
                return resp.read()
    except urllib.error.HTTPError as err:
        if err.code != 404:
            print(f"[WARN] HTTP {err.code} fetching {url}", file=sys.stderr)
    except Exception as exc:
        print(f"[WARN] Request failed for {url}: {exc}", file=sys.stderr)
    return None


def fetch_pokeapi_species(
    project_root: Path,
    dex_ids: List[int],
    protected: Set[str],
    download_sprites: bool,
    force: bool,
    rate_delay: float = 0.08,
) -> Tuple[int, int, int, Dict[int, str]]:
    """Fetches species metadata, cries, and optional front/shiny PNGs from PokeAPI."""
    out_json = project_root / "data" / "imported_official_species.json"
    out_json.parent.mkdir(parents=True, exist_ok=True)
    cries_dir = project_root / "assets" / "audio" / "cries"
    cries_dir.mkdir(parents=True, exist_ok=True)
    front_dir = project_root / "assets" / "sprites" / "battlers"
    shiny_dir = front_dir / "shiny"
    if download_sprites:
        front_dir.mkdir(parents=True, exist_ok=True)
        shiny_dir.mkdir(parents=True, exist_ok=True)

    existing_db: Dict[str, dict] = {}
    if out_json.is_file():
        try:
            loaded = json.loads(out_json.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                existing_db = loaded.get("species", loaded) if "species" in loaded else loaded
        except Exception:
            existing_db = {}

    dex_to_species: Dict[int, str] = {}
    for sid, rec in existing_db.items():
        if isinstance(rec, dict) and isinstance(rec.get("dex_id"), int):
            dex_to_species[rec["dex_id"]] = sid

    imported_species = 0
    imported_cries = 0
    imported_sprites = 0

    for dex_id in dex_ids:
        existing_sid = dex_to_species.get(dex_id)
        need_meta = force or (existing_sid is None)

        species_id = existing_sid
        if need_meta:
            raw_bytes = http_get_bytes(POKEAPI_POKEMON_URL.format(dex_id=dex_id))
            if raw_bytes is None:
                continue
            try:
                payload = json.loads(raw_bytes.decode("utf-8"))
            except Exception as exc:
                print(f"[WARN] Invalid JSON for dex #{dex_id}: {exc}", file=sys.stderr)
                continue

            species_id = normalize_id(str(payload.get("name", f"pokemon_{dex_id}")))
            if species_id in protected:
                print(f"[SKIP] Protected Amber Epoch original: {species_id}")
                continue

            stat_map_keys = {
                "hp": "hp",
                "attack": "atk",
                "defense": "def",
                "special-attack": "sp_atk",
                "special-defense": "sp_def",
                "speed": "spd",
            }
            base_stats: Dict[str, int] = {}
            for st in payload.get("stats", []):
                sname = stat_map_keys.get(str((st.get("stat") or {}).get("name", "")))
                if sname:
                    base_stats[sname] = int(st.get("base_stat", 50))

            types = [
                str((t.get("type") or {}).get("name", "normal")).capitalize()
                for t in sorted(payload.get("types", []), key=lambda x: int(x.get("slot", 99)))
            ]
            abilities: List[str] = []
            hidden_ability = ""
            for ab in sorted(payload.get("abilities", []), key=lambda x: int(x.get("slot", 99))):
                aname = normalize_id(str((ab.get("ability") or {}).get("name", "")))
                if not aname:
                    continue
                if bool(ab.get("is_hidden", False)):
                    hidden_ability = aname
                elif aname not in abilities:
                    abilities.append(aname)

            move_pool: List[str] = []
            for mv in payload.get("moves", []):
                mname = normalize_id(str((mv.get("move") or {}).get("name", "")))
                if mname and mname not in move_pool:
                    move_pool.append(mname)

            existing_db[species_id] = {
                "dex_id": dex_id,
                "national_dex_id": dex_id,
                "species_id": species_id,
                "display_name": species_id.replace("_", " ").title(),
                "types": types or ["Normal"],
                "base_stats": base_stats,
                "abilities": abilities,
                "hidden_ability": hidden_ability,
                "height_dm": int(payload.get("height", 10)),
                "weight_hg": int(payload.get("weight", 100)),
                "moves": move_pool,
            }
            dex_to_species[dex_id] = species_id
            imported_species += 1
            if rate_delay > 0:
                time.sleep(rate_delay)

        if not species_id or species_id in protected:
            continue

        # Cry download: latest -> legacy fallback (with Rotom base #479 fallback for appliance forms)
        # Saves deterministic `cry_<dex_id>.ogg` + `<species_id>.ogg`, both strictly loop=false!
        cry_dst = cries_dir / f"{species_id}.ogg"
        det_cry_dst = cries_dir / f"cry_{dex_id}.ogg"
        need_slug_cry = force or not cry_dst.is_file()
        need_det_cry = force or not det_cry_dst.is_file()
        if need_slug_cry or need_det_cry:
            cry_bytes: Optional[bytes] = None
            if not need_slug_cry and cry_dst.is_file():
                cry_bytes = cry_dst.read_bytes()
            elif not need_det_cry and det_cry_dst.is_file():
                cry_bytes = det_cry_dst.read_bytes()
            else:
                cry_bytes = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=dex_id))
                if cry_bytes is None:
                    cry_bytes = http_get_bytes(POKEAPI_CRY_LEGACY_URL.format(dex_id=dex_id))
                if cry_bytes is None and dex_id in ROTOM_FORM_IDS:
                    cry_bytes = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=ROTOM_BASE_ID))
            if cry_bytes:
                if need_slug_cry:
                    cry_dst.write_bytes(cry_bytes)
                write_audio_import(project_root, cry_dst, loop=False)
                if need_det_cry:
                    det_cry_dst.write_bytes(cry_bytes)
                write_audio_import(project_root, det_cry_dst, loop=False)
                imported_cries += 1
        else:
            # Always guarantee loop=false .import sidecars stay intact
            if not Path(str(cry_dst) + ".import").is_file():
                write_audio_import(project_root, cry_dst, loop=False)
            if not Path(str(det_cry_dst) + ".import").is_file():
                write_audio_import(project_root, det_cry_dst, loop=False)

        # Optional front & shiny official sprites (prefer Gen 5 96x96 pixel sprites from Showdown for Gen 6+, fallback to PokeAPI)
        if download_sprites:
            sd_slug = CORE_LEGENDARY_DEX_IDS.get(dex_id, species_id).replace("_", "")
            front_dst = front_dir / f"{species_id}.png"
            if force or not front_dst.is_file():
                fbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5/{sd_slug}.png") if dex_id >= 650 else None
                if fbytes is None:
                    fbytes = http_get_bytes(POKEAPI_SPRITE_FRONT_URL.format(dex_id=dex_id))
                if fbytes:
                    front_dst.write_bytes(fbytes)
                    write_png_import(project_root, front_dst)
                    imported_sprites += 1

            shiny_dst = shiny_dir / f"{species_id}.png"
            if force or not shiny_dst.is_file():
                sbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5-shiny/{sd_slug}.png") if dex_id >= 650 else None
                if sbytes is None:
                    sbytes = http_get_bytes(POKEAPI_SPRITE_SHINY_URL.format(dex_id=dex_id))
                if sbytes:
                    shiny_dst.write_bytes(sbytes)
                    write_png_import(project_root, shiny_dst)
                    imported_sprites += 1

    wrapper = {
        "schema_version": 1,
        "source": "pokeapi",
        "species_count": len(existing_db),
        "species": dict(sorted(existing_db.items())),
    }
    out_json.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")
    return imported_species, imported_cries, imported_sprites, dex_to_species


def parse_pbs_pokemon_txt(pbs_path: Path, protected: Set[str]) -> Dict[str, dict]:
    """Parses Pokemon Essentials / Infinite Fusion PBS/pokemon.txt into normalized metadata."""
    entries: Dict[str, dict] = {}
    if not pbs_path.is_file():
        return entries

    cur_section = ""
    cur_fields: Dict[str, str] = {}

    def _flush() -> None:
        nonlocal cur_section, cur_fields
        if not cur_section and not cur_fields:
            return
        raw_name = cur_fields.get("InternalName", cur_fields.get("Name", cur_section))
        sid = normalize_id(raw_name)
        if sid and sid not in protected:
            rec: Dict[str, object] = {"species_id": sid}
            if cur_section.isdigit():
                rec["pif_dex_id"] = int(cur_section)
            if "Name" in cur_fields:
                rec["display_name"] = cur_fields["Name"].strip()
            types: List[str] = []
            for tk in ("Type1", "Type2"):
                tv = cur_fields.get(tk, "").strip()
                if tv:
                    types.append(tv.capitalize())
            if "Types" in cur_fields:
                types = [t.strip().capitalize() for t in cur_fields["Types"].split(",") if t.strip()]
            if types:
                rec["types"] = types
            if "BaseStats" in cur_fields:
                nums = [int(x.strip()) for x in cur_fields["BaseStats"].split(",") if x.strip().isdigit()]
                if len(nums) >= 6:
                    # Essentials order: HP, Atk, Def, Speed, SpAtk, SpDef
                    rec["base_stats"] = {
                        "hp": nums[0],
                        "atk": nums[1],
                        "def": nums[2],
                        "spd": nums[3],
                        "sp_atk": nums[4],
                        "sp_def": nums[5],
                    }
            if "Abilities" in cur_fields:
                rec["abilities"] = [normalize_id(a) for a in cur_fields["Abilities"].split(",") if a.strip()]
            if "HiddenAbility" in cur_fields or "HiddenAbilities" in cur_fields:
                ha = cur_fields.get("HiddenAbility", cur_fields.get("HiddenAbilities", ""))
                rec["hidden_ability"] = normalize_id(ha.split(",")[0]) if ha else ""
            entries[sid] = rec
        cur_section = ""
        cur_fields = {}

    for line in pbs_path.read_text(encoding="utf-8", errors="replace").splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if s.startswith("[") and s.endswith("]"):
            _flush()
            cur_section = s[1:-1].strip()
        elif "=" in s:
            k, v = s.split("=", 1)
            cur_fields[k.strip()] = v.strip()
    _flush()
    return entries


def parse_pbs_moves_txt(pbs_path: Path) -> Dict[str, dict]:
    """Parses Pokemon Essentials / Infinite Fusion PBS/moves.txt (both CSV & v20 INI styles)."""
    moves: Dict[str, dict] = {}
    if not pbs_path.is_file():
        return moves

    cur_section = ""
    cur_fields: Dict[str, str] = {}

    def _flush_ini() -> None:
        nonlocal cur_section, cur_fields
        if not cur_section:
            return
        mid = normalize_id(cur_section)
        if mid:
            moves[mid] = {
                "move_id": mid,
                "display_name": cur_fields.get("Name", mid.replace("_", " ").title()),
                "type": cur_fields.get("Type", "Normal").capitalize(),
                "category": cur_fields.get("Category", "Physical"),
                "power": int(cur_fields.get("Power", "0")) if cur_fields.get("Power", "0").isdigit() else 0,
                "accuracy": int(cur_fields.get("Accuracy", "100")) if cur_fields.get("Accuracy", "100").isdigit() else 100,
                "pp": int(cur_fields.get("TotalPP", "15")) if cur_fields.get("TotalPP", "15").isdigit() else 15,
            }
        cur_section = ""
        cur_fields = {}

    for line in pbs_path.read_text(encoding="utf-8", errors="replace").splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if s.startswith("[") and s.endswith("]"):
            _flush_ini()
            cur_section = s[1:-1].strip()
        elif cur_section and "=" in s:
            k, v = s.split("=", 1)
            cur_fields[k.strip()] = v.strip()
        elif not cur_section and "," in s:
            # Essentials v18 CSV format: ID,INTERNALNAME,DisplayName,FunctionCode,Power,Type,Category,Accuracy,PP,...
            parts = [p.strip() for p in s.split(",")]
            if len(parts) >= 9 and parts[0].isdigit():
                mid = normalize_id(parts[1])
                if mid:
                    moves[mid] = {
                        "pif_move_id": int(parts[0]),
                        "move_id": mid,
                        "display_name": parts[2],
                        "power": int(parts[4]) if parts[4].isdigit() else 0,
                        "type": parts[5].capitalize(),
                        "category": parts[6],
                        "accuracy": int(parts[7]) if parts[7].isdigit() else 100,
                        "pp": int(parts[8]) if parts[8].isdigit() else 15,
                    }
    _flush_ini()
    return moves


def sync_from_pif_dir(
    project_root: Path,
    pif_dir: Path,
    protected: Set[str],
    dex_to_species: Dict[int, str],
    force: bool,
    all_bgm: bool = False,
) -> Dict[str, int]:
    """Imports SFX (with Shiny -> shiny_sparkle_chime), BGM, fallback Cries, and PBS overrides from PIF."""
    stats = {"sfx": 0, "bgm": 0, "cries": 0, "pif_pokemon": 0, "pif_moves": 0, "shiny_mapped": 0}
    if not pif_dir.is_dir():
        print(f"[WARN] Infinite Fusion folder not found: {pif_dir}", file=sys.stderr)
        return stats

    sfx_out = project_root / "assets" / "audio" / "sfx"
    bgm_out = project_root / "assets" / "audio" / "bgm"
    cries_out = project_root / "assets" / "audio" / "cries"
    sfx_out.mkdir(parents=True, exist_ok=True)
    bgm_out.mkdir(parents=True, exist_ok=True)
    cries_out.mkdir(parents=True, exist_ok=True)

    # 1. Audio/SE -> Core Battle/UI SFX + Automatic Shiny.* -> shiny_sparkle_chime.<ext>
    se_dir = pif_dir / "Audio" / "SE"
    if se_dir.is_dir():
        for f in sorted(se_dir.iterdir()):
            if not f.is_file() or f.suffix.lower() not in AUDIO_EXTS:
                continue
            stem_lower = f.stem.strip().lower()
            target_stem: Optional[str] = None
            if "shiny" in stem_lower:
                target_stem = "shiny_sparkle_chime"
            elif stem_lower in PIF_CORE_SFX_MAP:
                target_stem = PIF_CORE_SFX_MAP[stem_lower]
            else:
                for key_pat, mapped in PIF_CORE_SFX_MAP.items():
                    if stem_lower == key_pat or (key_pat != "shiny" and stem_lower.startswith(key_pat)):
                        target_stem = mapped
                        break
                if not target_stem and any(kw in stem_lower for kw in PIF_SFX_KEYWORDS):
                    norm_sfx = normalize_id(f.stem)
                    if norm_sfx:
                        target_stem = f"pif_{norm_sfx}"
            if not target_stem:
                continue
            dst = sfx_out / f"{target_stem}{f.suffix.lower()}"
            # Always map official PIF Shiny.* into shiny_sparkle_chime.<ext> so MesozoicVFXManager uses the real chime
            if force or not dst.is_file() or target_stem == "shiny_sparkle_chime":
                shutil.copy2(f, dst)
                write_audio_import(project_root, dst, loop=False)
                stats["sfx"] += 1
                if target_stem == "shiny_sparkle_chime":
                    stats["shiny_mapped"] = 1
                    print(f"[OK] Mapped shiny chime: {f.name} -> {dst.name}")

    # 2. Audio/BGM -> Battle / Wild / Legendary BGM Tracks (or all tracks with --all-bgm, loop=true)
    bgm_dir = pif_dir / "Audio" / "BGM"
    if bgm_dir.is_dir():
        for f in sorted(bgm_dir.iterdir()):
            if not f.is_file() or f.suffix.lower() not in AUDIO_EXTS:
                continue
            low = f.stem.lower()
            if not all_bgm and not any(kw in low for kw in PIF_BGM_KEYWORDS):
                continue
            norm = normalize_id(f.stem)
            if not norm:
                continue
            dst = bgm_out / f"pif_{norm}{f.suffix.lower()}"
            if force or not dst.is_file():
                shutil.copy2(f, dst)
                write_audio_import(project_root, dst, loop=True)
                stats["bgm"] += 1

    # 3. Audio/SE/Cries -> Offline fallback cries (loop=false, never overwrite protected originals)
    pif_cries_dir = se_dir / "Cries"
    if pif_cries_dir.is_dir():
        for f in sorted(pif_cries_dir.iterdir()):
            if not f.is_file() or f.suffix.lower() not in AUDIO_EXTS:
                continue
            stem_raw = re.sub(r"cry$", "", f.stem.strip(), flags=re.IGNORECASE).strip("_- ")
            species_key = ""
            if stem_raw.isdigit():
                dex_num = int(stem_raw)
                species_key = dex_to_species.get(dex_num, f"dex_{dex_num:03d}")
            else:
                species_key = normalize_id(stem_raw)
            if not species_key or species_key in protected:
                continue
            dst = cries_out / f"{species_key}{f.suffix.lower()}"
            if force or not dst.is_file():
                shutil.copy2(f, dst)
                write_audio_import(project_root, dst, loop=False)
                stats["cries"] += 1

    # 4. PBS/pokemon.txt & PBS/moves.txt -> res://data/imported_pif_overrides.json
    pbs_dir = pif_dir / "PBS"
    if pbs_dir.is_dir():
        pif_pokemon = parse_pbs_pokemon_txt(pbs_dir / "pokemon.txt", protected)
        pif_moves = parse_pbs_moves_txt(pbs_dir / "moves.txt")
        stats["pif_pokemon"] = len(pif_pokemon)
        stats["pif_moves"] = len(pif_moves)
        if pif_pokemon or pif_moves:
            out_pif = project_root / "data" / "imported_pif_overrides.json"
            out_pif.parent.mkdir(parents=True, exist_ok=True)
            payload = {
                "schema_version": 1,
                "source_pif_dir": str(pif_dir),
                "pokemon_count": len(pif_pokemon),
                "moves_count": len(pif_moves),
                "pokemon": pif_pokemon,
                "moves": pif_moves,
            }
            out_pif.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")

    return stats


def find_godot_binary(explicit: Optional[str]) -> Optional[str]:
    if explicit and Path(explicit).is_file():
        return explicit
    local_app = os.environ.get("LOCALAPPDATA", "")
    if local_app:
        winget_dir = Path(local_app) / "Microsoft" / "WinGet" / "Packages"
        if winget_dir.is_dir():
            for cand in sorted(winget_dir.rglob("*Godot*console*.exe"), reverse=True):
                return str(cand)
    return shutil.which("godot")


def sync_legendary_official_cries(
    project_root: Path,
    dex_ids: Iterable[int],
    force: bool = False,
) -> Tuple[int, int]:
    """
    Guarantees official .ogg cries for all Legendary National Dex IDs (#150 Mewtwo, #384 Rayquaza,
    #487 Giratina, #493 Arceus, plus all configured legendaries) exist as deterministic
    `res://assets/audio/cries/cry_<dex_id>.ogg` (plus `<species_id>.ogg`) with `loop=false` .import files.
    """
    cries_dir = project_root / "assets" / "audio" / "cries"
    cries_dir.mkdir(parents=True, exist_ok=True)
    sfx_dir = project_root / "assets" / "audio" / "sfx"
    sfx_dir.mkdir(parents=True, exist_ok=True)

    synced = 0
    verified = 0
    for dex_id in sorted(set(int(d) for d in dex_ids if int(d) > 0)):
        slug = CORE_LEGENDARY_DEX_IDS.get(dex_id, "")
        det_dst = cries_dir / f"cry_{dex_id}.ogg"
        slug_dst = (cries_dir / f"{slug}.ogg") if slug else None
        cry_bytes: Optional[bytes] = None

        if force or not det_dst.is_file():
            if not force and slug_dst and slug_dst.is_file() and slug_dst.stat().st_size > 128:
                cry_bytes = slug_dst.read_bytes()
            else:
                cry_bytes = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=dex_id))
                if cry_bytes is None:
                    cry_bytes = http_get_bytes(POKEAPI_CRY_LEGACY_URL.format(dex_id=dex_id))
            if cry_bytes:
                det_dst.write_bytes(cry_bytes)
                synced += 1
                if slug_dst and (force or not slug_dst.is_file()):
                    slug_dst.write_bytes(cry_bytes)
        if det_dst.is_file() and det_dst.stat().st_size > 128:
            write_audio_import(project_root, det_dst, loop=False)
            verified += 1
        if slug_dst and slug_dst.is_file() and slug_dst.stat().st_size > 128:
            write_audio_import(project_root, slug_dst, loop=False)

    # Guarantee shiny_sparkle_chime.* .import sidecars strictly enforce loop=false
    for ext in AUDIO_EXTS:
        chime_p = sfx_dir / f"shiny_sparkle_chime{ext}"
        if chime_p.is_file():
            write_audio_import(project_root, chime_p, loop=False)

    # Sync Necrozma alternate form official .ogg cries (10155 Dusk Mane, 10156 Dawn Wings, 10157 Ultra)
    for form_dex, spec in NECROZMA_FORM_SPECS.items():
        form_dst = cries_dir / f"{spec['cry_stem']}.ogg"
        form_slug_dst = cries_dir / f"{spec['slug']}.ogg"
        if force or not form_dst.is_file():
            fb = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=form_dex))
            if fb is None:
                fb = http_get_bytes(POKEAPI_CRY_LEGACY_URL.format(dex_id=form_dex))
            if fb is None:
                fb = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=NECROZMA_BASE_ID))
            if fb:
                form_dst.write_bytes(fb)
                synced += 1
                if force or not form_slug_dst.is_file():
                    form_slug_dst.write_bytes(fb)
        if form_dst.is_file() and form_dst.stat().st_size > 128:
            write_audio_import(project_root, form_dst, loop=False)
            verified += 1
        if form_slug_dst.is_file() and form_slug_dst.stat().st_size > 128:
            write_audio_import(project_root, form_slug_dst, loop=False)

    # Sync Wave 4 Regional & Wave 5 Alternate/Primal/Origin/Fusion Form official .ogg cries
    combined_form_specs: Dict[int, Dict[str, object]] = {}
    combined_form_specs.update(WAVE4_REGIONAL_FORM_SPECS)
    combined_form_specs.update(WAVE5_ALTERNATE_FORM_SPECS)
    for form_dex, spec in combined_form_specs.items():
        cry_stem = str(spec["cry_stem"])
        slug = str(spec["slug"])
        sd_slug = str(spec.get("showdown_slug", slug.replace("_", "-")))
        fallback_dex = int(spec["fallback_dex"])
        form_dst = cries_dir / f"{cry_stem}.ogg"
        form_slug_dst = cries_dir / f"{slug}.ogg"
        form_det_dst = cries_dir / f"cry_{form_dex}.ogg"
        needs_fetch = (
            force
            or not _file_is_valid_ogg_vorbis(form_dst)
            or not _file_is_valid_ogg_vorbis(form_slug_dst)
            or not _file_is_valid_ogg_vorbis(form_det_dst)
        )
        if needs_fetch:
            fb = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=form_dex))
            if not is_valid_ogg_vorbis(fb):
                fb = http_get_bytes(f"https://play.pokemonshowdown.com/audio/cries/{sd_slug}.ogg")
            if not is_valid_ogg_vorbis(fb):
                fb = http_get_bytes(POKEAPI_CRY_LEGACY_URL.format(dex_id=form_dex))
            if not is_valid_ogg_vorbis(fb):
                fb = http_get_bytes(POKEAPI_CRY_LATEST_URL.format(dex_id=fallback_dex))
            if is_valid_ogg_vorbis(fb):
                if force or not _file_is_valid_ogg_vorbis(form_dst):
                    form_dst.write_bytes(fb)
                    synced += 1
                if force or not _file_is_valid_ogg_vorbis(form_slug_dst):
                    form_slug_dst.write_bytes(fb)
                if force or not _file_is_valid_ogg_vorbis(form_det_dst):
                    form_det_dst.write_bytes(fb)
        for p in (form_dst, form_slug_dst, form_det_dst):
            if _file_is_valid_ogg_vorbis(p):
                write_audio_import(project_root, p, loop=False)
        if _file_is_valid_ogg_vorbis(form_dst):
            verified += 1

    return synced, verified


def sync_wave5_sprites_and_metadata(project_root: Path, force: bool = False) -> Tuple[int, int]:
    """
    Guarantees all 9 Wave 5 species AND all 11 major Alternate/Primal/Origin/Fusion forms have:
      1. Crisp 96x96 Gen 5 pixel-art normal & shiny sprites in assets/sprites/battlers/ (lossless, zero mipmaps).
      2. Official PokeAPI base stats, types, abilities & move pools in data/imported_official_species.json (for the 9 species).
    """
    front_dir = project_root / "assets" / "sprites" / "battlers"
    shiny_dir = front_dir / "shiny"
    root_dir = project_root / "assets" / "sprites"
    front_dir.mkdir(parents=True, exist_ok=True)
    shiny_dir.mkdir(parents=True, exist_ok=True)

    out_json = project_root / "data" / "imported_official_species.json"
    existing_db: Dict[str, dict] = {}
    if out_json.is_file():
        try:
            loaded = json.loads(out_json.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                existing_db = loaded.get("species", loaded) if "species" in loaded else loaded
        except Exception:
            existing_db = {}

    sprites_synced = 0
    species_added = 0
    db_dirty = False
    stat_map_keys = {
        "hp": "hp",
        "attack": "atk",
        "defense": "def",
        "special-attack": "sp_atk",
        "special-defense": "sp_def",
        "speed": "spd",
    }

    # 1. Sync 9 Wave 5 Species (sprites + official PokeAPI metadata)
    for slug, spec in WAVE5_SPECIES_SPECS.items():
        dex_id = int(spec["dex_id"])
        pokeapi_id = int(spec["pokeapi_id"])
        sd_slug = str(spec["showdown_slug"])
        disp_name = str(spec["display_name"])

        front_dst = front_dir / f"{slug}.png"
        shiny_dst = shiny_dir / f"{slug}.png"
        if force or not front_dst.is_file():
            fbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5/{sd_slug}.png")
            if fbytes is None:
                fbytes = http_get_bytes(POKEAPI_SPRITE_FRONT_URL.format(dex_id=pokeapi_id))
            if fbytes:
                front_dst.write_bytes(fbytes)
                write_png_import(project_root, front_dst)
                sprites_synced += 1
        elif not Path(str(front_dst) + ".import").is_file():
            write_png_import(project_root, front_dst)

        if force or not shiny_dst.is_file():
            sbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5-shiny/{sd_slug}.png")
            if sbytes is None:
                sbytes = http_get_bytes(POKEAPI_SPRITE_SHINY_URL.format(dex_id=pokeapi_id))
            if sbytes:
                shiny_dst.write_bytes(sbytes)
                write_png_import(project_root, shiny_dst)
                sprites_synced += 1
        elif not Path(str(shiny_dst) + ".import").is_file():
            write_png_import(project_root, shiny_dst)

        if force or slug not in existing_db:
            raw_bytes = http_get_bytes(POKEAPI_POKEMON_URL.format(dex_id=pokeapi_id))
            if raw_bytes:
                try:
                    payload = json.loads(raw_bytes.decode("utf-8"))
                    base_stats: Dict[str, int] = {}
                    for st in payload.get("stats", []):
                        sname = stat_map_keys.get(str((st.get("stat") or {}).get("name", "")))
                        if sname:
                            base_stats[sname] = int(st.get("base_stat", 50))
                    types = [
                        str((t.get("type") or {}).get("name", "normal")).capitalize()
                        for t in sorted(payload.get("types", []), key=lambda x: int(x.get("slot", 99)))
                    ]
                    abilities: List[str] = []
                    hidden_ability = ""
                    for ab in sorted(payload.get("abilities", []), key=lambda x: int(x.get("slot", 99))):
                        aname = normalize_id(str((ab.get("ability") or {}).get("name", "")))
                        if not aname:
                            continue
                        if bool(ab.get("is_hidden", False)):
                            hidden_ability = aname
                        elif aname not in abilities:
                            abilities.append(aname)
                    move_pool: List[str] = []
                    for mv in payload.get("moves", []):
                        mname = normalize_id(str((mv.get("move") or {}).get("name", "")))
                        if mname and mname not in move_pool:
                            move_pool.append(mname)
                    existing_db[slug] = {
                        "dex_id": dex_id,
                        "national_dex_id": dex_id,
                        "species_id": slug,
                        "display_name": disp_name,
                        "types": types or ["Normal"],
                        "base_stats": base_stats,
                        "abilities": abilities,
                        "hidden_ability": hidden_ability,
                        "height_dm": int(payload.get("height", 10)),
                        "weight_hg": int(payload.get("weight", 100)),
                        "moves": move_pool,
                    }
                    species_added += 1
                    db_dirty = True
                except Exception as exc:
                    print(f"[WARN] Wave 5 metadata parse failed for {slug}: {exc}", file=sys.stderr)

    # 2. Sync all 11 Wave 5 Major Alternate, Primal, Origin & Fusion Form Gen 5 sprites
    for form_dex, spec in WAVE5_ALTERNATE_FORM_SPECS.items():
        slug = str(spec["slug"])
        sd_slug = str(spec["showdown_slug"])
        front_dst = front_dir / f"{slug}.png"
        shiny_dst = shiny_dir / f"{slug}.png"
        root_dst = root_dir / f"{slug}.png"

        if force or not front_dst.is_file():
            fbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5/{sd_slug}.png")
            if fbytes is None:
                fbytes = http_get_bytes(POKEAPI_SPRITE_FRONT_URL.format(dex_id=form_dex))
            if fbytes:
                front_dst.write_bytes(fbytes)
                write_png_import(project_root, front_dst)
                root_dst.write_bytes(fbytes)
                write_png_import(project_root, root_dst)
                sprites_synced += 1
        elif not Path(str(front_dst) + ".import").is_file():
            write_png_import(project_root, front_dst)

        if force or not shiny_dst.is_file():
            sbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5-shiny/{sd_slug}.png")
            if sbytes is None:
                sbytes = http_get_bytes(POKEAPI_SPRITE_SHINY_URL.format(dex_id=form_dex))
            if sbytes:
                shiny_dst.write_bytes(sbytes)
                write_png_import(project_root, shiny_dst)
                sprites_synced += 1
        elif not Path(str(shiny_dst) + ".import").is_file():
            write_png_import(project_root, shiny_dst)

    if db_dirty:
        wrapper = {
            "schema_version": 1,
            "source": "pokeapi",
            "species_count": len(existing_db),
            "species": dict(sorted(existing_db.items())),
        }
        out_json.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")

    return sprites_synced, species_added


def sync_wave4_sprites_and_metadata(project_root: Path, force: bool = False) -> Tuple[int, int]:
    """
    Guarantees all 40 Wave 4 Completionist species have:
      1. Crisp 96x96 Gen 5 pixel-art normal & shiny sprites in assets/sprites/battlers/ (lossless, zero mipmaps).
      2. Official PokeAPI base stats, types, abilities & move pools in data/imported_official_species.json.
    """
    front_dir = project_root / "assets" / "sprites" / "battlers"
    shiny_dir = front_dir / "shiny"
    front_dir.mkdir(parents=True, exist_ok=True)
    shiny_dir.mkdir(parents=True, exist_ok=True)

    out_json = project_root / "data" / "imported_official_species.json"
    existing_db: Dict[str, dict] = {}
    if out_json.is_file():
        try:
            loaded = json.loads(out_json.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                existing_db = loaded.get("species", loaded) if "species" in loaded else loaded
        except Exception:
            existing_db = {}

    sprites_synced = 0
    species_added = 0
    db_dirty = False

    stat_map_keys = {
        "hp": "hp",
        "attack": "atk",
        "defense": "def",
        "special-attack": "sp_atk",
        "special-defense": "sp_def",
        "speed": "spd",
    }

    for slug, spec in WAVE4_ROSTER_SPECS.items():
        dex_id = int(spec["dex_id"])
        pokeapi_id = int(spec["pokeapi_id"])
        sd_slug = str(spec["showdown_slug"])
        disp_name = str(spec["display_name"])

        front_dst = front_dir / f"{slug}.png"
        shiny_dst = shiny_dir / f"{slug}.png"

        if force or not front_dst.is_file():
            fbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5/{sd_slug}.png")
            if fbytes is None:
                fbytes = http_get_bytes(POKEAPI_SPRITE_FRONT_URL.format(dex_id=pokeapi_id))
            if fbytes:
                front_dst.write_bytes(fbytes)
                write_png_import(project_root, front_dst)
                sprites_synced += 1
        elif not Path(str(front_dst) + ".import").is_file():
            write_png_import(project_root, front_dst)

        if force or not shiny_dst.is_file():
            sbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5-shiny/{sd_slug}.png")
            if sbytes is None:
                sbytes = http_get_bytes(POKEAPI_SPRITE_SHINY_URL.format(dex_id=pokeapi_id))
            if sbytes:
                shiny_dst.write_bytes(sbytes)
                write_png_import(project_root, shiny_dst)
                sprites_synced += 1
        elif not Path(str(shiny_dst) + ".import").is_file():
            write_png_import(project_root, shiny_dst)

        if force or slug not in existing_db:
            raw_bytes = http_get_bytes(POKEAPI_POKEMON_URL.format(dex_id=pokeapi_id))
            if raw_bytes:
                try:
                    payload = json.loads(raw_bytes.decode("utf-8"))
                    base_stats: Dict[str, int] = {}
                    for st in payload.get("stats", []):
                        sname = stat_map_keys.get(str((st.get("stat") or {}).get("name", "")))
                        if sname:
                            base_stats[sname] = int(st.get("base_stat", 50))
                    types = [
                        str((t.get("type") or {}).get("name", "normal")).capitalize()
                        for t in sorted(payload.get("types", []), key=lambda x: int(x.get("slot", 99)))
                    ]
                    abilities: List[str] = []
                    hidden_ability = ""
                    for ab in sorted(payload.get("abilities", []), key=lambda x: int(x.get("slot", 99))):
                        aname = normalize_id(str((ab.get("ability") or {}).get("name", "")))
                        if not aname:
                            continue
                        if bool(ab.get("is_hidden", False)):
                            hidden_ability = aname
                        elif aname not in abilities:
                            abilities.append(aname)
                    move_pool: List[str] = []
                    for mv in payload.get("moves", []):
                        mname = normalize_id(str((mv.get("move") or {}).get("name", "")))
                        if mname and mname not in move_pool:
                            move_pool.append(mname)
                    existing_db[slug] = {
                        "dex_id": dex_id,
                        "national_dex_id": dex_id,
                        "pokeapi_form_id": pokeapi_id if pokeapi_id != dex_id else dex_id,
                        "species_id": slug,
                        "display_name": disp_name,
                        "types": types or ["Normal"],
                        "base_stats": base_stats,
                        "abilities": abilities,
                        "hidden_ability": hidden_ability,
                        "height_dm": int(payload.get("height", 10)),
                        "weight_hg": int(payload.get("weight", 100)),
                        "moves": move_pool,
                    }
                    species_added += 1
                    db_dirty = True
                except Exception as exc:
                    print(f"[WARN] Wave 4 metadata parse failed for {slug} (#{pokeapi_id}): {exc}", file=sys.stderr)

    if db_dirty:
        wrapper = {
            "schema_version": 1,
            "source": "pokeapi",
            "species_count": len(existing_db),
            "species": dict(sorted(existing_db.items())),
        }
        out_json.write_text(json.dumps(wrapper, indent=2) + "\n", encoding="utf-8")

    return sprites_synced, species_added


def sync_necrozma_form_sprites(project_root: Path, force: bool = False) -> int:
    """Downloads crisp Gen 5 96x96 normal & shiny pixel-art sprites for Dusk Mane, Dawn Wings & Ultra Necrozma."""
    front_dir = project_root / "assets" / "sprites" / "battlers"
    shiny_dir = front_dir / "shiny"
    root_dir = project_root / "assets" / "sprites"
    front_dir.mkdir(parents=True, exist_ok=True)
    shiny_dir.mkdir(parents=True, exist_ok=True)

    synced = 0
    for form_dex, spec in NECROZMA_FORM_SPECS.items():
        slug = spec["slug"]
        sd_slug = spec["showdown_slug"]
        front_dst = front_dir / f"{slug}.png"
        shiny_dst = shiny_dir / f"{slug}.png"
        root_dst = root_dir / f"{slug}.png"

        if force or not front_dst.is_file():
            fbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5/{sd_slug}.png")
            if fbytes is None:
                fbytes = http_get_bytes(POKEAPI_SPRITE_FRONT_URL.format(dex_id=form_dex))
            if fbytes:
                front_dst.write_bytes(fbytes)
                write_png_import(project_root, front_dst)
                root_dst.write_bytes(fbytes)
                write_png_import(project_root, root_dst)
                synced += 1
        if force or not shiny_dst.is_file():
            sbytes = http_get_bytes(f"https://play.pokemonshowdown.com/sprites/gen5-shiny/{sd_slug}.png")
            if sbytes is None:
                sbytes = http_get_bytes(POKEAPI_SPRITE_SHINY_URL.format(dex_id=form_dex))
            if sbytes:
                shiny_dst.write_bytes(sbytes)
                write_png_import(project_root, shiny_dst)
                synced += 1
    return synced


def collect_configured_legendary_dex_ids(project_root: Path) -> List[int]:
    """Dynamically collects all legendary, mythical, UB, paradox & regional form dex IDs from
    data/original_legendaries.json and data/legendary_canon_domains.json (plus CORE_LEGENDARY_DEX_IDS)."""
    found: Set[int] = set(CORE_LEGENDARY_DEX_IDS.keys())
    for rel in ("data/original_legendaries.json", "data/legendary_canon_domains.json"):
        p = project_root / rel
        if not p.is_file():
            continue
        try:
            raw = json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            continue

        def _walk(obj: object) -> None:
            if isinstance(obj, dict):
                for key in ("national_dex_id", "dex_id", "pokeapi_form_id"):
                    nd = obj.get(key)
                    if isinstance(nd, int) and (1 <= nd <= 1025 or 10001 <= nd <= 10300):
                        found.add(nd)
                extra = obj.get("extra_form_cry_ids")
                if isinstance(extra, list):
                    for ex in extra:
                        if isinstance(ex, int) and (1 <= ex <= 1025 or 10001 <= ex <= 10300):
                            found.add(ex)
                for v in obj.values():
                    _walk(v)
            elif isinstance(obj, list):
                for it in obj:
                    _walk(it)

        _walk(raw)
    return sorted(found)


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(
        description="Amber Epoch External Pokemon Asset & Data Bulk Importer (PokeAPI + Infinite Fusion)"
    )
    parser.add_argument("--project-root", default=str(DEFAULT_PROJECT_ROOT), help="Godot project root directory")
    parser.add_argument("--pif-dir", default="", help="Path to local Pokemon Infinite Fusion (or infinitefusion-e18) folder")
    parser.add_argument("--dex-ids", default="", help='National Dex IDs/ranges, e.g. "1-151,249-251,382-386"')
    parser.add_argument("--from-roster", default="", help="Path to roster JSON manifest (supports res://...)")
    parser.add_argument(
        "--with-sprites",
        "--download-sprites",
        dest="download_sprites",
        action="store_true",
        help="Also download official front & shiny PNG sprites from PokeAPI",
    )
    parser.add_argument("--delay", type=float, default=0.1, help="Delay (seconds) between PokeAPI requests")
    parser.add_argument("--all-bgm", action="store_true", help="Copy all Audio/BGM tracks from PIF instead of battle/boss/legendary subset")
    parser.add_argument("--skip-pokeapi", action="store_true", help="Skip network PokeAPI requests (offline PIF sync only)")
    parser.add_argument("--force", action="store_true", help="Overwrite existing imported files (never overwrites Amber Epoch originals)")
    parser.add_argument("--godot-import", action="store_true", help="Invoke `godot --headless --import` after syncing")
    parser.add_argument("--godot-bin", default="", help="Explicit path to Godot 4 console executable")
    args = parser.parse_args(argv)

    project_root = Path(args.project_root).resolve()
    protected = load_protected_originals(project_root)

    dex_ids: List[int] = []
    if args.dex_ids:
        dex_ids.extend(parse_dex_ids(args.dex_ids))
    if args.from_roster:
        for n in parse_roster_manifest(project_root, args.from_roster):
            if n not in dex_ids:
                dex_ids.append(n)
    if ROTOM_BASE_ID in dex_ids:
        for fid in ROTOM_FORM_IDS:
            if fid not in dex_ids:
                dex_ids.append(fid)

    # Always ensure official Legendary cries (#150 Mewtwo, #384 Rayquaza, #487 Giratina, #493 Arceus,
    # plus all configured legendaries) are synced deterministically to res://assets/audio/cries/cry_<dex_id>.ogg!
    legendary_dex_ids = collect_configured_legendary_dex_ids(project_root)

    total_species = 0
    total_cries = 0
    total_sprites = 0
    dex_to_species: Dict[int, str] = {}

    print(f"=== AMBER EPOCH ASSET SYNC ({project_root}) ===")

    if not args.skip_pokeapi:
        leg_synced, leg_verified = sync_legendary_official_cries(
            project_root=project_root,
            dex_ids=legendary_dex_ids,
            force=args.force,
        )
        total_cries += leg_synced
        expected_total_cries = len(legendary_dex_ids) + len(NECROZMA_FORM_SPECS) + len(WAVE4_REGIONAL_FORM_SPECS) + len(WAVE5_ALTERNATE_FORM_SPECS)
        print(
            f"[Legendary Cries] Newly Synced: {leg_synced} | Verified cry_<dex_id>.ogg (loop=false): "
            f"{leg_verified}/{expected_total_cries}"
        )
        nec_spr_synced = sync_necrozma_form_sprites(project_root=project_root, force=args.force and args.download_sprites)
        if nec_spr_synced > 0:
            total_sprites += nec_spr_synced
            print(f"[Necrozma Forms] Synced {nec_spr_synced} Gen 5 pixel-art normal/shiny form sprites")
        w4_spr_synced, w4_sp_added = sync_wave4_sprites_and_metadata(project_root=project_root, force=args.force and args.download_sprites)
        total_sprites += w4_spr_synced
        total_species += w4_sp_added
        if w4_spr_synced > 0 or w4_sp_added > 0:
            print(f"[Wave 4 Completionist] Synced {w4_spr_synced} Gen 5 normal/shiny sprites | Added {w4_sp_added} official species stats")
        w5_spr_synced, w5_sp_added = sync_wave5_sprites_and_metadata(project_root=project_root, force=args.force and args.download_sprites)
        total_sprites += w5_spr_synced
        total_species += w5_sp_added
        if w5_spr_synced > 0 or w5_sp_added > 0:
            print(f"[Wave 5 Final Wrap-Up] Synced {w5_spr_synced} Gen 5 normal/shiny sprites (9 species + 11 forms) | Added {w5_sp_added} official species stats")

    if dex_ids and not args.skip_pokeapi:
        total_species, total_cries, total_sprites, dex_to_species = fetch_pokeapi_species(
            project_root=project_root,
            dex_ids=dex_ids,
            protected=protected,
            download_sprites=args.download_sprites,
            force=args.force,
            rate_delay=args.delay,
        )
        print(
            f"[PokeAPI] Species: {total_species} | Cries: {total_cries} | "
            f"Sprites: {total_sprites} | Protected Guarded: {len(protected)}"
        )

    pif_stats = {"sfx": 0, "bgm": 0, "cries": 0, "pif_pokemon": 0, "pif_moves": 0, "shiny_mapped": 0}
    if args.pif_dir:
        pif_stats = sync_from_pif_dir(
            project_root=project_root,
            pif_dir=Path(args.pif_dir).resolve(),
            protected=protected,
            dex_to_species=dex_to_species,
            force=args.force,
            all_bgm=args.all_bgm,
        )
        total_cries += pif_stats["cries"]
        print(
            f"[Infinite Fusion] Shiny Chime: {pif_stats['shiny_mapped']} | SFX: {pif_stats['sfx']} | "
            f"BGM: {pif_stats['bgm']} | Fallback Cries: {pif_stats['cries']}"
        )

    print(
        f"Imported: {total_cries} cries, {pif_stats['sfx']} SFX, {total_species} species "
        f"(BGM: {pif_stats['bgm']}, Sprites: {total_sprites}, "
        f"PIF Overrides: {pif_stats['pif_pokemon']} pokemon / {pif_stats['pif_moves']} moves, "
        f"Protected Originals Guarded: {len(protected)})"
    )

    if args.godot_import:
        godot_exe = find_godot_binary(args.godot_bin or None)
        if godot_exe:
            print(f"[GODOT IMPORT] Running: {godot_exe} --headless --path {project_root} --import")
            proc = subprocess.run([godot_exe, "--headless", "--path", str(project_root), "--import"])
            return proc.returncode
        print("[WARN] --godot-import requested, but no Godot executable was found.", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
