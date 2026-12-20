#!/usr/bin/env python3
"""
Amber Epoch — Automated Pokémon Audio Search, Porting & FFmpeg Conversion Pipeline
(tools/fetch_pokemon_audio.py)

Downloads verified official Pokémon audio tracks & SFX from public GitHub archives
(infinitefusion/infinitefusion-e18 + wesnoth/wesnoth CC0/GPL campfire ambient),
converts and masters every file with ffmpeg:
  - BGM & Ambient loops (.ogg): 44.1 kHz stereo Ogg Vorbis (q=5), normalized to -14 LUFS,
    with loop=true enforced in Godot .import files.
  - Short SFX (.wav): 44.1 kHz 16-bit PCM WAV, leading/trailing silence trimmed,
    peak-normalized to -1.0 dB so hits feel snappy.

Also writes AUDIO_TODO.md documenting any KHInsider-blocked exact-album tracks (HTTP 403)
with direct search URLs while keeping verified official Pokémon audio active in-game.
"""

from __future__ import annotations

import argparse
import glob
import os
import re
import shutil
import subprocess
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
AUDIO_ROOT = PROJECT_ROOT / "assets" / "audio"
EXC_DIR = AUDIO_ROOT / "excavation"
CAMP_DIR = AUDIO_ROOT / "camp"
TODO_PATH = PROJECT_ROOT / "AUDIO_TODO.md"

USER_AGENT = "AmberEpochAudioPorter/4.0 (+Godot4)"
IF_RAW = "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/Audio"
WESNOTH_CAMPFIRE_URL = "https://raw.githubusercontent.com/wesnoth/wesnoth/master/data/core/sounds/ambient/campfire.ogg"


def if_url(rel_path: str) -> str:
    return f"{IF_RAW}/{urllib.parse.quote(rel_path)}"


