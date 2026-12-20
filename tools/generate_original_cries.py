#!/usr/bin/env python3
"""
Amber Epoch — Hybrid Pokémon Cry Pipeline & Gen 4/5 DS Original Cry Synthesizer
(tools/generate_original_cries.py)

Built with numpy, scipy.signal, and ffmpeg:
  1. Official Pokémon (matching National Pokédex species):
       Downloads exact official .ogg cry from:
         https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/<pokedex_id>.ogg
       Normalizes to -1.0 dB (44.1 kHz mono .ogg) and saves to:
         res://assets/audio/cries/<species_id>.ogg
  2. Original Mesozoic Species (Kindlony, Finnyx, Cycylo, Pyrodon, etc. + Primal/Apex variants):
       Synthesizes authentic Gen 4/5 DS-style Pokémon cries using:
         - Deterministic SHA-256 seeding (with editable seed_offset in res://data/cry_profiles.json)
         - Size & Evolution Stage Scaling (Starter/Base 380-750Hz, Mid 220-420Hz, Final/Apex/Legendary 75-190Hz)
         - Element / Type Timbre Shaping (Fire overdrive saw + noise burst, Water bubbly FM triangle/sine,
           Grass 25% pulse + 2-note arpeggio trill, Bug 40-70Hz metallic FM buzz + clicks,
           Rock/Fossil/Steel low-passed square + ring-mod, Primal/Apex sub-octave + resonant echo tail)
         - Authentic DS/GBA downsample/bitcrush pass (44.1kHz -> 16-22kHz -> 44.1kHz)
         - Exported as 44.1 kHz mono .ogg normalized to -1.0 dB with trimmed silence.
  3. Fusion Cry Blending (--blend <head> <body> + signature fusion cache):
       Blends Head pitch/tempo envelope with Body timbre & roar into
       res://assets/audio/cries/fusions/<head>.<body>.ogg.
  4. Writes preview/tuning manifest to res://data/cry_profiles.json.
"""

from __future__ import annotations

import argparse
import glob
import hashlib
import json
import math
import os
import re
import shutil
import struct
import subprocess
import tempfile
import urllib.request
import wave
from pathlib import Path

import numpy as np
from scipy import signal

PROJECT_ROOT = Path(__file__).resolve().parent.parent
GAME_STATE_GD = PROJECT_ROOT / "scripts" / "core" / "game_state.gd"
LEGENDARIES_JSON = PROJECT_ROOT / "data" / "legendaries_13.json"
MESOZOIC_DEX_JSON = PROJECT_ROOT / "data" / "mesozoic_dex_151.json"
PORTED_SPECIES_JSON = PROJECT_ROOT / "assets" / "ported_dex" / "species_db.json"
CRIES_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
FUSION_CRIES_DIR = CRIES_DIR / "fusions"
PROFILES_JSON = PROJECT_ROOT / "data" / "cry_profiles.json"

SR = 44100
POKEAPI_CRY_LATEST_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/{dex_id}.ogg"
POKEAPI_CRY_LEGACY_URL = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/legacy/{dex_id}.ogg"
USER_AGENT = "AmberEpochHybridCryPipeline/1.1"

# Featured entries placed first in cry_profiles.json["species"] for quick tuning
FEATURED_SPECIES_ORDER: list[str] = [
    "kindlony",
    "finnyx",
    "cycylo",
    "pyrodon",
    "tyrantrum",
]

# Map human-friendly stage names in cry_profiles.json <-> internal DSP stage buckets
def normalize_stage_name(raw_stage: str) -> str:
    s = raw_stage.strip().lower()
    if s in ("starter", "starter_base", "base", "small"):
        return "starter"
    if s in ("mid", "mid_stage", "medium"):
        return "mid"
    if s in ("final", "final_stage"):
        return "final"
    if s in ("apex", "legendary", "final_apex_legendary"):
        return "apex"
    if s == "primal":
        return "primal"
    return "mid"


def stage_to_dsp_bucket(stage: str) -> str:
    s = normalize_stage_name(stage)
    if s == "starter":
        return "starter_base"
    if s == "mid":
        return "mid_stage"
    if s == "final":
        return "final_stage"
    return "apex_legendary"

# Official Pokémon that appear in early routes / encounters / core scripts — ensure direct
# normalized -1 dB .ogg cries directly in res://assets/audio/cries/<species_id>.ogg!
PRIORITY_OFFICIAL_POKEMON: dict[str, int] = {
    "audino": 531,
    "chansey": 113,
    "burmy": 412,
    "cherubi": 420,
    "combee": 415,
    "eevee": 133,
    "riolu": 447,
    "lucario": 448,
    "espeon": 196,
    "umbreon": 197,
    "blissey": 242,
    "togepi": 175,
    "togetic": 176,
    "golbat": 42,
    "crobat": 169,
    "budew": 406,
    "roselia": 315,
    "gible": 443,
    "pikachu": 25,
    "charmander": 4,
    "charizard": 6,
    "bulbasaur": 1,
    "squirtle": 7,
    "blastoise": 9,
    "aerodactyl": 142,
    "kabuto": 140,
    "kabutops": 141,
    "omanyte": 138,
    "omastar": 139,
    "anorith": 347,
    "armaldo": 348,
    "lileep": 345,
    "cradily": 346,
    "cranidos": 408,
    "rampardos": 409,
    "shieldon": 410,
    "bastiodon": 411,
    "tyrunt": 696,
    "tyrantrum": 697,
    "amaura": 698,
    "aurorus": 699,
    "shuckle": 213,
    "heracross": 214,
    "munchlax": 446,
    "snorlax": 143,
    "pineco": 204,
    "aipom": 190,
    "teddiursa": 216,
    "pinsir": 127,
    "scyther": 123,
    "mewtwo": 150,
    "rayquaza": 384,
    "jirachi": 385,
    "lugia": 249,
}

