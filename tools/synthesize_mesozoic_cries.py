#!/usr/bin/env python3
"""
Archetype-Driven Retro-Modern Layered Mesozoic Species Cry Synthesizer
for Amber Epoch (res://assets/audio/cries/<species_id>.wav).
Produces 44.1kHz, 16-bit mono PCM WAV files (0.48s - 0.92s), peak-normalized to -6.0 dB.
"""

import array
import hashlib
import math
import os
import re
import wave

PROJECT_ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot"
GAME_STATE_PATH = os.path.join(PROJECT_ROOT, "scripts", "core", "game_state.gd")
CUTOUTS_DIR = os.path.join(PROJECT_ROOT, "assets", "sprites", "cutouts")
CRIES_DIR = os.path.join(PROJECT_ROOT, "assets", "audio", "cries")

SAMPLE_RATE = 44100
TARGET_PEAK_DB = -6.0
TARGET_PEAK_AMP = 10.0 ** (TARGET_PEAK_DB / 20.0)  # ~0.5012

# Extended metadata for the 19 extra Mesozoic species in cutouts/ beyond SPECIES_BASE_DATA
EXTENDED_META = {
    "aetheronyx":   {"types": ["Psychic", "Dragon"], "bst": 550, "tier": "apex"},
    "ambershell":   {"types": ["Bug", "Rock"],       "bst": 360, "tier": "small"},
    "ankylosteel":  {"types": ["Steel", "Rock"],     "bst": 525, "tier": "heavy"},
    "aurevoir":     {"types": ["Ghost", "Fairy"],    "bst": 510, "tier": "mystic"},
    "calderex":     {"types": ["Fire", "Rock"],      "bst": 545, "tier": "heavy"},
    "chicxulith":   {"types": ["Rock", "Dark"],      "bst": 590, "tier": "apex"},
    "chronofossil": {"types": ["Psychic", "Steel"],  "bst": 580, "tier": "apex"},
    "glaciomast":   {"types": ["Ice", "Ground"],     "bst": 535, "tier": "heavy"},
    "gondwaroot":   {"types": ["Grass", "Ground"],   "bst": 530, "tier": "heavy"},
    "nautilore":    {"types": ["Water", "Psychic"],  "bst": 430, "tier": "mid"},
    "pyroraptor":   {"types": ["Fire", "Dragon"],    "bst": 485, "tier": "mid"},
    "quetzalquaza": {"types": ["Dragon", "Flying"],  "bst": 600, "tier": "apex"},
    "rexolith":     {"types": ["Rock", "Dragon"],    "bst": 560, "tier": "apex"},
    "solatitan":    {"types": ["Fire", "Steel"],     "bst": 575, "tier": "apex"},
    "tarwraith":    {"types": ["Ghost", "Poison"],   "bst": 495, "tier": "mystic"},
    "thalassor":    {"types": ["Water", "Dragon"],   "bst": 545, "tier": "heavy"},
    "triceroot":    {"types": ["Grass", "Rock"],     "bst": 515, "tier": "heavy"},
    "voltaeryx":    {"types": ["Electric", "Flying"],"bst": 505, "tier": "mid"},
    "voltraptor":   {"types": ["Electric", "Dragon"],"bst": 490, "tier": "mid"},
}


def parse_species_base_data() -> dict:
    meta = dict(EXTENDED_META)
    with open(GAME_STATE_PATH, "r", encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"const SPECIES_BASE_DATA:\s*Dictionary\s*=\s*\{(.*?)\n\}", text, flags=re.DOTALL)
    if not m:
        return meta
    block = m.group(1)
    # Parse each top-level species block
    for sp_match in re.finditer(r'\t"([a-z0-9_]+)":\s*\{(.*?)\n\t\},', block, flags=re.DOTALL):
        sp_id = sp_match.group(1).lower()
        body = sp_match.group(2)
        tm = re.search(r'"types":\s*\[(.*?)\]', body)
        types = [t.strip().strip('"').strip("'") for t in tm.group(1).split(",")] if tm else ["Normal"]
        bm = re.search(r'"base_stats":\s*\{(.*?)\}', body)
        bst = 420
        if bm:
            nums = [int(n) for n in re.findall(r':\s*(\d+)', bm.group(1))]
            if nums:
                bst = sum(nums)
        tier = "small" if bst <= 390 else ("apex" if bst >= 540 else ("heavy" if bst >= 490 else "mid"))
        meta[sp_id] = {"types": types, "bst": bst, "tier": tier}
    return meta


def deterministic_rng(species_id: str):
    digest = hashlib.sha256(f"amber_epoch_cry_v2_{species_id}".encode("utf-8")).digest()
    state = int.from_bytes(digest[:8], "little")

    def rand_u():
        nonlocal state
        state = (state * 6364136223846793005 + 1442695040888963407) & ((1 << 64) - 1)
        return ((state >> 11) & ((1 << 53) - 1)) / float(1 << 53)

    return rand_u


