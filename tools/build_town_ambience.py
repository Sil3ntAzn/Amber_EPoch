"""
Synthesizes 4 seamless, non-intrusive per-biome ambient loop tracks (.ogg) for the
Kindle Isles Living Towns pass on the dedicated 'Ambient' audio bus:
  - amb_coastal_waves.ogg   (Fernhollow, Basalt Haven, Tideglass Cove)
  - amb_forge_quarry.ogg    (Ochre Basin, Ashcradle, Rimwatch Camp)
  - amb_mountain_wind.ogg   (Sparkcrag, Frosthearth, Drakeperch, Geyserwind Hall)
  - amb_marsh_crickets.ogg  (Bogstilt, Cycad Spire, Route Rest Cabins)
"""

import shutil
import subprocess
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, filtfilt

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
OUT_DIR = PROJECT_ROOT / "assets" / "audio" / "ambient"
OUT_DIR.mkdir(parents=True, exist_ok=True)

SR = 22050
DUR = 8.0
N = int(SR * DUR)


def make_loop_crossfade(sig: np.ndarray, fade_sec: float = 0.75) -> np.ndarray:
    """Blends tail cleanly into head for click-free seamless looping."""
    f = int(SR * fade_sec)
    out = sig.copy()
    ramp = np.linspace(0.0, 1.0, f, dtype=np.float32)
    out[:f] = out[:f] * ramp + out[-f:] * (1.0 - ramp)
    return out[:-f]


def bandpass(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    b, a = butter(2, [lo / (SR * 0.5), hi / (SR * 0.5)], btype="band")
    return filtfilt(b, a, x).astype(np.float32)


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    b, a = butter(2, cutoff / (SR * 0.5), btype="low")
    return filtfilt(b, a, x).astype(np.float32)


def save_ogg(name: str, mono: np.ndarray) -> None:
    peak = float(np.max(np.abs(mono))) + 1e-6
    norm = (mono / peak) * 0.45  # gentle ambient headroom
    pcm = np.clip(norm * 32767.0, -32767, 32767).astype(np.int16)
    wav_path = OUT_DIR / f"{name}.wav"
    ogg_path = OUT_DIR / f"{name}.ogg"
    wavfile.write(wav_path, SR, pcm)
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        subprocess.run(
            [ffmpeg, "-y", "-v", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", "3", str(ogg_path)],
            check=True,
        )
        wav_path.unlink(missing_ok=True)
        print(f"[AMBIENT] Built {ogg_path.name} ({ogg_path.stat().st_size} bytes)")
    else:
        print(f"[AMBIENT] Built WAV fallback {wav_path.name}")


def build_coastal_waves() -> None:
    rng = np.random.default_rng(101)
    t = np.arange(N, dtype=np.float32) / SR
    noise = rng.normal(0.0, 1.0, N).astype(np.float32)
    surf = lowpass(noise, 480.0)
    foam = bandpass(noise, 900.0, 2600.0) * 0.22
    swell = 0.52 + 0.48 * np.sin(2.0 * np.pi * (t / 3.625))
    swell2 = 0.65 + 0.35 * np.sin(2.0 * np.pi * (t / 7.25) + 1.1)
    sig = surf * (0.45 + 0.55 * swell * swell2) + foam * (0.25 + 0.75 * np.maximum(0.0, swell))
    save_ogg("amb_coastal_waves", make_loop_crossfade(sig))


def build_forge_quarry() -> None:
    rng = np.random.default_rng(202)
    t = np.arange(N, dtype=np.float32) / SR
    noise = rng.normal(0.0, 1.0, N).astype(np.float32)
    hearth = lowpass(noise, 240.0) * (0.75 + 0.25 * np.sin(2.0 * np.pi * t * 0.55))
    crackle = bandpass(noise, 1800.0, 4200.0) * (rng.random(N) > 0.996).astype(np.float32) * 0.55
    sig = hearth * 0.65 + crackle * 0.35
    # Soft distant anvil/chisel clanks at gentle intervals
    for strike_t, freq in [(1.4, 980.0), (4.7, 1140.0)]:
        idx = int(strike_t * SR)
        cl_len = int(0.42 * SR)
        if idx + cl_len < N:
            ct = np.arange(cl_len, dtype=np.float32) / SR
            env = np.exp(-ct * 9.5)
            bell = (np.sin(2.0 * np.pi * freq * ct) + 0.45 * np.sin(2.0 * np.pi * freq * 2.41 * ct)) * env
            sig[idx:idx + cl_len] += bell * 0.22
    save_ogg("amb_forge_quarry", make_loop_crossfade(sig))


def build_mountain_wind() -> None:
    rng = np.random.default_rng(303)
    t = np.arange(N, dtype=np.float32) / SR
    noise = rng.normal(0.0, 1.0, N).astype(np.float32)
    gust_a = bandpass(noise, 180.0, 620.0) * (0.55 + 0.45 * np.sin(2.0 * np.pi * t / 3.625))
    gust_b = bandpass(noise, 680.0, 1450.0) * (0.40 + 0.60 * np.sin(2.0 * np.pi * t / 7.25 + 0.8)) * 0.32
    # Subtle glass chime harmonic drifting in wind
    chime = np.sin(2.0 * np.pi * 659.25 * t) * 0.03 * (0.5 + 0.5 * np.sin(2.0 * np.pi * t * 0.35))
    sig = gust_a + gust_b + chime
    save_ogg("amb_mountain_wind", make_loop_crossfade(sig))


def build_marsh_crickets() -> None:
    rng = np.random.default_rng(404)
    t = np.arange(N, dtype=np.float32) / SR
    noise = rng.normal(0.0, 1.0, N).astype(np.float32)
    leaves = bandpass(noise, 320.0, 1200.0) * 0.22 * (0.7 + 0.3 * np.sin(2.0 * np.pi * t * 0.4))
    sig = leaves.copy()
    # Soft rhythmic twilight cricket trills
    for c_start, c_freq in [(0.6, 3950.0), (1.9, 4180.0), (3.4, 3880.0), (5.1, 4120.0), (6.5, 3960.0)]:
        idx = int(c_start * SR)
        dur_c = int(0.45 * SR)
        if idx + dur_c < N:
            ct = np.arange(dur_c, dtype=np.float32) / SR
            pulse = np.maximum(0.0, np.sin(2.0 * np.pi * 18.0 * ct)) ** 2
            env = np.sin(np.pi * ct / 0.45) * pulse
            chirp = np.sin(2.0 * np.pi * c_freq * ct) * env * 0.16
            sig[idx:idx + dur_c] += chirp
    save_ogg("amb_marsh_crickets", make_loop_crossfade(sig))


if __name__ == "__main__":
    build_coastal_waves()
    build_forge_quarry()
    build_mountain_wind()
    build_marsh_crickets()