# Supplementary metadata for additional original Mesozoic species present in cries/ or data/
EXTRA_ORIGINAL_SPECIES: dict[str, dict] = {
    "aetheronyx":   {"display_name": "Aetheronyx",   "types": ["Dragon", "Psychic"],  "stage": "final_apex_legendary"},
    "ambershell":   {"display_name": "Ambershell",   "types": ["Bug", "Rock"],        "stage": "starter_base"},
    "ankylosteel":  {"display_name": "Ankylosteel",  "types": ["Steel", "Rock"],      "stage": "final_apex_legendary"},
    "chronofossil": {"display_name": "Chronofossil", "types": ["Dragon", "Steel"],    "stage": "final_apex_legendary"},
    "glaciomast":   {"display_name": "Glaciomast",   "types": ["Ice", "Ground"],      "stage": "final_apex_legendary"},
    "pyroraptor":   {"display_name": "Pyroraptor",   "types": ["Fire", "Flying"],     "stage": "mid_stage"},
    "rexolith":     {"display_name": "Rexolith",     "types": ["Rock", "Fire"],       "stage": "final_apex_legendary"},
    "solatitan":    {"display_name": "Solatitan",    "types": ["Fire", "Ground"],     "stage": "final_apex_legendary"},
    "triceroot":    {"display_name": "Triceroot",    "types": ["Grass", "Ground"],    "stage": "final_apex_legendary"},
    "voltraptor":   {"display_name": "Voltraptor",   "types": ["Electric", "Flying"], "stage": "starter_base"},
}

# Explicit evolution-stage classification overrides so starters & apexes hit exact frequency ranges
STAGE_OVERRIDES: dict[str, str] = {
    # Small / Base Starters & early small natives (380-750 Hz, 0.45-0.75s)
    "kindlony": "starter_base",
    "finnyx": "starter_base",
    "cycylo": "starter_base",
    "microrapt": "starter_base",
    "trilobug": "starter_base",
    "nautilore": "starter_base",
    "sapshell": "starter_base",
    "amberglow": "starter_base",
    "ambershell": "starter_base",
    "voltraptor": "starter_base",
    # Mid-Stage agile hunters & flyers (220-420 Hz, 0.70-1.00s)
    "velorix": "mid_stage",
    "archaoplume": "mid_stage",
    "pyroraptor": "mid_stage",
    "cycadwing": "mid_stage",
    "nectaraptor": "mid_stage",
    "pteravolt": "mid_stage",
    # Final Stage evolutions (130-240 Hz, 0.95-1.25s)
    "tidalyx": "final",
    "verdalo": "final",
    "ankylith": "final",
    "tricerock": "final",
    "spinosurge": "final",
    "cryodon": "final",
    "resinmaw": "final",
    "ashenmaw": "final",
    "monsoodon": "final",
    # Apex & Legendary titans (75-155 Hz, 1.15-1.55s)
    "pyrodon": "apex",
    "gildodon": "apex",
    "fulgurops": "apex",
    "ignition_fossil": "apex",
    "conduit_fossil": "apex",
    "extinction_fossil": "apex",
    "calderex": "apex",
    "thalassor": "apex",
    "chicxulith": "apex",
    "gondwaroot": "apex",
    "quetzalquaza": "apex",
    "aurevoir": "apex",
    "voltaeryx": "apex",
    "tarwraith": "apex",
}

# Signature Primal Awakening & Apex Wild variants (base cry + sub-octave + resonant echo tail)
PRIMAL_APEX_VARIANTS: list[tuple[str, str]] = [
    ("pyrodon_apex", "pyrodon"),
    ("tricerock_apex", "tricerock"),
    ("spinosurge_apex", "spinosurge"),
    ("calderex_primal", "calderex"),
    ("thalassor_primal", "thalassor"),
    ("chicxulith_primal", "chicxulith"),
    ("ignition_fossil_primal", "ignition_fossil"),
    ("conduit_fossil_primal", "conduit_fossil"),
    ("extinction_fossil_primal", "extinction_fossil"),
]

# Pre-cached signature fused cries demonstrating Head-contour x Body-timbre blending
SIGNATURE_FUSION_CRIES: list[tuple[str, str]] = [
    ("kindlony", "finnyx"),
    ("kindlony", "cycylo"),
    ("pyrodon", "tricerock"),
    ("calderex", "thalassor"),
    ("charizard", "blastoise"),
]


def find_ffmpeg() -> str:
    which = shutil.which("ffmpeg")
    if which:
        return which
    local_app = os.environ.get("LOCALAPPDATA", "")
    if local_app:
        matches = glob.glob(
            os.path.join(local_app, "Microsoft", "WinGet", "Packages", "Gyan.FFmpeg*", "**", "ffmpeg.exe"),
            recursive=True,
        )
        if matches:
            return matches[0]
    raise FileNotFoundError("ffmpeg.exe not found!")


def parse_gamestate_species_base_data() -> dict[str, dict]:
    """Parse SPECIES_BASE_DATA entries cleanly from scripts/core/game_state.gd."""
    txt = GAME_STATE_GD.read_text(encoding="utf-8", errors="ignore")
    m = re.search(r"const SPECIES_BASE_DATA: Dictionary = \{(.*?)\n\}", txt, re.S)
    if not m:
        return {}
    block = m.group(1)
    entries: dict[str, dict] = {}
    for em in re.finditer(r'\t"([a-z0-9_]+)":\s*\{(.*?)\n\t\},', block, re.S):
        sid = em.group(1).strip().lower()
        body = em.group(2)
        nm = re.search(r'"display_name":\s*"([^"]+)"', body)
        tm = re.search(r'"types":\s*\[([^\]]+)\]', body)
        dm = re.search(r'"national_dex_id":\s*(\d+)', body)
        types = [t.strip().strip('"').strip("'") for t in tm.group(1).split(",")] if tm else ["Normal"]
        stats = [int(v) for v in re.findall(r'"(?:hp|atk|def|sp_atk|sp_def|spd)":\s*(\d+)', body)]
        entries[sid] = {
            "display_name": nm.group(1) if nm else sid.capitalize(),
            "types": [t for t in types if t],
            "bst": sum(stats) if stats else 450,
            "national_dex_id": int(dm.group(1)) if dm else 0,
        }
    return entries


def load_legendaries_metadata() -> dict[str, dict]:
    out: dict[str, dict] = {}
    if not LEGENDARIES_JSON.exists():
        return out
    data = json.loads(LEGENDARIES_JSON.read_text(encoding="utf-8"))
    for row in data.get("legendaries_and_mythicals", []):
        sid = str(row.get("id", "")).strip().lower()
        if not sid:
            continue
        out[sid] = {
            "display_name": str(row.get("name", sid.capitalize())),
            "types": [str(t) for t in row.get("types", ["Dragon"])],
            "bst": int(row.get("bst", 660)),
            "stage": "final_apex_legendary",
        }
    return out