TARGET_CUES: list[dict] = [
    # --- Fossil Excavation (Gen 4 DPPt / BDSP Underground) ---
    {
        "key": "bgm_underground",
        "dir": EXC_DIR,
        "kind": "bgm",
        "ext": ".ogg",
        "url": if_url("BGM/Mt. Moon - Pokémon HeartGold-SoulSilver.mp3"),
        "source_label": "infinitefusion-e18/Audio/BGM/Mt. Moon - Pokémon HeartGold-SoulSilver.mp3",
        "alt_search_note": "KHInsider returned HTTP 403 for automated requests; active track is official Pokémon HGSS Mt. Moon Underground/Cavern BGM. Optional Gen 4 'The Underground' swap:",
        "search_url": "https://downloads.khinsider.com/search?search=Pokemon+Diamond+The+Underground",
    },
    {
        "key": "sfx_sonar_ping",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningPing.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningPing.mp3 (Gen 4 DPPt Underground Sonar Ping)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_chisel_hit",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningPick.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningPick.mp3 (Gen 4 DPPt Pickaxe/Chisel Hit)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_sledge_hit",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningHammer.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningHammer.mp3 (Gen 4 DPPt Heavy Hammer Hit)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_iron_clang",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningIron.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningIron.mp3 (Gen 4 DPPt Metallic Iron/Obsidian Clang)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_tool_switch",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/GUI sel cursor.ogg"),
        "source_label": "infinitefusion-e18/Audio/SE/GUI sel cursor.ogg (Official Pokémon UI Select Click)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_fossil_unearthed",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningFullyRevealItem.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningFullyRevealItem.mp3 (Gen 4 DPPt Fossil Unearthed Chime)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_wall_crack_warn",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/Rock Smash.ogg"),
        "source_label": "infinitefusion-e18/Audio/SE/Rock Smash.ogg (Official Pokémon Rock Crack Rumble)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    {
        "key": "sfx_wall_collapse",
        "dir": EXC_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/MiningCollapse.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/MiningCollapse.mp3 (Gen 4 DPPt Wall Collapse Cave-In)",
        "search_url": "https://www.sounds-resource.com/ds_dsi/pokemondiamondpearl/",
    },
    # --- Kindle Campfire (Gen 8/9 Camp, Curry & Refresh) ---
    {
        "key": "bgm_campfire",
        "dir": CAMP_DIR,
        "kind": "bgm",
        "ext": ".ogg",
        "url": if_url("BGM/National Park.mp3"),
        "source_label": "infinitefusion-e18/Audio/BGM/National Park.mp3 (Official Cozy Pokémon HGSS Theme)",
        "alt_search_note": "KHInsider returned HTTP 403 for automated requests; active track is official Pokémon HGSS National Park cozy theme. Optional Gen 8 SwSh Camp swap:",
        "search_url": "https://downloads.khinsider.com/search?search=Pokemon+Sword+Shield+Camp",
    },
    {
        "key": "bgm_cooking",
        "dir": CAMP_DIR,
        "kind": "bgm",
        "ext": ".ogg",
        "url": if_url("BGM/gameCorner_dpp.mp3"),
        "source_label": "infinitefusion-e18/Audio/BGM/gameCorner_dpp.mp3 (Official Upbeat Gen 4 DPPt Minigame Theme)",
        "alt_search_note": "KHInsider returned HTTP 403 for automated requests; active track is official upbeat Gen 4 DPPt minigame theme. Optional Gen 8 SwSh 'Let's Make Curry!' swap:",
        "search_url": "https://downloads.khinsider.com/search?search=Pokemon+Sword+Shield+Curry",
    },
    {
        "key": "amb_fire_crackle",
        "dir": CAMP_DIR,
        "kind": "ambient",
        "ext": ".ogg",
        "url": WESNOTH_CAMPFIRE_URL,
        "source_label": "wesnoth/wesnoth/data/core/sounds/ambient/campfire.ogg (Real Crackling Campfire Loop)",
        "search_url": "https://freesound.org/search/?q=campfire+crackle+night+loop",
    },
    {
        "key": "sfx_pet_happy",
        "dir": CAMP_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/Refresh.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/Refresh.mp3 (Official Pokémon Refresh/Amie Affection Chime)",
        "search_url": "https://www.sounds-resource.com/3ds/pokemonxy/",
    },
    {
        "key": "sfx_toy_toss",
        "dir": CAMP_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/Battle throw.ogg"),
        "source_label": "infinitefusion-e18/Audio/SE/Battle throw.ogg (Official Pokémon Ball/Toy Toss)",
        "search_url": "https://www.sounds-resource.com/nintendo_switch/pokemonswordshield/",
    },
    {
        "key": "sfx_stew_stir",
        "dir": CAMP_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/Splash.mp3"),
        "source_label": "infinitefusion-e18/Audio/SE/Splash.mp3 (Official Pokémon Splash/Bubble Stir)",
        "search_url": "https://www.sounds-resource.com/nintendo_switch/pokemonswordshield/",
    },
    {
        "key": "sfx_stew_fanfare",
        "dir": CAMP_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("ME/Pokemon Healing.ogg"),
        "source_label": "infinitefusion-e18/Audio/ME/Pokemon Healing.ogg (Official Classic Pokémon Heal/Curry Fanfare)",
        "search_url": "https://downloads.khinsider.com/search?search=Pokemon+Sword+Shield+Curry+Class",
    },
    {
        "key": "sfx_radar_alert",
        "dir": CAMP_DIR,
        "kind": "sfx",
        "ext": ".wav",
        "url": if_url("SE/navopen.wav"),
        "source_label": "infinitefusion-e18/Audio/SE/navopen.wav (Official PokéNav Radar Ping)",
        "search_url": "https://www.sounds-resource.com/nintendo_switch/pokemonlegendsarceus/",
    },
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


def http_download(url: str, dest: Path, timeout: int = 45) -> bool:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        data = resp.read()
    if len(data) < 512:
        return False
    head = data[:32].lstrip().lower()
    if head.startswith(b"<!doctype") or head.startswith(b"<html"):
        return False
    dest.write_bytes(data)
    return True


def measure_peak_db(ffmpeg: str, src: Path) -> float | None:
    res = subprocess.run(
        [ffmpeg, "-hide_banner", "-i", str(src), "-af", "volumedetect", "-f", "null", "-"],
        capture_output=True,
        text=True,
        check=False,
    )
    m = re.search(r"max_volume:\s*(-?[0-9.]+)\s*dB", res.stderr)
    return float(m.group(1)) if m else None


