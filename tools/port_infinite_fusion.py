#!/usr/bin/env python3
"""
Offline Porting & Infinite Fusion 2 Sprite Manifest Builder for Amber Epoch (Godot 4).

Usage:
    python tools/port_infinite_fusion.py --input <raw_dir> --output <godot_project_or_ported_dex_dir>
    python tools/port_infinite_fusion.py --input D:\\SpritePacks\\InfiniteFusion --output D:\\Amber Epoch\\amber_epoch_bw2_godot\\assets\\ported_dex

Capabilities:
  1. Ingests raw Pokemon CSV/JSON datasets OR Infinite Fusion RPG Maker `species.dat`
     (Ruby Marshal 4.8) alongside original Mesozoic species JSON into
     `<ported_dex>/species_db.json`, validating and mapping every move ID against
     `scripts/core/move_database.gd` and every ability against `battle/ability_manager.gd`.
  2. Scans raw Infinite Fusion / custom sprite packs:
       - Base sprites (`Other/BaseSprites`, `BaseSprites`, `Battlers`, `sprites/base`)
       - 2-Part Fusions (`CustomBattlers`, `sprites/fusions`, `fusions`)
       - Triple Fusions (`Other/Triples`, `Triples`, `sprites/triples`, plus any
         `id1.id2.id3*.png` found in `CustomBattlers`)
     Classifies `^(\\d+)\\.(\\d+)\\.(\\d+)\\.png$` as primary triple fusion sprites and
     `^(\\d+)\\.(\\d+)\\.(\\d+)([a-z]+|_\\w+)\\.png$` as alt variants appended to `alts`.
  3. Downscales `288x288` (or oversized) sprites to `96x96` using `PIL.Image.NEAREST`
     in parallel across CPU cores, writes `.gdignore` in `<ported_dex>/sprites/` so Godot
     never stalls trying to import hundreds of thousands of `.ctex` files while
     `PortedDexLoader` loads them on demand via its bounded 128-entry LRU cache.
  4. Emits `<ported_dex>/fusion_manifest.json` (`pairs` + `triple_fusions` + artist credits).
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import re
import shutil
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path
from typing import Any, Dict, List, Optional, Set, Tuple

try:
    from PIL import Image, ImageFile  # type: ignore

    ImageFile.LOAD_TRUNCATED_IMAGES = True
    HAS_PILLOW = True
except ImportError:
    Image = None  # type: ignore
    ImageFile = None  # type: ignore
    HAS_PILLOW = False


PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

TAG_SUFFIX_RE = re.compile(r"^(?P<base>.+?)_(?P<tag>badass|apex|ref|reference)(?P<tag_num>\d+)?$", re.IGNORECASE)
TOKEN_RE = re.compile(r"^[a-z0-9_]+$", re.IGNORECASE)
NUMERIC_ALT_RE = re.compile(r"^(?P<num>\d+)(?P<alt>[a-z]{1,3}\d*)$", re.IGNORECASE)

# Explicit Triple Fusion filename regexes (as specified)
TRIPLE_PRIMARY_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)\.png$", re.IGNORECASE)
TRIPLE_ALT_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)([a-z]+|_\w+)\.png$", re.IGNORECASE)
TRIPLE_SLUG_RE = re.compile(r"^([a-z][a-z0-9_]*)\.([a-z][a-z0-9_]*)\.([a-z][a-z0-9_]*?)(_[a-z0-9_]+)?\.png$", re.IGNORECASE)

BASE_PRIMARY_RE = re.compile(r"^(\d+)\.png$", re.IGNORECASE)
BASE_ALT_RE = re.compile(r"^(\d+)([a-z]+|_\w+)\.png$", re.IGNORECASE)

MOVE_REG_RE = re.compile(r'_reg\(\s*"([a-z0-9_]+)"')
ABILITY_DEF_RE = re.compile(r'^\t"([a-z0-9_]+)":\s*\{', re.MULTILINE)

# Type-accurate fallback learnsets & abilities guaranteed to exist in MoveDatabase & AbilityManager
TYPE_FALLBACK_MOVES: Dict[str, List[Tuple[int, str]]] = {
    "Normal":   [(1, "tackle"), (10, "quick_attack"), (22, "slash"), (34, "body_slam"), (46, "hyper_voice"), (56, "double_edge")],
    "Fire":     [(1, "ember"), (14, "flame_charge"), (26, "flamethrower"), (38, "will_o_wisp"), (48, "fire_blast"), (58, "flare_blitz")],
    "Water":    [(1, "water_gun"), (14, "aqua_jet"), (26, "scald"), (36, "surf"), (48, "liquidation"), (58, "hydro_pump")],
    "Grass":    [(1, "vine_whip"), (14, "synthesis"), (26, "giga_drain"), (36, "leaf_blade"), (48, "energy_ball"), (58, "solar_beam")],
    "Electric": [(1, "thunder_shock"), (14, "volt_switch"), (26, "thunder_wave"), (36, "thunderbolt"), (48, "discharge"), (58, "thunder")],
    "Ice":      [(1, "ice_shard"), (16, "icy_wind"), (28, "frost_breath"), (38, "ice_beam"), (48, "icicle_crash"), (58, "blizzard")],
    "Fighting": [(1, "mach_punch"), (16, "brick_break"), (28, "drain_punch"), (38, "aura_sphere"), (48, "bulk_up"), (58, "close_combat")],
    "Poison":   [(1, "poison_sting"), (16, "toxic"), (28, "venoshock"), (38, "sludge_bomb"), (48, "poison_jab"), (58, "gunk_shot")],
    "Ground":   [(1, "mud_shot"), (16, "bulldoze"), (28, "dig"), (38, "earth_power"), (48, "stealth_rock"), (58, "earthquake")],
    "Flying":   [(1, "quick_attack"), (16, "aerial_ace"), (28, "air_slash"), (38, "roost"), (48, "brave_bird"), (58, "hurricane")],
    "Psychic":  [(1, "psybeam"), (16, "calm_mind"), (28, "psyshock"), (38, "psychic"), (48, "zen_headbutt"), (58, "recover")],
    "Bug":      [(1, "bug_bite"), (16, "u_turn"), (28, "x_scissor"), (38, "bug_buzz"), (48, "quiver_dance"), (58, "leech_life")],
    "Rock":     [(1, "rock_throw"), (16, "stealth_rock"), (28, "rock_blast"), (38, "rock_slide"), (48, "power_gem"), (58, "stone_edge")],
    "Ghost":    [(1, "shadow_sneak"), (16, "will_o_wisp"), (28, "hex"), (38, "shadow_claw"), (48, "shadow_ball"), (58, "phantom_force")],
    "Dragon":   [(1, "dragon_breath"), (18, "dragon_claw"), (30, "dragon_pulse"), (42, "dragon_dance"), (52, "outrage"), (62, "draco_meteor")],
    "Dark":     [(1, "bite"), (16, "snarl"), (28, "knock_off"), (38, "crunch"), (48, "dark_pulse"), (58, "nasty_plot")],
    "Steel":    [(1, "bullet_punch"), (16, "iron_defense"), (28, "iron_head"), (38, "flash_cannon"), (48, "stealth_rock"), (58, "meteor_mash")],
    "Fairy":    [(1, "disarming_voice"), (16, "draining_kiss"), (28, "dazzling_gleam"), (38, "play_rough"), (48, "calm_mind"), (58, "moonblast")],
}

TYPE_FALLBACK_ABILITIES: Dict[str, Tuple[str, str]] = {
    "Normal":   ("technician", "adaptability"),
    "Fire":     ("blaze", "drought"),
    "Water":    ("torrent", "drizzle"),
    "Grass":    ("overgrow", "chlorophyll"),
    "Electric": ("volt_absorb", "electric_surge"),
    "Ice":      ("snow_warning", "slush_rush"),
    "Fighting": ("moxie", "intimidate"),
    "Poison":   ("infiltrator", "regenerator"),
    "Ground":   ("sand_rush", "earth_eater"),
    "Flying":   ("gale_wings", "multiscale"),
    "Psychic":  ("magic_guard", "psychic_surge"),
    "Bug":      ("technician", "skill_link"),
    "Rock":     ("sturdy", "sand_stream"),
    "Ghost":    ("infiltrator", "levitate"),
    "Dragon":   ("intimidate", "multiscale"),
    "Dark":     ("prankster", "moxie"),
    "Steel":    ("clear_body", "sturdy"),
    "Fairy":    ("misty_surge", "magic_guard"),
}

LEGENDARY_SLUGS: Set[str] = {
    "articuno", "zapdos", "moltres", "mewtwo", "raikou", "entei", "suicune",
    "lugia", "ho_oh", "regirock", "regice", "registeel", "latias", "latios",
    "kyogre", "groudon", "rayquaza", "uxie", "mesprit", "azelf", "dialga",
    "palkia", "heatran", "regigigas", "giratina", "cresselia", "cobalion",
    "terrakion", "virizion", "tornadus", "thundurus", "reshiram", "zekrom",
    "landorus", "kyurem", "xerneas", "yveltal", "zygarde", "necrozma",
}

MYTHICAL_SLUGS: Set[str] = {
    "mew", "celebi", "jirachi", "deoxys", "phione", "manaphy", "darkrai",
    "shaymin", "arceus", "victini", "keldeo", "meloetta", "genesect", "diancie",
    "hoopa", "volcanion", "magearna", "marshadow", "zeraora",
}


class RubyMarshalReader:
    """Zero-dependency Ruby Marshal 4.8 decoder for RPG Maker / Pokemon Essentials species.dat."""

    def __init__(self, data: bytes) -> None:
        self.data = data
        self.pos = 0
        self.symbols: List[str] = []
        self.objects: List[Any] = []

    def _read_byte(self) -> int:
        b = self.data[self.pos]
        self.pos += 1
        return b

    def _read_bytes(self, n: int) -> bytes:
        s = self.data[self.pos : self.pos + n]
        self.pos += n
        return s

    def _read_int(self) -> int:
        c = self._read_byte()
        if c == 0:
            return 0
        if c > 127:
            c -= 256
        if 5 <= c <= 127:
            return c - 5
        if -128 <= c <= -5:
            return c + 5
        if c > 0:
            val = 0
            for i in range(c):
                val |= self._read_byte() << (8 * i)
            return val
        n = -c
        val = -1
        for i in range(n):
            val &= ~(0xFF << (8 * i))
            val |= self._read_byte() << (8 * i)
        return val

    def load(self) -> Any:
        ver = self._read_bytes(2)
        if ver != b"\x04\x08":
            raise ValueError(f"Unsupported Ruby Marshal version: {ver!r}")
        return self._read()

    def _read(self) -> Any:
        t = chr(self._read_byte())
        if t == "0":
            return None
        if t == "T":
            return True
        if t == "F":
            return False
        if t == "i":
            return self._read_int()
        if t == "f":
            n = self._read_int()
            s = self._read_bytes(n).decode("ascii", errors="replace").split("\x00")[0]
            try:
                val = float(s)
            except ValueError:
                val = 0.0
            self.objects.append(val)
            return val
        if t == ":":
            n = self._read_int()
            sym = self._read_bytes(n).decode("utf-8", errors="replace")
            self.symbols.append(sym)
            return sym
        if t == ";":
            return self.symbols[self._read_int()]
        if t == "@":
            return self.objects[self._read_int()]
        if t == '"':
            n = self._read_int()
            s = self._read_bytes(n).decode("utf-8", errors="replace")
            self.objects.append(s)
            return s
        if t == "I":
            obj = self._read()
            iv_n = self._read_int()
            for _ in range(iv_n):
                self._read()
                self._read()
            return obj
        if t == "[":
            n = self._read_int()
            arr: List[Any] = []
            self.objects.append(arr)
            for _ in range(n):
                arr.append(self._read())
            return arr
        if t in ("{", "}"):
            n = self._read_int()
            d: Dict[Any, Any] = {}
            self.objects.append(d)
            for _ in range(n):
                k = self._read()
                v = self._read()
                d[k] = v
            if t == "}":
                self._read()
            return d
        if t == "o":
            cls = self._read()
            obj: Dict[str, Any] = {"__class__": cls}
            self.objects.append(obj)
            iv_n = self._read_int()
            for _ in range(iv_n):
                k = self._read()
                v = self._read()
                obj[str(k)] = v
            return obj
        if t == "u":
            cls = self._read()
            n = self._read_int()
            raw = self._read_bytes(n)
            obj_u = {"__user__": cls, "bytes": len(raw)}
            self.objects.append(obj_u)
            return obj_u
        if t == "l":
            sign = chr(self._read_byte())
            n = self._read_int() * 2
            val_i = int.from_bytes(self._read_bytes(n), "little")
            if sign == "-":
                val_i = -val_i
            self.objects.append(val_i)
            return val_i
        if t in ("c", "m", "M"):
            n = self._read_int()
            s = self._read_bytes(n).decode("utf-8", errors="replace")
            self.objects.append(s)
            return s
        raise ValueError(f"Unsupported Marshal tag {t!r} at byte {self.pos - 1}")


def resolve_project_and_ported_dirs(output_arg: Path) -> Tuple[Path, Path]:
    """Accept either the Godot project root OR <project>/assets/ported_dex cleanly."""
    out = output_arg.resolve()
    if (out / "project.godot").is_file():
        return out, out / "assets" / "ported_dex"
    if out.name.lower() == "ported_dex" and out.parent.name.lower() == "assets":
        proj = out.parent.parent
        return proj, out
    # Walk upward looking for project.godot
    for anc in out.parents:
        if (anc / "project.godot").is_file():
            return anc, out if out.name.lower() == "ported_dex" else anc / "assets" / "ported_dex"
    return out, out / "assets" / "ported_dex"


def extract_valid_move_ids(project_dir: Path) -> Set[str]:
    """Parse MoveDatabase (scripts/core/move_database.gd) for all registered move IDs."""
    move_db_path = project_dir / "scripts" / "core" / "move_database.gd"
    if not move_db_path.is_file():
        return set()
    content = move_db_path.read_text(encoding="utf-8", errors="replace")
    return {m.group(1).strip().lower() for m in MOVE_REG_RE.finditer(content)}


def extract_valid_ability_ids(project_dir: Path) -> Set[str]:
    """Parse AbilityManager (battle/ability_manager.gd) for all registered ability IDs."""
    ab_path = project_dir / "battle" / "ability_manager.gd"
    if not ab_path.is_file():
        return set()
    content = ab_path.read_text(encoding="utf-8", errors="replace")
    return {m.group(1).strip().lower() for m in ABILITY_DEF_RE.finditer(content)}


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9_]+", "_", text.strip().lower()).strip("_")


def _compact_lookup(valid_ids: Set[str]) -> Dict[str, str]:
    """Map stripped alphanumeric tokens (e.g. 'vinewhip') -> canonical snake_case ID ('vine_whip')."""
    out: Dict[str, str] = {}
    for vid in valid_ids:
        out[vid] = vid
        out[vid.replace("_", "")] = vid
    return out


def parse_learnset_cell(raw_value: Any) -> List[Dict[str, Any]]:
    """Accept JSON arrays, '1:ember;16:flamethrower' strings, or comma-separated lists."""
    out: List[Dict[str, Any]] = []
    if isinstance(raw_value, list):
        for item in raw_value:
            if isinstance(item, dict):
                mv = slugify(str(item.get("move_id", item.get("move", ""))))
                if mv:
                    out.append({"level": max(1, int(item.get("level", 1))), "move_id": mv})
            elif isinstance(item, (list, tuple)) and len(item) >= 2:
                mv = slugify(str(item[1]))
                if mv:
                    out.append({"level": max(1, int(item[0])), "move_id": mv})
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
    dedup_types: List[str] = []
    for t in types:
        tc = t.capitalize()
        if tc and tc not in dedup_types:
            dedup_types.append(tc)
    types = dedup_types or ["Normal"]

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
        "hp": _stat(("hp", "HP")),
        "atk": _stat(("atk", "attack", "ATTACK")),
        "def": _stat(("def", "defense", "DEFENSE")),
        "sp_atk": _stat(("sp_atk", "spa", "special_attack", "SPECIAL_ATTACK")),
        "sp_def": _stat(("sp_def", "spd_def", "special_defense", "SPECIAL_DEFENSE")),
        "spd": _stat(("spd", "spe", "speed", "SPEED")),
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
        "is_legendary": str(raw.get("is_legendary", sp_id in LEGENDARY_SLUGS)).strip().lower() in ("true", "1", "yes"),
        "is_mythical": str(raw.get("is_mythical", sp_id in MYTHICAL_SLUGS)).strip().lower() in ("true", "1", "yes"),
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


def load_infinite_fusion_species_dat(
    dat_path: Path,
    valid_moves: Set[str],
    valid_abilities: Set[str],
) -> List[Dict[str, Any]]:
    """Decode Infinite Fusion RPG Maker species.dat and sanitize moves/abilities against live Godot registries."""
    if not dat_path.is_file():
        return []
    move_map = _compact_lookup(valid_moves)
    ab_map = _compact_lookup(valid_abilities)

    sp_dict = RubyMarshalReader(dat_path.read_bytes()).load()
    if not isinstance(sp_dict, dict):
        return []

    records: List[Dict[str, Any]] = []
    seen_ids: Set[str] = set()
    for _k, v in sp_dict.items():
        if not isinstance(v, dict):
            continue
        num = v.get("@id_number")
        if not isinstance(num, int) or num <= 0 or num >= 10000:
            continue
        if int(v.get("@form", 0) or 0) != 0:
            continue

        raw_id = str(v.get("@id") or v.get("@real_name") or "").strip()
        sp_id = slugify(raw_id)
        if not sp_id or sp_id in seen_ids:
            continue
        # Fix common Infinite Fusion ID normalization (e.g. HOOH -> ho_oh, MR_MIME -> mr_mime)
        if sp_id == "hooh":
            sp_id = "ho_oh"
        seen_ids.add(sp_id)

        disp_name = str(v.get("@real_name") or sp_id.capitalize()).strip()
        t1 = str(v.get("@type1") or "Normal").strip().capitalize()
        t2 = str(v.get("@type2") or "").strip().capitalize()
        types = [t1] if (not t2 or t2 == t1) else [t1, t2]

        bs_raw = v.get("@base_stats") if isinstance(v.get("@base_stats"), dict) else {}
        base_stats = {
            "hp": max(1, int(bs_raw.get("HP", 70))),
            "atk": max(1, int(bs_raw.get("ATTACK", 70))),
            "def": max(1, int(bs_raw.get("DEFENSE", 70))),
            "sp_atk": max(1, int(bs_raw.get("SPECIAL_ATTACK", 70))),
            "sp_def": max(1, int(bs_raw.get("SPECIAL_DEFENSE", 70))),
            "spd": max(1, int(bs_raw.get("SPEED", 70))),
        }

        # Map abilities strictly to AbilityManager-supported IDs
        fb_ab, fb_hab = TYPE_FALLBACK_ABILITIES.get(types[0], ("technician", "adaptability"))
        if valid_abilities and fb_ab not in valid_abilities:
            fb_ab = "technician"
        if valid_abilities and fb_hab not in valid_abilities:
            fb_hab = "adaptability"
        mapped_abs: List[str] = []
        for raw_a in (v.get("@abilities") or []):
            tok = slugify(str(raw_a)).replace("_", "")
            cand = ab_map.get(tok) or ab_map.get(slugify(str(raw_a)))
            if cand and cand not in mapped_abs:
                mapped_abs.append(cand)
        if not mapped_abs:
            mapped_abs = [fb_ab]

        mapped_hab = ""
        for raw_ha in (v.get("@hidden_abilities") or []):
            tok = slugify(str(raw_ha)).replace("_", "")
            cand = ab_map.get(tok) or ab_map.get(slugify(str(raw_ha)))
            if cand:
                mapped_hab = cand
                break
        if not mapped_hab:
            mapped_hab = fb_hab

        # Map learnset moves strictly to MoveDatabase-supported IDs + elemental STAB fill
        learnset: List[Dict[str, Any]] = []
        seen_mv: Set[str] = set()
        for entry in (v.get("@moves") or []):
            if isinstance(entry, (list, tuple)) and len(entry) >= 2:
                lvl = max(1, int(entry[0]))
                raw_m = slugify(str(entry[1]))
                cand = move_map.get(raw_m) or move_map.get(raw_m.replace("_", ""))
                if cand and cand not in seen_mv:
                    seen_mv.add(cand)
                    learnset.append({"level": lvl, "move_id": cand})
        # Guarantee at least 4 rich elemental moves
        if len(learnset) < 4:
            for t in types:
                for lvl, fb_mv in TYPE_FALLBACK_MOVES.get(t, TYPE_FALLBACK_MOVES["Normal"]):
                    if fb_mv in valid_moves and fb_mv not in seen_mv:
                        seen_mv.add(fb_mv)
                        learnset.append({"level": lvl, "move_id": fb_mv})
                        if len(learnset) >= 6:
                            break
        learnset.sort(key=lambda r: (r["level"], r["move_id"]))

        egg_moves: List[str] = []
        for raw_em in (v.get("@egg_moves") or []):
            raw_m = slugify(str(raw_em))
            cand = move_map.get(raw_m) or move_map.get(raw_m.replace("_", ""))
            if cand and cand not in egg_moves:
                egg_moves.append(cand)
                if len(egg_moves) >= 4:
                    break

        rec: Dict[str, Any] = {
            "dex_id": num,
            "species_id": sp_id,
            "display_name": disp_name,
            "types": types,
            "base_stats": base_stats,
            "abilities": mapped_abs,
            "hidden_ability": mapped_hab,
            "learnset": learnset[:10],
            "egg_moves": egg_moves,
            "era_tag": "Post-Game",
            "is_legendary": sp_id in LEGENDARY_SLUGS,
            "is_mythical": sp_id in MYTHICAL_SLUGS,
            "blurb": str(v.get("@real_pokedex_entry") or "Discovered across the Fusion Archipelago.").strip(),
        }

        evos = v.get("@evolutions")
        if isinstance(evos, list):
            for ev in evos:
                if isinstance(ev, (list, tuple)) and len(ev) >= 3:
                    into_sp = slugify(str(ev[0]))
                    if into_sp == "hooh":
                        into_sp = "ho_oh"
                    if into_sp and not bool(ev[3] if len(ev) > 3 else False):
                        ev_lvl = int(ev[2]) if isinstance(ev[2], int) and ev[2] > 0 else 32
                        rec["evolution"] = {
                            "level": max(1, min(99, ev_lvl)),
                            "into": into_sp,
                            "display_name": into_sp.replace("_", " ").capitalize(),
                        }
                        break
        records.append(rec)
    return records


def build_unified_species_db(
    input_dir: Path,
    project_dir: Path,
    ported_dex_dir: Path,
    mesozoic_json: Optional[Path],
    species_dat: Optional[Path],
    valid_move_ids: Set[str],
    valid_ability_ids: Set[str],
    dry_run: bool,
) -> Tuple[Dict[str, Dict[str, Any]], Dict[int, str], List[str]]:
    merged: Dict[str, Dict[str, Any]] = {}
    dex_to_slug: Dict[int, str] = {}
    flagged_moves: List[str] = []

    # 1. Seed with existing ported species_db.json if present
    existing_db = ported_dex_dir / "species_db.json"
    existing_map: Dict[str, Dict[str, Any]] = {}
    for rec in load_species_file(existing_db):
        existing_map[rec["species_id"]] = rec
        merged[rec["species_id"]] = rec

    # 2. Auto-locate Infinite Fusion species.dat (gives exact IF2 dex IDs for all ~470+ base Pokemon!)
    dat_candidates: List[Path] = []
    if species_dat is not None:
        dat_candidates.append(species_dat)
    dat_candidates.extend([
        input_dir / "species.dat",
        input_dir / "Data" / "species.dat",
        Path(r"D:\Infinite Fusion\InfiniteFusion\Data\species.dat"),
    ])
    used_dat: Optional[Path] = None
    for cand in dat_candidates:
        if cand.is_file():
            used_dat = cand
            break

    if used_dat is not None:
        for rec in load_infinite_fusion_species_dat(used_dat, valid_move_ids, valid_ability_ids):
            sp_id = rec["species_id"]
            if sp_id in existing_map:
                # Preserve custom Amber Epoch curated learnset/abilities/blurb while syncing exact IF2 dex_id!
                curated = dict(existing_map[sp_id])
                curated["dex_id"] = rec["dex_id"]
                merged[sp_id] = curated
            else:
                merged[sp_id] = rec

    # 3. Load any raw CSV / JSON species sources inside input_dir and input_dir/data
    candidate_data_dirs = [input_dir, input_dir / "data"]
    seen_files: Set[Path] = set()
    for d in candidate_data_dirs:
        if not d.is_dir():
            continue
        for f in sorted(d.iterdir()):
            if not f.is_file() or f.resolve() in seen_files:
                continue
            lname = f.name.lower()
            if f.suffix.lower() in (".csv", ".json") and not any(
                skip in lname for skip in ("manifest", "habitat", "credit", "hat", "cloth", "hair")
            ):
                seen_files.add(f.resolve())
                for rec in load_species_file(f):
                    merged[rec["species_id"]] = rec

    # 4. Merge explicit Mesozoic species JSON if provided
    if mesozoic_json and mesozoic_json.is_file():
        for rec in load_species_file(mesozoic_json):
            merged[rec["species_id"]] = rec

    # 5. Validate all move IDs & abilities against live Godot registries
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


def _normalize_single_worker(task: Tuple[str, str, int]) -> Tuple[str, bool]:
    src_s, dst_s, sprite_size = task
    src = Path(src_s)
    dst = Path(dst_s)
    try:
        with src.open("rb") as fh:
            if fh.read(8) != PNG_SIGNATURE:
                return dst_s, False
        dst.parent.mkdir(parents=True, exist_ok=True)
        if dst.is_file() and dst.stat().st_size > 64:
            # Reuse existing normalized output on incremental re-runs
            return dst_s, True
        if HAS_PILLOW and Image is not None:
            with Image.open(src) as img:
                rgba = img.convert("RGBA")
                if sprite_size > 0 and rgba.size != (sprite_size, sprite_size):
                    rgba = rgba.resize((sprite_size, sprite_size), Image.Resampling.NEAREST)
                rgba.save(dst, format="PNG", optimize=False, compress_level=1)
        else:
            shutil.copy2(src, dst)
        return dst_s, True
    except Exception:
        return dst_s, False


def _run_copy_tasks(tasks: List[Tuple[str, str, int]], dry_run: bool, workers: int) -> Tuple[int, List[str]]:
    if not tasks:
        return 0, []
    if dry_run:
        return len(tasks), []

    # Pre-create destination directories once in main thread
    for parent in {Path(t[1]).parent for t in tasks}:
        parent.mkdir(parents=True, exist_ok=True)

    ok_count = 0
    failed: List[str] = []
    if workers <= 1 or len(tasks) < 64:
        for t in tasks:
            dst_s, ok = _normalize_single_worker(t)
            if ok:
                ok_count += 1
            else:
                failed.append(t[0])
        return ok_count, failed

    chunk = max(16, min(256, len(tasks) // (workers * 4) + 1))
    with ProcessPoolExecutor(max_workers=workers) as ex:
        for (src_s, _dst_s, _sz), (_res_dst, ok) in zip(tasks, ex.map(_normalize_single_worker, tasks, chunksize=chunk)):
            if ok:
                ok_count += 1
            else:
                failed.append(src_s)
    return ok_count, failed


def parse_triple_sprite_filename(
    filename: str,
    dex_to_slug: Dict[int, str],
) -> Optional[Tuple[str, Tuple[str, str, str], bool, str]]:
    """
    Classify Triple Fusion PNG filenames:
      - `^(\\d+)\\.(\\d+)\\.(\\d+)\\.png$` -> primary triple sprite (is_alt = False)
      - `^(\\d+)\\.(\\d+)\\.(\\d+)([a-z]+|_\\w+)\\.png$` -> alt variant (is_alt = True)
      - Also accepts slug triples (`kindlony.finnyx.cycylo.png`, `kindlony.finnyx.cycylo_alt.png`).
    Returns `(canonical_key, (s1, s2, s3), is_alt, alt_suffix)` or None.
    """
    m_pri = TRIPLE_PRIMARY_RE.match(filename)
    if m_pri:
        d1, d2, d3 = m_pri.group(1), m_pri.group(2), m_pri.group(3)
        s1 = dex_to_slug.get(int(d1), d1)
        s2 = dex_to_slug.get(int(d2), d2)
        s3 = dex_to_slug.get(int(d3), d3)
        return f"{d1}.{d2}.{d3}", (s1, s2, s3), False, ""

    m_alt = TRIPLE_ALT_RE.match(filename)
    if m_alt:
        d1, d2, d3, suffix = m_alt.group(1), m_alt.group(2), m_alt.group(3), m_alt.group(4).lower()
        s1 = dex_to_slug.get(int(d1), d1)
        s2 = dex_to_slug.get(int(d2), d2)
        s3 = dex_to_slug.get(int(d3), d3)
        return f"{d1}.{d2}.{d3}", (s1, s2, s3), True, suffix

    m_slug = TRIPLE_SLUG_RE.match(filename)
    if m_slug:
        s1, s2, s3 = m_slug.group(1).lower(), m_slug.group(2).lower(), m_slug.group(3).lower()
        suf = (m_slug.group(4) or "").lower()
        return f"{s1}.{s2}.{s3}", (s1, s2, s3), bool(suf), suf

    return None


def parse_fusion_sprite_filename(
    stem: str,
    dex_to_slug: Dict[int, str],
) -> Optional[Tuple[str, str, str, str]]:
    """
    Returns (head_token, body_token, variant_slot, alt_key) or None if invalid.
    variant_slot is 'badass' or 'reference'.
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

    if tag in ("ref", "reference"):
        slot = "reference"
        alt_key = f"ref{tag_num}" if tag_num else "ref"
    else:
        slot = "badass"
        alt_key = f"{tag}{tag_num}" if tag else (alt_letters or "0")

    return raw_h, raw_b, slot, alt_key


