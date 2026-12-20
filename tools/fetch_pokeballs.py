#!/usr/bin/env python3
"""
Amber Epoch — Canonical Poké Ball Sprite Fetcher & Normalizer (tools/fetch_pokeballs.py)

Auto-fetches all 23 canonical Pokémon ball sprites from PokeAPI:
  https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/{slug}.png

Normalizes each sprite cleanly into a crisp 16x16 RGBA8 pixel-art PNG (zero blur,
tight centered bounding box preserving native 1:1 official pixels, alpha-cut safe)
in res://assets/sprites/items/balls/<ball_id>.png, plus a sprite-sheet preview and
manifest JSON. Falls back to exact pixel-accurate procedural rendering if offline.
"""

from __future__ import annotations

import io
import json
import sys
import urllib.request
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "assets" / "sprites" / "items" / "balls"
MANIFEST_PATH = OUT_DIR / "_balls_manifest.json"
PREVIEW_PATH = PROJECT_ROOT / "_visual_check" / "30k_balls_spritesheet_check.png"

POKEAPI_BASE = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items"

# Complete 23-ball canonical roster: (canonical_id, pokeapi_slug, fallback_colors)
# fallback_colors = (top_hex, bot_hex, band_hex, accent_hex)
CANONICAL_BALLS: List[Tuple[str, str, Tuple[str, str, str, str]]] = [
    # Core Balls (4)
    ("poke_ball",    "poke-ball",    ("#DC2E2A", "#F4F0E8", "#181A22", "#FF6A5E")),
    ("great_ball",   "great-ball",   ("#246CD8", "#F4F0E8", "#181A22", "#E2302A")),
    ("ultra_ball",   "ultra-ball",   ("#282B34", "#F4F0E8", "#181A22", "#F4C224")),
    ("master_ball",  "master-ball",  ("#7C2EC2", "#F4F0E8", "#181A22", "#E84E96")),
    # Situational & Elemental Specialty Balls (12)
    ("premier_ball", "premier-ball", ("#F6F6F6", "#F0F0F2", "#DC2A28", "#FFFFFF")),
    ("quick_ball",   "quick-ball",   ("#2698EC", "#2698EC", "#181A22", "#F6D42C")),
    ("dusk_ball",    "dusk-ball",    ("#24783A", "#222A2E", "#C82828", "#181A1E")),
    ("timer_ball",   "timer-ball",   ("#F4F2EC", "#F4F2EC", "#20222A", "#DC2A28")),
    ("net_ball",     "net-ball",     ("#2294A8", "#F4F0E8", "#181A22", "#181E24")),
    ("dive_ball",    "dive-ball",    ("#2474CC", "#C6E8FF", "#18467A", "#FFFFFF")),
    ("nest_ball",    "nest-ball",    ("#44A446", "#F0F2DC", "#264628", "#D6B86C")),
    ("repeat_ball",  "repeat-ball",  ("#DC2E2A", "#F4F0E8", "#181A22", "#F2C426")),
    ("luxury_ball",  "luxury-ball",  ("#1E2028", "#1E2028", "#E6B438", "#D83028")),
    ("heal_ball",    "heal-ball",    ("#F288BC", "#F6C8DE", "#40C4E8", "#FCE658")),
    ("dream_ball",   "dream-ball",   ("#E85CA8", "#F2A8D0", "#5A2478", "#FF8CD0")),
    ("beast_ball",   "beast-ball",   ("#1C4EC8", "#1A3A94", "#181A24", "#F2C832")),
    # Apricorn / Classic Specialty Balls (7)
    ("heavy_ball",   "heavy-ball",   ("#6C7688", "#DCE0E8", "#1D202A", "#2A4EA6")),
    ("fast_ball",    "fast-ball",    ("#E85224", "#F4F0E8", "#181A22", "#F8D830")),
    ("level_ball",   "level-ball",   ("#F0C426", "#F4F0E8", "#181A22", "#D83024")),
    ("lure_ball",    "lure-ball",    ("#248AC8", "#F4F0E8", "#181A22", "#E23430")),
    ("moon_ball",    "moon-ball",    ("#1C2438", "#F4F0E8", "#141824", "#F6D438")),
    ("friend_ball",  "friend-ball",  ("#48A444", "#F4F0E8", "#181A22", "#E43A32")),
    ("love_ball",    "love-ball",    ("#F282B4", "#F4F0E8", "#181A22", "#FFF4F8")),
]


