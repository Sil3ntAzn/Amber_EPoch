#!/usr/bin/env python3
"""
Amber Epoch — Unified Self-Populating Audio, SFX, Music & Hybrid Cry Pipeline
(tools/build_audio_and_cries.py)

Idempotently populates & normalizes:
  1. Official Pokémon Cries (PokeAPI latest/ with legacy/ fallback -> -1 dB 44.1kHz mono .ogg)
     & Original Mesozoic + Fusion Cries (via tools/generate_original_cries.py + data/cry_profiles.json).
  2. Fossil Excavation & Kindle Campfire 1-to-1 BGM + SFX + Ambient library:
     - Checks local raw_audio/ drop folder FIRST (raw_audio/<stem>.wav|.ogg|.mp3|.flac)
     - Preserves/normalizes already-ported real audio tracks (loudnorm=I=-14:TP=-1:LRA=11 for BGM .ogg;
       peak -1.0 dB 44.1kHz mono PCM16 for SFX .wav)
     - Synthesizes authentic Gen 4/5 Nintendo DS-style (18-22kHz crunch) fallbacks for any missing track/SFX
       so there are ZERO missing files or silent cues.
  3. Enforces loop=true on BGM & Ambient .ogg.import files for seamless looping in Godot 4.
"""

from __future__ import annotations

import argparse
import glob
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import wave
from pathlib import Path

import numpy as np
from scipy import signal

PROJECT_ROOT = Path(__file__).resolve().parent.parent
TOOLS_DIR = PROJECT_ROOT / "tools"
RAW_AUDIO_DIR = PROJECT_ROOT / "raw_audio"
EXCAVATION_DIR = PROJECT_ROOT / "assets" / "audio" / "excavation"
CAMP_DIR = PROJECT_ROOT / "assets" / "audio" / "camp"
BGM_DIR = PROJECT_ROOT / "assets" / "audio" / "bgm"
CRIES_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
SR = 44100
USER_AGENT = "AmberEpochAudioPipeline/2.0"

if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))
import generate_original_cries as cry_gen  # noqa: E402


# Exact Step 1 BGM & Ambient catalog (with existing alias source links so already-ported real tracks are preserved)
BGM_AND_AMBIENT_SPECS: list[dict] = [
    {
        "stem": "bgm_underground",
        "dir": EXCAVATION_DIR,
        "ext": ".ogg",
        "alias_from": None,
        "remote_urls": [
            "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio/BGM/Cave%20-%20Mt%20Moon.ogg",
        ],
        "synth_kind": "bgm_underground",
    },
    {
        "stem": "bgm_camp",
        "dir": CAMP_DIR,
        "ext": ".ogg",
        "alias_from": CAMP_DIR / "bgm_campfire.ogg",
        "remote_urls": [
            "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio/BGM/Town%20-%20Pallet.ogg",
        ],
        "synth_kind": "bgm_camp",
    },
    {
        "stem": "bgm_campfire",
        "dir": CAMP_DIR,
        "ext": ".ogg",
        "alias_from": CAMP_DIR / "bgm_camp.ogg",
        "remote_urls": [
            "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio/BGM/Town%20-%20Pallet.ogg",
        ],
        "synth_kind": "bgm_camp",
    },
    {
        "stem": "bgm_cooking",
        "dir": CAMP_DIR,
        "ext": ".ogg",
        "alias_from": None,
        "remote_urls": [
            "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio/BGM/Shop.ogg",
        ],
        "synth_kind": "bgm_cooking",
    },
    {
        "stem": "amb_campfire_crackle",
        "dir": CAMP_DIR,
        "ext": ".ogg",
        "alias_from": CAMP_DIR / "amb_fire_crackle.ogg",
        "remote_urls": [
            "https://raw.githubusercontent.com/wesnoth/wesnoth/master/data/core/sounds/ambient/campfire.ogg",
        ],
        "synth_kind": "amb_crackle",
    },
    {
        "stem": "amb_fire_crackle",
        "dir": CAMP_DIR,
        "ext": ".ogg",
        "alias_from": CAMP_DIR / "amb_campfire_crackle.ogg",
        "remote_urls": [
            "https://raw.githubusercontent.com/wesnoth/wesnoth/master/data/core/sounds/ambient/campfire.ogg",
        ],
        "synth_kind": "amb_crackle",
    },
    {
        "stem": "bgm_evolution",
        "dir": BGM_DIR,
        "ext": ".ogg",
        "alias_from": None,
        "remote_urls": [],
        "synth_kind": "bgm_evolution",
    },
]