def classify_all_species() -> tuple[dict[str, int], dict[str, dict]]:
    """Return (official_pokemon_dex_map, original_mesozoic_species_map)."""
    official_map: dict[str, int] = dict(PRIORITY_OFFICIAL_POKEMON)

    # Read species_db.json to know all official Pokémon slugs in the project
    official_slugs: set[str] = set(official_map.keys())
    if PORTED_SPECIES_JSON.exists():
        ported = json.loads(PORTED_SPECIES_JSON.read_text(encoding="utf-8"))
        for row in ported:
            sp = str(row.get("species_id", "")).strip().lower()
            if sp:
                official_slugs.add(sp)

    originals: dict[str, dict] = {}

    # 1. GameState SPECIES_BASE_DATA
    gs_species = parse_gamestate_species_base_data()
    for sid, meta in gs_species.items():
        if meta.get("national_dex_id", 0) > 0 or sid in official_slugs:
            if meta.get("national_dex_id", 0) > 0:
                official_map[sid] = int(meta["national_dex_id"])
            continue
        originals[sid] = dict(meta)

    # 2. Legendary 13 custom Mesozoic deities
    for sid, meta in load_legendaries_metadata().items():
        if sid in official_slugs:
            continue
        if sid in originals:
            originals[sid]["stage"] = "final_apex_legendary"
            if meta.get("types"):
                originals[sid]["types"] = meta["types"]
        else:
            originals[sid] = dict(meta)

    # 3. Additional custom Mesozoic species present in project assets
    for sid, meta in EXTRA_ORIGINAL_SPECIES.items():
        if sid not in originals and sid not in official_slugs:
            originals[sid] = dict(meta)

    # Assign stage cleanly for every original species
    for sid, meta in originals.items():
        if sid in STAGE_OVERRIDES:
            meta["stage"] = STAGE_OVERRIDES[sid]
        elif "stage" not in meta:
            bst = int(meta.get("bst", 440))
            if bst <= 390:
                meta["stage"] = "starter_base"
            elif bst <= 505:
                meta["stage"] = "mid_stage"
            else:
                meta["stage"] = "final_apex_legendary"

    return official_map, originals


# ==============================================================================
# GEN 4/5 DS POKÉMON CRY DSP SYNTHESIZER (numpy + scipy.signal)
# ==============================================================================

def detect_primary_timbre(types: list[str]) -> str:
    tl = [t.strip().lower() for t in types]
    for t in tl:
        if t in ("fire",):
            return "fire_volcanic"
        if t in ("water",):
            return "water_aquatic"
        if t in ("grass",):
            return "grass_flora"
        if t in ("bug",):
            return "bug_amber"
        if t in ("rock", "steel", "ground"):
            return "rock_fossil_steel"
    # Secondary typings mapped to expressive prehistoric archetypes
    if "electric" in tl:
        return "bug_amber"
    if "ice" in tl:
        return "water_aquatic"
    if "dragon" in tl or "dark" in tl:
        return "fire_volcanic"
    return "rock_fossil_steel"


def make_seed(species_id: str, seed_offset: int = 0) -> int:
    digest = hashlib.sha256(f"amber_epoch_cry:{species_id}:{seed_offset}".encode("utf-8")).hexdigest()
    return int(digest[:8], 16)


