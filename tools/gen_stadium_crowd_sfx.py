"""
Generate a warm, atmospheric, subtle stadium crowd cheer/roar WAV
(`assets/audio/sfx/stadium_crowd_roar.wav`) for official Gym/Trial/Champion/Tower
stadium matches routed onto `SFX_AMBIENT`.
Uses layered vocal-formant filtered pink noise + soft applause swell (never harsh static).
"""
import math
import os
import random
import struct
import wave

OUT_PATH = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\audio\sfx\stadium_crowd_roar.wav"


def generate_crowd_roar_wav(path: str, duration_sec: float = 1.65, sample_rate: int = 22050) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    n_samples = int(duration_sec * sample_rate)
    rng = random.Random(20261217)

    # 1. Smooth pink noise base (Paul Kellet's filter)
    b0 = b1 = b2 = b3 = b4 = b5 = b6 = 0.0
    pink = [0.0] * n_samples
    for i in range(n_samples):
        white = rng.uniform(-1.0, 1.0)
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        pink[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
        b6 = white * 0.115926

    # 2. Multi-band vocal formant biquad resonators (warm stadium "WHOAAA!" murmur at 340Hz, 720Hz, 1280Hz)
    def apply_bandpass(src, freq, q):
        w0 = 2.0 * math.pi * freq / sample_rate
        alpha = math.sin(w0) / (2.0 * q)
        b_0 = alpha
        b_1 = 0.0
        b_2 = -alpha
        a_0 = 1.0 + alpha
        a_1 = -2.0 * math.cos(w0)
        a_2 = 1.0 - alpha
        b_0 /= a_0
        b_1 /= a_0
        b_2 /= a_0
        a_1 /= a_0
        a_2 /= a_0
        out = [0.0] * len(src)
        x1 = x2 = y1 = y2 = 0.0
        for idx, x0 in enumerate(src):
            y0 = b_0 * x0 + b_1 * x1 + b_2 * x2 - a_1 * y1 - a_2 * y2
            out[idx] = y0
            x2, x1 = x1, x0
            y2, y1 = y1, y0
        return out

    f1 = apply_bandpass(pink, 340.0, 2.2)
    f2 = apply_bandpass(pink, 740.0, 2.6)
    f3 = apply_bandpass(pink, 1320.0, 2.8)
    claps_band = apply_bandpass(pink, 2100.0, 1.5)

    # 3. Soft distributed applause/cheer ripple envelope
    clap_env = [0.0] * n_samples
    for _ in range(95):
        t_clap = rng.uniform(0.08, duration_sec * 0.80)
        center = int(t_clap * sample_rate)
        amp = rng.uniform(0.18, 0.55)
        span = int(0.022 * sample_rate)
        for k in range(span):
            idx = center + k
            if 0 <= idx < n_samples:
                clap_env[idx] += amp * math.exp(-k / (0.0055 * sample_rate))

    # 4. Mix with natural stadium swell envelope (fast energetic rise, warm long decay)
    mixed = [0.0] * n_samples
    peak = 1e-6
    for i in range(n_samples):
        t = i / float(sample_rate)
        if t < 0.22:
            env = (t / 0.22) ** 0.72
        elif t < 0.62:
            env = 1.0 + 0.06 * math.sin((t - 0.22) * 14.0)
        else:
            u = (t - 0.62) / max(0.01, duration_sec - 0.62)
            env = max(0.0, (1.0 - u) ** 1.65)
        # Gentle organic swell shimmer
        shimmer = 0.92 + 0.08 * math.sin(t * 9.5) * math.cos(t * 4.3)
        sample = (f1[i] * 0.58 + f2[i] * 0.52 + f3[i] * 0.28 + claps_band[i] * (0.14 + clap_env[i] * 0.22)) * env * shimmer
        mixed[i] = sample
        if abs(sample) > peak:
            peak = abs(sample)

    # Normalize gently to ~0.72 headroom so it sits smoothly under battle SFX & BGM
    scale = 0.72 / peak
    pcm = bytearray()
    for s in mixed:
        v = max(-32767, min(32767, int(round(s * scale * 32767.0))))
        pcm.extend(struct.pack("<h", v))

    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(pcm))
    print(f"[CROWD SFX] Generated {path} ({duration_sec:.2f}s, {len(pcm)} bytes)")


if __name__ == "__main__":
    generate_crowd_roar_wav(OUT_PATH)