def synth_species_cry(species_id: str, info: dict) -> list[float]:
    rand_u = deterministic_rng(species_id)
    types = [t.lower() for t in info.get("types", ["normal"])]
    bst = int(info.get("bst", 420))
    tier = str(info.get("tier", "mid"))

    is_starter = species_id in ("kindlony", "finnyx", "cycylo")
    is_small = is_starter or tier == "small" or species_id in ("microrapt", "velorix", "trilobug", "archaoplume", "sapshell", "amberglow")
    is_heavy = (tier in ("heavy", "apex")) or species_id in ("fulgurops", "monsoodon", "gildodon", "pyrodon", "tidalyx", "verdalo", "spinosurge", "tricerock", "ankylith", "cryodon", "ashenmaw")
    has_amber_elec = any(t in types for t in ("electric", "steel", "psychic")) or species_id in ("amberglow", "gildodon", "fulgurops", "conduit_fossil")
    has_ghost_dark = any(t in types for t in ("ghost", "dark", "poison")) or species_id in ("ashenmaw", "extinction_fossil", "tarwraith")
    has_bug_grass = any(t in types for t in ("bug", "grass", "flying")) or species_id in ("cycadwing", "nectaraptor", "cycylo")
    has_fire = "fire" in types
    has_water_ice = any(t in types for t in ("water", "ice"))

    # Duration: agile/small 0.48-0.64s, mid 0.60-0.74s, heavy/apex 0.72-0.92s
    if is_small and not is_heavy:
        dur = 0.48 + rand_u() * 0.16
    elif is_heavy:
        dur = 0.72 + rand_u() * 0.20
    else:
        dur = 0.58 + rand_u() * 0.16

    n_samples = int(SAMPLE_RATE * dur)
    buf = [0.0] * n_samples

    # Species-specific unique fundamental frequencies & pitch contours
    if is_small and not is_heavy:
        f0 = 420.0 + rand_u() * 280.0
        f_mid = f0 * (1.28 + rand_u() * 0.42)
        f_end = f0 * (0.86 + rand_u() * 0.48)
        mod_ratio = 2.0 if rand_u() < 0.5 else 3.0
        mod_idx = 2.2 + rand_u() * 2.4
    elif is_heavy:
        f0 = 72.0 + rand_u() * 58.0
        f_mid = f0 * (1.18 + rand_u() * 0.26)
        f_end = f0 * (0.62 + rand_u() * 0.20)
        mod_ratio = 1.5 if rand_u() < 0.5 else 2.0
        mod_idx = 3.2 + rand_u() * 2.8
    else:
        f0 = 210.0 + rand_u() * 170.0
        f_mid = f0 * (1.22 + rand_u() * 0.34)
        f_end = f0 * (0.78 + rand_u() * 0.34)
        mod_ratio = 2.0 if rand_u() < 0.6 else 2.5
        mod_idx = 2.5 + rand_u() * 2.2

    vib_rate = (22.0 + rand_u() * 18.0) if has_bug_grass else ((6.5 + rand_u() * 5.0) if has_ghost_dark else (10.0 + rand_u() * 11.0))
    vib_depth = 0.045 if has_ghost_dark else (0.032 if has_bug_grass else 0.018)
    split_pt = 0.30 + rand_u() * 0.24
    trill_gap = (0.34 + rand_u() * 0.14) if (is_small and not is_heavy) else -1.0

    # Formant / roar noise filter state
    lp_noise = 0.0
    bp_noise = 0.0
    phase_c = 0.0
    phase_m = 0.0
    phase_sub = 0.0
    phase_shim = 0.0
    phase_formant = 0.0

    shim_f = 1350.0 + rand_u() * 950.0
    formant_start = (420.0 + rand_u() * 260.0) if is_heavy else (720.0 + rand_u() * 420.0)
    formant_end = formant_start * (0.48 + rand_u() * 0.28)
    crackle_thresh = 0.968 if has_amber_elec else (0.982 if has_fire else 1.1)

    two_pi = 2.0 * math.pi
    inv_sr = 1.0 / SAMPLE_RATE

    for i in range(n_samples):
        t = i * inv_sr
        u = i / float(n_samples)

        # Piecewise smooth pitch bend contour
        if u < split_pt:
            k = u / max(0.01, split_pt)
            freq = f0 + (f_mid - f0) * (k * (2.0 - k))
        else:
            k = (u - split_pt) / max(0.01, 1.0 - split_pt)
            freq = f_mid + (f_end - f_mid) * (k * k)

        # Vibrato + water/ice bubbly LFO modulation
        vib = 1.0 + math.sin(two_pi * vib_rate * t) * vib_depth
        if has_water_ice:
            vib *= 1.0 + math.sin(two_pi * (14.0 + u * 8.0) * t) * 0.045
        inst_f = max(36.0, freq * vib)

        # Envelope with crisp attack, dual-note chirp articulation for small/starters, smooth tail
        att = min(1.0, u / 0.045)
        rel = min(1.0, (1.0 - u) / 0.22)
        env = att * (rel ** 1.35)
        if trill_gap > 0.0:
            # Energetic dual-note chirp articulation!
            dip = abs(u - trill_gap)
            if dip < 0.055:
                env *= 0.22 + 0.78 * (dip / 0.055)

        # Layer 1: Core retro-modern FM vocal oscillator
        phase_c += two_pi * inst_f * inv_sr
        phase_m += two_pi * (inst_f * mod_ratio) * inv_sr
        fm_index_env = mod_idx * (0.45 + 0.55 * (1.0 - u))
        core = math.sin(phase_c + math.sin(phase_m) * fm_index_env)
        # Retro DS/Game Boy gentle square-harmonic grit
        grit = 0.24 * (1.0 if math.sin(phase_c) >= 0.0 else -1.0)
        sig = (core * 0.76 + grit) * env

        # Layer 2: Heavy / Armored / Apex sub-bass growl + resonant formant sweep + roar noise
        if is_heavy:
            sub_f = inst_f * 0.5
            phase_sub += two_pi * sub_f * inv_sr
            # Rich saw-like sub-growl
            sub_wave = (2.0 * ((phase_sub / two_pi) % 1.0) - 1.0) * 0.45 + math.sin(phase_sub) * 0.55
            # Resonant formant sweep
            fm_f = formant_start + (formant_end - formant_start) * u
            phase_formant += two_pi * fm_f * inv_sr
            formant_voice = math.sin(phase_formant) * (0.5 + 0.5 * math.sin(phase_c * 0.5))
            # Bandpass filtered roar noise
            wn = rand_u() * 2.0 - 1.0
            lp_noise = lp_noise * 0.84 + wn * 0.16
            bp_noise = bp_noise * 0.92 + (lp_noise - bp_noise) * 0.18
            roar_env = env * (0.65 + 0.35 * math.sin(u * math.pi))
            sig += (sub_wave * 0.58 + formant_voice * 0.36 + bp_noise * 0.55) * roar_env

        # Layer 3: Amber / Electric / Psychic crystalline harmonic shimmer & static crackle
        if has_amber_elec:
            sh_f = shim_f * (1.0 + 0.18 * math.sin(two_pi * 6.0 * t))
            phase_shim += two_pi * sh_f * inv_sr
            shimmer = (math.sin(phase_shim) + 0.5 * math.sin(phase_shim * 1.5)) * 0.22 * (rel ** 0.9)
            crackle = (rand_u() * 2.0 - 1.0) * 0.48 if rand_u() > crackle_thresh else 0.0
            sig += (shimmer + crackle) * env

        # Layer 4: Ghost / Dark eerie harmonic vibrato tail
        if has_ghost_dark:
            tail_f = (inst_f * 1.498) * (1.0 + 0.065 * math.sin(two_pi * 5.8 * t))
            eerie = math.sin(two_pi * tail_f * t) * 0.30 * (u ** 0.6) * (rel ** 0.85)
            sig += eerie

        # Layer 5: Fire crackle & warm fifth harmonic / Bug-Grass flutter overtone
        if has_fire:
            fire_crk = (rand_u() * 2.0 - 1.0) * 0.35 if rand_u() > crackle_thresh else 0.0
            sig += (math.sin(phase_c * 1.5) * 0.18 + fire_crk) * env
        elif has_bug_grass and not is_heavy:
            flutter = 0.80 + 0.20 * math.sin(two_pi * 34.0 * t)
            sig *= flutter

        # Soft musical saturation for punchy DS/Gen 5 presence
        buf[i] = math.tanh(sig * 1.15)

    # Peak-normalize strictly to -6.0 dB (0.5012 linear peak)
    peak = max((abs(v) for v in buf), default=1.0)
    if peak > 1e-6:
        gain = TARGET_PEAK_AMP / peak
        buf = [v * gain for v in buf]
    return buf


