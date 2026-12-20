"""
Generate distinct, audible, Gen 5 / prehistoric dinosaur creature cries (.wav)
for every original Mesozoic species in Amber Epoch into res://assets/audio/cries/.
Never overwrites existing ported Pokemon .ogg cries.
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
CRIES_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
SAMPLE_RATE = 22050


# Acoustic profiles: (base_f0_hz, end_f0_hz, duration_s, fm_rate_hz, fm_depth, rasp, style)
SPECIES_CRY_PROFILES: dict[str, tuple[float, float, float, float, float, float, str]] = {
    # Core 15 Mesozoic Species (GameState.SPECIES_DB)
    "kindlony":          (520.0, 740.0, 0.56, 26.0, 0.14, 0.22, "raptor_chirp"),
    "pyrodon":           (145.0, 92.0,  0.84, 18.0, 0.20, 0.42, "apex_roar"),
    "finnyx":            (640.0, 880.0, 0.54, 14.0, 0.12, 0.08, "aqua_trill"),
    "tidalyx":           (240.0, 360.0, 0.78, 11.0, 0.18, 0.14, "leviathan_call"),
    "cycylo":            (580.0, 440.0, 0.52, 22.0, 0.10, 0.12, "leaf_peep"),
    "verdalo":           (175.0, 130.0, 0.80, 12.0, 0.16, 0.26, "titan_bellow"),
    "velorix":           (680.0, 490.0, 0.52, 34.0, 0.18, 0.25, "raptor_chirp"),
    "ankylith":          (190.0, 120.0, 0.68, 16.0, 0.15, 0.34, "metallic_growl"),
    "pteravolt":         (820.0, 560.0, 0.64, 42.0, 0.24, 0.28, "volt_screech"),
    "tricerock":         (220.0, 150.0, 0.72, 15.0, 0.16, 0.32, "titan_bellow"),
    "spinosurge":        (185.0, 118.0, 0.82, 20.0, 0.22, 0.38, "apex_roar"),
    "cryodon":           (310.0, 210.0, 0.74, 24.0, 0.18, 0.20, "frost_howl"),
    "ignition_fossil":   (135.0, 84.0,  0.92, 22.0, 0.26, 0.46, "legendary_roar"),
    "conduit_fossil":    (740.0, 460.0, 0.88, 48.0, 0.28, 0.30, "volt_screech"),
    "extinction_fossil": (118.0, 72.0,  0.96, 17.0, 0.30, 0.48, "legendary_roar"),
    # Extended Original Mesozoic Roster (assets/sprites/cutouts/)
    "pyroraptor":        (560.0, 780.0, 0.58, 30.0, 0.16, 0.26, "raptor_chirp"),
    "voltraptor":        (700.0, 960.0, 0.60, 44.0, 0.22, 0.24, "volt_screech"),
    "calderex":          (140.0, 88.0,  0.86, 19.0, 0.22, 0.44, "apex_roar"),
    "thalassor":         (230.0, 340.0, 0.78, 12.0, 0.18, 0.14, "leviathan_call"),
    "gondwaroot":        (165.0, 122.0, 0.82, 10.0, 0.15, 0.26, "titan_bellow"),
    "ankylosteel":       (182.0, 114.0, 0.70, 17.0, 0.18, 0.36, "metallic_growl"),
    "triceroot":         (235.0, 165.0, 0.68, 14.0, 0.14, 0.28, "titan_bellow"),
    "voltaeryx":         (860.0, 590.0, 0.64, 46.0, 0.25, 0.26, "volt_screech"),
    "glaciomast":        (158.0, 108.0, 0.80, 14.0, 0.18, 0.30, "frost_howl"),
    "nautilore":         (480.0, 620.0, 0.62, 16.0, 0.14, 0.10, "aqua_trill"),
    "ambershell":        (390.0, 290.0, 0.60, 18.0, 0.14, 0.18, "metallic_growl"),
    "aurevoir":          (620.0, 840.0, 0.66, 13.0, 0.16, 0.08, "aqua_trill"),
    "quetzalquaza":      (420.0, 680.0, 0.88, 28.0, 0.24, 0.28, "legendary_roar"),
    "aetheronyx":        (510.0, 330.0, 0.76, 32.0, 0.22, 0.20, "frost_howl"),
    "chicxulith":        (124.0, 76.0,  0.90, 21.0, 0.28, 0.46, "legendary_roar"),
    "chronofossil":      (460.0, 320.0, 0.82, 36.0, 0.24, 0.22, "volt_screech"),
    "rexolith":          (150.0, 96.0,  0.84, 18.0, 0.22, 0.42, "apex_roar"),
    "solatitan":         (210.0, 310.0, 0.86, 15.0, 0.20, 0.26, "legendary_roar"),
    "tarwraith":         (280.0, 160.0, 0.74, 29.0, 0.26, 0.34, "frost_howl"),
    # Weather-Exclusive Mesozoic Species
    "ashenmaw":          (205.0, 118.0, 0.80, 26.0, 0.24, 0.42, "frost_howl"),
    "monsoodon":         (245.0, 385.0, 0.82, 13.0, 0.18, 0.16, "leviathan_call"),
    "fulgurops":         (175.0, 112.0, 0.84, 38.0, 0.26, 0.36, "volt_screech"),
}


def synthesize_cry(
    species_id: str,
    f0: float,
    f1: float,
    dur: float,
    fm_rate: float,
    fm_depth: float,
    rasp: float,
    style: str,
) -> list[int]:
    rng = random.Random(hash(species_id) & 0xFFFFFFFF)
    n_samples = int(SAMPLE_RATE * dur)
    raw: list[float] = []
    phase1 = 0.0
    phase2 = 0.0
    phase3 = 0.0
    noise_lp = 0.0

    for i in range(n_samples):
        t = i / SAMPLE_RATE
        u = i / max(1, n_samples - 1)

        # Expressive pitch contour by dinosaur archetype
        if style == "raptor_chirp":
            # Sharp upbeat chirp with second syllable flick!
            glide = f0 + (f1 - f0) * (math.sin(u * math.pi * 1.35) ** 2)
            if 0.42 < u < 0.54:
                glide *= 0.82
        elif style == "aqua_trill":
            glide = f0 + (f1 - f0) * (u ** 0.7) + math.sin(2.0 * math.pi * 11.0 * t) * 45.0
        elif style == "leaf_peep":
            glide = f0 + (f1 - f0) * u + math.sin(2.0 * math.pi * 9.0 * t) * 32.0
        elif style == "volt_screech":
            glide = f0 * (1.0 - 0.32 * u) + math.sin(2.0 * math.pi * 24.0 * t) * 90.0 * (1.0 - 0.5 * u)
        elif style == "legendary_roar":
            # Dramatic two-stage tectonic roar with harmonic rise then deep drop
            if u < 0.25:
                glide = f0 * (1.0 + 0.35 * (u / 0.25))
            else:
                glide = f0 * 1.35 + (f1 - f0 * 1.35) * ((u - 0.25) / 0.75) ** 1.15
        else:
            glide = f0 + (f1 - f0) * (u ** 0.85)

        vibrato = 1.0 + fm_depth * math.sin(2.0 * math.pi * fm_rate * t) * (0.4 + 0.6 * math.sin(u * math.pi))
        freq = max(55.0, glide * vibrato)

        phase1 += 2.0 * math.pi * freq / SAMPLE_RATE
        phase2 += 2.0 * math.pi * (freq * 1.503) / SAMPLE_RATE
        phase3 += 2.0 * math.pi * (freq * 2.012) / SAMPLE_RATE

        # DS/Gen-5 crunchy waveform blend (band-rich saw/pulse + formant harmonic)
        w1 = math.sin(phase1) + 0.45 * math.sin(2.0 * phase1) + 0.22 * math.sin(3.0 * phase1)
        w2 = 0.38 * math.sin(phase2)
        w3 = 0.25 * (1.0 if math.sin(phase3) >= 0.0 else -1.0)

        # Low-passed throat breath/roar noise
        white = rng.uniform(-1.0, 1.0)
        noise_lp = noise_lp * 0.78 + white * 0.22

        # Crisp amplitude envelope with subtle two-syllable articulation for chirps/trills
        if u < 0.05:
            env = u / 0.05
        elif u > 0.78:
            env = max(0.0, (1.0 - u) / 0.22) ** 1.25
        else:
            env = 1.0 - 0.14 * u
        if style in ("raptor_chirp", "leaf_peep") and 0.40 < u < 0.52:
            env *= 0.45

        val = (w1 * 0.56 + w2 + w3 * 0.35 + noise_lp * rasp) * env
        # Gentle soft-clipping warmth for classic handheld punch
        val = math.tanh(val * 1.25)
        raw.append(val)

    peak = max((abs(s) for s in raw), default=1.0)
    scale = (0.72 / peak) if peak > 1e-5 else 0.0
    return [max(-32767, min(32767, int(round(s * scale * 32767.0)))) for s in raw]


def main() -> None:
    CRIES_DIR.mkdir(parents=True, exist_ok=True)
    generated = 0
    for sp_id, prof in SPECIES_CRY_PROFILES.items():
        out_path = CRIES_DIR / f"{sp_id}.wav"
        samples = synthesize_cry(sp_id, *prof)
        with wave.open(str(out_path), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(SAMPLE_RATE)
            wf.writeframes(struct.pack(f"<{len(samples)}h", *samples))
        generated += 1
    print(f"[OK] Generated {generated} distinct Mesozoic creature cries (.wav) in {CRIES_DIR}")


if __name__ == "__main__":
    main()
