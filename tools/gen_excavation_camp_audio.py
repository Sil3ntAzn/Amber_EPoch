"""Generate authentic Pokémon-inspired retro-modern audio tracks & SFX for
Fossil Excavation (res://assets/audio/excavation/) and Kindle Campfire (res://assets/audio/camp/).

All files are 22050 Hz 16-bit PCM .wav with seamless loop-boundary crossfades on BGM/Ambient tracks.
Drop-in Porting Support: AudioManager prioritizes .ogg > .wav > .mp3, so dropping any official
ported .ogg track (e.g. bgm_underground.ogg or bgm_campfire.ogg) into these folders automatically
overrides these built-in .wav tracks with zero code changes!
"""
import math
import os
import random
import struct
import wave

SR = 22050
EXC_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\audio\excavation"
CAMP_DIR = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\audio\camp"
os.makedirs(EXC_DIR, exist_ok=True)
os.makedirs(CAMP_DIR, exist_ok=True)


def write_wav(path, samples):
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray(len(samples) * 2)
        for i, s in enumerate(samples):
            v = max(-32767, min(32767, int(round(max(-0.98, min(0.98, s)) * 32767.0))))
            struct.pack_into("<h", buf, i * 2, v)
        wf.writeframes(buf)


def apply_loop_crossfade(samples, fade_len=600):
    n = len(samples)
    fl = min(fade_len, n // 8)
    for i in range(fl):
        t = i / float(fl)
        a = samples[i]
        b = samples[n - fl + i]
        samples[i] = a * t + b * (1.0 - t)
    return samples[:-fl]


def note_hz(midi):
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def synth_melody_loop(bpm, melody_midi, bass_midi, step_beats=0.5, style="underground"):
    beat_sec = 60.0 / bpm
    step_sec = beat_sec * step_beats
    total_steps = len(melody_midi)
    total_sec = total_steps * step_sec
    n = int(total_sec * SR)
    out = [0.0] * n
    rng = random.Random(42)

    for si in range(total_steps):
        start_i = int(si * step_sec * SR)
        end_i = min(n, int((si + 1) * step_sec * SR))
        m = melody_midi[si]
        b = bass_midi[si % len(bass_midi)]
        for i in range(start_i, end_i):
            lt = (i - start_i) / float(SR)
            lnorm = (i - start_i) / float(max(1, end_i - start_i))
            val = 0.0
            if m > 0:
                f = note_hz(m)
                if style == "underground":
                    # Crisp DPPt/BDSP Underground marimba + square-bell pluck
                    env = min(1.0, lt * 90.0) * math.exp(-lt * 8.5)
                    tone = math.sin(math.tau * f * lt) * 0.65 + math.sin(math.tau * f * 2.0 * lt) * 0.22 + math.sin(math.tau * f * 3.0 * lt) * 0.08
                    val += tone * env * 0.34
                elif style == "campfire":
                    # Warm acoustic guitar / kalimba arpeggio with gentle shimmer
                    env = min(1.0, lt * 65.0) * math.exp(-lt * 4.2)
                    tone = math.sin(math.tau * f * lt) * 0.72 + math.sin(math.tau * f * 2.0 * lt) * 0.18 * math.exp(-lt * 7.0)
                    val += tone * env * 0.30
                elif style == "cooking":
                    # Upbeat bouncy Gen 8/9 Curry cooking marimba + bright brass pop
                    env = min(1.0, lt * 110.0) * math.exp(-lt * 9.5)
                    sq = 1.0 if math.sin(math.tau * f * lt) >= 0.0 else -1.0
                    tone = math.sin(math.tau * f * lt) * 0.62 + sq * 0.14 + math.sin(math.tau * f * 2.0 * lt) * 0.18
                    val += tone * env * 0.30
            if b > 0:
                fb = note_hz(b)
                b_env = min(1.0, lt * 50.0) * (1.0 - lnorm * 0.55)
                val += (math.sin(math.tau * fb * lt) * 0.75 + math.sin(math.tau * fb * 2.0 * lt) * 0.15) * b_env * 0.22
            # Light rhythmic shaker/percussion on underground & cooking
            if style in ("underground", "cooking") and lt < 0.028:
                perc_amp = 0.09 if (si % 2 == 0) else 0.045
                val += rng.uniform(-1.0, 1.0) * (1.0 - lt / 0.028) * perc_amp
            out[i] += val
    return apply_loop_crossfade(out, 800)


# ==============================================================================
# FOSSIL EXCAVATION CUES (9 files in res://assets/audio/excavation/)
# ==============================================================================
def build_excavation_audio():
    # 1. bgm_underground — Bouncy mysterious Gen 4 Underground cavern rhythm (D minor pentatonic)
    mel = [
        62, 0, 65, 69, 72, 69, 65, 62,
        67, 0, 69, 72, 74, 72, 69, 0,
        62, 65, 69, 72, 77, 74, 72, 69,
        67, 65, 64, 62, 65, 64, 62, 0,
    ]
    bass = [
        50, 50, 53, 50, 57, 50, 53, 50,
        55, 55, 57, 55, 53, 53, 52, 50,
    ]
    write_wav(os.path.join(EXC_DIR, "bgm_underground.wav"), synth_melody_loop(126, mel, bass, 0.5, "underground"))

    # 2. sfx_sonar_ping — Crisp radar sweep + high crystalline shimmer ping
    n = int(SR * 0.42)
    s = []
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        f = 580.0 + 960.0 * (p ** 0.75)
        env = min(1.0, t * 45.0) * ((1.0 - p) ** 1.3)
        shimmer = math.sin(math.tau * 1760.0 * t) * 0.25 * max(0.0, p - 0.35)
        s.append((math.sin(math.tau * f * t) * 0.55 + shimmer) * env * 0.75)
    write_wav(os.path.join(EXC_DIR, "sfx_sonar_ping.wav"), s)

    # 3. sfx_chisel_hit — Crisp sharp pickaxe/chisel chip on rock
    rng = random.Random(101)
    n = int(SR * 0.14)
    s = []
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        env = math.exp(-t * 36.0)
        tink = math.sin(math.tau * 1580.0 * t) * 0.52 + math.sin(math.tau * 2940.0 * t) * 0.28
        chip = rng.uniform(-1.0, 1.0) * math.exp(-t * 52.0) * 0.42
        s.append((tink * env + chip) * 0.78)
    write_wav(os.path.join(EXC_DIR, "sfx_chisel_hit.wav"), s)

    # 4. sfx_sledge_hit — Heavy resonant bass hammer thud + crumbling stone crunch
    rng = random.Random(202)
    n = int(SR * 0.26)
    s = []
    lp = 0.0
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        f = 165.0 * math.exp(-t * 14.0) + 42.0
        thud = math.sin(math.tau * f * t) * math.exp(-t * 15.0) * 0.85
        lp += (rng.uniform(-1.0, 1.0) - lp) * 0.18
        crunch = lp * math.exp(-t * 18.0) * 0.75
        s.append((thud + crunch) * 0.88)
    write_wav(os.path.join(EXC_DIR, "sfx_sledge_hit.wav"), s)

    # 5. sfx_iron_clang — Bright metallic anvil/obsidian CLANG with inharmonic overtones
    n = int(SR * 0.34)
    s = []
    partials = [(1640.0, 0.48, 12.0), (2590.0, 0.36, 15.0), (3920.0, 0.26, 19.0), (5410.0, 0.14, 26.0)]
    for i in range(n):
        t = i / float(SR)
        v = 0.0
        for freq, amp, dec in partials:
            v += math.sin(math.tau * freq * t) * amp * math.exp(-t * dec)
        s.append(v * 0.82)
    write_wav(os.path.join(EXC_DIR, "sfx_iron_clang.wav"), s)

    # 6. sfx_tool_switch — Snappy 2-tick tactile UI switch click
    n = int(SR * 0.08)
    s = []
    for i in range(n):
        t = i / float(SR)
        f = 920.0 if t < 0.032 else 1380.0
        lt = t if t < 0.032 else (t - 0.032)
        s.append(math.sin(math.tau * f * lt) * math.exp(-lt * 65.0) * 0.52)
    write_wav(os.path.join(EXC_DIR, "sfx_tool_switch.wav"), s)

    # 7. sfx_fossil_unearthed — Classic 5-note Pokémon Item/Fossil discovery fanfare
    seq = [(587.33, 0.085), (739.99, 0.085), (880.0, 0.085), (1174.66, 0.10), (1479.98, 0.36)]
    s = []
    for freq, dur in seq:
        cnt = int(SR * dur)
        for i in range(cnt):
            t = i / float(SR)
            env = min(1.0, t * 80.0) * math.exp(-t * (4.2 if dur > 0.2 else 9.0))
            v = (math.sin(math.tau * freq * t) * 0.64 + math.sin(math.tau * freq * 2.0 * t) * 0.24 + math.sin(math.tau * freq * 1.5 * t) * 0.10) * env
            s.append(v * 0.72)
    write_wav(os.path.join(EXC_DIR, "sfx_fossil_unearthed.wav"), s)

    # 8. sfx_wall_crack_warn — Ominous low tectonic rumble + fissure snap
    rng = random.Random(303)
    n = int(SR * 0.45)
    s = []
    lp = 0.0
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        lp += (rng.uniform(-1.0, 1.0) - lp) * 0.07
        sub = math.sin(math.tau * (78.0 - 26.0 * p) * t) * 0.45
        snap = (rng.uniform(-0.8, 0.8) if abs(t - 0.12) < 0.015 else 0.0)
        env = min(1.0, t * 18.0) * (1.0 - p * 0.85)
        s.append((lp * 1.8 + sub + snap) * env * 0.75)
    write_wav(os.path.join(EXC_DIR, "sfx_wall_crack_warn.wav"), s)

    # 9. sfx_wall_collapse — Heavy cascading rockfall cave-in rumble
    rng = random.Random(404)
    n = int(SR * 0.95)
    s = []
    lp1 = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        raw = rng.uniform(-1.0, 1.0)
        lp1 += (raw - lp1) * 0.11
        lp2 += (lp1 - lp2) * 0.06
        boulders = 0.65 + 0.35 * math.sin(t * 28.0) ** 2
        sub = math.sin(math.tau * (62.0 - 28.0 * p) * t) * 0.45
        env = min(1.0, t * 22.0) * ((1.0 - p) ** 0.9)
        s.append((lp2 * 2.4 * boulders + lp1 * 0.55 + sub) * env * 0.85)
    write_wav(os.path.join(EXC_DIR, "sfx_wall_collapse.wav"), s)


# ==============================================================================
# KINDLE CAMPFIRE CUES (8 files in res://assets/audio/camp/ + real species cries!)
# ==============================================================================
def build_camp_audio():
    # 1. bgm_campfire — Cozy pastoral Gen 8/9 Camp & Picnic acoustic guitar/kalimba loop (G major)
    mel = [
        67, 71, 74, 71, 76, 74, 71, 67,
        69, 72, 76, 72, 74, 0, 71, 0,
        67, 71, 74, 79, 78, 74, 71, 67,
        69, 71, 72, 74, 67, 0, 67, 0,
    ]
    bass = [
        55, 0, 59, 0, 60, 0, 55, 0,
        57, 0, 60, 0, 50, 0, 55, 0,
    ]
    write_wav(os.path.join(CAMP_DIR, "bgm_campfire.wav"), synth_melody_loop(92, mel, bass, 0.5, "campfire"))

    # 2. bgm_cooking — Upbeat cheerful Curry/Stew cooking theme (C major, bouncy 144 BPM!)
    mel_c = [
        72, 76, 79, 76, 81, 79, 76, 72,
        74, 77, 79, 74, 76, 79, 84, 0,
        79, 76, 72, 76, 77, 79, 81, 79,
        74, 77, 76, 74, 72, 76, 72, 0,
    ]
    bass_c = [
        48, 55, 48, 55, 53, 57, 55, 59,
        50, 55, 52, 55, 53, 55, 48, 55,
    ]
    write_wav(os.path.join(CAMP_DIR, "bgm_cooking.wav"), synth_melody_loop(144, mel_c, bass_c, 0.5, "cooking"))

    # 3. amb_fire_crackle — Warm continuous low-volume campfire crackle & twilight crickets loop
    rng = random.Random(505)
    dur = 3.2
    n = int(SR * dur)
    s = []
    lp = 0.0
    pop_env = 0.0
    for i in range(n):
        t = i / float(SR)
        raw = rng.uniform(-1.0, 1.0)
        lp += (raw - lp) * 0.035
        if rng.random() < 0.0024:
            pop_env = rng.uniform(0.35, 0.85)
        pop_env *= 0.988
        crackle = raw * pop_env * 0.45
        # Soft twilight cricket chirps
        chirp_cycle = t % 0.8
        chirp_gate = 1.0 if (0.12 < chirp_cycle < 0.28 or 0.34 < chirp_cycle < 0.46) else 0.0
        cricket = math.sin(math.tau * 4280.0 * t) * (0.5 + 0.5 * math.sin(math.tau * 42.0 * t)) * 0.055 * chirp_gate
        s.append((lp * 1.4 + crackle + cricket) * 0.62)
    write_wav(os.path.join(CAMP_DIR, "amb_fire_crackle.wav"), apply_loop_crossfade(s, 900))

    # 4. sfx_pet_happy — Warm Pokémon Refresh/Amie heart-burst sparkle chime
    seq = [(659.25, 0.06), (880.0, 0.06), (1046.50, 0.065), (1318.51, 0.16)]
    s = []
    for freq, dur in seq:
        cnt = int(SR * dur)
        for i in range(cnt):
            t = i / float(SR)
            env = min(1.0, t * 90.0) * math.exp(-t * 10.0)
            s.append((math.sin(math.tau * freq * t) * 0.72 + math.sin(math.tau * freq * 2.0 * t) * 0.20) * env * 0.68)
    write_wav(os.path.join(CAMP_DIR, "sfx_pet_happy.wav"), s)

    # 5. sfx_toy_toss — Soft ascending ball whoosh + bouncy pop
    n = int(SR * 0.24)
    s = []
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        if t < 0.14:
            f = 320.0 + 620.0 * (t / 0.14)
            env = math.sin((t / 0.14) * math.pi)
            s.append(math.sin(math.tau * f * t) * env * 0.52)
        else:
            lt = t - 0.14
            f = 540.0 * math.exp(-lt * 8.0) + 190.0
            s.append(math.sin(math.tau * f * lt) * math.exp(-lt * 24.0) * 0.62)
    write_wav(os.path.join(CAMP_DIR, "sfx_toy_toss.wav"), s)

    # 6. sfx_stew_stir — Bubbling cauldron splash + ember fan whoosh
    rng = random.Random(606)
    n = int(SR * 0.24)
    s = []
    lp = 0.0
    for i in range(n):
        t = i / float(SR)
        p = i / float(n)
        lp += (rng.uniform(-1.0, 1.0) - lp) * 0.14
        whoosh = lp * math.sin(p * math.pi) * 0.65
        bubble_f = 240.0 + 480.0 * ((t * 6.0) % 1.0)
        bubble = math.sin(math.tau * bubble_f * t) * math.exp(-t * 9.0) * 0.42
        s.append((whoosh + bubble) * 0.75)
    write_wav(os.path.join(CAMP_DIR, "sfx_stew_stir.wav"), s)

    # 7. sfx_stew_fanfare — Classic upbeat Pokémon Curry / Party Heal fanfare
    seq = [(523.25, 0.08), (659.25, 0.08), (783.99, 0.08), (659.25, 0.07), (1046.50, 0.11), (1318.51, 0.38)]
    s = []
    for freq, dur in seq:
        cnt = int(SR * dur)
        for i in range(cnt):
            t = i / float(SR)
            env = min(1.0, t * 85.0) * math.exp(-t * (3.8 if dur > 0.2 else 9.0))
            v = (math.sin(math.tau * freq * t) * 0.65 + math.sin(math.tau * freq * 2.0 * t) * 0.22 + math.sin(math.tau * freq * 1.5 * t) * 0.10) * env
            s.append(v * 0.74)
    write_wav(os.path.join(CAMP_DIR, "sfx_stew_fanfare.wav"), s)

    # 8. sfx_radar_alert — Crisp PokéNav / Outbreak two-tone electronic ping
    seq = [(1174.66, 0.055), (1567.98, 0.13)]
    s = []
    for freq, dur in seq:
        cnt = int(SR * dur)
        for i in range(cnt):
            t = i / float(SR)
            env = min(1.0, t * 120.0) * math.exp(-t * 16.0)
            s.append(math.sin(math.tau * freq * t) * env * 0.56)
    write_wav(os.path.join(CAMP_DIR, "sfx_radar_alert.wav"), s)


def write_readmes():
    with open(os.path.join(EXC_DIR, "README.txt"), "w", encoding="utf-8") as f:
        f.write(
            "Fossil Excavation Audio Drop-In Folder (Auto-Discovered by AudioManager)\n"
            "Drop .ogg, .wav, or .mp3 files matching these exact cue keys (.ogg overrides .wav):\n"
            "  bgm_underground, sfx_sonar_ping, sfx_chisel_hit, sfx_sledge_hit, sfx_iron_clang,\n"
            "  sfx_tool_switch, sfx_fossil_unearthed, sfx_wall_crack_warn, sfx_wall_collapse\n"
        )
    with open(os.path.join(CAMP_DIR, "README.txt"), "w", encoding="utf-8") as f:
        f.write(
            "Kindle Campfire Audio Drop-In Folder (Auto-Discovered by AudioManager)\n"
            "Drop .ogg, .wav, or .mp3 files matching these exact cue keys (.ogg overrides .wav):\n"
            "  bgm_campfire, bgm_cooking, amb_fire_crackle, sfx_pet_happy, sfx_toy_toss,\n"
            "  sfx_stew_stir, sfx_stew_fanfare, sfx_radar_alert\n"
            "(sfx_partner_cry resolves species cries from res://assets/audio/cries/<species_id>.wav/.ogg)\n"
        )


if __name__ == "__main__":
    build_excavation_audio()
    build_camp_audio()
    write_readmes()
    print(f"Generated 9 excavation cues in {EXC_DIR} and 8 camp cues in {CAMP_DIR}")
