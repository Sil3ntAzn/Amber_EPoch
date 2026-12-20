#!/usr/bin/env python3
"""
Amber Epoch — Legendary Shrines Audio, Official Cry & Pixel Texture Pipeline
(tools/build_legendary_assets.py)

Idempotently imports, normalizes, and generates all assets for Legendary & Anomaly HD-2D Shrines:
  1. Official Pokémon Legendary / Mythical species cries -> assets/audio/cries/<species_id>.ogg
     (PokeAPI latest/ with legacy/ fallback, peak -1.0 dB, 44.1 kHz mono Ogg Vorbis) + syncs data/cry_profiles.json.
  2. Official Shrine Pre-Encounter BGM & Signature Legendary Battle BGM -> assets/audio/legendaries/*.ogg
     (fetched from infinitefusion-e18 official BGM library, normalized to -14 LUFS, loop=true).
  3. Looping Location Ambience beds (magma cavern, summit wind, ice chasm, ancient ruin, abyssal cave)
     & Awakening SFX (sfx_shrine_awaken.ogg, sfx_relic_pedestal.ogg) -> assets/audio/legendaries/*.ogg.
  4. Manifest log -> assets/audio/legendaries/README_LEGENDARY_AUDIO.txt (exact 1-to-1 hot-swap guide).
  5. Seamless TEXTURE_FILTER_NEAREST pixel-art shrine biome floor tiles, fluted basalt-amber pillar,
     and 128x128 sacred ammonite-rune altar medallion -> assets/tiles/legendary_shrines/*.png.
"""

from __future__ import annotations

import json
import math
import shutil
import subprocess
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import signal
from scipy.io import wavfile

PROJECT_ROOT = Path(__file__).resolve().parent.parent
CRIES_DIR = PROJECT_ROOT / "assets" / "audio" / "cries"
LEG_AUDIO_DIR = PROJECT_ROOT / "assets" / "audio" / "legendaries"
AMB_EXISTING_DIR = PROJECT_ROOT / "assets" / "audio" / "ambient"
TILES_DIR = PROJECT_ROOT / "assets" / "tiles" / "legendary_shrines"
CRY_PROFILES_PATH = PROJECT_ROOT / "data" / "cry_profiles.json"

SR = 44100
USER_AGENT = "AmberEpochLegendaryPipeline/1.0"
IF18_BGM_BASE = "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio/BGM/"
POKEAPI_CRY_BASE = "https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/"

# Complete Official Legendary & Mythical Roster present in PortedDexLoader (species_db.json)
OFFICIAL_LEGENDARY_CRIES: dict[str, int] = {
    "articuno": 144,
    "zapdos": 145,
    "moltres": 146,
    "mewtwo": 150,
    "mew": 151,
    "raikou": 243,
    "entei": 244,
    "suicune": 245,
    "lugia": 249,
    "ho_oh": 250,
    "celebi": 251,
    "regirock": 377,
    "regice": 378,
    "registeel": 379,
    "latias": 380,
    "latios": 381,
    "kyogre": 382,
    "groudon": 383,
    "rayquaza": 384,
    "jirachi": 385,
    "deoxys": 386,
    "dialga": 483,
    "palkia": 484,
    "giratina": 487,
    "regigigas": 486,
    "cresselia": 488,
    "darkrai": 491,
    "arceus": 493,
    "reshiram": 643,
    "zekrom": 644,
    "kyurem": 646,
    "meloetta": 648,
    "genesect": 649,
    "diancie": 719,
    "necrozma": 800,
}