def save_wav_16bit_mono(path: str, samples: list[float]) -> None:
    pcm = array.array("h", (max(-32767, min(32767, int(round(s * 32767.0)))) for s in samples))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(pcm.tobytes())


def main():
    os.makedirs(CRIES_DIR, exist_ok=True)
    meta = parse_species_base_data()
    # Cover every species in SPECIES_BASE_DATA plus every cutout PNG in assets/sprites/cutouts/
    all_ids = set(meta.keys())
    if os.path.isdir(CUTOUTS_DIR):
        for fn in os.listdir(CUTOUTS_DIR):
            if fn.lower().endswith(".png"):
                all_ids.add(os.path.splitext(fn)[0].lower())

    sorted_ids = sorted(all_ids)
    for sp_id in sorted_ids:
        info = meta.get(sp_id, {"types": ["Normal"], "bst": 420, "tier": "mid"})
        samples = synth_species_cry(sp_id, info)
        out_path = os.path.join(CRIES_DIR, f"{sp_id}.wav")
        save_wav_16bit_mono(out_path, samples)
    print(f"SYNTHESIZED_CRIES={len(sorted_ids)} SR={SAMPLE_RATE}Hz PEAK_DB={TARGET_PEAK_DB}dB")


if __name__ == "__main__":
    main()