def synthesize_original_cry(
    species_id: str,
    types: list[str],
    stage: str,
    seed_offset: int = 0,
    is_primal_apex: bool = False,
) -> tuple[np.ndarray, dict]:
    """Synthesize a crisp Gen 4/5 DS-style Pokémon cry using layered oscillators,
    pitch envelopes, type-specific DSP timbre shaping, and DS downsample crunch."""
    seed = make_seed(species_id, seed_offset)
    rng = np.random.default_rng(seed)
    timbre = detect_primary_timbre(types)
    tl = [t.strip().lower() for t in types]

    # 1. Size & Evolution Stage Scaling (4-tier ladder: starter / mid / final / apex)
    dsp_bucket = stage_to_dsp_bucket(stage)
    if dsp_bucket == "starter_base":
        f0 = float(rng.uniform(400.0, 720.0))
        dur = float(rng.uniform(0.45, 0.72))
        ds_rate = int(rng.choice([18000, 20000, 22050]))
    elif dsp_bucket == "mid_stage":
        f0 = float(rng.uniform(220.0, 410.0))
        dur = float(rng.uniform(0.70, 0.98))
        ds_rate = int(rng.choice([16000, 18000, 20000]))
    elif dsp_bucket == "final_stage":
        f0 = float(rng.uniform(130.0, 240.0))
        dur = float(rng.uniform(0.95, 1.25))
        ds_rate = int(rng.choice([16000, 18000, 19000]))
    else:
        # apex / legendary / primal
        f0 = float(rng.uniform(75.0, 155.0))
        dur = float(rng.uniform(1.15, 1.55))
        ds_rate = int(rng.choice([16000, 17500, 18000]))

    if is_primal_apex or stage.strip().lower() == "primal":
        f0 = max(72.0, f0 * 0.88)
        dur = min(1.65, dur + 0.18)

    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    p = t / max(dur, 1e-6)

    # 2. Expressive Multi-Syllable Pitch Contour (classic DS cry phrasing)
    if dsp_bucket == "starter_base":
        # Playful upward chirp -> little bounce -> crisp downward flick
        up_peak = float(rng.uniform(1.24, 1.48))
        dip_val = float(rng.uniform(0.86, 0.96))
        end_mult = float(rng.uniform(0.78, 1.18))
        pitch_curve = np.interp(
            p,
            [0.0, 0.16, 0.36, 0.56, 0.78, 1.0],
            [0.92, up_peak, dip_val, up_peak * 1.04, 1.02, end_mult],
        )
        # Double-chirp syllable amplitude envelope
        syl1 = np.exp(-((p - 0.22) / 0.16) ** 2)
        syl2 = np.exp(-((p - 0.68) / 0.22) ** 2)
        amp_env = np.clip(syl1 * 0.95 + syl2 * 1.05, 0.0, 1.0)
    elif dsp_bucket == "mid_stage":
        # Dual-syllable fierce cadence with sweeping formant rise & drop
        rise1 = float(rng.uniform(1.18, 1.38))
        drop1 = float(rng.uniform(0.78, 0.90))
        rise2 = float(rng.uniform(1.10, 1.30))
        pitch_curve = np.interp(
            p,
            [0.0, 0.14, 0.38, 0.52, 0.72, 1.0],
            [0.96, rise1, drop1, rise2, 0.94, 0.72],
        )
        syl1 = np.exp(-((p - 0.24) / 0.18) ** 2)
        syl2 = np.exp(-((p - 0.66) / 0.26) ** 2)
        amp_env = np.clip(syl1 * 0.92 + syl2 * 1.0, 0.0, 1.0)
    else:
        # Final Stage / Apex / Legendary: commanding roar swell + dramatic downward pitch tail!
        peak_roar = float(rng.uniform(1.15, 1.34))
        tail_drop = float(rng.uniform(0.52, 0.68))
        pitch_curve = np.interp(
            p,
            [0.0, 0.10, 0.30, 0.55, 0.80, 1.0],
            [0.92, peak_roar, 1.06, 0.96, 0.76, tail_drop],
        )
        attack = np.clip(p / 0.06, 0.0, 1.0)
        body_swell = 0.78 + 0.22 * np.sin(np.pi * np.clip((p - 0.05) / 0.65, 0.0, 1.0))
        decay = np.clip((1.0 - p) / 0.30, 0.0, 1.0) ** 1.25
        amp_env = attack * body_swell * decay

    # Subtle natural vocal vibrato
    vib_rate = float(rng.uniform(14.0, 26.0))
    vib_depth = float(rng.uniform(0.018, 0.042))
    inst_freq = f0 * pitch_curve * (1.0 + vib_depth * np.sin(2.0 * np.pi * vib_rate * t))

    # 3. Element / Type Timbre Shaping
    if timbre == "fire_volcanic":
        # Overdriven sawtooth + crackle/roar bandpass noise burst
        phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
        saw = signal.sawtooth(phase)
        drive = float(rng.uniform(2.4, 3.8))
        core = np.tanh(drive * saw) * 0.68 + np.sin(phase * 0.5) * (0.28 if dsp_bucket in ("final_stage", "apex_legendary") else 0.12)
        noise = rng.uniform(-1.0, 1.0, n)
        bp_lo = float(rng.uniform(600.0, 950.0))
        bp_hi = float(rng.uniform(2200.0, 3600.0))
        sos = signal.butter(4, [bp_lo, bp_hi], btype="bandpass", fs=SR, output="sos")
        roar_noise = signal.sosfilt(sos, noise)
        burst_env = np.exp(-((p - 0.18) / 0.16) ** 2) + 0.55 * np.exp(-((p - 0.62) / 0.24) ** 2)
        raw = core + roar_noise * burst_env * 0.58

    elif timbre == "water_aquatic":
        # Smooth triangle/sine with rapid bubbly FM vibrato + rising pitch bend
        bubble_rate = float(rng.uniform(25.0, 38.0))
        bubble_idx = float(rng.uniform(0.14, 0.24))
        rise_bend = 1.0 + 0.18 * (p ** 1.4) * (1.0 - 0.45 * np.clip((p - 0.72) / 0.28, 0.0, 1.0))
        water_freq = inst_freq * rise_bend * (1.0 + bubble_idx * np.sin(2.0 * np.pi * bubble_rate * t))
        phase = 2.0 * np.pi * np.cumsum(water_freq) / SR
        tri = signal.sawtooth(phase, width=0.5)
        sine = np.sin(phase)
        overtone = np.sin(phase * 2.0 + 0.4 * np.sin(2.0 * np.pi * bubble_rate * t))
        raw = tri * 0.52 + sine * 0.36 + overtone * 0.18

    elif timbre == "grass_flora":
        # Warm 25% duty-cycle pulse wave + quick 2-note arpeggio trill
        trill_rate = float(rng.uniform(16.0, 24.0))
        interval = float(rng.choice([1.1892, 1.2599, 1.3348]))  # minor 3rd, major 3rd, or 4th
        trill_gate = np.where((p > 0.14) & (p < 0.62) & (np.sin(2.0 * np.pi * trill_rate * t) > 0.0), interval, 1.0)
        grass_freq = inst_freq * trill_gate
        phase = 2.0 * np.pi * np.cumsum(grass_freq) / SR
        pulse25 = np.where((phase % (2.0 * np.pi)) < (0.25 * 2.0 * np.pi), 1.0, -1.0)
        sos_lp = signal.butter(3, min(3800.0, f0 * 6.5), btype="low", fs=SR, output="sos")
        warm_pulse = signal.sosfilt(sos_lp, pulse25)
        raw = warm_pulse * 0.68 + np.sin(phase) * 0.28

    elif timbre == "bug_amber":
        # High-speed metallic FM buzz (40-70 Hz modulation) + staccato clicks
        fm_rate = float(rng.uniform(42.0, 68.0))
        fm_idx = float(rng.uniform(2.6, 4.4))
        phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
        mod = fm_idx * np.sin(2.0 * np.pi * fm_rate * t)
        buzz = np.sin(phase + mod) * 0.72 + signal.sawtooth(phase * 1.5) * 0.22
        # Crisp staccato chitin clicks
        click_times = [0.06, 0.15, 0.42, 0.50]
        clicks = np.zeros(n)
        for ct in click_times:
            ci = int(ct * n)
            clen = min(n - ci, int(SR * 0.012))
            if clen > 4:
                lt = np.linspace(0.0, 1.0, clen)
                clicks[ci : ci + clen] += np.sin(2.0 * np.pi * 2400.0 * lt * 0.012) * np.exp(-lt * 8.0) * 0.65
        raw = buzz + clicks

    else:
        # Rock / Fossil / Steel: Heavy low-passed square wave + gritty metallic ring-modulation
        phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
        sq = signal.square(phase)
        lp_cut = float(rng.uniform(950.0, 1650.0))
        sos_lp = signal.butter(4, lp_cut, btype="low", fs=SR, output="sos")
        heavy_sq = signal.sosfilt(sos_lp, sq)
        ring_hz = float(rng.uniform(110.0, 260.0)) if dsp_bucket in ("final_stage", "apex_legendary") else float(rng.uniform(280.0, 520.0))
        ring_mod = heavy_sq * np.sin(2.0 * np.pi * ring_hz * t)
        raw = heavy_sq * 0.62 + ring_mod * 0.46

    # 4. Stage-Specific Roar & Secondary Type Harmonic Accents
    base_phase = 2.0 * np.pi * np.cumsum(inst_freq) / SR
    if dsp_bucket in ("final_stage", "apex_legendary"):
        # Deep sub-bass roar + gritty FM growl
        sub_roar = np.sin(base_phase * 0.5) * (0.42 if dsp_bucket == "apex_legendary" else 0.30)
        growl = np.tanh(2.5 * np.sin(base_phase + 2.2 * np.sin(2.0 * np.pi * 34.0 * t))) * 0.28
        raw = raw * 0.74 + sub_roar + growl

    if "electric" in tl and timbre != "bug_amber":
        raw += np.sin(base_phase * 2.0 + 3.0 * np.sin(2.0 * np.pi * 58.0 * t)) * 0.22
    if "ice" in tl:
        raw += np.sin(base_phase * 3.0) * np.exp(-p * 3.2) * 0.20
    if "ghost" in tl or "psychic" in tl:
        raw += np.sin(base_phase * 1.5 + 1.8 * np.sin(2.0 * np.pi * 9.0 * t)) * 0.22
    if "fairy" in tl:
        raw += np.sin(base_phase * 2.5) * 0.18

    sig = raw * amp_env

    # 5. Primal Awakening / Apex Variants: Sub-octave harmonic + short resonant echo tail
    if is_primal_apex or stage.strip().lower() == "primal":
        sub_oct = np.sin(base_phase * 0.5) * amp_env * 0.48
        sig = sig * 0.82 + sub_oct
        # Pad 0.22s for resonant echo tail
        pad_n = int(SR * 0.22)
        ext = np.concatenate([sig, np.zeros(pad_n)])
        d1 = int(SR * 0.058)
        d2 = int(SR * 0.122)
        echo = np.zeros_like(ext)
        echo[d1:] += ext[:-d1] * 0.36
        echo[d2:] += ext[:-d2] * 0.20
        sos_res = signal.butter(2, [280.0, 1950.0], btype="bandpass", fs=SR, output="sos")
        ext = ext + signal.sosfilt(sos_res, echo)
        sig = ext

    # 6. Authentic DS / GBA Polish: Mild bitcrush + downsample/upsample crunch (16-22kHz -> 44.1kHz)
    peak = float(np.max(np.abs(sig)))
    if peak > 1e-6:
        sig = sig / peak
    # Downsample to DS rate and resample back to 44.1 kHz
    g = math.gcd(SR, ds_rate)
    down = signal.resample_poly(sig, ds_rate // g, SR // g)
    # Subtle 11-bit DS ADPCM-style quantization
    levels = 1024.0
    down = np.round(down * levels) / levels
    crushed = signal.resample_poly(down, SR // g, ds_rate // g)

    # Smooth 4ms fade-in/out to prevent clicks
    fade_n = min(len(crushed) // 10, int(SR * 0.006))
    if fade_n > 2:
        crushed[:fade_n] *= np.linspace(0.0, 1.0, fade_n)
        crushed[-fade_n:] *= np.linspace(1.0, 0.0, fade_n)

    profile = {
        "id": species_id,
        "species_id": species_id,
        "mode": "original",
        "stage": normalize_stage_name(stage),
        "dsp_stage": dsp_bucket,
        "type": (types[0].strip().lower() if types else "rock"),
        "types": types,
        "primary_timbre": timbre,
        "fundamental_hz": round(f0, 1),
        "duration_sec": round(dur, 3),
        "ds_rate_hz": ds_rate,
        "seed": seed,
        "seed_offset": seed_offset,
        "is_primal_apex": bool(is_primal_apex or stage.strip().lower() == "primal"),
    }
    return crushed.astype(np.float32), profile


# ==============================================================================
# FFMPEG EXPORT & FUSION CRY BLENDING
# ==============================================================================

def write_float_wav(samples: np.ndarray, path: Path, sr: int = SR) -> None:
    peak = float(np.max(np.abs(samples)))
    if peak > 1e-6:
        samples = samples / peak * 0.92
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def measure_peak_db(ffmpeg: str, src: Path) -> float | None:
    res = subprocess.run(
        [ffmpeg, "-hide_banner", "-i", str(src), "-af", "volumedetect", "-f", "null", "-"],
        capture_output=True,
        text=True,
        check=False,
    )
    m = re.search(r"max_volume:\s*(-?[0-9.]+)\s*dB", res.stderr)
    return float(m.group(1)) if m else None


def encode_cry_ogg_norm(ffmpeg: str, src: Path, dst: Path) -> None:
    """Trim silence, normalize peak to -1.0 dB, and encode 44.1 kHz mono .ogg (q=5)."""
    with tempfile.TemporaryDirectory() as td:
        trimmed = Path(td) / "trimmed.wav"
        trim_f = (
            "silenceremove=start_periods=1:start_silence=0.005:start_threshold=-45dB,"
            "areverse,"
            "silenceremove=start_periods=1:start_silence=0.012:start_threshold=-45dB,"
            "areverse"
        )
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(src),
                "-vn", "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le",
                "-af", trim_f,
                str(trimmed),
            ],
            check=True,
        )
        if not trimmed.exists() or trimmed.stat().st_size < 256:
            subprocess.run(
                [
                    ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                    "-i", str(src),
                    "-vn", "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le",
                    str(trimmed),
                ],
                check=True,
            )
        peak = measure_peak_db(ffmpeg, trimmed)
        gain = (-1.1 - peak) if (peak is not None and peak > -60.0) else 0.0
        gain = max(-18.0, min(24.0, gain))
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(trimmed),
                "-vn", "-ar", str(SR), "-ac", "1",
                "-af", f"volume={gain:.2f}dB,alimiter=limit=0.891:level=disabled:attack=2:release=25",
                "-c:a", "libvorbis", "-q:a", "5",
                str(dst),
            ],
            check=True,
        )