# Official Shrine BGM & Signature Legendary Battle BGM mappings (1-to-1 hot-swappable!)
LEGENDARY_BGM_SPECS: list[dict] = [
    # Pre-encounter Shrine BGM
    {"stem": "bgm_shrine_volcanic",     "remote": "Cave - johto.mp3",                              "role": "Shrine BGM (Volcanic Magma Cavern)"},
    {"stem": "bgm_shrine_sky_pillar",   "remote": "sky pillar.mp3",                                "role": "Shrine BGM (Windswept Sky-Spine Pillar)"},
    {"stem": "bgm_shrine_glacial",      "remote": "Seafoam Islands Music.mp3",                     "role": "Shrine BGM (Permafrost Ice Chasm)"},
    {"stem": "bgm_shrine_ancient_ruin", "remote": "tintower.mp3",                                  "role": "Shrine BGM (Ancient Columned Temporal Ruin)"},
    {"stem": "bgm_shrine_abyssal",      "remote": "Mt. Moon - Pokémon HeartGold-SoulSilver.mp3",   "role": "Shrine BGM (Abyssal Sea-Cave & Containment Vault)"},
    # Signature Legendary Battle BGM
    {"stem": "bgm_battle_legendary_primal",   "remote": "ancientbattle.mp3",      "role": "Battle BGM (Primal / Volcanic Legendary — Groudon / Calderex)"},
    {"stem": "bgm_battle_legendary_sky",      "remote": "Legendary Birds.mp3",    "role": "Battle BGM (Sky Pillar / Storm Legendary — Rayquaza / Zapdos)"},
    {"stem": "bgm_battle_legendary_ice",      "remote": "BW2_Ghetsis Battle.mp3", "role": "Battle BGM (Permafrost Chasm Legendary — Kyurem / Glaciomast)"},
    {"stem": "bgm_battle_legendary_temporal", "remote": "dpp_legend.mp3",         "role": "Battle BGM (Temporal / Distortion Legendary — Dialga / Giratina)"},
    {"stem": "bgm_battle_legendary_abyssal",  "remote": "regibattle.mp3",         "role": "Battle BGM (Abyssal / Ancient Titan Legendary — Kyogre / Regigigas)"},
    {"stem": "bgm_battle_legendary_psychic",  "remote": "mewtwo.mp3",             "role": "Battle BGM (Psychic / Astral Anomaly — Mewtwo / Jirachi)"},
]


def _ffmpeg_path() -> str:
    found = shutil.which("ffmpeg")
    if found:
        return found
    raise RuntimeError("ffmpeg not found on PATH!")


def _download_bytes(url: str, timeout: int = 20) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def _transcode_to_ogg(src_path: Path, dst_path: Path, is_bgm: bool = True, mono: bool = False) -> None:
    ff = _ffmpeg_path()
    af = "loudnorm=I=-14:TP=-1.0:LRA=11" if is_bgm else "alimiter=limit=0.89:attack=2:release=40"
    cmd = [
        ff, "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(src_path),
        "-vn",
        "-ar", str(SR),
        "-ac", "1" if mono else "2",
        "-af", af,
        "-c:a", "libvorbis",
        "-q:a", "5",
        str(dst_path),
    ]
    subprocess.run(cmd, check=True)