def load_sprite_credits(input_dir: Path) -> Dict[str, str]:
    """Load optional Infinite Fusion Sprite_Credits.csv mapping sprite stem -> artist."""
    credits_map: Dict[str, str] = {}
    for cand in (input_dir / "Sprite_Credits.csv", input_dir / "data" / "Sprite_Credits.csv"):
        if not cand.is_file():
            continue
        try:
            with cand.open("r", encoding="utf-8-sig", errors="replace", newline="") as fh:
                reader = csv.reader(fh)
                for row in reader:
                    if len(row) >= 2:
                        sprite_key = row[0].strip().lower()
                        artist = row[1].strip()
                        if sprite_key and artist and sprite_key != "sprite":
                            credits_map[sprite_key] = artist
        except OSError:
            pass
        break
    return credits_map


def organize_sprites_and_manifest(
    input_dir: Path,
    ported_dex_dir: Path,
    merged_species: Dict[str, Dict[str, Any]],
    dex_to_slug: Dict[int, str],
    sprite_size: int,
    dry_run: bool,
    workers: int,
    max_fusions: int = 0,
    max_base_alts: int = 2,
    curated_only: bool = False,
) -> Dict[str, Any]:
    out_sprites_root = ported_dex_dir / "sprites"
    out_base_dir = out_sprites_root / "base"
    out_fusion_dir = out_sprites_root / "fusions"
    out_triple_dir = out_sprites_root / "triples"
    manifest_path = ported_dex_dir / "fusion_manifest.json"

    # Write .gdignore inside sprites/ so Godot's editor/importer does NOT generate 250k .ctex files;
    # PortedDexLoader reads PNGs directly on-demand via FileAccess + Image.load() + 128-entry LRU cache!
    if not dry_run:
        out_sprites_root.mkdir(parents=True, exist_ok=True)
        gdignore = out_sprites_root / ".gdignore"
        if not gdignore.exists():
            gdignore.write_text("# Loaded on-demand via PortedDexLoader LRU cache (Image.load).\n", encoding="utf-8")

    credits_map = load_sprite_credits(input_dir)
    invalid_files: List[str] = []

    # --- 1. Base Sprites (primary <dex_id>.png + up to max_base_alts per species) ---
    base_tasks: List[Tuple[str, str, int]] = []
    base_seen: Set[str] = set()
    base_alt_counts: Dict[str, int] = {}
    base_dirs = [
        input_dir / "Other" / "BaseSprites",
        input_dir / "BaseSprites",
        input_dir / "sprites" / "base",
        input_dir / "base",
        input_dir / "Battlers",
    ]
    for bdir in base_dirs:
        if not bdir.is_dir():
            continue
        for png in sorted(bdir.rglob("*.png")):
            fname = png.name
            if fname.startswith("._"):
                continue
            m_pri = BASE_PRIMARY_RE.match(fname)
            if m_pri:
                did = m_pri.group(1)
                dst_name = f"{did}.png"
                if dst_name not in base_seen:
                    base_seen.add(dst_name)
                    base_tasks.append((str(png), str(out_base_dir / dst_name), sprite_size))
                continue
            m_alt = BASE_ALT_RE.match(fname)
            if m_alt:
                did = m_alt.group(1)
                alt_s = m_alt.group(2).lstrip("_").lower()
                if max_base_alts > 0 and base_alt_counts.get(did, 0) >= max_base_alts:
                    continue
                dst_name = f"{did}_{alt_s}.png"
                if dst_name not in base_seen:
                    base_seen.add(dst_name)
                    base_alt_counts[did] = base_alt_counts.get(did, 0) + 1
                    base_tasks.append((str(png), str(out_base_dir / dst_name), sprite_size))

    # --- 2. Discover 2-Part Fusion Sprites & Triple Fusion Sprites ---
    triple_sources: List[Path] = []
    for tdir in (
        input_dir / "Other" / "Triples",
        input_dir / "Triples",
        input_dir / "triples",
        input_dir / "sprites" / "triples",
    ):
        if tdir.is_dir():
            for png in sorted(tdir.rglob("*.png")):
                if not png.name.startswith("._"):
                    triple_sources.append(png)

    fusion_sources: List[Path] = []
    candidate_fusion_dirs = [
        input_dir / "CustomBattlers",
        input_dir / "custom_battlers",
        input_dir / "sprites" / "fusions",
        input_dir / "fusions",
    ]
    found_fdir = False
    for fdir in candidate_fusion_dirs:
        if fdir.is_dir():
            found_fdir = True
            with os.scandir(fdir) as it:
                entries = sorted(it, key=lambda e: e.name)
            for e in entries:
                if e.is_file() and e.name.lower().endswith(".png") and not e.name.startswith("._"):
                    p = Path(e.path)
                    # Route any 3-part triple sprites found inside CustomBattlers cleanly!
                    if TRIPLE_PRIMARY_RE.match(e.name) or TRIPLE_ALT_RE.match(e.name):
                        triple_sources.append(p)
                    else:
                        fusion_sources.append(p)
    if not found_fdir:
        for png in sorted(input_dir.glob("*.png")):
            if png.name.startswith("._"):
                continue
            if TRIPLE_PRIMARY_RE.match(png.name) or TRIPLE_ALT_RE.match(png.name) or TRIPLE_SLUG_RE.match(png.name):
                triple_sources.append(png)
            else:
                fusion_sources.append(png)

    # --- 3. Process Triple Fusions (ALL 288x288 -> 96x96 NEAREST) ---
    triple_manifest: Dict[str, Dict[str, Any]] = {}
    triple_tasks: List[Tuple[str, str, int]] = []
    triple_primary_count = 0
    triple_alt_count = 0
    seen_triple_dst: Set[str] = set()

    for src in sorted(triple_sources, key=lambda p: p.name.lower()):
        parsed_t = parse_triple_sprite_filename(src.name, dex_to_slug)
        if parsed_t is None:
            invalid_files.append(str(src.relative_to(input_dir)))
            continue
        canon_key, species_tup, is_alt, alt_suffix = parsed_t
        clean_suf = alt_suffix.lstrip("_")
        dst_name = f"{canon_key}_{clean_suf}.png" if is_alt else f"{canon_key}.png"
        if dst_name in seen_triple_dst:
            continue
        seen_triple_dst.add(dst_name)
        dst_path = out_triple_dir / dst_name
        res_path = f"res://assets/ported_dex/sprites/triples/{dst_name}"
        triple_tasks.append((str(src), str(dst_path), sprite_size))

        entry = triple_manifest.setdefault(
            canon_key,
            {
                "primary": [],
                "alts": [],
                "species": list(species_tup),
            },
        )
        if is_alt:
            if res_path not in entry["alts"]:
                entry["alts"].append(res_path)
            triple_alt_count += 1
        else:
            if res_path not in entry["primary"]:
                entry["primary"].append(res_path)
            triple_primary_count += 1

        # Artist credit lookup if present in Sprite_Credits.csv
        stem_key = src.stem.lower()
        artist = credits_map.get(stem_key, "")
        if artist:
            entry.setdefault("credits", {})[res_path] = artist

    # Promote first alt to primary if a trio only ships lettered files (e.g., 2.5.8b.png without 2.5.8.png)
    for t_key, t_entry in triple_manifest.items():
        if not t_entry["primary"] and t_entry["alts"]:
            t_entry["primary"].append(t_entry["alts"].pop(0))

    # --- 4. Process 2-Part Fusions ---
    grouped: Dict[Tuple[str, str, str], List[Tuple[str, Path]]] = {}
    curated_dex_set: Set[str] = {str(rec["dex_id"]) for rec in merged_species.values() if int(rec.get("dex_id", 0)) > 0}
    for src in fusion_sources:
        parsed = parse_fusion_sprite_filename(src.stem, dex_to_slug)
        if parsed is None:
            invalid_files.append(str(src.relative_to(input_dir)))
            continue
        head_tok, body_tok, slot, alt_key = parsed
        if curated_only and head_tok.isdigit() and body_tok.isdigit():
            if head_tok not in curated_dex_set or body_tok not in curated_dex_set:
                continue
        grouped.setdefault((head_tok, body_tok, slot), []).append((alt_key, src))

    pairs_manifest: Dict[str, Dict[str, Any]] = {}
    fusion_tasks: List[Tuple[str, str, int]] = []
    badass_count = 0
    reference_count = 0
    processed_fusions = 0

    for (head_tok, body_tok, slot), items in sorted(grouped.items()):
        items.sort(key=lambda tup: (tup[0] != "0", tup[0], tup[1].name.lower()))
        # Keep primary + up to 4 alts per pair when porting massive 250k packs so everything stays nimble
        limit_items = items if max_fusions <= 0 else items[:5]
        for idx, (_alt_key, src) in enumerate(limit_items):
            if max_fusions > 0 and processed_fusions >= max_fusions:
                break
            if slot == "reference":
                suffix = "_ref" if idx == 0 else f"_ref{idx + 1}"
            else:
                suffix = "_badass" if idx == 0 else f"_badass{idx + 1}"
            dest_name = f"{head_tok}.{body_tok}{suffix}.png"
            dest_path = out_fusion_dir / dest_name
            res_path = f"res://assets/ported_dex/sprites/fusions/{dest_name}"
            fusion_tasks.append((str(src), str(dest_path), sprite_size))

            pair_key = f"{head_tok}.{body_tok}"
            entry = pairs_manifest.setdefault(pair_key, {})
            slot_arr = entry.setdefault(slot, [])
            if res_path not in slot_arr:
                slot_arr.append(res_path)

            if idx == 0 and "artist" not in entry:
                artist = credits_map.get(src.stem.lower(), "")
                if artist:
                    entry["artist"] = artist

            if slot == "reference":
                reference_count += 1
            else:
                badass_count += 1
            processed_fusions += 1
        if max_fusions > 0 and processed_fusions >= max_fusions:
            break

    # Execute parallel Pillow Image.NEAREST normalization
    base_ok, base_bad = _run_copy_tasks(base_tasks, dry_run, workers)
    triple_ok, triple_bad = _run_copy_tasks(triple_tasks, dry_run, workers)
    fusion_ok, fusion_bad = _run_copy_tasks(fusion_tasks, dry_run, workers)

    # Prune any unreadable/failed PNG paths from manifest so 100% of manifest paths exist on disk
    if not dry_run and (fusion_bad or triple_bad):
        bad_src_set = set(fusion_bad + triple_bad)
        bad_res_paths: Set[str] = set()
        for s_p, d_p, _sz in fusion_tasks:
            if s_p in bad_src_set:
                bad_res_paths.add(f"res://assets/ported_dex/sprites/fusions/{Path(d_p).name}")
        for s_p, d_p, _sz in triple_tasks:
            if s_p in bad_src_set:
                bad_res_paths.add(f"res://assets/ported_dex/sprites/triples/{Path(d_p).name}")
        for pk in list(pairs_manifest.keys()):
            ed = pairs_manifest[pk]
            for slot in ("badass", "reference", "alts"):
                if slot in ed:
                    ed[slot] = [p for p in ed[slot] if p not in bad_res_paths]
                    if not ed[slot]:
                        ed.pop(slot, None)
            if not ed.get("badass") and not ed.get("reference") and not ed.get("alts"):
                pairs_manifest.pop(pk, None)
        for tk in list(triple_manifest.keys()):
            ed = triple_manifest[tk]
            for slot in ("primary", "alts"):
                if slot in ed:
                    ed[slot] = [p for p in ed[slot] if p not in bad_res_paths]
            if not ed.get("primary") and not ed.get("alts"):
                triple_manifest.pop(tk, None)

    for bad_path in base_bad + triple_bad + fusion_bad:
        try:
            invalid_files.append(str(Path(bad_path).relative_to(input_dir)))
        except ValueError:
            invalid_files.append(bad_path)

    bidirectional_pairs = sum(
        1 for k in pairs_manifest.keys() if ".".join(reversed(k.split("."))) in pairs_manifest
    )

    manifest_payload = {
        "schema_version": 2,
        "generated_by": "tools/port_infinite_fusion.py",
        "sprite_size": sprite_size,
        "summary": {
            "total_indexed_keys": len(pairs_manifest),
            "custom_badass_sprites": badass_count,
            "custom_reference_sprites": reference_count,
            "bidirectional_pairs": bidirectional_pairs,
            "triple_fusion_trios": len(triple_manifest),
            "triple_primary_sprites": triple_primary_count,
            "triple_alt_sprites": triple_alt_count,
        },
        "pairs": dict(sorted(pairs_manifest.items())),
        "triple_fusions": dict(sorted(triple_manifest.items())),
    }

    if not dry_run:
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        # Compact JSON when large (>2,000 keys) for fast Godot JSON.parse_string loading
        if len(pairs_manifest) > 2000:
            manifest_path.write_text(json.dumps(manifest_payload, separators=(",", ":")) + "\n", encoding="utf-8")
        else:
            manifest_path.write_text(json.dumps(manifest_payload, indent=2) + "\n", encoding="utf-8")

    return {
        "base_copied": base_ok,
        "badass_count": badass_count,
        "reference_count": reference_count,
        "fusion_ok": fusion_ok,
        "indexed_keys": len(pairs_manifest),
        "bidirectional_pairs": bidirectional_pairs,
        "triple_trios": len(triple_manifest),
        "triple_primary": triple_primary_count,
        "triple_alts": triple_alt_count,
        "triple_ok": triple_ok,
        "invalid_files": invalid_files,
        "manifest_path": manifest_path,
    }