def decode_cry_to_float(ffmpeg: str, src: Path) -> np.ndarray:
    with tempfile.TemporaryDirectory() as td:
        raw_wav = Path(td) / "dec.wav"
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(src), "-vn", "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le",
                str(raw_wav),
            ],
            check=True,
        )
        with wave.open(str(raw_wav), "rb") as wf:
            frames = wf.readframes(wf.getnframes())
        arr = np.frombuffer(frames, dtype=np.int16).astype(np.float32) / 32768.0
        return arr


def find_species_cry_file(species_id: str) -> Path | None:
    sp = species_id.strip().lower()
    for cand in (
        CRIES_DIR / f"{sp}.ogg",
        CRIES_DIR / f"{sp}.wav",
        CRIES_DIR / "pokemon" / f"{sp}.ogg",
    ):
        if cand.exists():
            return cand
    return None


def blend_fusion_cry(ffmpeg: str, head_id: str, body_id: str) -> Path | None:
    """Blend Head species pitch/tempo contour with Body species timbre & roar -> fusions/<head>.<body>.ogg."""
    h_path = find_species_cry_file(head_id)
    b_path = find_species_cry_file(body_id)
    if h_path is None or b_path is None:
        return None
    h_sig = decode_cry_to_float(ffmpeg, h_path)
    b_sig = decode_cry_to_float(ffmpeg, b_path)
    if len(h_sig) < 256 or len(b_sig) < 256:
        return None

    # Target duration anchored to Head tempo (blended slightly toward Body)
    target_n = int(len(h_sig) * 0.70 + len(b_sig) * 0.30)
    target_n = max(int(SR * 0.40), min(int(SR * 1.75), target_n))

    h_rs = signal.resample(h_sig, target_n)
    # Pitch-shift Body slightly deeper (-2 semitones) while conforming to target tempo
    b_deep_n = int(len(b_sig) * 1.12)
    b_rs = signal.resample(signal.resample(b_sig, b_deep_n), target_n)

    # Extract Head amplitude envelope to imprint Head articulation/tempo onto Body timbre
    win = max(64, int(SR * 0.018))
    kernel = np.ones(win, dtype=np.float32) / float(win)
    h_env = np.sqrt(np.convolve(h_rs ** 2, kernel, mode="same") + 1e-8)
    h_env /= max(1e-5, float(np.max(h_env)))

    # Smooth crossfade: Head leads attack & high contour, Body anchors mid/tail roar & timbre
    t_norm = np.linspace(0.0, 1.0, target_n, dtype=np.float32)
    head_w = np.clip(1.05 - t_norm * 0.55, 0.32, 0.92)
    body_w = np.clip(0.35 + t_norm * 0.60, 0.35, 0.92)

    # Slight 45ms onset stagger for natural dual-resonance fusion cry
    stagger = int(SR * 0.045)
    b_shifted = np.zeros_like(b_rs)
    if stagger < target_n:
        b_shifted[stagger:] = b_rs[:-stagger]

    blended = h_rs * head_w + (b_shifted * (0.55 + 0.45 * h_env)) * body_w

    FUSION_CRIES_DIR.mkdir(parents=True, exist_ok=True)
    out_ogg = FUSION_CRIES_DIR / f"{head_id.lower()}.{body_id.lower()}.ogg"
    with tempfile.TemporaryDirectory() as td:
        tmp_wav = Path(td) / "blend.wav"
        write_float_wav(blended, tmp_wav)
        encode_cry_ogg_norm(ffmpeg, tmp_wav, out_ogg)
    return out_ogg