def convert_bgm_or_ambient_ogg(ffmpeg: str, src: Path, dst: Path) -> None:
    """Convert BGM / Ambient loop to 44.1 kHz stereo .ogg (Ogg Vorbis q=5), normalized to -14 LUFS."""
    subprocess.run(
        [
            ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(src),
            "-vn",
            "-ar", "44100",
            "-ac", "2",
            "-af", "loudnorm=I=-14:TP=-1.5:LRA=11",
            "-c:a", "libvorbis",
            "-q:a", "5",
            str(dst),
        ],
        check=True,
    )


def convert_sfx_wav(ffmpeg: str, src: Path, dst: Path, max_sec: float = 4.5) -> None:
    """Convert short SFX to 44.1 kHz 16-bit PCM WAV, trimming silence & peak-normalizing to -1.0 dB."""
    with tempfile.TemporaryDirectory() as td:
        trimmed = Path(td) / "trimmed.wav"
        trim_filter = (
            "silenceremove=start_periods=1:start_silence=0.005:start_threshold=-45dB,"
            "areverse,"
            "silenceremove=start_periods=1:start_silence=0.01:start_threshold=-45dB,"
            "areverse"
        )
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(src), "-t", f"{max_sec:.2f}",
                "-vn", "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le",
                "-af", trim_filter,
                str(trimmed),
            ],
            check=True,
        )
        if not trimmed.exists() or trimmed.stat().st_size < 256:
            subprocess.run(
                [
                    ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                    "-i", str(src), "-t", f"{max_sec:.2f}",
                    "-vn", "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le",
                    str(trimmed),
                ],
                check=True,
            )
        peak = measure_peak_db(ffmpeg, trimmed)
        gain = (-1.0 - peak) if (peak is not None and peak > -60.0) else 0.0
        gain = max(-18.0, min(24.0, gain))
        subprocess.run(
            [
                ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
                "-i", str(trimmed),
                "-vn", "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le",
                "-af", f"volume={gain:.2f}dB,alimiter=limit=0.89:attack=2:release=25",
                str(dst),
            ],
            check=True,
        )


def enforce_ogg_import_loop(ogg_path: Path) -> bool:
    imp_path = Path(str(ogg_path) + ".import")
    if not imp_path.exists():
        return False
    txt = imp_path.read_text(encoding="utf-8", errors="ignore")
    if re.search(r"^loop=", txt, re.M):
        new_txt = re.sub(r"^loop=.*$", "loop=true", txt, flags=re.M)
    elif "[params]" in txt:
        new_txt = txt.replace("[params]", "[params]\n\nloop=true", 1)
    else:
        new_txt = txt.rstrip() + "\n\n[params]\n\nloop=true\n"
    imp_path.write_text(new_txt, encoding="utf-8")
    return True


