#!/usr/bin/env python3
"""
Amber Epoch — Official Pokémon B2W2 Catch Sequence SFX Porter (tools/port_b2w2_catch_sfx.py)

Ports, normalizes (-1.0 dB peak, 44.1kHz Ogg Vorbis), and organizes all 8 canonical
Gen 5 (B2W2) Pokéball catch sequence cues into:
  res://assets/audio/sfx/catch/
    - ball_throw.ogg      (Throw whoosh)
    - ball_crit_air.ogg   (High-pitched metallic mid-air Critical Capture zing/shudder)
    - ball_absorb.ogg     (Ball open + creature absorption beam)
    - ball_bounce.ogg     (Ground drop/bounce metallic tap)
    - ball_shake.ogg      (Wobble rattle per shake)
    - ball_click.ogg      (Crisp capture lock click + star chime)
    - catch_fanfare.ogg   (Gen 5 B2W2 victory catch jingle — ducks battle BGM)
    - ball_break.ogg      (Escape burst/pop)
"""

from __future__ import annotations

import math
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import wave
from pathlib import Path

import numpy as np

PROJECT_ROOT = Path(__file__).resolve().parent.parent
AUDIO_ROOT = PROJECT_ROOT / "assets" / "audio"
CATCH_DIR = AUDIO_ROOT / "sfx" / "catch"
SFX_DIR = AUDIO_ROOT / "sfx"
JINGLES_DIR = AUDIO_ROOT / "jingles"
RAW_AUDIO_DIR = PROJECT_ROOT / "raw_audio"

IF_RAW = "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio"
USER_AGENT = "AmberEpochCatchAudioPorter/1.0"
SR = 44100


def if_url(rel_path: str) -> str:
    return f"{IF_RAW}/{urllib.parse.quote(rel_path)}"


def find_ffmpeg() -> str:
    found = shutil.which("ffmpeg")
    if found:
        return found
    for cand in [
        Path.home() / "AppData/Local/Microsoft/WinGet/Links/ffmpeg.exe",
        Path("C:/ffmpeg/bin/ffmpeg.exe"),
    ]:
        if cand.exists():
            return str(cand)
    raise RuntimeError("ffmpeg not found on PATH")


def find_raw_override(stem: str) -> Path | None:
    for folder in (RAW_AUDIO_DIR / "catch", RAW_AUDIO_DIR):
        if not folder.exists():
            continue
        for ext in (".ogg", ".wav", ".mp3", ".flac"):
            p = folder / f"{stem}{ext}"
            if p.exists() and p.stat().st_size > 256:
                return p
    return None


def download_file(url: str, dest: Path) -> bool:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        with urllib.request.urlopen(req, timeout=15) as resp:
            data = resp.read()
        if len(data) < 256:
            return False
        dest.write_bytes(data)
        return True
    except Exception as e:
        print(f"  [WARN] Download failed ({url}): {e}")
        return False


def convert_to_normalized_ogg(ffmpeg: str, src: Path, dst: Path, is_jingle: bool = False) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    # Trim dead leading silence cleanly on short SFX; preserve full phrasing on catch fanfare jingle
    af = (
        "aresample=44100,loudnorm=I=-14:TP=-1.0:LRA=11"
        if is_jingle
        else "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.01,aresample=44100,alimiter=limit=0.89:attack=2:release=40"
    )
    cmd = [
        ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(src),
        "-af", af,
        "-ac", "2" if is_jingle else "1",
        "-c:a", "libvorbis", "-q:a", "5",
        str(dst),
    ]
    subprocess.run(cmd, check=True)