# ==============================================================================
# MAIN HYBRID PIPELINE EXECUTION
# ==============================================================================

def download_official_cry(ffmpeg: str, species_id: str, dex_id: int, use_legacy: bool = False) -> bool:
    urls = (
        [POKEAPI_CRY_LEGACY_URL.format(dex_id=dex_id), POKEAPI_CRY_LATEST_URL.format(dex_id=dex_id)]
        if use_legacy
        else [POKEAPI_CRY_LATEST_URL.format(dex_id=dex_id)]
    )
    dst = CRIES_DIR / f"{species_id}.ogg"
    with tempfile.TemporaryDirectory() as td:
        last_exc: Exception | None = None
        for idx, url in enumerate(urls):
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            try:
                with urllib.request.urlopen(req, timeout=20) as resp:
                    data = resp.read()
                if len(data) < 512 or data[:16].lstrip().lower().startswith((b"<html", b"<!doc")):
                    continue
                # Note: PokeAPI latest/25.ogg (Pikachu) is an MP3 payload named .ogg;
                # ffmpeg inspects container/codec bytes automatically and re-encodes cleanly to Ogg Vorbis.
                raw_ext = ".mp3" if data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xf2") or data[:3] == b"ID3" else ".ogg"
                raw_ogg = Path(td) / f"{dex_id}{raw_ext}"
                raw_ogg.write_bytes(data)
                encode_cry_ogg_norm(ffmpeg, raw_ogg, dst)
                # Remove stale synthetic .wav duplicate if any (e.g. audino.wav / chansey.wav)
                for stale in (CRIES_DIR / f"{species_id}.wav", CRIES_DIR / f"{species_id}.wav.import"):
                    if stale.exists():
                        stale.unlink()
                if use_legacy and idx == 1:
                    print(f"  [OFFICIAL_INFO] {species_id} (#{dex_id}) has no legacy cry; fell back to latest.")
                return True
            except Exception as exc:
                last_exc = exc
        if last_exc is not None:
            print(f"  [OFFICIAL_ERR] {species_id} (#{dex_id}): {last_exc}")
        return False


def _load_profile_overrides(config_path: Path) -> tuple[dict[str, dict], list[dict]]:
    """Load user-editable species overrides from cry_profiles.json (supports compact 'species' schema)."""
    overrides: dict[str, dict] = {}
    existing_fusions: list[dict] = []
    if not config_path.exists():
        return overrides, existing_fusions
    try:
        prev = json.loads(config_path.read_text(encoding="utf-8"))
        for row in prev.get("original_species", []):
            sid = str(row.get("id", row.get("species_id", ""))).strip().lower()
            if sid:
                overrides[sid] = dict(row)
        for row in prev.get("species", []):
            if not isinstance(row, dict):
                continue
            sid = str(row.get("id", row.get("species_id", ""))).strip().lower()
            if sid:
                overrides[sid] = dict(row)
        existing_fusions = list(prev.get("signature_fusions", []))
    except Exception as exc:
        print(f"[HybridCries] Warning parsing {config_path}: {exc}")
    return overrides, existing_fusions


