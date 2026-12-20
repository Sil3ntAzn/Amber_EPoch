#!/usr/bin/env python3
"""
Amber Epoch — Official B2W2 / Gen 5 Opening & Title Audio Pipeline
(tools/port_title_audio.py)

Populates & normalizes res://assets/audio/title/:
  - opening_intro.ogg  (Cold-open camera pan & Legendary reveal flash BGM)
  - title_theme.ogg    (Looping Title Screen BGM)
  - title_confirm.ogg  (Gen 5 Press-Start confirm chime paired with mascot cry)
  - menu_move.ogg      (Gen 5 Continue/New Game cursor move click)
  - menu_confirm.ogg   (Gen 5 Continue/New Game confirm click)
Also writes assets/audio/title/README_TITLE_AUDIO.txt logging provenance for 1-to-1 hot-swapping.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
TITLE_DIR = PROJECT_ROOT / "assets" / "audio" / "title"
BGM_DIR = PROJECT_ROOT / "assets" / "audio" / "bgm"
SR = 44100
USER_AGENT = "AmberEpochTitleAudioPipeline/1.0"
IF18_BASE = "https://raw.githubusercontent.com/infinitefusion/infinitefusion-e18/releases/"


def _ffmpeg() -> str:
    ff = shutil.which("ffmpeg")
    if not ff:
        raise RuntimeError("ffmpeg not found on PATH")
    return ff


def _download(rel_path: str) -> bytes:
    url = IF18_BASE + "/".join(urllib.parse.quote(part) for part in rel_path.split("/"))
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=25) as resp:
        return resp.read()


def _transcode_ogg(src: Path, dst: Path, is_bgm: bool, mono: bool = False) -> None:
    af = "loudnorm=I=-14:TP=-1.0:LRA=11" if is_bgm else "alimiter=limit=0.89:attack=2:release=40"
    cmd = [
        _ffmpeg(), "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(src), "-vn", "-ar", str(SR),
        "-ac", "1" if mono else "2",
        "-af", af,
        "-c:a", "libvorbis", "-q:a", "5",
        str(dst),
    ]
    subprocess.run(cmd, check=True)


def main() -> None:
    TITLE_DIR.mkdir(parents=True, exist_ok=True)
    manifest: list[str] = [
        "AMBER EPOCH — OPENING & TITLE SCREEN AUDIO MANIFEST",
        "Drop any replacement .ogg with the exact filename below for 1-to-1 hot-swapping.",
        "================================================================================",
        "",
    ]

    # 1. opening_intro.ogg (official intro_part1.ogg -> fallback intro.ogg -> existing bgm_opening_cinematic.ogg)
    out_open = TITLE_DIR / "opening_intro.ogg"
    imported_open = False
    for cand in ("Audio/BGM/intro_part1.ogg", "Audio/BGM/intro.ogg"):
        try:
            raw = _download(cand)
            if len(raw) > 40000:
                with tempfile.TemporaryDirectory() as td:
                    tmp = Path(td) / "open_in.ogg"
                    tmp.write_bytes(raw)
                    _transcode_ogg(tmp, out_open, is_bgm=True, mono=False)
                manifest.append(f"  [OFFICIAL-BGM] opening_intro.ogg  | {out_open.stat().st_size:,} B | src: infinitefusion-e18/{cand}")
                print(f"[TITLE] Imported opening_intro.ogg <- {cand} ({out_open.stat().st_size:,} B)")
                imported_open = True
                break
        except Exception as exc:
            print(f"[WARN] Could not fetch {cand}: {exc}")
    if not imported_open and (BGM_DIR / "bgm_opening_cinematic.ogg").exists():
        _transcode_ogg(BGM_DIR / "bgm_opening_cinematic.ogg", out_open, is_bgm=True, mono=False)
        manifest.append(f"  [EXISTING-BGM] opening_intro.ogg  | {out_open.stat().st_size:,} B | src: assets/audio/bgm/bgm_opening_cinematic.ogg")

    # 2. title_theme.ogg (preserve existing 1.86 MB official title_theme.ogg, normalized into assets/audio/title/)
    out_title = TITLE_DIR / "title_theme.ogg"
    src_title = BGM_DIR / "title_theme.ogg"
    if src_title.exists() and src_title.stat().st_size > 100000:
        _transcode_ogg(src_title, out_title, is_bgm=True, mono=False)
        manifest.append(f"  [OFFICIAL-BGM] title_theme.ogg    | {out_title.stat().st_size:,} B | src: assets/audio/bgm/title_theme.ogg (loop=true)")
        print(f"[TITLE] Normalized title_theme.ogg ({out_title.stat().st_size:,} B)")
    else:
        raw = _download("Audio/BGM/Pokemon Red-Blue Opening.mp3")
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / "title_in.mp3"
            tmp.write_bytes(raw)
            _transcode_ogg(tmp, out_title, is_bgm=True, mono=False)
        manifest.append(f"  [OFFICIAL-BGM] title_theme.ogg    | {out_title.stat().st_size:,} B | src: infinitefusion-e18/Audio/BGM/Pokemon Red-Blue Opening.mp3")

    # 3. Official Gen 5 Press-Start Confirm & Menu UI Clicks
    sfx_specs = [
        ("title_confirm", "Audio/SE/BW_open.wav",           "Gen 5 Press-Start confirm chime paired with mascot cry"),
        ("menu_move",     "Audio/SE/GUI sel cursor.ogg",    "Gen 5 Continue/New Game cursor click"),
        ("menu_confirm",  "Audio/SE/GUI sel decision.ogg",  "Gen 5 Continue/New Game decision click"),
    ]
    for stem, remote_rel, desc in sfx_specs:
        out_p = TITLE_DIR / f"{stem}.ogg"
        raw = _download(remote_rel)
        ext = Path(remote_rel).suffix or ".wav"
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / f"in{ext}"
            tmp.write_bytes(raw)
            _transcode_ogg(tmp, out_p, is_bgm=False, mono=True)
        manifest.append(f"  [OFFICIAL-SFX] {stem}.ogg  | {out_p.stat().st_size:,} B | {desc} (src: {remote_rel})")
        print(f"[TITLE] Imported {stem}.ogg <- {remote_rel} ({out_p.stat().st_size:,} B)")

    readme = TITLE_DIR / "README_TITLE_AUDIO.txt"
    readme.write_text("\n".join(manifest) + "\n", encoding="utf-8")
    print(f"[MANIFEST] Wrote {readme}")


if __name__ == "__main__":
    main()