def main(argv: Optional[List[str]] = None) -> int:
    t0 = time.time()
    parser = argparse.ArgumentParser(
        description="Port Pokemon species data and Infinite Fusion 2 (2-Part + Triple) sprites into Amber Epoch (Godot 4)."
    )
    parser.add_argument("--input", required=True, type=Path, help="Raw input folder containing sprite packs & optional data.")
    parser.add_argument("--output", required=True, type=Path, help="Target Godot project root OR assets/ported_dex directory.")
    parser.add_argument("--mesozoic-json", type=Path, default=None, help="Optional original Mesozoic species JSON to merge.")
    parser.add_argument("--species-dat", type=Path, default=None, help="Optional Infinite Fusion species.dat path.")
    parser.add_argument("--sprite-size", type=int, default=96, help="Target square pixel size (default 96 via PIL.Image.NEAREST).")
    parser.add_argument("--workers", type=int, default=max(1, min(16, (os.cpu_count() or 4))), help="Parallel worker processes.")
    parser.add_argument("--max-fusions", type=int, default=0, help="Optional cap on 2-part fusions (0 = import ALL).")
    parser.add_argument("--max-base-alts", type=int, default=2, help="Max extra alt skins copied per base species (default 2).")
    parser.add_argument("--curated-only", action="store_true", help="Only import 2-part fusions whose species are in species_db.json.")
    parser.add_argument("--dry-run", action="store_true", help="Validate and report without copying or writing files.")
    args = parser.parse_args(argv)

    input_dir: Path = args.input.resolve()
    if not input_dir.is_dir():
        print(f"[ERROR] Input directory does not exist: {input_dir}", file=sys.stderr)
        return 2

    project_dir, ported_dex_dir = resolve_project_and_ported_dirs(args.output)
    valid_moves = extract_valid_move_ids(project_dir)
    valid_abilities = extract_valid_ability_ids(project_dir)

    merged_species, dex_to_slug, flagged_moves = build_unified_species_db(
        input_dir,
        project_dir,
        ported_dex_dir,
        args.mesozoic_json,
        args.species_dat,
        valid_moves,
        valid_abilities,
        args.dry_run,
    )
    sprite_stats = organize_sprites_and_manifest(
        input_dir,
        ported_dex_dir,
        merged_species,
        dex_to_slug,
        args.sprite_size,
        args.dry_run,
        args.workers,
        args.max_fusions,
        args.max_base_alts,
        args.curated_only,
    )

    elapsed = time.time() - t0
    print("============================================================")
    print(" AMBER EPOCH // INFINITE FUSION PORTING & MANIFEST REPORT")
    print("============================================================")
    print(f" Pillow Normalization            : {'ENABLED (NEAREST -> %dpx)' % args.sprite_size if HAS_PILLOW else 'STDLIB FALLBACK'}")
    print(f" Valid MoveDatabase Moves Found  : {len(valid_moves)}")
    print(f" Valid AbilityManager Abilities  : {len(valid_abilities)}")
    print(f" Total Species                   : {len(merged_species)}")
    print(f" Base Sprites Copied             : {sprite_stats['base_copied']}")
    print(f" Forward/Reversed Custom Badass  : {sprite_stats['badass_count']}")
    print(f" Custom Reference Sprites        : {sprite_stats['reference_count']}")
    print(f" Indexed 2-Part Manifest Keys    : {sprite_stats['indexed_keys']} (Bidirectional: {sprite_stats['bidirectional_pairs']})")
    print(f" Triple Fusion Trios             : {sprite_stats['triple_trios']} (Primary: {sprite_stats['triple_primary']}, Alts: {sprite_stats['triple_alts']})")
    print(f" Missing/Invalid Filenames       : {len(sprite_stats['invalid_files'])}")
    print(f" Flagged Invalid Move IDs        : {len(flagged_moves)}")
    print(f" Elapsed Time                    : {elapsed:.1f}s")
    if sprite_stats["invalid_files"]:
        print("\n[WARN] Missing/Invalid Filenames (first 25):")
        for inv in sprite_stats["invalid_files"][:25]:
            print(f"  - {inv}")
    if flagged_moves:
        print("\n[WARN] Move IDs missing from MoveDatabase (first 25):")
        for fm in flagged_moves[:25]:
            print(f"  - {fm}")
    print("============================================================")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