def run_hybrid_pipeline(
    only_species: str = "",
    skip_official: bool = False,
    config_path: Path | None = None,
    only_configured: bool = False,
) -> None:
    CRIES_DIR.mkdir(parents=True, exist_ok=True)
    PROFILES_JSON.parent.mkdir(parents=True, exist_ok=True)
    ffmpeg = find_ffmpeg()
    print(f"[HybridCries] Using ffmpeg: {ffmpeg}")

    active_cfg = config_path if config_path is not None else PROFILES_JSON
    overrides, existing_fusions = _load_profile_overrides(active_cfg)

    official_map_raw, originals_raw = classify_all_species()

    # Merge config-driven overrides from cry_profiles.json["species"]
    official_entries: dict[str, dict] = {}
    originals: dict[str, dict] = {}

    if only_configured and overrides:
        for sid, row in overrides.items():
            mode = str(row.get("mode", "original")).strip().lower()
            if mode == "official":
                official_entries[sid] = {
                    "id": sid,
                    "mode": "official",
                    "pokedex_id": int(row.get("pokedex_id", official_map_raw.get(sid, 0))),
                    "use_legacy": bool(row.get("use_legacy", False)),
                }
            else:
                raw_type = str(row.get("type", "fire")).strip().lower()
                raw_types = row.get("types", [raw_type.capitalize()])
                originals[sid] = {
                    "display_name": str(row.get("display_name", sid.capitalize())),
                    "types": [str(t) for t in raw_types] if isinstance(raw_types, list) else [raw_type.capitalize()],
                    "stage": normalize_stage_name(str(row.get("stage", "starter"))),
                    "seed_offset": int(row.get("seed_offset", 0)),
                    "is_primal_apex": bool(row.get("is_primal_apex", str(row.get("stage", "")).lower() == "primal")),
                }
    else:
        for sp_id, dex_id in official_map_raw.items():
            ov = overrides.get(sp_id, {})
            official_entries[sp_id] = {
                "id": sp_id,
                "mode": "official",
                "pokedex_id": int(ov.get("pokedex_id", dex_id)),
                "use_legacy": bool(ov.get("use_legacy", False)),
            }
        for sid, meta in originals_raw.items():
            ov = overrides.get(sid, {})
            merged = dict(meta)
            merged["stage"] = normalize_stage_name(str(ov.get("stage", meta.get("stage", "mid"))))
            if "type" in ov and str(ov["type"]).strip():
                t0 = str(ov["type"]).strip().capitalize()
                rest = [t for t in merged.get("types", []) if t.lower() != t0.lower()]
                merged["types"] = [t0] + rest[:1]
            merged["seed_offset"] = int(ov.get("seed_offset", 0))
            merged["is_primal_apex"] = bool(ov.get("is_primal_apex", merged["stage"] == "primal"))
            originals[sid] = merged

        # Include any brand-new custom species added directly into cry_profiles.json["species"]
        primal_var_ids = {v for v, _ in PRIMAL_APEX_VARIANTS}
        for sid, ov in overrides.items():
            if sid in official_entries or sid in originals or sid in primal_var_ids:
                continue
            mode = str(ov.get("mode", "original")).strip().lower()
            if mode == "official" and int(ov.get("pokedex_id", 0)) > 0:
                official_entries[sid] = {
                    "id": sid,
                    "mode": "official",
                    "pokedex_id": int(ov["pokedex_id"]),
                    "use_legacy": bool(ov.get("use_legacy", False)),
                }
            elif mode == "original":
                t0 = str(ov.get("type", "rock")).strip().capitalize()
                originals[sid] = {
                    "display_name": str(ov.get("display_name", sid.capitalize())),
                    "types": [t0],
                    "stage": normalize_stage_name(str(ov.get("stage", "starter"))),
                    "seed_offset": int(ov.get("seed_offset", 0)),
                    "is_primal_apex": bool(ov.get("is_primal_apex", str(ov.get("stage", "")).lower() == "primal")),
                }

    only_lc = only_species.strip().lower()

    # 1. Official Pokémon Cries (PokeAPI latest or legacy -> res://assets/audio/cries/<species_id>.ogg @ -1 dB)
    official_ok = 0
    official_targets = [
        (sp_id, ent) for sp_id, ent in sorted(official_entries.items())
        if (not only_lc or sp_id == only_lc) and ent["pokedex_id"] > 0
    ]
    if not skip_official and official_targets:
        print(f"[HybridCries] Downloading & normalizing {len(official_targets)} official Pokémon cries from PokeAPI...")
        for sp_id, ent in official_targets:
            if download_official_cry(ffmpeg, sp_id, ent["pokedex_id"], use_legacy=ent["use_legacy"]):
                official_ok += 1
        print(f"[HybridCries] Official cries ported: {official_ok}/{len(official_targets)}")

    # 2. Original Mesozoic Species Cries (Gen 4/5 DS Synth -> res://assets/audio/cries/<species_id>.ogg @ -1 dB)
    profiles_list: list[dict] = []
    compact_species_map: dict[str, dict] = {}
    synth_count = 0
    with tempfile.TemporaryDirectory() as td:
        tmp_dir = Path(td)
        for sid in sorted(originals.keys()):
            meta = originals[sid]
            offset = int(meta.get("seed_offset", 0))
            stage_norm = normalize_stage_name(str(meta.get("stage", "mid")))
            is_pa = bool(meta.get("is_primal_apex", False))
            out_ogg = CRIES_DIR / f"{sid}.ogg"

            compact_species_map[sid] = {
                "id": sid,
                "mode": "original",
                "stage": stage_norm,
                "type": (meta["types"][0].strip().lower() if meta.get("types") else "rock"),
                "seed_offset": offset,
            }

            if only_lc and sid != only_lc:
                _, prof = synthesize_original_cry(sid, meta["types"], stage_norm, offset, is_pa)
                prof["display_name"] = meta.get("display_name", sid.capitalize())
                prof["classification"] = "original"
                prof["output_path"] = f"res://assets/audio/cries/{sid}.ogg"
                if out_ogg.exists():
                    prof["bytes"] = out_ogg.stat().st_size
                profiles_list.append(prof)
                continue

            samples, prof = synthesize_original_cry(sid, meta["types"], stage_norm, offset, is_pa)
            tmp_wav = tmp_dir / f"{sid}.wav"
            write_float_wav(samples, tmp_wav)
            encode_cry_ogg_norm(ffmpeg, tmp_wav, out_ogg)

            for stale in (CRIES_DIR / f"{sid}.wav", CRIES_DIR / f"{sid}.wav.import"):
                if stale.exists():
                    stale.unlink()

            prof["display_name"] = meta.get("display_name", sid.capitalize())
            prof["classification"] = "original"
            prof["output_path"] = f"res://assets/audio/cries/{sid}.ogg"
            prof["bytes"] = out_ogg.stat().st_size
            profiles_list.append(prof)
            synth_count += 1

        # 3. Primal Awakening / Apex Variant Cries (sub-octave + resonant echo tail)
        if not only_configured:
            for var_id, base_id in PRIMAL_APEX_VARIANTS:
                if base_id not in originals:
                    continue
                meta = originals[base_id]
                ov = overrides.get(var_id, {})
                offset = int(ov.get("seed_offset", 0))
                var_stage = "primal" if "primal" in var_id else "apex"
                out_ogg = CRIES_DIR / f"{var_id}.ogg"

                compact_species_map[var_id] = {
                    "id": var_id,
                    "mode": "original",
                    "stage": var_stage,
                    "type": (meta["types"][0].strip().lower() if meta.get("types") else "rock"),
                    "seed_offset": offset,
                    "base_species_id": base_id,
                    "is_primal_apex": True,
                }

                if only_lc and var_id != only_lc and base_id != only_lc:
                    _, prof = synthesize_original_cry(base_id, meta["types"], var_stage, offset, True)
                    prof["id"] = var_id
                    prof["species_id"] = var_id
                    prof["base_species_id"] = base_id
                    prof["display_name"] = f"{meta.get('display_name', base_id.capitalize())} ({'Primal' if 'primal' in var_id else 'Apex'})"
                    prof["classification"] = "primal_apex_variant"
                    prof["output_path"] = f"res://assets/audio/cries/{var_id}.ogg"
                    if out_ogg.exists():
                        prof["bytes"] = out_ogg.stat().st_size
                    profiles_list.append(prof)
                    continue

                samples, prof = synthesize_original_cry(base_id, meta["types"], var_stage, offset, True)
                tmp_wav = tmp_dir / f"{var_id}.wav"
                write_float_wav(samples, tmp_wav)
                encode_cry_ogg_norm(ffmpeg, tmp_wav, out_ogg)
                prof["id"] = var_id
                prof["species_id"] = var_id
                prof["base_species_id"] = base_id
                prof["display_name"] = f"{meta.get('display_name', base_id.capitalize())} ({'Primal' if 'primal' in var_id else 'Apex'})"
                prof["classification"] = "primal_apex_variant"
                prof["output_path"] = f"res://assets/audio/cries/{var_id}.ogg"
                prof["bytes"] = out_ogg.stat().st_size
                profiles_list.append(prof)
                synth_count += 1

    print(f"[HybridCries] Synthesized {synth_count} original & Primal/Apex DS-style .ogg cries.")

    # Add official species to compact "species" array
    for sp_id, ent in sorted(official_entries.items()):
        compact_species_map[sp_id] = {
            "id": sp_id,
            "mode": "official",
            "pokedex_id": ent["pokedex_id"],
            "use_legacy": ent["use_legacy"],
        }

    # Order "species" with featured entries first (kindlony, finnyx, cycylo, pyrodon, tyrantrum), then original -> primal/apex -> official
    ordered_species: list[dict] = []
    seen_ids: set[str] = set()
    for fid in FEATURED_SPECIES_ORDER:
        if fid in compact_species_map:
            ordered_species.append(compact_species_map[fid])
            seen_ids.add(fid)
    for sid in sorted(originals.keys()):
        if sid not in seen_ids and sid in compact_species_map:
            ordered_species.append(compact_species_map[sid])
            seen_ids.add(sid)
    for var_id, _ in PRIMAL_APEX_VARIANTS:
        if var_id not in seen_ids and var_id in compact_species_map:
            ordered_species.append(compact_species_map[var_id])
            seen_ids.add(var_id)
    for sp_id in sorted(official_entries.keys()):
        if sp_id not in seen_ids and sp_id in compact_species_map:
            ordered_species.append(compact_species_map[sp_id])
            seen_ids.add(sp_id)

    # 4. Pre-generate Signature Fusion Blended Cries (Head pitch/tempo x Body timbre/roar)
    fusion_entries: list[dict] = []
    if not only_lc and not only_configured:
        for h_id, b_id in SIGNATURE_FUSION_CRIES:
            blended_path = blend_fusion_cry(ffmpeg, h_id, b_id)
            if blended_path is not None and blended_path.exists():
                fusion_entries.append({
                    "fusion_key": f"{h_id}.{b_id}",
                    "head_id": h_id,
                    "body_id": b_id,
                    "output_path": f"res://assets/audio/cries/fusions/{h_id}.{b_id}.ogg",
                    "bytes": blended_path.stat().st_size,
                })
        print(f"[HybridCries] Generated {len(fusion_entries)} pre-blended signature fusion cries.")
    else:
        fusion_entries = existing_fusions

    if only_configured:
        print(f"[HybridCries] Processed {len(ordered_species)} configured species from {active_cfg}.")
        return

    # 5. Write res://data/cry_profiles.json with clean editable "species" array first!
    manifest = {
        "schema_version": 3,
        "generator": "tools/generate_original_cries.py",
        "format": "44.1kHz mono Ogg Vorbis (q=5), silence-trimmed, peak -1.0 dB",
        "official_source": "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/{latest|legacy}/<pokedex_id>.ogg",
        "howto_regenerate": "Edit any entry in 'species' (seed_offset, stage, type, use_legacy) and run: python tools/generate_original_cries.py --species <id>",
        "species": ordered_species,
        "signature_fusions": fusion_entries,
        "original_species": profiles_list,
        "official_direct_species": [
            {
                "species_id": sp,
                "pokedex_id": ent["pokedex_id"],
                "use_legacy": ent["use_legacy"],
                "output_path": f"res://assets/audio/cries/{sp}.ogg",
            }
            for sp, ent in sorted(official_entries.items())
        ],
    }
    PROFILES_JSON.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"[HybridCries] Wrote config & tuning manifest ({len(ordered_species)} species): {PROFILES_JSON}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Hybrid Official + Gen 4/5 Original Pokémon Cry Pipeline")
    ap.add_argument("--species", type=str, default="", help="Regenerate a single species id (original or official)")
    ap.add_argument("--config", type=str, default="", help="Path to custom cry_profiles.json config file")
    ap.add_argument("--only-configured", action="store_true", help="Process only entries listed in --config / cry_profiles.json")
    ap.add_argument("--skip-official", action="store_true", help="Skip downloading official PokeAPI cries")
    ap.add_argument("--blend", nargs=2, metavar=("HEAD", "BODY"), help="Generate a single blended fusion cry")
    args = ap.parse_args()

    if args.blend:
        ff = find_ffmpeg()
        out = blend_fusion_cry(ff, args.blend[0], args.blend[1])
        print(f"[HybridCries] Blended fusion cry -> {out}")
    else:
        cfg_path = Path(args.config) if args.config else None
        run_hybrid_pipeline(
            only_species=args.species,
            skip_official=args.skip_official,
            config_path=cfg_path,
            only_configured=args.only_configured,
        )