def _write_ogg_loop_import(ogg_path: Path, loop: bool = True) -> None:
    imp_path = ogg_path.with_suffix(ogg_path.suffix + ".import")
    if not imp_path.exists():
        return
    txt = imp_path.read_text(encoding="utf-8")
    target = "loop=true" if loop else "loop=false"
    if "loop=" in txt:
        lines = [target if ln.strip().startswith("loop=") else ln for ln in txt.splitlines()]
        imp_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def _save_wav_and_convert(samples: np.ndarray, dst_ogg: Path, is_bgm: bool = True, mono: bool = False) -> None:
    arr = np.asarray(samples, dtype=np.float32)
    peak = float(np.max(np.abs(arr))) if arr.size else 1.0
    if peak > 1e-6:
        arr = arr / peak * 0.88
    pcm = np.clip(arr * 32767.0, -32768.0, 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as td:
        wav_p = Path(td) / "tmp.wav"
        wavfile.write(wav_p, SR, pcm)
        _transcode_to_ogg(wav_p, dst_ogg, is_bgm=is_bgm, mono=mono)


def _make_seamless_noise(dur_sec: float, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * dur_sec)
    raw = rng.standard_normal(n).astype(np.float32)
    # Crossfade wrap-around tail so loop boundary is 100% click-free!
    xf = int(SR * 0.6)
    ramp = np.linspace(0.0, 1.0, xf, dtype=np.float32)
    raw[:xf] = raw[:xf] * ramp + raw[-xf:] * (1.0 - ramp)
    return raw


def _build_ambient_beds(manifest_rows: list[str]) -> None:
    specs = [
        ("amb_magma_cavern", "Looping subterranean magma rumble + low lava bubbles"),
        ("amb_summit_wind",  "Looping high-altitude sky-pillar wind + faint ozone shimmer"),
        ("amb_ice_chasm",    "Looping echoing glacial cavern breeze + crystalline frost harmonics"),
        ("amb_ancient_ruin", "Looping archaic basalt monolith drone + bronze temporal overtones"),
        ("amb_abyssal_cave", "Looping subterranean ocean cavern surge + deep abyssal hum"),
    ]
    for idx, (stem, desc) in enumerate(specs):
        out_p = LEG_AUDIO_DIR / f"{stem}.ogg"
        if out_p.exists() and out_p.stat().st_size > 8000:
            manifest_rows.append(f"  [OK-CACHED]   {stem}.ogg  | {desc}")
            continue
        dur = 10.0
        t = np.linspace(0.0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
        n_l = _make_seamless_noise(dur, 1000 + idx * 17)
        n_r = _make_seamless_noise(dur, 2000 + idx * 17)

        if stem == "amb_magma_cavern":
            sos = signal.butter(3, [28, 165], btype="bandpass", fs=SR, output="sos")
            rumble_l = signal.sosfilt(sos, n_l) * (0.78 + 0.22 * np.sin(2 * np.pi * 0.2 * t))
            rumble_r = signal.sosfilt(sos, n_r) * (0.78 + 0.22 * np.cos(2 * np.pi * 0.2 * t))
            # Soft lava bubble pops
            bub_sos = signal.butter(2, [220, 520], btype="bandpass", fs=SR, output="sos")
            bub_env = np.maximum(0.0, np.sin(2 * np.pi * 0.7 * t) ** 18) * 0.45
            l = rumble_l + signal.sosfilt(bub_sos, n_l) * bub_env + 0.08 * np.sin(2 * np.pi * 55.0 * t)
            r = rumble_r + signal.sosfilt(bub_sos, n_r) * bub_env + 0.08 * np.sin(2 * np.pi * 55.2 * t)
        elif stem == "amb_summit_wind":
            sos1 = signal.butter(3, [180, 950], btype="bandpass", fs=SR, output="sos")
            sos2 = signal.butter(2, [950, 2600], btype="bandpass", fs=SR, output="sos")
            gust = 0.58 + 0.42 * np.sin(2 * np.pi * 0.2 * t + 0.4)
            l = signal.sosfilt(sos1, n_l) * gust + 0.26 * signal.sosfilt(sos2, n_l) * (0.6 + 0.4 * np.cos(2 * np.pi * 0.3 * t))
            r = signal.sosfilt(sos1, n_r) * gust + 0.26 * signal.sosfilt(sos2, n_r) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.3 * t))
        elif stem == "amb_ice_chasm":
            sos = signal.butter(3, [320, 1400], btype="bandpass", fs=SR, output="sos")
            breeze_l = signal.sosfilt(sos, n_l) * (0.55 + 0.35 * np.sin(2 * np.pi * 0.1 * t))
            breeze_r = signal.sosfilt(sos, n_r) * (0.55 + 0.35 * np.cos(2 * np.pi * 0.1 * t))
            chime = (
                0.08 * np.sin(2 * np.pi * 880.0 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.3 * t))
                + 0.06 * np.sin(2 * np.pi * 1318.5 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.2 * t + 1.5))
            )
            l = breeze_l + chime
            r = breeze_r + chime * 0.92
        elif stem == "amb_ancient_ruin":
            sos = signal.butter(2, [60, 280], btype="bandpass", fs=SR, output="sos")
            hum = (
                0.24 * np.sin(2 * np.pi * 73.42 * t)
                + 0.14 * np.sin(2 * np.pi * 110.0 * t) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.2 * t))
                + 0.08 * np.sin(2 * np.pi * 220.0 * t) * (0.5 + 0.5 * np.cos(2 * np.pi * 0.1 * t))
            )
            l = signal.sosfilt(sos, n_l) * 0.45 + hum
            r = signal.sosfilt(sos, n_r) * 0.45 + hum * 0.95
        else:  # amb_abyssal_cave
            sos = signal.butter(3, [55, 420], btype="bandpass", fs=SR, output="sos")
            surge = 0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.2 * t)) ** 2
            l = signal.sosfilt(sos, n_l) * surge + 0.14 * np.sin(2 * np.pi * 65.4 * t)
            r = signal.sosfilt(sos, n_r) * (0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.2 * t + 0.35)) ** 2) + 0.14 * np.sin(2 * np.pi * 65.6 * t)

        stereo = np.stack([l, r], axis=-1).astype(np.float32)
        _save_wav_and_convert(stereo, out_p, is_bgm=True, mono=False)
        manifest_rows.append(f"  [SYNTH-HOTSWAP] {stem}.ogg  | {desc} (drop replacement at assets/audio/legendaries/{stem}.ogg)")
        print(f"[AMB] Built {out_p.name}")