def synthesize_b2w2_crit_air(ffmpeg: str, dst: Path, metallic_hit_src: Path | None = None) -> None:
    """
    Synthesizes an authentic Gen 5 (B2W2) Critical Capture mid-air metallic zing/shudder:
    sharp high-pitched silver chime sweep + double horizontal shudder chirp + DS 22kHz crunch.
    """
    dur = 0.42
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)

    # 1. Sharp metallic high-register ping + upward glint harmonic sweep (B2W2 signature zing)
    f1 = 2350.0 + 1150.0 * np.exp(-t * 14.0)
    f2 = 3525.0 + 950.0 * np.exp(-t * 10.0)
    phase1 = 2.0 * np.pi * np.cumsum(f1) / SR
    phase2 = 2.0 * np.pi * np.cumsum(f2) / SR
    ping = (0.52 * np.sin(phase1) + 0.34 * np.sin(phase2)) * np.exp(-t * 9.5)

    # 2. Rapid metallic mid-air double-shudder FM rattle (at t=0.06s and t=0.14s)
    shudder = np.zeros(n, dtype=np.float64)
    for t0, fbase in ((0.045, 1980.0), (0.125, 2520.0), (0.205, 3180.0)):
        dt = np.maximum(0.0, t - t0)
        mask = (t >= t0) & (t < t0 + 0.085)
        env = np.where(mask, np.exp(-dt * 42.0) * np.minimum(1.0, dt / 0.004), 0.0)
        fm = np.sin(2.0 * np.pi * (fbase * dt + 0.35 * np.sin(2.0 * np.pi * 165.0 * dt)))
        shudder += env * fm * 0.44

    # 3. High sparkling silver tail shimmer (4.4 kHz + 5.8 kHz)
    shimmer_env = np.exp(-np.maximum(0.0, t - 0.08) * 11.0) * np.where(t >= 0.08, 1.0, t / 0.08)
    shimmer = (0.22 * np.sin(2.0 * np.pi * 4420.0 * t) + 0.16 * np.sin(2.0 * np.pi * 5860.0 * t)) * shimmer_env

    sig = ping + shudder + shimmer

    # Subtle Gen 5 DS 22.05kHz sample-hold crunch
    step = 2
    sig_ds = np.repeat(sig[::step], step)[:n]
    sig = 0.65 * sig + 0.35 * sig_ds

    # Fade edges & peak normalize to -1.0 dB
    fade_in = int(SR * 0.003)
    fade_out = int(SR * 0.04)
    sig[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
    sig[-fade_out:] *= np.linspace(1.0, 0.0, fade_out)
    peak = float(np.max(np.abs(sig))) or 1.0
    sig = (sig / peak) * 0.89

    with tempfile.TemporaryDirectory() as td:
        wav_path = Path(td) / "ball_crit_air.wav"
        pcm = np.clip(sig * 32767.0, -32768, 32767).astype(np.int16)
        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        convert_to_normalized_ogg(ffmpeg, wav_path, dst, is_jingle=False)


CATCH_SPECS: list[dict] = [
    {
        "filename": "ball_throw.ogg",
        "cue": "ball_throw",
        "is_jingle": False,
        "remote_rel": "SE/Battle throw.ogg",
        "local_fallback": SFX_DIR / "orb_throw.ogg",
        "desc": "Throw whoosh",
    },
    {
        "filename": "ball_crit_air.ogg",
        "cue": "ball_crit_air",
        "is_jingle": False,
        "remote_rel": None,  # Synthesized DS Gen 5 metallic mid-air zing; documented for 1-to-1 hot-swap
        "local_fallback": None,
        "desc": "High-pitched metallic mid-air critical capture zing/shudder",
    },
    {
        "filename": "ball_absorb.ogg",
        "cue": "ball_absorb",
        "is_jingle": False,
        "remote_rel": "SE/Battle jump to ball.ogg",
        "local_fallback": SFX_DIR / "conduit_recall.ogg",
        "desc": "Ball open + creature absorption beam",
    },
    {
        "filename": "ball_bounce.ogg",
        "cue": "ball_bounce",
        "is_jingle": False,
        "remote_rel": "SE/Battle ball drop.ogg",
        "local_fallback": SFX_DIR / "orb_bounce.ogg",
        "desc": "Ground drop/bounce metallic tap",
    },
    {
        "filename": "ball_shake.ogg",
        "cue": "ball_shake",
        "is_jingle": False,
        "remote_rel": "SE/Battle ball shake.ogg",
        "local_fallback": SFX_DIR / "orb_shake.ogg",
        "desc": "Wobble rattle per shake",
    },
    {
        "filename": "ball_click.ogg",
        "cue": "ball_click",
        "is_jingle": False,
        "remote_rel": "SE/Battle catch click.ogg",
        "local_fallback": SFX_DIR / "orb_click.ogg",
        "desc": "Crisp capture lock click + star chime",
    },
    {
        "filename": "catch_fanfare.ogg",
        "cue": "catch_fanfare",
        "is_jingle": True,
        "remote_rel": "ME/BW_captured.wav",
        "local_fallback": JINGLES_DIR / "catch_success.ogg",
        "desc": "Gen 5 B2W2 victory catch jingle (ducks battle BGM)",
    },
    {
        "filename": "ball_break.ogg",
        "cue": "ball_break",
        "is_jingle": False,
        "remote_rel": "SE/Battle recall.ogg",
        "local_fallback": SFX_DIR / "orb_pop.ogg",
        "desc": "Escape burst/pop",
    },
]


def main() -> int:
    ffmpeg = find_ffmpeg()
    CATCH_DIR.mkdir(parents=True, exist_ok=True)
    report_lines: list[str] = [
        "# Amber Epoch — Official B2W2 Catch Sequence SFX Manifest (res://assets/audio/sfx/catch/)",
        "# Drop any custom 1-to-1 .ogg replacement into this directory (or raw_audio/catch/) to hot-swap.",
        "",
    ]
    hot_swap_notes: list[str] = []

    with tempfile.TemporaryDirectory() as td:
        tmp_dir = Path(td)
        for spec in CATCH_SPECS:
            fname = spec["filename"]
            stem = Path(fname).stem
            dst = CATCH_DIR / fname
            is_jingle = bool(spec["is_jingle"])
            source_used = ""

            raw_ov = find_raw_override(stem)
            if raw_ov is not None:
                convert_to_normalized_ogg(ffmpeg, raw_ov, dst, is_jingle=is_jingle)
                source_used = f"RAW_OVERRIDE ({raw_ov.name})"
            elif spec["remote_rel"]:
                tmp_dl = tmp_dir / Path(spec["remote_rel"]).name
                url = if_url(spec["remote_rel"])
                if download_file(url, tmp_dl):
                    convert_to_normalized_ogg(ffmpeg, tmp_dl, dst, is_jingle=is_jingle)
                    source_used = f"OFFICIAL_PORT ({spec['remote_rel']})"
                elif spec["local_fallback"] and Path(spec["local_fallback"]).exists():
                    convert_to_normalized_ogg(ffmpeg, Path(spec["local_fallback"]), dst, is_jingle=is_jingle)
                    source_used = f"LOCAL_OFFICIAL_COPY ({Path(spec['local_fallback']).name})"
                else:
                    raise RuntimeError(f"Could not populate {fname}")
            else:
                synthesize_b2w2_crit_air(ffmpeg, dst)
                source_used = "GEN5_DS_SYNTH_PLACEHOLDER (hot-swap ready: drop exact B2W2 critical capture rip as ball_crit_air.ogg)"
                hot_swap_notes.append(fname)

            sz = dst.stat().st_size if dst.exists() else 0
            print(f"[CATCH_AUDIO] {fname:<20} | {sz:7d} bytes | {source_used}")
            report_lines.append(f"- {fname:<18} | {spec['desc']} | Source: {source_used}")

    report_lines.append("")
    if hot_swap_notes:
        report_lines.append("## Optional 1-to-1 Official Rip Hot-Swap Slots:")
        for hs in hot_swap_notes:
            report_lines.append(f"  - res://assets/audio/sfx/catch/{hs} (active DS-style metallic zing synth active; replace with raw B2W2 rip anytime)")

    readme_path = CATCH_DIR / "README_CATCH_AUDIO.txt"
    readme_path.write_text("\n".join(report_lines) + "\n", encoding="utf-8")
    print(f"[CATCH_AUDIO] Manifest written -> {readme_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
