"""Generate crisp pixel-art Shiny VFX, Shaking Grass leaf VFX, Audino/Chansey cutouts,
and crystalline Shiny Chime / Twinkle / Shaking Grass Rustle WAV audio assets."""
import math
import os
import struct
import wave
from PIL import Image

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot"


def write_wav(path: str, samples: list[float], sample_rate: int = 44100) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.86 / max(peak, 1e-6)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for s in samples:
            v = max(-32767, min(32767, int(s * scale * 32767.0)))
            frames.extend(struct.pack("<h", v))
        wf.writeframes(bytes(frames))


def synth_shiny_chime(path: str) -> None:
    sr = 44100
    dur = 1.18
    n = int(sr * dur)
    buf = [0.0] * n
    # Ascending crystalline bell arpeggio + shimmering high fifth chord
    notes = [
        (0.00, 1318.51, 0.36, 0.50),  # E6
        (0.065, 1661.22, 0.36, 0.55), # G#6
        (0.13, 1975.53, 0.40, 0.62),  # B6
        (0.195, 2637.02, 0.58, 0.78), # E7
        (0.28, 3322.44, 0.64, 0.72),  # G#7
        (0.36, 3951.07, 0.78, 0.85),  # B7
        (0.45, 5274.04, 0.70, 0.42),  # E8 sparkle overtone
    ]
    for start_s, freq, length_s, amp in notes:
        i0 = int(start_s * sr)
        i1 = min(n, int((start_s + length_s) * sr))
        for i in range(i0, i1):
            t = (i - i0) / float(sr)
            env = min(1.0, t / 0.005) * math.exp(-t * 5.2)
            # Crystalline bell spectrum (fundamental + 2x + 3.01x shimmer + gentle vibrato)
            vib = 1.0 + 0.004 * math.sin(2.0 * math.pi * 9.5 * t)
            sig = (
                0.68 * math.sin(2.0 * math.pi * freq * vib * t)
                + 0.22 * math.sin(2.0 * math.pi * freq * 2.0 * t)
                + 0.10 * math.sin(2.0 * math.pi * freq * 3.008 * t) * math.exp(-t * 8.0)
            )
            buf[i] += sig * env * amp
    write_wav(path, buf, sr)


def synth_shiny_twinkle(path: str) -> None:
    sr = 44100
    dur = 0.48
    n = int(sr * dur)
    buf = [0.0] * n
    notes = [
        (0.00, 2637.02, 0.28, 0.55),  # E7
        (0.08, 3951.07, 0.38, 0.65),  # B7
    ]
    for start_s, freq, length_s, amp in notes:
        i0 = int(start_s * sr)
        i1 = min(n, int((start_s + length_s) * sr))
        for i in range(i0, i1):
            t = (i - i0) / float(sr)
            env = min(1.0, t / 0.004) * math.exp(-t * 7.8)
            sig = (
                0.75 * math.sin(2.0 * math.pi * freq * t)
                + 0.25 * math.sin(2.0 * math.pi * freq * 2.0 * t) * math.exp(-t * 6.0)
            )
            buf[i] += sig * env * amp
    write_wav(path, buf, sr)


def synth_shaking_grass_rustle(path: str) -> None:
    sr = 44100
    dur = 1.10
    n = int(sr * dur)
    buf = [0.0] * n
    # Deterministic LCG noise shaped through two organic rustling-leaf bursts per cycle
    seed = 48271
    prev1 = 0.0
    prev2 = 0.0
    bursts = [(0.05, 0.19), (0.28, 0.17), (0.62, 0.21), (0.86, 0.15)]
    for i in range(n):
        t = i / float(sr)
        seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF
        white = ((seed / float(0xFFFFFFFF)) * 2.0) - 1.0
        # Simple crisp bandpass emphasizing 1.4kHz-3.8kHz leaf rustle crackle
        hp = white - 0.72 * prev1
        bp = 0.42 * hp + 0.58 * prev2
        prev1 = white
        prev2 = bp
        env = 0.0
        for b0, blen in bursts:
            if b0 <= t <= b0 + blen:
                u = (t - b0) / blen
                env = max(env, max(0.0, math.sin(math.pi * u)) ** 1.4)
        # Subtle leafy woody knock modulation
        mod = 0.78 + 0.22 * math.sin(2.0 * math.pi * 24.0 * t)
        buf[i] = bp * env * mod * 0.65
    write_wav(path, buf, sr)


def synth_melodic_cry(path: str, base_hz: float, chirp_hz: float) -> None:
    sr = 44100
    dur = 0.56
    n = int(sr * dur)
    buf = [0.0] * n
    for i in range(n):
        t = i / float(sr)
        env = min(1.0, t / 0.015) * math.exp(-t * 4.2)
        f = base_hz + (chirp_hz - base_hz) * (0.5 + 0.5 * math.sin(2.0 * math.pi * 5.5 * t))
        sig = (
            0.65 * math.sin(2.0 * math.pi * f * t)
            + 0.25 * math.sin(2.0 * math.pi * f * 1.5 * t)
            + 0.10 * math.sin(2.0 * math.pi * f * 2.0 * t)
        )
        buf[i] = sig * env
    write_wav(path, buf, sr)