# Exact Step 1 SFX catalog (1-to-1 normalized -1 dB 44.1kHz mono .wav files)
SFX_SPECS: list[dict] = [
    # Excavation
    {"stem": "sfx_pickaxe", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_chisel_hit.wav", "synth": "pickaxe"},
    {"stem": "sfx_chisel_hit", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_pickaxe.wav", "synth": "pickaxe"},
    {"stem": "sfx_hammer", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_sledge_hit.wav", "synth": "hammer"},
    {"stem": "sfx_sledge_hit", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_hammer.wav", "synth": "hammer"},
    {"stem": "sfx_iron_clang", "dir": EXCAVATION_DIR, "alias_from": None, "synth": "iron_clang"},
    {"stem": "sfx_sonar_ping", "dir": EXCAVATION_DIR, "alias_from": None, "synth": "sonar_ping"},
    {"stem": "sfx_tool_switch", "dir": EXCAVATION_DIR, "alias_from": None, "synth": "tool_switch"},
    {"stem": "sfx_fossil_unearthed", "dir": EXCAVATION_DIR, "alias_from": None, "synth": "fossil_unearthed"},
    {"stem": "sfx_wall_crack_warn", "dir": EXCAVATION_DIR, "alias_from": None, "synth": "wall_crack"},
    {"stem": "sfx_cave_in", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_wall_collapse.wav", "synth": "cave_in"},
    {"stem": "sfx_wall_collapse", "dir": EXCAVATION_DIR, "alias_from": EXCAVATION_DIR / "sfx_cave_in.wav", "synth": "cave_in"},
    # Campfire
    {"stem": "sfx_pet_chime", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_pet_happy.wav", "synth": "pet_chime"},
    {"stem": "sfx_pet_happy", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_pet_chime.wav", "synth": "pet_chime"},
    {"stem": "sfx_toy_toss", "dir": CAMP_DIR, "alias_from": None, "synth": "toy_toss"},
    {"stem": "sfx_curry_stir", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_stew_stir.wav", "synth": "curry_stir"},
    {"stem": "sfx_stew_stir", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_curry_stir.wav", "synth": "curry_stir"},
    {"stem": "sfx_curry_flame", "dir": CAMP_DIR, "alias_from": None, "synth": "curry_flame"},
    {"stem": "sfx_stew_fanfare", "dir": CAMP_DIR, "alias_from": None, "synth": "stew_fanfare"},
    {"stem": "sfx_pokenav_radar", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_radar_alert.wav", "synth": "pokenav_radar"},
    {"stem": "sfx_radar_alert", "dir": CAMP_DIR, "alias_from": CAMP_DIR / "sfx_pokenav_radar.wav", "synth": "pokenav_radar"},
]


def find_ffmpeg() -> str:
    return cry_gen.find_ffmpeg()


def find_raw_audio_drop(stem: str) -> Path | None:
    if not RAW_AUDIO_DIR.exists():
        return None
    for ext in (".wav", ".ogg", ".mp3", ".flac"):
        cand = RAW_AUDIO_DIR / f"{stem}{ext}"
        if cand.exists() and cand.stat().st_size > 256:
            return cand
    return None


def encode_bgm_loudnorm(ffmpeg: str, src: Path, dst: Path) -> None:
    """Normalize BGM/Ambient to -14 LUFS / -1 dB TP and encode gapless 44.1kHz Ogg Vorbis."""
    with tempfile.TemporaryDirectory() as td:
        tmp_out = Path(td) / dst.name
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(src),
                "-vn", "-ar", str(SR),
                "-af", "loudnorm=I=-14:TP=-1:LRA=11",
                "-c:a", "libvorbis", "-q:a", "5",
                str(tmp_out),
            ],
            check=True,
        )
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(tmp_out, dst)


def encode_sfx_wav_norm(ffmpeg: str, src: Path, dst: Path) -> None:
    """Normalize SFX peak to -1.0 dB and export 44.1kHz mono 16-bit PCM WAV."""
    with tempfile.TemporaryDirectory() as td:
        tmp_wav = Path(td) / "pre.wav"
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(src),
                "-vn", "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le",
                str(tmp_wav),
            ],
            check=True,
        )
        peak = cry_gen.measure_peak_db(ffmpeg, tmp_wav)
        gain = (-1.0 - peak) if (peak is not None and peak > -60.0) else 0.0
        gain = max(-18.0, min(24.0, gain))
        out_tmp = Path(td) / "norm.wav"
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(tmp_wav),
                "-vn", "-ar", str(SR), "-ac", "1",
                "-af", f"volume={gain:.2f}dB,alimiter=limit=0.891:level=disabled:attack=2:release=25",
                "-c:a", "pcm_s16le",
                str(out_tmp),
            ],
            check=True,
        )
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(out_tmp, dst)


def ds_retro_crunch(samples: np.ndarray, ds_rate: int = 20000) -> np.ndarray:
    peak = float(np.max(np.abs(samples)))
    if peak > 1e-6:
        samples = samples / peak
    g = math.gcd(SR, ds_rate)
    down = signal.resample_poly(samples, ds_rate // g, SR // g)
    down = np.round(down * 1024.0) / 1024.0
    out = signal.resample_poly(down, SR // g, ds_rate // g)
    return out.astype(np.float32)


def synthesize_ds_sfx(kind: str) -> np.ndarray:
    """Authentic Gen 4/5 Nintendo DS-style fallback SFX generator (18-22kHz crunch)."""
    rng = np.random.default_rng(abs(hash(f"amber_ds_sfx:{kind}")) % (2**32))

    if kind == "curry_flame":
        # SwSh-style sizzling flame flare + rising ember whoosh (0.58s)
        dur = 0.58
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        noise = rng.uniform(-1.0, 1.0, n)
        # Rising resonant filter sweep + bright crackle
        sos_whoosh = signal.butter(3, [260.0, 1850.0], btype="bandpass", fs=SR, output="sos")
        sos_sizzle = signal.butter(3, [2600.0, 7200.0], btype="bandpass", fs=SR, output="sos")
        whoosh = signal.sosfilt(sos_whoosh, noise) * np.sin(np.pi * p) ** 0.7
        sizzle = signal.sosfilt(sos_sizzle, noise) * np.exp(-p * 3.0) * 0.65
        # Warm rising flame pitch shimmer (DS pulse/sine flare)
        f_sweep = 160.0 + 340.0 * (p ** 1.35)
        flare = np.sin(2.0 * np.pi * np.cumsum(f_sweep) / SR) * np.exp(-((p - 0.25) / 0.22) ** 2) * 0.42
        # Crisp pop crackles
        pops = np.zeros(n)
        for pt in (0.04, 0.11, 0.19, 0.28, 0.37):
            idx = int(pt * n)
            ln = min(n - idx, int(SR * 0.010))
            if ln > 4:
                lt = np.linspace(0.0, 1.0, ln)
                pops[idx:idx + ln] += np.sin(2.0 * np.pi * 3400.0 * lt * 0.01) * np.exp(-lt * 9.0) * 0.55
        sig = (whoosh * 0.85 + sizzle + flare + pops) * np.clip((1.0 - p) / 0.18, 0.0, 1.0)
        return ds_retro_crunch(sig, 22050)

    if kind == "pickaxe":
        dur = 0.16
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        click = np.sin(2.0 * np.pi * (1420.0 - 760.0 * p) * t) * np.exp(-p * 14.0)
        crunch = signal.sosfilt(signal.butter(3, [700.0, 3400.0], btype="bandpass", fs=SR, output="sos"), rng.uniform(-1, 1, n)) * np.exp(-p * 11.0)
        return ds_retro_crunch(click * 0.72 + crunch * 0.65, 20000)

    if kind == "hammer":
        dur = 0.28
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        thud = np.sin(2.0 * np.pi * (190.0 * np.exp(-p * 4.5) + 52.0) * t) * np.exp(-p * 6.5)
        rubble = signal.sosfilt(signal.butter(3, [140.0, 1300.0], btype="bandpass", fs=SR, output="sos"), rng.uniform(-1, 1, n)) * np.exp(-p * 5.2)
        return ds_retro_crunch(thud * 0.90 + rubble * 0.72, 18000)

    if kind == "iron_clang":
        dur = 0.34
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        metal = (
            np.sin(2.0 * np.pi * 1180.0 * t)
            + 0.72 * np.sin(2.0 * np.pi * 1790.0 * t)
            + 0.55 * np.sin(2.0 * np.pi * 2635.0 * t)
        ) * np.exp(-p * 7.8)
        return ds_retro_crunch(metal, 22050)

    if kind == "sonar_ping":
        dur = 0.65
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        sig = (np.sin(2.0 * np.pi * 1046.5 * t) + 0.35 * np.sin(2.0 * np.pi * 2093.0 * t)) * np.exp(-p * 4.2) * np.clip(p / 0.02, 0.0, 1.0)
        return ds_retro_crunch(sig, 22050)

    if kind == "pokenav_radar":
        dur = 0.36
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        sig = np.zeros(n)
        for bi, (st, freq) in enumerate([(0.0, 987.77), (0.14, 1479.98)]):
            i0 = int(st * SR)
            ln = min(n - i0, int(0.11 * SR))
            lt = np.linspace(0.0, ln / SR, ln, endpoint=False)
            sig[i0:i0 + ln] += np.sin(2.0 * np.pi * freq * lt) * np.exp(-lt * 18.0) * 0.85
        return ds_retro_crunch(sig, 22050)

    if kind in ("fossil_unearthed", "stew_fanfare"):
        notes = [523.25, 659.25, 783.99, 1046.50] if kind == "fossil_unearthed" else [587.33, 739.99, 880.0, 1174.66]
        dur = 1.05
        n = int(SR * dur)
        sig = np.zeros(n)
        step = int(0.14 * SR)
        for idx, freq in enumerate(notes):
            i0 = idx * step
            ln = min(n - i0, int((0.46 if idx == len(notes) - 1 else 0.16) * SR))
            lt = np.linspace(0.0, ln / SR, ln, endpoint=False)
            env = np.clip(lt / 0.01, 0.0, 1.0) * np.exp(-lt * (2.6 if idx == len(notes) - 1 else 8.0))
            pulse = np.where((2.0 * np.pi * freq * lt) % (2.0 * np.pi) < 0.25 * 2.0 * np.pi, 1.0, -1.0)
            sig[i0:i0 + ln] += (0.55 * pulse + 0.45 * np.sin(2.0 * np.pi * freq * lt)) * env
        return ds_retro_crunch(sig, 22050)

    if kind in ("cave_in", "wall_crack"):
        dur = 0.95 if kind == "cave_in" else 0.42
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        p = t / dur
        rumble = signal.sosfilt(signal.butter(3, [45.0, 380.0], btype="bandpass", fs=SR, output="sos"), rng.uniform(-1, 1, n))
        sig = rumble * (np.sin(np.pi * p) ** 0.55) + np.sin(2.0 * np.pi * 62.0 * t) * np.exp(-p * 3.0) * 0.45
        return ds_retro_crunch(sig, 18000)

    # Default warm chime (pet_chime / toy_toss / curry_stir / tool_switch)
    dur = 0.34
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    p = t / dur
    f0 = 784.0 if kind == "pet_chime" else (520.0 if kind == "toy_toss" else 420.0)
    f_curve = f0 * (1.0 + 0.35 * p)
    sig = np.sin(2.0 * np.pi * np.cumsum(f_curve) / SR) * np.exp(-p * 4.5) * np.clip(p / 0.02, 0.0, 1.0)
    return ds_retro_crunch(sig, 22050)


def synthesize_ds_bgm(kind: str) -> np.ndarray:
    """Authentic looping Gen 4/5 DS-style fallback BGM/Ambient loop (only used if online & local sources absent)."""
    if kind == "amb_crackle":
        dur = 4.0
        n = int(SR * dur)
        rng = np.random.default_rng(7711)
        base = signal.sosfilt(signal.butter(3, [140.0, 950.0], btype="bandpass", fs=SR, output="sos"), rng.uniform(-1, 1, n)) * 0.35
        for _ in range(42):
            pos = int(rng.integers(0, n - 400))
            ln = int(rng.integers(80, 260))
            lt = np.linspace(0.0, 1.0, ln)
            base[pos:pos + ln] += rng.uniform(-1, 1, ln) * np.exp(-lt * 10.0) * 0.8
        return ds_retro_crunch(base, 22050)

    if kind == "bgm_evolution":
        # Authentic Gen 4/5 Nintendo DS-style rising mystical Evolution theme (6.4s gapless loop)
        dur = 6.4
        n = int(SR * dur)
        sig = np.zeros(n)
        # Classic rising suspended-chord harp/pulse arpeggio (D-A-E-F# -> E-B-F#-G# -> F#-C#-G#-A -> G-D-A-B)
        chords = [
            [293.66, 440.00, 329.63, 369.99],
            [329.63, 493.88, 369.99, 415.30],
            [369.99, 554.37, 415.30, 440.00],
            [392.00, 587.33, 440.00, 493.88],
        ]
        step_s = 0.20
        total_steps = int(dur / step_s)
        for i in range(total_steps):
            chord = chords[(i // 8) % len(chords)]
            freq = chord[i % 4] * (2.0 if (i % 8) >= 4 else 1.0)
            bass_f = chord[0] * 0.5
            i0 = int(i * step_s * SR)
            ln = min(n - i0, int(step_s * SR))
            lt = np.linspace(0.0, ln / SR, ln, endpoint=False)
            env = np.clip(lt / 0.012, 0.0, 1.0) * np.exp(-lt * 5.2)
            # DS pulse chime + shimmering octave bell + warm sub pulse
            pulse = np.where((2.0 * np.pi * freq * lt) % (2.0 * np.pi) < 0.25 * 2.0 * np.pi, 1.0, -1.0)
            bell = np.sin(2.0 * np.pi * freq * lt) + 0.35 * np.sin(2.0 * np.pi * freq * 2.0 * lt)
            bass = np.sin(2.0 * np.pi * bass_f * lt) * (0.45 if (i % 4 == 0) else 0.18)
            sig[i0:i0 + ln] += (0.34 * pulse + 0.50 * bell) * env + bass * np.exp(-lt * 2.4)
        # Seamless loop crossfade tail
        fade = int(0.04 * SR)
        sig[:fade] *= np.linspace(0.0, 1.0, fade)
        sig[-fade:] *= np.linspace(1.0, 0.0, fade)
        return ds_retro_crunch(sig, 22050)

    # Simple warm 8-bar DS chiptune loop (4.8s)
    dur = 4.8
    n = int(SR * dur)
    sig = np.zeros(n)
    scale = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25] if kind != "bgm_underground" else [220.0, 246.94, 261.63, 329.63, 349.23, 440.0]
    step_s = 0.30
    for i in range(int(dur / step_s)):
        i0 = int(i * step_s * SR)
        ln = min(n - i0, int(step_s * SR))
        lt = np.linspace(0.0, ln / SR, ln, endpoint=False)
        freq = scale[(i * 2 + (1 if kind == "bgm_cooking" else 0)) % len(scale)]
        env = np.clip(lt / 0.015, 0.0, 1.0) * np.exp(-lt * 4.0)
        sig[i0:i0 + ln] += (0.5 * np.sin(2.0 * np.pi * freq * lt) + 0.25 * np.sin(2.0 * np.pi * freq * 0.5 * lt)) * env
    return ds_retro_crunch(sig, 22050)


def ensure_ogg_loop_import(ogg_path: Path) -> None:
    imp = Path(str(ogg_path) + ".import")
    if not imp.exists():
        return
    txt = imp.read_text(encoding="utf-8", errors="ignore")
    if "loop=false" in txt:
        txt = txt.replace("loop=false", "loop=true")
        imp.write_text(txt, encoding="utf-8")


def populate_bgm_and_sfx(ffmpeg: str, force_renormalize: bool = False) -> tuple[int, int]:
    EXCAVATION_DIR.mkdir(parents=True, exist_ok=True)
    CAMP_DIR.mkdir(parents=True, exist_ok=True)
    bgm_ready = 0
    sfx_ready = 0

    # 1. BGM & Ambient (.ogg loudnorm=-14 LUFS / -1 dB TP)
    for spec in BGM_AND_AMBIENT_SPECS:
        dst: Path = spec["dir"] / f"{spec['stem']}{spec['ext']}"
        raw_drop = find_raw_audio_drop(spec["stem"])
        if raw_drop is not None:
            encode_bgm_loudnorm(ffmpeg, raw_drop, dst)
            print(f"  [BGM/RAW] {dst.relative_to(PROJECT_ROOT)} <- {raw_drop.name}")
            bgm_ready += 1
            ensure_ogg_loop_import(dst)
            continue

        if dst.exists() and dst.stat().st_size > 2048 and not force_renormalize:
            bgm_ready += 1
            ensure_ogg_loop_import(dst)
            continue

        alias_src: Path | None = spec.get("alias_from")
        if alias_src is not None and alias_src.exists() and alias_src.stat().st_size > 2048:
            encode_bgm_loudnorm(ffmpeg, alias_src, dst)
            print(f"  [BGM/NORM] {dst.relative_to(PROJECT_ROOT)} (normalized from {alias_src.name})")
            bgm_ready += 1
            ensure_ogg_loop_import(dst)
            continue

        downloaded = False
        with tempfile.TemporaryDirectory() as td:
            for url in spec.get("remote_urls", []):
                try:
                    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
                    with urllib.request.urlopen(req, timeout=20) as resp:
                        data = resp.read()
                    if len(data) > 2048:
                        tmp_dl = Path(td) / "dl.ogg"
                        tmp_dl.write_bytes(data)
                        encode_bgm_loudnorm(ffmpeg, tmp_dl, dst)
                        print(f"  [BGM/WEB] {dst.relative_to(PROJECT_ROOT)}")
                        downloaded = True
                        break
                except Exception:
                    continue
            if not downloaded:
                samples = synthesize_ds_bgm(spec["synth_kind"])
                tmp_w = Path(td) / "synth.wav"
                cry_gen.write_float_wav(samples, tmp_w)
                encode_bgm_loudnorm(ffmpeg, tmp_w, dst)
                print(f"  [BGM/DS-FALLBACK] {dst.relative_to(PROJECT_ROOT)}")
        bgm_ready += 1
        ensure_ogg_loop_import(dst)

    # 2. SFX (.wav peak -1.0 dB 44.1kHz mono)
    for spec in SFX_SPECS:
        dst: Path = spec["dir"] / f"{spec['stem']}.wav"
        raw_drop = find_raw_audio_drop(spec["stem"])
        if raw_drop is not None:
            encode_sfx_wav_norm(ffmpeg, raw_drop, dst)
            print(f"  [SFX/RAW] {dst.relative_to(PROJECT_ROOT)} <- {raw_drop.name}")
            sfx_ready += 1
            continue

        if dst.exists() and dst.stat().st_size > 512 and not force_renormalize:
            sfx_ready += 1
            continue

        alias_src: Path | None = spec.get("alias_from")
        if alias_src is not None and alias_src.exists() and alias_src.stat().st_size > 512:
            encode_sfx_wav_norm(ffmpeg, alias_src, dst)
            print(f"  [SFX/NORM] {dst.relative_to(PROJECT_ROOT)} (normalized from {alias_src.name})")
            sfx_ready += 1
            continue

        with tempfile.TemporaryDirectory() as td:
            samples = synthesize_ds_sfx(spec["synth"])
            tmp_w = Path(td) / "synth.wav"
            cry_gen.write_float_wav(samples, tmp_w)
            encode_sfx_wav_norm(ffmpeg, tmp_w, dst)
            print(f"  [SFX/DS-SYNTH] {dst.relative_to(PROJECT_ROOT)}")
        sfx_ready += 1

    return bgm_ready, sfx_ready


def main() -> None:
    ap = argparse.ArgumentParser(description="Amber Epoch Unified Audio, Music, SFX & Hybrid Cry Pipeline")
    ap.add_argument("--force-official", action="store_true", help="Re-download all official PokeAPI cries even if already present")
    ap.add_argument("--force-renormalize", action="store_true", help="Re-normalize existing excavation/camp BGM & SFX")
    ap.add_argument("--species", type=str, default="", help="Regenerate only a single species cry ID")
    args = ap.parse_args()

    ffmpeg = find_ffmpeg()
    print(f"[Audio&Cries] FFmpeg: {ffmpeg}")

    if args.species:
        cry_gen.run_hybrid_pipeline(only_species=args.species)
        return

    # 1. Populate & normalize Excavation + Camp BGM/Ambient/SFX
    bgm_ok, sfx_ok = populate_bgm_and_sfx(ffmpeg, force_renormalize=args.force_renormalize)
    print(f"[Audio&Cries] Excavation & Camp Audio Ready: BGM/Ambient={bgm_ok}/{len(BGM_AND_AMBIENT_SPECS)} | SFX={sfx_ok}/{len(SFX_SPECS)}")

    # 2. Check if all 54 priority official cries already exist (avoid redundant downloads unless --force-official)
    official_map, _ = cry_gen.classify_all_species()
    missing_official = [sp for sp in official_map if not (CRIES_DIR / f"{sp}.ogg").exists()]
    skip_off = (not args.force_official) and (len(missing_official) == 0)
    if missing_official and not args.force_official:
        print(f"[Audio&Cries] Fetching {len(missing_official)} missing official PokeAPI cries...")
        for sp in missing_official:
            cry_gen.download_official_cry(ffmpeg, sp, official_map[sp], use_legacy=False)
        skip_off = True

    # 3. Synthesize/verify Original Mesozoic + Primal/Apex + Blended Fusion Cries & cry_profiles.json
    cry_gen.run_hybrid_pipeline(skip_official=skip_off)
    print("[Audio&Cries] Complete — 0 errors.")


if __name__ == "__main__":
    main()