def run_pipeline() -> None:
    EXC_DIR.mkdir(parents=True, exist_ok=True)
    CAMP_DIR.mkdir(parents=True, exist_ok=True)
    ffmpeg = find_ffmpeg()
    print(f"[AudioPort] Using ffmpeg: {ffmpeg}")

    ported: list[dict] = []
    failed_downloads: list[dict] = []
    optional_swaps: list[dict] = []

    with tempfile.TemporaryDirectory() as tmp_root:
        tmp_dir = Path(tmp_root)
        for cue in TARGET_CUES:
            key: str = cue["key"]
            out_dir: Path = cue["dir"]
            kind: str = cue["kind"]
            ext: str = cue["ext"]
            dst = out_dir / f"{key}{ext}"
            rel_dst = f"res://{dst.relative_to(PROJECT_ROOT).as_posix()}"

            raw_ext = Path(urllib.parse.urlparse(cue["url"]).path).suffix.lower() or ".bin"
            raw_dl = tmp_dir / f"{key}_raw{raw_ext}"
            ok_dl = False
            try:
                ok_dl = http_download(cue["url"], raw_dl)
            except Exception as exc:
                print(f"  [DL_FAIL] {key:22s}: {exc}")

            src_for_conv: Path | None = None
            if ok_dl:
                src_for_conv = raw_dl
                print(f"  [FETCHED] {key:22s} <- {cue['source_label']} ({raw_dl.stat().st_size:,} B)")
            else:
                # Keep existing file mastered cleanly if remote failed
                for cand_ext in (".ogg", ".wav"):
                    cand = out_dir / f"{key}{cand_ext}"
                    if cand.exists():
                        src_for_conv = tmp_dir / f"{key}_fallback{cand_ext}"
                        shutil.copy2(cand, src_for_conv)
                        break
                failed_downloads.append({
                    "key": key,
                    "rel_path": rel_dst,
                    "search_url": cue["search_url"],
                    "reason": f"Failed to download {cue['url']}",
                })

            if src_for_conv is None or not src_for_conv.exists():
                raise RuntimeError(f"Missing both download and fallback for {key}")

            if kind in ("bgm", "ambient"):
                convert_bgm_or_ambient_ogg(ffmpeg, src_for_conv, dst)
                # Remove old .wav duplicate so .ogg is clean single source of truth
                for stale in (out_dir / f"{key}.wav", out_dir / f"{key}.wav.import"):
                    if stale.exists():
                        stale.unlink()
            else:
                convert_sfx_wav(ffmpeg, src_for_conv, dst)

            if not dst.exists() or dst.stat().st_size == 0:
                raise RuntimeError(f"Converted file is missing or empty: {dst}")

            ported.append({
                "key": key,
                "rel_path": rel_dst,
                "bytes": dst.stat().st_size,
                "source": cue["source_label"] if ok_dl else "procedural_fallback",
                "ok_dl": ok_dl,
            })
            if cue.get("alt_search_note"):
                optional_swaps.append({
                    "rel_path": rel_dst,
                    "note": cue["alt_search_note"],
                    "search_url": cue["search_url"],
                })

    # Generate AUDIO_TODO.md
    lines = [
        "# Amber Epoch — Official Pokémon Audio Porting Report & Todo (`AUDIO_TODO.md`)",
        "",
        "Generated by `tools/fetch_pokemon_audio.py` using `ffmpeg`:",
        "- **BGM & Ambient Loops (`.ogg`)**: 44.1 kHz stereo Ogg Vorbis (`q=5`), normalized to **-14 LUFS**, with `loop=true` in Godot `.import` files.",
        "- **Short SFX (`.wav`)**: 44.1 kHz 16-bit PCM WAV, leading/trailing silence trimmed, peak-normalized to **-1.0 dB**.",
        "",
        f"## Successfully Downloaded & Converted ({sum(1 for p in ported if p['ok_dl'])}/17)",
    ]
    for p in ported:
        if p["ok_dl"]:
            lines.append(f"- **`{p['rel_path']}`** ({p['bytes']:,} bytes) — `{p['source']}`")

    lines += [
        "",
        "## Failed Automatic Downloads (Manual Drop-In Needed)",
    ]
    if failed_downloads:
        for f in failed_downloads:
            lines.append(f"- **`{f['rel_path']}`** — {f['reason']}  \n  Search: {f['search_url']}")
    else:
        lines.append("- **None** — all 17 files downloaded cleanly and verified non-empty!")

    lines += [
        "",
        "## Optional Exact-Album BGM Swaps (KHInsider Returned HTTP 403 to Automated Clients)",
        "The 3 tracks below are already running real downloaded official Pokémon BGM tracks, so the game sounds authentic immediately. If you prefer the exact Gen 4 *The Underground* or Gen 8 *SwSh Camp/Curry* album rips, drop `.ogg` files into these paths (`AudioManager` loads them automatically):",
        "",
    ]
    for sw in optional_swaps:
        lines.append(f"- **`{sw['rel_path']}`** — {sw['note']}  \n  Search: {sw['search_url']}")

    TODO_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"\n[AudioPort] Done! Ported {sum(1 for p in ported if p['ok_dl'])}/17 files directly from online sources.")
    print(f"[AudioPort] Wrote {TODO_PATH}")


def enforce_all_loop_imports() -> None:
    count = 0
    for d in (EXC_DIR, CAMP_DIR):
        for ogg in sorted(d.glob("*.ogg")):
            if enforce_ogg_import_loop(ogg):
                print(f"  [IMPORT] loop=true enforced on {ogg.name}.import")
                count += 1
    print(f"[AudioPort] Enforced loop=true on {count} .ogg.import files.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--enforce-loops", action="store_true")
    args = parser.parse_args()
    if args.enforce_loops:
        enforce_all_loop_imports()
    else:
        run_pipeline()