def make_shiny_star_4pt(path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    gold_out = (214, 148, 28, 255)
    gold_mid = (255, 212, 74, 255)
    white_core = (255, 252, 234, 255)
    cx, cy = 7.5, 7.5
    for y in range(16):
        for x in range(16):
            dx = abs(x - cx)
            dy = abs(y - cy)
            # Crisp diamond-flared 4-point pixel star
            d_axis = min(dx, dy)
            d_max = max(dx, dy)
            if d_max <= 1.6 and (dx + dy) <= 2.4:
                px[x, y] = white_core
            elif (d_axis <= 0.6 and d_max <= 6.8) or (dx + dy <= 3.6):
                px[x, y] = gold_mid if d_max <= 4.6 else gold_out
            elif d_axis <= 1.5 and d_max <= 3.6:
                px[x, y] = gold_out
    img.save(path)


def make_grass_blade_px(path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = img.load()
    c_out = (18, 42, 22, 255)
    c_dark = (42, 108, 46, 255)
    c_mid = (84, 178, 72, 255)
    c_hi = (154, 226, 106, 255)
    # Crisp curved pixel-art grass blade
    coords = [
        (2, 10, c_out), (3, 10, c_out), (4, 9, c_out),
        (3, 9, c_dark), (4, 8, c_dark), (3, 8, c_out),
        (4, 7, c_mid), (5, 7, c_dark), (3, 7, c_out),
        (5, 6, c_mid), (6, 6, c_dark), (4, 6, c_out),
        (6, 5, c_mid), (7, 5, c_dark), (5, 5, c_out),
        (7, 4, c_hi), (8, 4, c_mid), (6, 4, c_out),
        (8, 3, c_hi), (9, 3, c_out), (7, 3, c_out),
        (9, 2, c_hi), (10, 2, c_out), (8, 2, c_out),
        (10, 1, c_out),
    ]
    for x, y, col in coords:
        px[x, y] = col
    img.save(path)


def make_curious_alert_px(path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    bg = (252, 246, 228, 255)
    border = (26, 30, 44, 255)
    red = (224, 58, 48, 255)
    for y in range(1, 14):
        for x in range(2, 14):
            if (x in (2, 13) and y in (1, 13)):
                continue
            if x in (2, 13) or y in (1, 13):
                px[x, y] = border
            else:
                px[x, y] = bg
    # Small speech tail
    px[7, 14] = border
    px[8, 14] = border
    px[7, 13] = bg
    px[8, 13] = bg
    # Bold '!'
    for y in range(3, 9):
        px[7, y] = red
        px[8, y] = red
    for y in range(10, 12):
        px[7, y] = red
        px[8, y] = red
    img.save(path)


def normalize_ported_cutout(src_rel: str, dst_rel: str) -> None:
    src = os.path.join(ROOT, src_rel)
    dst = os.path.join(ROOT, dst_rel)
    if not os.path.exists(src):
        return
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im = Image.open(src).convert("RGBA")
    # Downscale 288x288 -> 96x96 with crisp NEAREST if 3x Infinite Fusion scale
    if im.width >= 192 and im.width % 96 == 0:
        im = im.resize((96, 96), Image.NEAREST)
    # Strip alpha fringe (< 180 -> 0) and bottom-center align feet cleanly
    px = im.load()
    w, h = im.size
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 180:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
                min_x = min(min_x, x)
                min_y = min(min_y, y)
                max_x = max(max_x, x)
                max_y = max(max_y, y)
    if max_x >= min_x and max_y >= min_y:
        crop = im.crop((min_x, min_y, max_x + 1, max_y + 1))
        out = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        cw, ch = crop.size
        ox = (96 - cw) // 2
        oy = max(2, 92 - ch)
        out.paste(crop, (ox, oy), crop)
        out.save(dst)


def main() -> None:
    synth_shiny_chime(os.path.join(ROOT, "assets", "audio", "sfx", "shiny_chime.wav"))
    synth_shiny_twinkle(os.path.join(ROOT, "assets", "audio", "sfx", "shiny_twinkle.wav"))
    synth_shaking_grass_rustle(os.path.join(ROOT, "assets", "audio", "sfx", "shaking_grass_rustle.wav"))
    synth_melodic_cry(os.path.join(ROOT, "assets", "audio", "cries", "audino.wav"), 620.0, 980.0)
    synth_melodic_cry(os.path.join(ROOT, "assets", "audio", "cries", "chansey.wav"), 540.0, 860.0)
    make_shiny_star_4pt(os.path.join(ROOT, "assets", "vfx", "shiny_star_4pt.png"))
    make_grass_blade_px(os.path.join(ROOT, "assets", "vfx", "grass_blade_px.png"))
    make_curious_alert_px(os.path.join(ROOT, "assets", "vfx", "curious_alert_px.png"))
    normalize_ported_cutout(r"assets\ported_dex\sprites\base\531.png", r"assets\sprites\cutouts\audino.png")
    normalize_ported_cutout(r"assets\ported_dex\sprites\base\113.png", r"assets\sprites\cutouts\chansey.png")
    print("GENERATED_SHINY_AND_PHENOMENON_ASSETS_OK")


if __name__ == "__main__":
    main()