def _build_shrine_sfx(manifest_rows: list[str]) -> None:
    # 1. sfx_shrine_awaken.ogg — deep basalt seismic tremor + rising harmonic resonance
    p_awaken = LEG_AUDIO_DIR / "sfx_shrine_awaken.ogg"
    if not p_awaken.exists():
        dur = 1.65
        t = np.linspace(0.0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
        rng = np.random.default_rng(7711)
        sos = signal.butter(3, [35, 220], btype="bandpass", fs=SR, output="sos")
        rumble = signal.sosfilt(sos, rng.standard_normal(t.size).astype(np.float32))
        env = np.minimum(1.0, t / 0.18) * np.exp(-np.maximum(0.0, t - 0.55) * 1.9)
        sweep_f = 146.8 * (1.0 + 0.95 * (t / dur) ** 1.4)
        phase = 2.0 * np.pi * np.cumsum(sweep_f) / SR
        chime = (0.35 * np.sin(phase) + 0.22 * np.sin(phase * 1.5) + 0.15 * np.sin(phase * 2.0)) * env
        sig = (rumble * 1.6 + chime) * env
        _save_wav_and_convert(sig, p_awaken, is_bgm=False, mono=True)
        print(f"[SFX] Built {p_awaken.name}")
    manifest_rows.append("  [SYNTH-HOTSWAP] sfx_shrine_awaken.ogg  | Shrine awakening seismic tremor + harmonic swell")

    # 2. sfx_relic_pedestal.ogg — crisp aged-bronze relic lock-in + golden amber triad chime
    p_relic = LEG_AUDIO_DIR / "sfx_relic_pedestal.ogg"
    if not p_relic.exists():
        dur = 1.10
        t = np.linspace(0.0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
        click = np.exp(-t * 38.0) * np.sin(2.0 * np.pi * 620.0 * t) * 0.55
        notes = [(0.08, 440.0), (0.19, 554.37), (0.30, 659.25), (0.42, 880.0)]
        bell = np.zeros_like(t)
        for st, freq in notes:
            dt = np.maximum(0.0, t - st)
            m = (t >= st).astype(np.float32)
            bell += m * np.exp(-dt * 4.2) * (0.40 * np.sin(2 * np.pi * freq * dt) + 0.18 * np.sin(2 * np.pi * freq * 2.0 * dt))
        _save_wav_and_convert(click + bell, p_relic, is_bgm=False, mono=True)
        print(f"[SFX] Built {p_relic.name}")
    manifest_rows.append("  [SYNTH-HOTSWAP] sfx_relic_pedestal.ogg | Key Relic pedestal socket chime")


def _download_official_cries(manifest_rows: list[str]) -> None:
    CRIES_DIR.mkdir(parents=True, exist_ok=True)
    profiles = json.loads(CRY_PROFILES_PATH.read_text(encoding="utf-8")) if CRY_PROFILES_PATH.exists() else {"species": []}
    existing_ids = {str(s.get("id", "")).lower() for s in profiles.get("species", [])}
    added_profiles = 0

    for sp_id, dex_id in OFFICIAL_LEGENDARY_CRIES.items():
        out_p = CRIES_DIR / f"{sp_id}.ogg"
        if not out_p.exists() or out_p.stat().st_size < 1200:
            ok = False
            for folder in ("latest", "legacy"):
                url = f"{POKEAPI_CRY_BASE}{folder}/{dex_id}.ogg"
                try:
                    raw = _download_bytes(url, timeout=15)
                    with tempfile.TemporaryDirectory() as td:
                        tmp_in = Path(td) / f"{sp_id}.ogg"
                        tmp_in.write_bytes(raw)
                        _transcode_to_ogg(tmp_in, out_p, is_bgm=False, mono=True)
                    ok = True
                    print(f"[CRY] Downloaded official {sp_id} (#{dex_id}) -> {out_p.name}")
                    break
                except Exception as exc:
                    print(f"[WARN] Cry fetch {url} failed: {exc}")
            manifest_rows.append(f"  [{'OFFICIAL-CRY' if ok else 'MISSING-CRY '}] cries/{sp_id}.ogg (#{dex_id})")
        else:
            manifest_rows.append(f"  [OFFICIAL-CRY] cries/{sp_id}.ogg (#{dex_id}, cached)")

        if sp_id not in existing_ids:
            profiles.setdefault("species", []).append({
                "id": sp_id,
                "mode": "official",
                "pokedex_id": dex_id,
                "use_legacy": False,
            })
            existing_ids.add(sp_id)
            added_profiles += 1

    if added_profiles > 0:
        CRY_PROFILES_PATH.write_text(json.dumps(profiles, indent=2) + "\n", encoding="utf-8")
        print(f"[CRY] Added {added_profiles} official Legendary entries to data/cry_profiles.json")


def _download_official_bgms(manifest_rows: list[str]) -> None:
    LEG_AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    for spec in LEGENDARY_BGM_SPECS:
        stem = spec["stem"]
        remote_name = spec["remote"]
        role = spec["role"]
        out_p = LEG_AUDIO_DIR / f"{stem}.ogg"
        if out_p.exists() and out_p.stat().st_size > 20000:
            manifest_rows.append(f"  [OFFICIAL-BGM] {stem}.ogg  | {role} (src: {remote_name}, cached)")
            continue
        url = IF18_BGM_BASE + urllib.parse.quote(remote_name)
        try:
            raw = _download_bytes(url, timeout=25)
            ext = Path(remote_name).suffix or ".mp3"
            with tempfile.TemporaryDirectory() as td:
                tmp_in = Path(td) / f"in{ext}"
                tmp_in.write_bytes(raw)
                _transcode_to_ogg(tmp_in, out_p, is_bgm=True, mono=False)
            manifest_rows.append(f"  [OFFICIAL-BGM] {stem}.ogg  | {role} (src: {remote_name})")
            print(f"[BGM] Imported {stem}.ogg <- {remote_name} ({out_p.stat().st_size:,} B)")
        except Exception as exc:
            print(f"[WARN] Could not download {url}: {exc} -> writing synth fallback")
            dur = 12.0
            t = np.linspace(0.0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
            base_f = 146.83 if "primal" in stem or "volcanic" in stem else (164.81 if "sky" in stem else 130.81)
            mel = 0.25 * np.sin(2 * np.pi * base_f * t) + 0.16 * np.sin(2 * np.pi * base_f * 1.5 * t)
            stereo = np.stack([mel, mel], axis=-1)
            _save_wav_and_convert(stereo, out_p, is_bgm=True, mono=False)
            manifest_rows.append(f"  [SYNTH-HOTSWAP] {stem}.ogg | {role} (download failed: {exc})")


def _hash2(x: int, y: int, seed: int = 0) -> int:
    return abs(((x + seed * 31) * 374761393) ^ ((y + seed * 17) * 668265263))


def _generate_shrine_pixel_textures() -> list[str]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    generated: list[str] = []

    def save_img(img: Image.Image, name: str) -> None:
        p = TILES_DIR / name
        img.save(p)
        generated.append(f"res://assets/tiles/legendary_shrines/{name}")

    # 1. floor_obsidian_magma.png (64x64 seamless volcanic basalt flagstones + glowing magma/amber fissures)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            bx, by = x % 32, y % 32
            stagger = 16 if (y // 32) % 2 == 1 else 0
            sx = (x + stagger) % 32
            seam = (sx <= 1 or sx >= 31 or by <= 1 or by >= 31)
            fissure_val = math.sin(x * 0.20 + math.cos(y * 0.18) * 1.6) + math.cos(y * 0.22 - x * 0.08)
            h = _hash2(x, y, 1) % 19
            if abs(fissure_val) < 0.16 and (sx < 4 or sx > 28 or by < 4 or by > 28):
                px[x, y] = (255, 188, 58, 255) if abs(fissure_val) < 0.06 else (232, 92, 26, 255)
            elif seam:
                px[x, y] = (20, 14, 16, 255)
            else:
                bevel_hi = (by == 2 or sx == 2)
                bevel_lo = (by == 30 or sx == 30)
                if bevel_hi:
                    px[x, y] = (68, 56, 58, 255)
                elif bevel_lo:
                    px[x, y] = (28, 22, 26, 255)
                elif h == 0:
                    px[x, y] = (54, 42, 46, 255)
                elif h == 1:
                    px[x, y] = (34, 28, 34, 255)
                else:
                    px[x, y] = (44, 36, 42, 255)
    save_img(im, "floor_obsidian_magma.png")

    # 2. floor_sky_pillar.png (64x64 weathered sky-pillar slate + emerald/gold ozone rune trim)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            bx, by = x % 32, y % 32
            seam = (bx == 0 or by == 0 or bx == 31 or by == 31)
            rune_band = (bx == 4 or by == 4 or bx == 27 or by == 27) and ((bx + by) % 4 != 0)
            h = _hash2(x, y, 2) % 23
            if seam:
                px[x, y] = (32, 42, 48, 255)
            elif rune_band and (bx in (4, 27) and 8 <= by <= 23 or by in (4, 27) and 8 <= bx <= 23):
                px[x, y] = (102, 224, 166, 255) if (x + y) % 3 == 0 else (218, 166, 72, 255)
            elif by == 1 or bx == 1:
                px[x, y] = (118, 134, 136, 255)
            elif by == 30 or bx == 30:
                px[x, y] = (58, 70, 76, 255)
            elif h == 0:
                px[x, y] = (102, 118, 120, 255)
            elif h == 1:
                px[x, y] = (72, 86, 92, 255)
            else:
                px[x, y] = (86, 102, 106, 255)
    save_img(im, "floor_sky_pillar.png")

    # 3. floor_permafrost_chasm.png (64x64 glacial crystal floor + pale-cyan cracks + basalt-amber joints)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            bx, by = x % 32, y % 32
            crack = abs(math.sin((x + y * 0.7) * 0.24) + math.cos((x * 0.6 - y) * 0.19)) < 0.12
            seam = (bx == 0 or by == 0)
            h = _hash2(x, y, 3) % 17
            if seam:
                px[x, y] = (48, 76, 104, 255)
            elif crack:
                px[x, y] = (206, 246, 255, 255)
            elif by == 1 or bx == 1:
                px[x, y] = (158, 218, 242, 255)
            elif h == 0:
                px[x, y] = (142, 206, 232, 255)
            elif h == 1:
                px[x, y] = (82, 132, 166, 255)
            else:
                px[x, y] = (108, 166, 198, 255)
    save_img(im, "floor_permafrost_chasm.png")

    # 4. floor_ancient_ruin.png (64x64 Spear Pillar inspired sandstone-basalt + inlaid golden-amber bands)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            bx, by = x % 32, y % 32
            seam = (bx == 0 or by == 0 or bx == 31 or by == 31)
            inlay = (bx == 15 or bx == 16 or by == 15 or by == 16) and not seam
            h = _hash2(x, y, 4) % 21
            if seam:
                px[x, y] = (34, 28, 24, 255)
            elif inlay and ((bx in (15, 16) and by in (15, 16)) or ((bx + by) % 4 == 0)):
                px[x, y] = (224, 162, 62, 255) if (bx + by) % 2 == 0 else (150, 102, 46, 255)
            elif by == 1 or bx == 1:
                px[x, y] = (128, 118, 104, 255)
            elif by == 30 or bx == 30:
                px[x, y] = (64, 56, 48, 255)
            elif h == 0:
                px[x, y] = (112, 102, 88, 255)
            elif h == 1:
                px[x, y] = (80, 72, 64, 255)
            else:
                px[x, y] = (96, 88, 76, 255)
    save_img(im, "floor_ancient_ruin.png")

    # 5. floor_abyssal_cave.png (64x64 wet sea-basalt + glowing teal tidal veins)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            bx, by = x % 32, y % 32
            seam = (bx <= 1 or by <= 1)
            vein = abs(math.sin(x * 0.19 - y * 0.14)) < 0.08
            h = _hash2(x, y, 5) % 19
            if seam and vein:
                px[x, y] = (52, 224, 232, 255)
            elif seam:
                px[x, y] = (14, 28, 42, 255)
            elif by == 2 or bx == 2:
                px[x, y] = (56, 94, 118, 255)
            elif h == 0:
                px[x, y] = (46, 78, 102, 255)
            else:
                px[x, y] = (32, 56, 78, 255)
    save_img(im, "floor_abyssal_cave.png")

    # 6. pillar_carved_basalt.png (64x64 fluted basalt column + aged-bronze bands + glowing amber seam)
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for y in range(64):
        for x in range(64):
            flute = (x % 8)
            is_band = (y in (4, 5, 6, 7, 56, 57, 58, 59))
            is_amber_vein = (y in (30, 31, 32) and (x % 8) in (2, 3, 4, 5))
            h = _hash2(x, y, 6) % 23
            if is_amber_vein:
                px[x, y] = (248, 176, 56, 255) if y == 31 else (178, 108, 32, 255)
            elif is_band:
                if y in (4, 56):
                    px[x, y] = (196, 146, 82, 255)
                elif y in (7, 59):
                    px[x, y] = (88, 58, 30, 255)
                else:
                    px[x, y] = (142, 98, 56, 255)
            elif flute == 0:
                px[x, y] = (26, 28, 34, 255)
            elif flute in (1, 2):
                px[x, y] = (72, 74, 84, 255) if h != 0 else (84, 86, 96, 255)
            elif flute == 7:
                px[x, y] = (38, 40, 48, 255)
            else:
                px[x, y] = (54, 56, 66, 255) if h != 1 else (44, 46, 54, 255)
    save_img(im, "pillar_carved_basalt.png")

    # 7. altar_rune_medallion.png (128x128 sacred basalt, aged-bronze & glowing amber ammonite dais!)
    sz = 128
    im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    px = im.load()
    half = sz * 0.5
    for y in range(sz):
        for x in range(sz):
            nx = (x - half + 0.5) / (half - 2.0)
            ny = (y - half + 0.5) / (half - 2.0)
            r = math.hypot(nx, ny)
            if r > 1.0:
                continue
            ang = math.atan2(ny, nx)
            if ang < 0.0:
                ang += math.tau
            if r > 0.94:
                px[x, y] = (18, 16, 22, 255)
            elif r > 0.84:
                # 16 bronze-trimmed runic bevel blocks
                seg = int(ang / (math.tau / 16.0))
                rem = ang % (math.tau / 16.0)
                if rem < 0.04:
                    px[x, y] = (22, 18, 24, 255)
                else:
                    px[x, y] = (162, 114, 64, 255) if seg % 2 == 0 else (126, 86, 48, 255)
            elif r > 0.78:
                px[x, y] = (248, 174, 58, 255) if int(ang * 8.0) % 2 == 0 else (92, 62, 34, 255)
            elif r > 0.74:
                px[x, y] = (18, 18, 24, 255)
            else:
                # Dark basalt interior inlaid with glowing golden-amber spiral ammonite seal
                col = (30, 32, 40, 255) if ((x // 4 + y // 4) % 2 == 0) else (26, 28, 36, 255)
                best_d = 99.0
                for turn in range(3):
                    th = ang + turn * math.tau
                    if th <= 2.6 * math.tau:
                        t = th / math.tau
                        sr = 0.06 + 0.21 * t
                        tw = 0.038 + 0.024 * t
                        d = abs(r - sr) / tw
                        if d < best_d:
                            best_d = d
                if best_d < 0.92:
                    if best_d > 0.72:
                        col = (140, 88, 30, 255)
                    elif best_d < 0.35:
                        col = (255, 224, 118, 255)
                    else:
                        col = (244, 162, 54, 255)
                elif abs(r - 0.50) < 0.025 and (int(ang * 12.0) % 2 == 0):
                    col = (146, 102, 56, 255)
                px[x, y] = col
    save_img(im, "altar_rune_medallion.png")

    print(f"[TILES] Generated {len(generated)} TEXTURE_FILTER_NEAREST shrine textures in {TILES_DIR}")
    return generated


def main() -> None:
    LEG_AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    manifest: list[str] = [
        "AMBER EPOCH — LEGENDARY SHRINES AUDIO & CRY MANIFEST",
        "Drop any replacement .ogg with the exact filename below for 1-to-1 hot-swapping.",
        "================================================================================",
        "",
        "[1] OFFICIAL POKEMON LEGENDARY / MYTHICAL CRIES (assets/audio/cries/)",
    ]
    _download_official_cries(manifest)
    manifest.append("")
    manifest.append("[2] SHRINE PRE-ENCOUNTER & LEGENDARY BATTLE BGM (assets/audio/legendaries/)")
    _download_official_bgms(manifest)
    manifest.append("")
    manifest.append("[3] LOCATION AMBIENCE BEDS & AWAKENING SFX (assets/audio/legendaries/)")
    _build_ambient_beds(manifest)
    _build_shrine_sfx(manifest)

    # Ensure loop=true on any already-generated .import files for looping BGM/ambience
    for ogg in LEG_AUDIO_DIR.glob("*.ogg"):
        is_sfx = ogg.name.startswith("sfx_")
        _write_ogg_loop_import(ogg, loop=not is_sfx)

    readme = LEG_AUDIO_DIR / "README_LEGENDARY_AUDIO.txt"
    readme.write_text("\n".join(manifest) + "\n", encoding="utf-8")
    print(f"[MANIFEST] Wrote {readme}")

    _generate_shrine_pixel_textures()


if __name__ == "__main__":
    main()