def hex_to_rgba(h: str, a: int = 255) -> Tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def normalize_sprite_to_16x16(src: Image.Image) -> Image.Image:
    """Trim transparent margins and center 1:1 native pixels cleanly on a 16x16 RGBA canvas."""
    rgba = src.convert("RGBA")
    # Clean semi-transparent alpha halo while preserving crisp sprite edges
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)

    bbox = rgba.getbbox()
    if bbox is None:
        return Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size

    # Keep 1:1 official pixels if already <= 16x16; downscale NEAREST only if larger
    if cw > 16 or ch > 16:
        scale = min(16.0 / cw, 16.0 / ch)
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        cropped = cropped.resize((nw, nh), Image.Resampling.NEAREST)
        cw, ch = cropped.size

    canvas = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    ox = (16 - cw) // 2
    oy = (16 - ch) // 2
    canvas.paste(cropped, (ox, oy), cropped)
    return canvas


def build_offline_fallback(colors: Tuple[str, str, str, str]) -> Image.Image:
    top_c = hex_to_rgba(colors[0])
    bot_c = hex_to_rgba(colors[1])
    band_c = hex_to_rgba(colors[2])
    acc_c = hex_to_rgba(colors[3])
    ink = (18, 20, 27, 255)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y in range(16):
        for x in range(16):
            dx = x - 7.5
            dy = y - 7.5
            d = (dx * dx + dy * dy) ** 0.5
            if d > 7.4:
                continue
            if d >= 6.3:
                px[x, y] = ink
            elif y in (7, 8):
                px[x, y] = band_c
            elif y < 7:
                px[x, y] = acc_c if (y in (3, 4) and x in (4, 5, 10, 11)) else top_c
            else:
                px[x, y] = bot_c
    for y in range(6, 10):
        for x in range(6, 10):
            if (x in (6, 9)) and (y in (6, 9)):
                continue
            edge = x in (6, 9) or y in (6, 9)
            px[x, y] = ink if edge else (250, 248, 244, 255)
    return img


def fetch_ball(ball_id: str, slug: str, fallback_colors: Tuple[str, str, str, str]) -> Dict[str, object]:
    url = f"{POKEAPI_BASE}/{slug}.png"
    out_path = OUT_DIR / f"{ball_id}.png"
    source = "pokeapi_official"
    raw_size = (0, 0)

    try:
        req = urllib.request.Request(url, headers={"User-Agent": "AmberEpoch-PokeballFetcher/1.0"})
        with urllib.request.urlopen(req, timeout=15) as resp:
            data = resp.read()
        raw_img = Image.open(io.BytesIO(data))
        raw_size = raw_img.size
        norm_img = normalize_sprite_to_16x16(raw_img)
    except Exception as exc:
        print(f"[WARN] Offline/fallback for {ball_id} ({url}): {exc}", file=sys.stderr)
        source = "procedural_fallback"
        norm_img = build_offline_fallback(fallback_colors)
        raw_size = norm_img.size

    norm_img.save(out_path, "PNG")
    return {
        "id": ball_id,
        "slug": slug,
        "url": url,
        "file": f"res://assets/sprites/items/balls/{ball_id}.png",
        "source": source,
        "raw_size": list(raw_size),
        "size": list(norm_img.size),
    }


def write_preview_sheet(entries: List[Dict[str, object]]) -> None:
    cols = 8
    rows = (len(entries) + cols - 1) // cols
    cell = 48  # 16x16 upscaled 3x nearest with padding
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (18, 20, 28, 255))
    for i, entry in enumerate(entries):
        fp = OUT_DIR / f"{entry['id']}.png"
        if not fp.exists():
            continue
        im = Image.open(fp).convert("RGBA").resize((32, 32), Image.Resampling.NEAREST)
        r = i // cols
        c = i % cols
        sheet.paste(im, (c * cell + 8, r * cell + 8), im)
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW_PATH, "PNG")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    entries: List[Dict[str, object]] = []
    official_count = 0
    for ball_id, slug, fb_cols in CANONICAL_BALLS:
        info = fetch_ball(ball_id, slug, fb_cols)
        if info["source"] == "pokeapi_official":
            official_count += 1
        entries.append(info)
        print(f"[{info['source']}] {ball_id:14s} <- {slug}.png (raw={info['raw_size']} -> {info['size']})")

    manifest = {
        "total": len(entries),
        "official_fetched": official_count,
        "fallback_count": len(entries) - official_count,
        "balls": entries,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    write_preview_sheet(entries)
    print(f"Done: {official_count}/{len(entries)} official PokeAPI sprites saved to {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
