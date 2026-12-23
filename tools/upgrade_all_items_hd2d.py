#!/usr/bin/env python3
"""
Amber Epoch — AAA HD-2D Item Art Overhaul Pipeline (tools/upgrade_all_items_hd2d.py)

Eliminates ALL flat geometric item icons & crude rectangular props across the game,
upgrading them to cohesive 32x32 / 48x48 Octopath Traveler II x Pokemon BW2 HD-2D
pixel art (strict TEXTURE_FILTER_NEAREST, zero blur, zero flat shapes):

  1. Extracts & defringes 32 bespoke hand-painted HD-2D sprites from Sheet B & Sheet E.
  2. Fetches canonical official Gen 5-9 item pixel art from PokeAPI (cached locally)
     and harmonizes framing/outlines/palettes to crisp 32x32 HD-2D sprites.
  3. Preserves the 76 existing hand-crafted AAA icons (17 Arceus Plates, 45 Mega Stones,
     14 Legendary Orbs/Relics) while upgrading every geometric icon (~256 icons + 6
     new Phase-5 Fused Relics + 12 legacy assets/icons/relics/ + 13 original plaques).
  4. Crafts crisp 32x32/48x48 Overworld & Interior HD-2D item billboards (replacing 3D
     SphereMesh/BoxMesh/CylinderMesh/TorusMesh item geometry!) + 3 stocked Tech-Mart
     walnut display shelf textures.
  5. Exports visual QC contact sheets to _visual_check/hd2d_items/.
"""

from __future__ import annotations

import colorsys
import concurrent.futures
import glob
import io
import math
import os
import urllib.request
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ICONS_DIR = PROJECT_ROOT / "assets" / "ui" / "icons"
LEGACY_RELICS_DIR = PROJECT_ROOT / "assets" / "icons" / "relics"
BALLS_DIR = PROJECT_ROOT / "assets" / "sprites" / "items" / "balls"
OVERWORLD_ITEMS_DIR = PROJECT_ROOT / "assets" / "sprites" / "items" / "overworld_hd2d"
PROPS_DIR = PROJECT_ROOT / "assets" / "sprites" / "props"
INTERIORS_DIR = PROJECT_ROOT / "assets" / "interiors"
SPECIES_ICONS_DIR = PROJECT_ROOT / "assets" / "sprites" / "icons"
VISUAL_DIR = PROJECT_ROOT / "_visual_check" / "hd2d_items"
CACHE_DIR = VISUAL_DIR / "pokeapi_cache"

SHEET_B_PATH = Path(
    r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\raw_sheet_b_medicine_icons_1798051989835.jpg"
)
SHEET_E_PATH = Path(
    r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\raw_sheet_e_archetypes_1798051988778.jpg"
)

POKEAPI_BASE = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items"

# ------------------------------------------------------------------------------
# Already-AAA icons to PRESERVE untouched (17 Arceus Plates, 45 Mega Stones,
# 14 Legendary Orbs/Relics)
# ------------------------------------------------------------------------------
KEEP_UNTOUCHED = {
    # 17 Arceus Multitype Plates (32x32 hand-crafted stone tablets)
    "draco_plate", "dread_plate", "earth_plate", "fist_plate", "flame_plate",
    "icicle_plate", "insect_plate", "iron_plate", "meadow_plate", "mind_plate",
    "pixie_plate", "sky_plate", "splash_plate", "spooky_plate", "stone_plate",
    "toxic_plate", "zap_plate",
    # 45 Mega Stones (smooth shaded marble DNA-helix orbs)
    "absolite", "aerodactylite", "aggronite", "alakazite", "altarianite",
    "ampharosite", "banettite", "beedrillite", "blastoisinite", "blazikenite",
    "cameruptite", "charizardite_x", "charizardite_y", "diancite", "galladite",
    "garchompite", "gardevoirite", "gengarite", "glalitite", "gyaradosite",
    "heracronite", "houndoominite", "kangaskhanite", "latiasite", "latiosite",
    "lopunnite", "lucarionite", "manectite", "mawilite", "medichamite",
    "metagrossite", "mewtwonite_x", "mewtwonite_y", "pidgeotite", "pinsirite",
    "sablenite", "salamencite", "sceptilite", "scizorite", "sharpedonite",
    "slowbronite", "steelixite", "swampertite", "tyranitarite", "venusaurite",
    # 14 Hand-crafted Legendary Orbs / Relics / Special
    "adamant_crystal", "blue_orb", "red_orb", "jade_orb", "griseous_core",
    "lustrous_globe", "cosmic_meteorite", "shadow_core", "sun_plume_crest",
    "tricore_splicer", "zygarde_cube", "sweet_strawberry", "gracidea",
    "plaque_orig_quetzalquaza",
}

# ------------------------------------------------------------------------------
# Chroma-Key Cell Extraction from 1024x1024 4x4 HD-2D Sheets (B & E)
# ------------------------------------------------------------------------------
SHEET_B_NAMES = [
    ["potion", "super_potion", "hyper_potion", "max_potion"],
    ["antidote", "revive", "max_revive", "amber_elixir"],
    ["rare_candy", "exp_candy_crystal", "escape_rope", "repel"],
    ["vitamin_bottle", "sweet_amber_honey", "nature_mint", "fresh_water"],
]

SHEET_E_NAMES = [
    ["tm_disc_base", "evo_stone_base", "pear_berry_base", "round_berry_base"],
    ["cherry_berry_base", "ornate_key", "bronze_medallion", "plume_feather"],
    ["crest_shield", "fate_knot", "odd_keystone", "map_compass"],
    ["forged_anchor", "astrolabe_orb", "prison_urn", "badge_case"],
]


def is_magenta_bg(r: int, g: int, b: int) -> bool:
    """Detect pure/JPEG-compressed magenta chroma background without eating normal reds/purples."""
    # Pure magenta has high R, very low G, high B (R > 165, B > 155, G < 105, R+B - 2*G > 210)
    return (r > 155 and b > 145 and g < 115 and (r + b - 2 * g) > 195)


def extract_grid_cell(sheet: Image.Image, row: int, col: int, rows: int = 4, cols: int = 4, out_size: int = 32) -> Image.Image:
    """Flood-fill remove #FF00FF from cell edges, defringe JPEG magenta halo, crop tight, resize crisply."""
    sw, sh = sheet.size
    cw, ch = sw // cols, sh // rows
    pad = 4
    x0 = max(0, col * cw + pad)
    y0 = max(0, row * ch + pad)
    x1 = min(sw, (col + 1) * cw - pad)
    y1 = min(sh, (row + 1) * ch - pad)
    cell = sheet.crop((x0, y0, x1, y1)).convert("RGBA")
    arr = np.array(cell)
    h, w, _ = arr.shape

    # 1. Border-connected flood fill of magenta pixels (protects any pink/violet interior!)
    visited = np.zeros((h, w), dtype=bool)
    bg_mask = np.zeros((h, w), dtype=bool)
    q = deque()

    def try_seed(sy: int, sx: int) -> None:
        if not visited[sy, sx]:
            r, g, b, _ = arr[sy, sx]
            if is_magenta_bg(int(r), int(g), int(b)):
                visited[sy, sx] = True
                bg_mask[sy, sx] = True
                q.append((sy, sx))

    for sx in range(w):
        try_seed(0, sx)
        try_seed(h - 1, sx)
    for sy in range(h):
        try_seed(sy, 0)
        try_seed(sy, w - 1)

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                r, g, b, _ = arr[ny, nx]
                # Slightly looser tolerance adjacent to confirmed magenta bg (kills JPEG edge ringing!)
                if (int(r) > 120 and int(b) > 115 and int(g) < 110 and (int(r) + int(b) - 2 * int(g)) > 145):
                    visited[ny, nx] = True
                    bg_mask[ny, nx] = True
                    q.append((ny, nx))

    # Also catch isolated enclosed magenta holes (e.g., inside key bow, rope loop, astrolabe rings!)
    r_ch = arr[:, :, 0].astype(np.int32)
    g_ch = arr[:, :, 1].astype(np.int32)
    b_ch = arr[:, :, 2].astype(np.int32)
    strict_mag = (r_ch > 185) & (b_ch > 175) & (g_ch < 85) & ((r_ch + b_ch - 2 * g_ch) > 265)
    bg_mask |= strict_mag

    # Dilate bg_mask by 1px into semi-magenta JPEG ringing pixels
    padded = np.pad(bg_mask, 1, mode="constant", constant_values=True)
    adj_bg = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    fringe = (~bg_mask) & adj_bg & (r_ch > 95) & (b_ch > 90) & (g_ch < 95) & ((r_ch + b_ch - 2 * g_ch) > 105)
    bg_mask |= fringe

    # Decontaminate 1 more ring of edge pixels by suppressing any residual magenta cast on dark outlines
    padded2 = np.pad(bg_mask, 1, mode="constant", constant_values=True)
    edge_ring = (~bg_mask) & (padded2[:-2, 1:-1] | padded2[2:, 1:-1] | padded2[1:-1, :-2] | padded2[1:-1, 2:])
    # On outer border outline pixels that look magenta-tinted, pull toward deep warm espresso outline
    mag_cast = edge_ring & ((r_ch + b_ch - 2 * g_ch) > 60) & (g_ch < 80)
    arr[mag_cast, 0] = np.clip(arr[mag_cast, 0] * 0.38, 18, 65).astype(np.uint8)
    arr[mag_cast, 1] = np.clip(arr[mag_cast, 1] * 0.45, 14, 52).astype(np.uint8)
    arr[mag_cast, 2] = np.clip(arr[mag_cast, 2] * 0.38, 18, 62).astype(np.uint8)

    arr[bg_mask] = (0, 0, 0, 0)
    clean = Image.fromarray(arr, mode="RGBA")
    bbox = clean.getbbox()
    if bbox is None:
        return Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    cropped = clean.crop(bbox)

    # Fit into (out_size - 2) box preserving aspect ratio with crisp premultiplied box downsampling
    target_max = out_size - 2
    cw2, ch2 = cropped.size
    scale = min(target_max / cw2, target_max / ch2)
    nw = max(1, int(round(cw2 * scale)))
    nh = max(1, int(round(ch2 * scale)))

    # Premultiply alpha before LANCZOS downscale so zero halo bleeds, then un-premultiply & alpha-cut!
    ca = np.array(cropped, dtype=np.float32)
    a_f = ca[:, :, 3:4] / 255.0
    pm = ca.copy()
    pm[:, :, :3] *= a_f
    # Downscale RGB & Alpha separately via PIL BOX/LANCZOS
    rgb_im = Image.fromarray(np.clip(pm[:, :, :3], 0, 255).astype(np.uint8), mode="RGB").resize((nw, nh), Image.Resampling.LANCZOS)
    alp_im = Image.fromarray(np.clip(ca[:, :, 3], 0, 255).astype(np.uint8), mode="L").resize((nw, nh), Image.Resampling.LANCZOS)

    rgb_a = np.array(rgb_im, dtype=np.float32)
    alp_a = np.array(alp_im, dtype=np.float32)
    out_arr = np.zeros((nh, nw, 4), dtype=np.uint8)
    # Crisp pixel-art alpha threshold (cut soft blur halos cleanly!)
    solid = alp_a >= 115.0
    safe_a = np.where(solid, np.maximum(alp_a / 255.0, 0.35), 1.0)
    out_arr[:, :, 0] = np.where(solid, np.clip(rgb_a[:, :, 0] / safe_a, 0, 255), 0).astype(np.uint8)
    out_arr[:, :, 1] = np.where(solid, np.clip(rgb_a[:, :, 1] / safe_a, 0, 255), 0).astype(np.uint8)
    out_arr[:, :, 2] = np.where(solid, np.clip(rgb_a[:, :, 2] / safe_a, 0, 255), 0).astype(np.uint8)
    out_arr[:, :, 3] = np.where(solid, 255, 0).astype(np.uint8)

    # Final tiny contrast & saturation crispness bump for HD-2D pop at 32x32
    icon_small = Image.fromarray(out_arr, mode="RGBA")
    icon_small = polish_pixel_art(icon_small, outline_boost=True)

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    ox = (out_size - nw) // 2
    oy = (out_size - nh) // 2
    canvas.paste(icon_small, (ox, oy), icon_small)
    return canvas


def polish_pixel_art(im: Image.Image, outline_boost: bool = True) -> Image.Image:
    """Crisp up colors and ensure clean 1px dark-tinted outline with zero magenta/alpha blur."""
    arr = np.array(im.convert("RGBA"))
    alpha = arr[:, :, 3]
    rgb = Image.fromarray(arr[:, :, :3], mode="RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.08)
    rgb = ImageEnhance.Color(rgb).enhance(1.06)
    out = np.zeros_like(arr)
    out[:, :, :3] = np.array(rgb)
    out[:, :, 3] = np.where(alpha >= 128, 255, 0)

    if outline_boost:
        # Ensure any boundary pixel adjacent to transparent that is overly pale gets gently darkened for crisp sel-out
        solid = out[:, :, 3] > 0
        p = np.pad(solid, 1, mode="constant", constant_values=False)
        edge = solid & (~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]))
        r, g, b = out[:, :, 0].astype(np.float32), out[:, :, 1].astype(np.float32), out[:, :, 2].astype(np.float32)
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        # Suppress any stray magenta edge pixels
        is_mag = edge & ((r + b - 2.0 * g) > 75.0) & (g < 105.0)
        out[is_mag, 0] = 36
        out[is_mag, 1] = 24
        out[is_mag, 2] = 30
        # Gently ground pale/washed outer pixels into tinted outline
        pale_edge = edge & (luma > 165.0)
        out[pale_edge, 0] = np.clip(r[pale_edge] * 0.45, 20, 105).astype(np.uint8)
        out[pale_edge, 1] = np.clip(g[pale_edge] * 0.42, 16, 95).astype(np.uint8)
        out[pale_edge, 2] = np.clip(b[pale_edge] * 0.45, 20, 105).astype(np.uint8)

    return Image.fromarray(out, mode="RGBA")


def hsv_recolor(
    im: Image.Image,
    target_hue_deg: Optional[float] = None,
    hue_shift_deg: float = 0.0,
    sat_mult: float = 1.0,
    val_mult: float = 1.0,
    preserve_neutral_sat_below: float = 0.18,
    min_luma_recolor: float = 0.16,
    warm_gold_tint: Optional[Tuple[int, int, int]] = None,
    tint_strength: float = 0.0,
) -> Image.Image:
    """Hue-shifted pixel-art recolor preserving dark outlines, metallic grays, and specular whites."""
    arr = np.array(im.convert("RGBA"))
    out = arr.copy()
    h, w, _ = arr.shape
    for y in range(h):
        for x in range(w):
            r, g, b, a = arr[y, x]
            if a < 128:
                out[y, x] = (0, 0, 0, 0)
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hh, ss, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            if vv >= min_luma_recolor and ss >= preserve_neutral_sat_below:
                if target_hue_deg is not None:
                    # Subtle hue-shifting for shadows/highlights like authentic pixel art!
                    shift = (vv - 0.55) * 14.0
                    nh = ((target_hue_deg + shift) % 360.0) / 360.0
                else:
                    nh = ((hh * 360.0 + hue_shift_deg) % 360.0) / 360.0
                ns = max(0.0, min(1.0, ss * sat_mult))
                nv = max(0.0, min(1.0, vv * val_mult))
                nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                r, g, b = int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255))
            if warm_gold_tint is not None and tint_strength > 0.0 and vv >= 0.14:
                r = int(round(r * (1.0 - tint_strength) + warm_gold_tint[0] * tint_strength))
                g = int(round(g * (1.0 - tint_strength) + warm_gold_tint[1] * tint_strength))
                b = int(round(b * (1.0 - tint_strength) + warm_gold_tint[2] * tint_strength))
            out[y, x] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)), 255)
    return Image.fromarray(out, mode="RGBA")


def add_tinted_outline_pil(im: Image.Image, outline_rgba: Tuple[int, int, int, int] = (28, 22, 24, 255)) -> Image.Image:
    arr = np.array(im.convert("RGBA"))
    solid = arr[:, :, 3] >= 128
    p = np.pad(solid, 1, mode="constant", constant_values=False)
    border = (~solid) & (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:])
    out = arr.copy()
    out[border] = outline_rgba
    return Image.fromarray(out, mode="RGBA")


def add_pixel_glint(im: Image.Image, gx: int, gy: int, col: Tuple[int, int, int] = (255, 252, 220)) -> Image.Image:
    out = im.copy()
    px = out.load()
    w, h = out.size
    for dx, dy, a in ((0, 0, 255), (-1, 0, 210), (1, 0, 210), (0, -1, 210), (0, 1, 210)):
        nx, ny = gx + dx, gy + dy
        if 0 <= nx < w and 0 <= ny < h:
            if a == 255:
                px[nx, ny] = (col[0], col[1], col[2], 255)
            else:
                or_, og, ob, oa = px[nx, ny]
                if oa > 0:
                    px[nx, ny] = (
                        min(255, (or_ + col[0]) // 2),
                        min(255, (og + col[1]) // 2),
                        min(255, (ob + col[2]) // 2),
                        255,
                    )
    return out


def strip_sv_white_sticker_border(im: Image.Image) -> Image.Image:
    """Strip the baked 1px white sticker halo present on Sword/Shield & Scarlet/Violet sprites."""
    arr = np.array(im.convert("RGBA"))
    for _ in range(2):
        solid = arr[:, :, 3] >= 128
        p = np.pad(solid, 1, mode="constant", constant_values=False)
        edge = solid & (~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]))
        r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
        # Only strip near-white outer border pixels if there is a darker interior outline right behind them
        white_edge = edge & (r >= 224) & (g >= 224) & (b >= 224)
        # Check whether at least 35% of the sprite's perimeter is white (true sticker border vs white item like Premier Ball/Lucky Egg!)
        total_edge = int(np.sum(edge))
        white_cnt = int(np.sum(white_edge))
        if total_edge > 0 and (white_cnt / float(total_edge)) >= 0.42:
            arr[white_edge] = (0, 0, 0, 0)
        else:
            break
    return Image.fromarray(arr, mode="RGBA")


def normalize_pokeapi_sprite(src: Image.Image, out_size: int = 32, warm_grade: bool = True) -> Image.Image:
    """Cleanly frame a native official Pokemon pixel-art item sprite on a crisp 32x32 HD-2D canvas."""
    rgba = src.convert("RGBA")
    arr = np.array(rgba)
    arr[:, :, 3] = np.where(arr[:, :, 3] >= 128, 255, 0)
    arr[arr[:, :, 3] == 0] = (0, 0, 0, 0)
    rgba = strip_sv_white_sticker_border(Image.fromarray(arr, mode="RGBA"))
    bbox = rgba.getbbox()
    if bbox is None:
        return Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size

    # Normalize visual weight so 15-20px classic sprites fill 24-28px cleanly inside 32x32!
    max_dim = max(cw, ch)
    if max_dim <= 15:
        cropped = cropped.resize((cw * 2, ch * 2), Image.Resampling.NEAREST)
    elif max_dim <= 20:
        # Crisp ~1.4x pixel-art upscale targeting ~26px so small icons match 32x32 HD-2D icons
        sc = 26.0 / float(max_dim)
        cropped = cropped.resize((max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))), Image.Resampling.NEAREST)
    elif max_dim > out_size - 2:
        sc = (out_size - 2) / float(max_dim)
        cropped = cropped.resize((max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))), Image.Resampling.NEAREST)

    if warm_grade:
        arr2 = np.array(cropped)
        solid = arr2[:, :, 3] >= 128
        pure_blk = solid & (arr2[:, :, 0] < 22) & (arr2[:, :, 1] < 22) & (arr2[:, :, 2] < 22)
        arr2[pure_blk, 0] = 28
        arr2[pure_blk, 1] = 22
        arr2[pure_blk, 2] = 26
        cropped = Image.fromarray(arr2, mode="RGBA")

    cw2, ch2 = cropped.size
    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    canvas.paste(cropped, ((out_size - cw2) // 2, (out_size - ch2) // 2), cropped)
    return canvas


# ------------------------------------------------------------------------------
# PokeAPI Fetcher (Parallel + Local Cache)
# ------------------------------------------------------------------------------
POKEAPI_SLUGS_NEEDED = sorted(set([
    # Competitive Held Relics & Gear
    "leftovers", "life-orb", "focus-sash", "assault-vest", "choice-band", "choice-specs", "choice-scarf",
    "rocky-helmet", "heavy-duty-boots", "scope-lens", "ability-capsule", "ability-patch", "eviolite",
    "everstone", "damp-rock", "heat-rock", "smooth-rock", "light-clay", "macho-brace", "weakness-policy",
    "clear-amulet", "booster-energy", "razor-claw", "shed-shell", "terrain-extender", "lucky-egg",
    "amulet-coin", "expert-belt", "covert-cloak", "dragon-fang", "heart-scale", "relic-crown",
    "relic-band", "silk-scarf", "leaders-crest", "metronome", "throat-spray", "magma-stone",
    "magmarizer", "electirizer", "protector", "dubious-disc", "up-grade", "prism-scale", "shoal-shell",
    "black-augurite", "auspicious-armor", "malicious-armor", "metal-alloy", "mirror-herb",
    "ultranecrozium-z",
    # Key Items & Legendary Relics
    "shiny-charm", "catching-charm", "glimmering-charm", "oval-charm", "dna-splicers", "n-solarizer",
    "n-lunarizer", "reins-of-unity", "reveal-glass", "red-scale", "bicycle", "running-shoes",
    "old-rod", "good-rod", "super-rod", "sprayduck", "wailmer-pail", "poke-flute", "blue-flute",
    "red-flute", "vs-seeker", "meteorite", "big-nugget", "comet-shard", "star-piece", "rich-mulch",
    "masterpiece-teacup", "cracked-pot", "unremarkable-teacup", "scroll-of-darkness", "scroll-of-waters",
    "mysterious-shard-l", "sun-stone", "fire-stone", "water-stone", "thunder-stone", "leaf-stone",
    "ice-stone", "dusk-stone", "dawn-stone", "shiny-stone", "moon-stone",
    # Fossils
    "jaw-fossil", "sail-fossil", "dome-fossil", "helix-fossil", "claw-fossil", "skull-fossil",
    "armor-fossil", "plume-fossil", "cover-fossil", "root-fossil", "old-amber",
    "fossilized-bird", "fossilized-fish", "fossilized-drake", "fossilized-dino", "peat-block",
    # Classic Drinks/Meds backups
    "soda-pop", "lemonade", "energy-root", "revival-herb", "miracle-seed",
]))


def fetch_one_pokeapi(slug: str) -> Tuple[str, Optional[Image.Image]]:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    cache_file = CACHE_DIR / f"{slug}.png"
    if cache_file.exists():
        try:
            return slug, Image.open(cache_file).convert("RGBA")
        except Exception:
            pass
    url = f"{POKEAPI_BASE}/{slug}.png"
    req = urllib.request.Request(url, headers={"User-Agent": "AmberEpochHD2D/2.0"})
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            raw = resp.read()
        im = Image.open(io.BytesIO(raw)).convert("RGBA")
        im.save(cache_file)
        return slug, im
    except Exception:
        return slug, None


def fetch_all_pokeapi() -> Dict[str, Image.Image]:
    out: Dict[str, Image.Image] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
        for slug, im in pool.map(fetch_one_pokeapi, POKEAPI_SLUGS_NEEDED):
            if im is not None:
                out[slug] = im
    return out


# ------------------------------------------------------------------------------
# Bespoke High-Craft Pixel-Art Builders (32x32 & 48x48, ZERO Flat Geometry!)
# ------------------------------------------------------------------------------
def make_hd2d_pokeball(
    size: int,
    top_ramp: Tuple[str, str, str, str],
    bot_ramp: Tuple[str, str, str],
    band_col: str = "#1C1A24",
    clasp_col: str = "#FFFDF4",
    accent_col: Optional[str] = None,
    pattern: str = "classic",
) -> Image.Image:
    """Hand-shaded 32x32 HD-2D spherical Capture Orb / Poké Ball with curved specular arc & metallic clasp."""
    def h2c(hx: str) -> Tuple[int, int, int]:
        hx = hx.lstrip("#")
        return (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))

    t_hi, t_lit, t_mid, t_sh = [h2c(c) for c in top_ramp]
    b_lit, b_mid, b_sh = [h2c(c) for c in bot_ramp]
    band = h2c(band_col)
    clasp = h2c(clasp_col)
    acc = h2c(accent_col) if accent_col else t_hi
    ink = (24, 18, 22)

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    rad = size * 0.415
    # Directional top-left light vector
    lx, ly, lz = -0.48, -0.56, 0.67

    for y in range(size):
        for x in range(size):
            dx = (x - cx) / rad
            dy = (y - cy) / rad
            r2 = dx * dx + dy * dy
            if r2 > 1.07:
                continue
            if r2 > 0.86:
                px[x, y] = (*ink, 255)
                continue
            nz = math.sqrt(max(0.0, 1.0 - min(1.0, r2)))
            ndotl = dx * lx + dy * ly + nz * lz
            # Specular crescent on upper-left
            hx_v, hy_v, hz_v = lx, ly, lz + 1.0
            hlen = math.sqrt(hx_v * hx_v + hy_v * hy_v + hz_v * hz_v)
            spec = max(0.0, (dx * hx_v + dy * hy_v + nz * hz_v) / hlen) ** 14

            # Slightly curved equatorial seam for 3/4 HD-2D depth!
            seam_y = 0.08 * (1.0 - dx * dx)
            dist_seam = dy - seam_y
            dist_btn = math.sqrt(dx * dx + (dy - seam_y) ** 2)

            if dist_btn <= 0.27:
                if dist_btn >= 0.19:
                    col = band
                elif dist_btn >= 0.13:
                    col = (210, 198, 178) if dy > seam_y else (255, 250, 236)
                else:
                    col = clasp
                px[x, y] = (*col, 255)
                continue

            if abs(dist_seam) <= 0.105:
                col = band if abs(dist_seam) <= 0.065 else (
                    (band[0] + 32, band[1] + 28, band[2] + 24) if dist_seam < 0 else (18, 15, 20)
                )
                px[x, y] = (*col, 255)
                continue

            if dist_seam < 0:
                # Top dome with optional pattern
                if pattern == "great" and abs(dx) > 0.36 and dy > -0.58 and dy < -0.14:
                    base = acc
                elif pattern == "ultra" and ((abs(dx) > 0.24 and abs(dx) < 0.44 and dy > -0.82) or (abs(dx) <= 0.44 and dy < -0.52 and dy > -0.72)):
                    base = acc
                elif pattern == "master" and (abs(dx) > 0.42 and dy > -0.62 and dy < -0.18):
                    base = acc
                elif pattern == "amber" and (abs(dx) < 0.22 and dy > -0.68 and dy < -0.26):
                    base = acc
                else:
                    if spec > 0.45:
                        base = t_hi
                    elif ndotl > 0.42:
                        base = t_lit
                    elif ndotl > 0.02:
                        base = t_mid
                    else:
                        base = t_sh
                # Subtle rim glow on lower-right curve
                if nz < 0.34 and dy > -0.35 and dx > 0.3:
                    base = (min(255, base[0] + 22), min(255, base[1] + 18), min(255, base[2] + 10))
                px[x, y] = (*base, 255)
            else:
                # Bottom ivory dome with warm bounce
                if ndotl > 0.35:
                    base = b_lit
                elif ndotl > -0.08:
                    base = b_mid
                else:
                    base = b_sh
                px[x, y] = (*base, 255)

    # Crisp 2-pixel specular star gleam
    gx = int(cx - rad * 0.38)
    gy = int(cy - rad * 0.42)
    img = add_pixel_glint(img, gx, gy, (255, 253, 240))
    return img


def make_hd2d_relic_chest(opened: bool = False, size: int = 48) -> Image.Image:
    """Hand-crafted 48x48 Octopath Traveler II HD-2D Carved Walnut & Hammered-Bronze Relic Chest
    resting directly on a pixel-art carved basalt plinth (ZERO 3D BoxMesh/TorusMesh needed!)."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    ink = (22, 16, 18, 255)
    # Stone plinth palette
    st_hi = (122, 126, 144, 255)
    st_mid = (82, 86, 102, 255)
    st_sh = (48, 50, 64, 255)
    # Dark walnut wood palette
    w_hi = (138, 86, 48, 255)
    w_mid = (102, 58, 32, 255)
    w_sh = (64, 34, 20, 255)
    w_dk = (42, 22, 14, 255)
    # Hammered aged-bronze & amber-gold trim palette
    br_sp = (255, 236, 152, 255)
    br_hi = (232, 178, 78, 255)
    br_mid = (178, 120, 46, 255)
    br_sh = (116, 72, 28, 255)
    # Glowing amber lock/interior palette
    am_w = (255, 250, 212, 255)
    am_hi = (255, 202, 74, 255)
    am_mid = (238, 134, 34, 255)
    velvet = (124, 30, 36, 255)
    velvet_sh = (78, 16, 24, 255)

    # 1. Carved octagonal-beveled basalt plinth at base (y = 37..44)
    d.polygon([(7, 38), (11, 35), (36, 35), (40, 38), (40, 43), (36, 45), (11, 45), (7, 43)], fill=st_mid, outline=ink)
    d.line([(11, 36), (36, 36)], fill=st_hi)
    d.line([(8, 38), (39, 38)], fill=st_hi)
    d.rectangle([9, 41, 38, 44], fill=st_sh)
    # Bronze trim inlay along plinth rim
    d.line([(10, 37), (37, 37)], fill=br_mid)
    d.point([(14, 37), (24, 37), (33, 37)], fill=br_hi)

    # 2. Chest lower wooden carcass (x = 9..38, y = 22..38)
    d.rectangle([9, 22, 38, 38], fill=w_mid, outline=ink)
    # Horizontal wood plank seams + shading
    for py in range(23, 38):
        for px_i in range(10, 38):
            if py in (27, 32):
                px[px_i, py] = w_dk
            elif py in (23, 28, 33):
                px[px_i, py] = w_hi if px_i < 28 else w_mid
            elif py >= 35 or px_i >= 34:
                px[px_i, py] = w_sh
            elif (px_i + py * 3) % 7 == 0:
                px[px_i, py] = w_sh

    # Corner L-brackets & vertical riveted bronze straps on lower chest
    for sx0, sx1 in ((9, 13), (34, 38)):
        d.rectangle([sx0, 22, sx1, 38], fill=br_mid, outline=ink)
        d.line([(sx0 + 1, 23), (sx0 + 1, 37)], fill=br_hi)
        d.line([(sx1 - 1, 23), (sx1 - 1, 37)], fill=br_sh)
        for ry in (25, 30, 35):
            px[sx0 + 2, ry] = br_sp
            px[sx0 + 2, ry + 1] = br_sh
    # Horizontal bronze waist trim
    d.rectangle([9, 22, 38, 24], fill=br_mid, outline=ink)
    d.line([(10, 23), (37, 23)], fill=br_hi)
    d.rectangle([9, 36, 38, 38], fill=br_sh, outline=ink)
    d.line([(10, 37), (36, 37)], fill=br_mid)

    if not opened:
        # 3a. Arched curved dome lid (closed) y = 11..22
        d.polygon([(9, 22), (10, 15), (14, 11), (33, 11), (37, 15), (38, 22)], fill=w_hi, outline=ink)
        for py in range(12, 22):
            x_l = 10 if py >= 15 else 14 - (py - 11)
            x_r = 37 if py >= 15 else 33 + (py - 11)
            for px_i in range(x_l, x_r + 1):
                if py <= 13:
                    px[px_i, py] = (164, 108, 62, 255) if px_i < 30 else w_hi
                elif py in (16, 19):
                    px[px_i, py] = w_dk
                elif py >= 20 or px_i > 33:
                    px[px_i, py] = w_sh
                else:
                    px[px_i, py] = w_hi if py < 16 else w_mid
        # Vertical arched bronze straps over lid
        for sx0, sx1 in ((10, 14), (33, 37)):
            for py in range(12, 22):
                for px_i in range(sx0, sx1 + 1):
                    if px_i == sx0 or px_i == sx1:
                        px[px_i, py] = ink
                    elif px_i == sx0 + 1:
                        px[px_i, py] = br_sp if py <= 14 else br_hi
                    elif px_i == sx1 - 1:
                        px[px_i, py] = br_sh
                    else:
                        px[px_i, py] = br_hi if py <= 14 else br_mid
        # Ornate hammered-bronze Amber Gem Lock Plate centered at x=20..27, y=19..28
        d.rectangle([20, 19, 27, 28], fill=br_mid, outline=ink)
        d.line([(21, 20), (26, 20)], fill=br_sp)
        d.line([(21, 20), (21, 27)], fill=br_hi)
        d.line([(26, 21), (26, 27)], fill=br_sh)
        # Glowing faceted amber lock jewel
        d.rectangle([22, 22, 25, 26], fill=am_mid)
        d.rectangle([22, 22, 24, 24], fill=am_hi)
        px[23, 23] = am_w
        # Subtle golden sparkle motes hovering around unopened relic chest
        for sx, sy in ((15, 7), (34, 8), (24, 5)):
            px[sx, sy] = am_w
            for ddx, ddy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                px[sx + ddx, sy + ddy] = (255, 210, 96, 185)
    else:
        # 3b. Hinged lid swung back open + warm velvet interior glow!
        d.polygon([(10, 21), (12, 7), (35, 7), (37, 21)], fill=w_sh, outline=ink)
        d.rectangle([13, 9, 34, 19], fill=velvet, outline=ink)
        d.rectangle([14, 10, 33, 14], fill=velvet_sh)
        # Interior bronze rim of lid
        d.line([(12, 8), (35, 8)], fill=br_hi)
        d.line([(11, 20), (36, 20)], fill=br_mid)
        # Soft warm residual amber glow inside opened cavity
        d.rectangle([13, 18, 34, 22], fill=am_mid)
        d.rectangle([16, 19, 31, 21], fill=am_hi)
        d.line([(19, 20), (28, 20)], fill=am_w)
        # Empty brass latch clasp on front rim
        d.rectangle([21, 22, 26, 27], fill=br_mid, outline=ink)
        d.rectangle([22, 23, 25, 25], fill=br_sh)
        px[23, 23] = br_hi

    return img


def make_hd2d_tm_capsule_prop(tm_disc_32: Image.Image, size: int = 48) -> Image.Image:
    """Hand-crafted 48x48 HD-2D Floating Iridescent Holo-TM Disc hovering above an ornate
    carved-basalt & bronze rune shrine cradle (ZERO 3D CylinderMesh/TorusMesh needed!)."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    px = img.load()

    ink = (20, 18, 24, 255)
    st_hi = (126, 134, 152, 255)
    st_mid = (84, 90, 108, 255)
    st_sh = (46, 50, 64, 255)
    br_sp = (255, 236, 152, 255)
    br_hi = (228, 174, 72, 255)
    br_mid = (168, 114, 44, 255)
    br_sh = (108, 66, 26, 255)
    cyn_hi = (188, 252, 255, 255)
    cyn_mid = (72, 212, 238, 255)

    # 1. Miniature carved basalt & bronze octagonal shrine cradle at bottom (y=32..45)
    d.polygon([(11, 38), (15, 34), (32, 34), (36, 38), (36, 43), (32, 46), (15, 46), (11, 43)], fill=st_mid, outline=ink)
    d.line([(15, 35), (32, 35)], fill=st_hi)
    d.rectangle([13, 41, 34, 44], fill=st_sh)
    # Bronze rune collar + glowing cyan energy lens on cradle
    d.polygon([(14, 34), (17, 31), (30, 31), (33, 34), (30, 37), (17, 37)], fill=br_mid, outline=ink)
    d.line([(17, 32), (30, 32)], fill=br_hi)
    d.line([(19, 34), (28, 34)], fill=cyn_mid)
    d.line([(21, 34), (26, 34)], fill=cyn_hi)
    # Flanking bronze cradle prongs rising toward disc
    for lx in (13, 33):
        d.rectangle([lx, 26, lx + 2, 34], fill=br_mid, outline=ink)
        px[lx + 1, 27] = br_sp
        px[lx + 1, 29] = br_hi
        px[lx + 1, 32] = br_sh

    # 2. Subtle pixel beam rays between cradle and floating Holo-TM Disc
    for y in range(25, 33):
        a_beam = int(120 - (33 - y) * 10)
        for bx in range(19, 29):
            if (bx + y) % 2 == 0:
                px[bx, y] = (100, 232, 248, max(45, a_beam))

    # 3. Crisp Holo-TM Disc floating cleanly centered above cradle!
    disc_s = tm_disc_32.resize((28, 28), Image.Resampling.NEAREST)
    img.alpha_composite(disc_s, (10, 2))

    # 4. Crisp 4-point golden-cyan pixel sparkles framing the floating disc
    for sx, sy, col in ((8, 9, br_sp), (39, 11, cyn_hi), (24, 1, br_sp), (37, 23, br_hi)):
        px[sx, sy] = col
        for ddx, ddy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            if 0 <= sx + ddx < size and 0 <= sy + ddy < size and px[sx + ddx, sy + ddy][3] == 0:
                px[sx + ddx, sy + ddy] = (col[0], col[1], col[2], 165)

    return img


def make_hd2d_berry_basket(pear_b: Image.Image, round_b: Image.Image, cherry_b: Image.Image, size: int = 32) -> Image.Image:
    """32x32 HD-2D woven wicker basket overflowing with our hand-painted shaded berries."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    px = img.load()
    ink = (26, 18, 14, 255)
    w_hi = (212, 162, 92, 255)
    w_mid = (168, 116, 56, 255)
    w_sh = (118, 76, 34, 255)

    # Place mini hand-painted berries tucked into the basket top!
    b1 = round_b.resize((13, 13), Image.Resampling.LANCZOS)
    b2 = pear_b.resize((13, 13), Image.Resampling.LANCZOS)
    b3 = cherry_b.resize((13, 13), Image.Resampling.LANCZOS)
    img.alpha_composite(polish_pixel_art(b1, False), (4, 6))
    img.alpha_composite(polish_pixel_art(b2, False), (14, 5))
    img.alpha_composite(polish_pixel_art(b3, False), (9, 8))

    # Woven wicker basket front (y=17..29)
    d.polygon([(4, 17), (27, 17), (24, 29), (7, 29)], fill=w_mid, outline=ink)
    d.rectangle([3, 16, 28, 19], fill=w_hi, outline=ink)
    d.line([(4, 17), (27, 17)], fill=(238, 192, 118, 255))
    # Cross-hatch wicker weave texture
    for y in range(20, 29):
        xl = 5 + (y - 20) // 3
        xr = 26 - (y - 20) // 3
        for x in range(xl, xr + 1):
            if (x // 2 + y // 2) % 2 == 0:
                px[x, y] = w_hi if y < 25 else w_mid
            else:
                px[x, y] = w_sh
    return img


def make_hd2d_copper_kettle(size: int = 32) -> Image.Image:
    """32x32 HD-2D hammered-copper teapot/kettle with curved spout & arched wood handle (replaces 3D SphereMesh!)."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)
    ink = (26, 16, 14, 255)
    c_sp = (255, 224, 172, 255)
    c_hi = (232, 142, 74, 255)
    c_mid = (184, 96, 44, 255)
    c_sh = (122, 56, 26, 255)
    wood = (88, 52, 28, 255)
    wood_hi = (132, 82, 44, 255)

    # Arched handle
    d.arc([8, 4, 23, 19], 190, 350, fill=ink, width=3)
    d.arc([9, 5, 22, 18], 195, 345, fill=wood, width=1)
    px[14, 5] = wood_hi
    px[15, 5] = wood_hi
    px[16, 5] = wood_hi

    # Curved pouring spout on right
    d.polygon([(22, 20), (28, 14), (29, 15), (24, 24)], fill=c_mid, outline=ink)
    d.line([(23, 19), (27, 15)], fill=c_hi)

    # Rounded hammered copper kettle belly (shaded sphere!)
    cx, cy = 15.0, 21.0
    rx, ry = 8.5, 7.2
    for y in range(13, 30):
        for x in range(5, 26):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            r2 = dx * dx + dy * dy
            if r2 > 1.08:
                continue
            if r2 > 0.85 or y == 28:
                px[x, y] = ink
                continue
            nz = math.sqrt(max(0.0, 1.0 - min(1.0, r2)))
            ndotl = dx * -0.5 + dy * -0.55 + nz * 0.66
            if ndotl > 0.72:
                px[x, y] = c_sp
            elif ndotl > 0.34:
                px[x, y] = c_hi
            elif ndotl > -0.04:
                px[x, y] = c_mid
            else:
                px[x, y] = c_sh

    # Domed lid & brass finial knob
    d.ellipse([10, 12, 20, 16], fill=c_hi, outline=ink)
    d.rectangle([14, 9, 16, 12], fill=c_sp, outline=ink)
    img = add_pixel_glint(img, 11, 18, (255, 244, 212))
    return img


def make_hd2d_amber_heart(base_core: Image.Image, hue_deg: float, outline_col: Tuple[int, int, int, int] = (34, 18, 16, 255)) -> Image.Image:
    """32x32 HD-2D faceted translucent heart gemstone cradled in delicate hammered-bronze filigree."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = img.load()
    # Sculpted heart distance field with faceted crystal normal lighting
    for y in range(32):
        for x in range(32):
            # Normalized heart coords (y flipped)
            nx = (x - 15.5) / 10.5
            ny = -(y - 14.5) / 10.5
            # Classic smooth plump heart implicit curve: (x^2 + y^2 - 1)^3 - x^2 y^3 <= 0
            f = (nx * nx + ny * ny - 0.82) ** 3 - (nx * nx) * (ny ** 3) * 1.15
            if f > 0.14:
                continue
            if f > 0.0:
                px[x, y] = outline_col
                continue
            # Depth inside heart -> bevel facets
            depth = min(1.0, max(0.0, -f * 3.8))
            # Facet quantization for carved crystal look
            fx = round(nx * 2.5) / 2.5
            fy = round(ny * 2.5) / 2.5
            light = max(0.0, min(1.0, 0.56 - fx * 0.38 + fy * 0.36 + depth * 0.30))
            # Hue-shifted warm-to-cool crystal ramp
            h = ((hue_deg + (light - 0.5) * 26.0) % 360.0) / 360.0
            s = max(0.28, min(0.96, 0.94 - max(0.0, light - 0.72) * 1.4))
            v = max(0.32, min(1.0, 0.40 + light * 0.62))
            rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), 255)
    # Bronze filigree collar cradle at base & sides of heart gem
    br_hi = (238, 186, 84, 255)
    br_sh = (132, 82, 32, 255)
    for bx, by, bc in (
        (14, 25, br_hi), (15, 26, br_hi), (16, 26, br_hi), (17, 25, br_sh),
        (13, 24, br_hi), (18, 24, br_sh), (15, 27, br_sh), (16, 27, br_sh),
        (15, 7, br_hi), (16, 7, br_hi), (15, 8, br_sh), (16, 8, br_sh),
    ):
        px[bx, by] = bc
    img = add_pixel_glint(img, 11, 12, (255, 252, 232))
    return img


def make_hd2d_running_shoes(size: int = 32) -> Image.Image:
    """Hand-crafted 32x32 HD-2D crimson, ivory & hammered-gold explorer Running Shoes."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (26, 18, 22, 255)
    r_hi = (242, 88, 72, 255)
    r_mid = (198, 44, 42, 255)
    r_sh = (132, 24, 30, 255)
    iv_hi = (252, 246, 232, 255)
    iv_sh = (196, 184, 164, 255)
    g_hi = (248, 202, 86, 255)
    g_sh = (176, 118, 42, 255)
    # Back shoe (tucked slightly upper-left for 3/4 pair depth)
    d.polygon([(5, 13), (12, 9), (19, 13), (22, 18), (6, 19)], fill=r_sh, outline=ink)
    d.rectangle([5, 18, 22, 20], fill=iv_sh, outline=ink)
    # Front flagship shoe (3/4 profile)
    d.polygon([(8, 23), (8, 15), (14, 11), (18, 14), (24, 17), (28, 21), (28, 25), (8, 25)], fill=r_mid, outline=ink)
    # Upper highlight & padded ankle cuff
    d.polygon([(11, 13), (15, 12), (18, 15), (13, 16)], fill=iv_hi, outline=ink)
    d.line([(16, 16), (25, 20)], fill=r_hi, width=2)
    # Golden lightning/wing side stripe
    d.line([(13, 21), (20, 19), (24, 21)], fill=g_hi, width=2)
    d.line([(13, 22), (20, 20), (24, 22)], fill=g_sh, width=1)
    # Crisp white cushioned sole + dark tread
    d.rectangle([8, 24, 28, 27], fill=iv_hi, outline=ink)
    d.line([(9, 26), (27, 26)], fill=iv_sh)
    # White laces
    for lx, ly in ((18, 15), (20, 16), (22, 17)):
        img.putpixel((lx, ly), iv_hi)
    return add_pixel_glint(img, 14, 18, (255, 248, 212))


def make_hd2d_tide_raft(size: int = 32) -> Image.Image:
    """Hand-crafted 32x32 HD-2D lashed cedar expedition Tide Raft with billowing cream-amber sail."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = (24, 18, 16, 255)
    w_hi = (178, 120, 64, 255)
    w_mid = (132, 82, 42, 255)
    w_sh = (84, 48, 24, 255)
    s_hi = (252, 244, 222, 255)
    s_mid = (224, 204, 166, 255)
    s_sh = (172, 148, 112, 255)
    rope = (222, 182, 98, 255)
    water = (68, 178, 218, 255)
    # Mast pole
    d.rectangle([15, 5, 17, 22], fill=w_mid, outline=ink)
    # Billowing canvas sail with amber stripe
    d.polygon([(16, 6), (26, 11), (24, 19), (16, 18)], fill=s_hi, outline=ink)
    d.polygon([(17, 13), (25, 14), (24, 18), (17, 17)], fill=s_mid)
    d.line([(17, 11), (25, 12)], fill=(232, 146, 48, 255), width=2)
    d.line([(23, 12), (23, 18)], fill=s_sh)
    # Lashed cedar log raft deck
    d.polygon([(4, 23), (10, 19), (27, 19), (22, 26), (4, 26)], fill=w_mid, outline=ink)
    for ly in (21, 23, 25):
        d.line([(6, ly), (24, ly)], fill=w_hi if ly == 21 else w_sh)
    # Rope lashings & cresting turquoise wave underneath
    d.line([(9, 20), (9, 25)], fill=rope)
    d.line([(20, 20), (20, 25)], fill=rope)
    d.line([(3, 27), (10, 26), (17, 28), (24, 26), (29, 27)], fill=water, width=2)
    return img


def make_hd2d_gear_sprocket(size: int = 32) -> Image.Image:
    """32x32 HD-2D antique hammered-brass Amber-Drive Sprocket with beveled spokes & glowing amber core."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    cx, cy = (size - 1) / 2.0, (size - 1) / 2.0
    ink = (28, 20, 14, 255)
    b_sp = (255, 238, 160, 255)
    b_hi = (234, 180, 74, 255)
    b_mid = (182, 124, 46, 255)
    b_sh = (118, 72, 26, 255)
    am_hi = (255, 214, 92, 255)
    am_mid = (236, 132, 28, 255)

    for y in range(size):
        for x in range(size):
            dx, dy = x - cx, y - cy
            r = math.sqrt(dx * dx + dy * dy)
            ang = math.atan2(dy, dx)
            # 8 sculpted sprocket teeth
            tooth = 2.6 * max(0.0, math.cos(ang * 8.0))
            outer = 10.6 + tooth
            if r > outer + 1.1:
                continue
            # Hollow cutouts between 4 spokes
            spoke = abs(math.cos(ang * 2.0)) > 0.32 and abs(math.sin(ang * 2.0)) > 0.32
            if 4.2 < r < 7.8 and spoke:
                if r < 5.0 or r > 7.1:
                    px[x, y] = ink
                continue
            if r > outer or (3.2 < r <= 4.1):
                px[x, y] = ink
                continue
            if r <= 3.2:
                # Glowing amber drive gem hub
                px[x, y] = am_hi if (dx + dy < 0.8) else am_mid
                continue
            # Directional metallic bevel lighting
            nd = (-dx * 0.6 - dy * 0.7) / max(1.0, r)
            if nd > 0.55:
                px[x, y] = b_sp
            elif nd > 0.12:
                px[x, y] = b_hi
            elif nd > -0.35:
                px[x, y] = b_mid
            else:
                px[x, y] = b_sh
    return add_pixel_glint(img, 14, 14, (255, 252, 224))


def make_hd2d_fused_relic(img_a: Image.Image, img_b: Image.Image, aura_rgb: Tuple[int, int, int]) -> Image.Image:
    """Compose a bespoke 32x32 Phase-5 Fused Relic by interlocking its two ingredient relics
    inside a radiant hammered-gold & elemental fusion crest aura (zero flat boxes!)."""
    canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = canvas.load()
    ar, ag, ab = aura_rgb
    # Subtle faceted diamond-crest golden-elemental halo backing
    for y in range(32):
        for x in range(32):
            dx, dy = abs(x - 15.5), abs(y - 15.5)
            md = dx + dy
            if md <= 13.5:
                if md >= 12.2:
                    px[x, y] = (32, 24, 28, 255)
                elif md >= 11.0:
                    px[x, y] = (232, 182, 78, 255) if (x + y < 31) else (142, 92, 36, 255)
                else:
                    fade = 1.0 - (md / 11.5) * 0.55
                    px[x, y] = (
                        int(min(255, ar * fade * 0.55 + 24)),
                        int(min(255, ag * fade * 0.55 + 22)),
                        int(min(255, ab * fade * 0.55 + 32)),
                        255,
                    )
    sa = polish_pixel_art(img_a.resize((19, 19), Image.Resampling.LANCZOS), False)
    sb = polish_pixel_art(img_b.resize((19, 19), Image.Resampling.LANCZOS), False)
    canvas.alpha_composite(sa, (2, 3))
    canvas.alpha_composite(sb, (11, 10))
    canvas = add_pixel_glint(canvas, 15, 6, (255, 252, 225))
    canvas = add_pixel_glint(canvas, 25, 16, (min(255, ar + 80), min(255, ag + 80), min(255, ab + 80)))
    return canvas


def make_hd2d_orig_plaque(species_id: str) -> Optional[Image.Image]:
    """Frame an original Amber Epoch creature from assets/sprites/icons/<id>.png inside an ornate
    carved dark-obsidian & hammered-gold museum plaque matching plaque_orig_quetzalquaza.png!"""
    sp_path = SPECIES_ICONS_DIR / f"{species_id}.png"
    if not sp_path.exists():
        return None
    sp = Image.open(sp_path).convert("RGBA")
    bbox = sp.getbbox()
    if bbox:
        sp = sp.crop(bbox)
    canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    ink = (20, 16, 20, 255)
    g_sp = (255, 232, 144, 255)
    g_hi = (224, 168, 66, 255)
    g_mid = (166, 112, 42, 255)
    g_sh = (102, 64, 26, 255)
    bg_top = (36, 42, 58, 255)
    bg_bot = (22, 24, 34, 255)

    # Ornate chamfered hammered-bronze frame
    d.rectangle([2, 2, 29, 29], fill=g_mid, outline=ink)
    d.line([(3, 3), (28, 3)], fill=g_hi)
    d.line([(3, 3), (3, 28)], fill=g_hi)
    d.line([(4, 28), (28, 28)], fill=g_sh)
    d.line([(28, 4), (28, 28)], fill=g_sh)
    # Recessed dark-obsidian plaque velvet backing
    d.rectangle([5, 5, 26, 26], fill=bg_bot, outline=ink)
    d.rectangle([6, 6, 25, 16], fill=bg_top)
    # Corner gold studs
    for cx, cy in ((3, 3), (28, 3), (3, 28), (28, 28)):
        canvas.putpixel((cx, cy), g_sp)

    # Fit species portrait cleanly inside 20x20 inner window
    cw, ch = sp.size
    sc = min(20.0 / max(1, cw), 20.0 / max(1, ch))
    nw, nh = max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))
    sp_r = sp.resize((nw, nh), Image.Resampling.NEAREST)
    canvas.alpha_composite(sp_r, (6 + (20 - nw) // 2, 6 + (20 - nh) // 2))
    return canvas


def build_stocked_mart_shelves(icons: Dict[str, Image.Image]) -> None:
    """Replace the 3 crude flat-rectangle Tech-Mart shelf textures with rich 96x72 HD-2D
    stocked walnut display shelves featuring our real upgraded HD-2D items + glass sheen!"""
    def make_shelf_bg(w: int = 96, h: int = 72, backing: Tuple[int, int, int] = (46, 32, 24), rows_y: List[int] = [24, 46, 68]) -> Image.Image:
        im = Image.new("RGBA", (w, h), (*backing, 255))
        d = ImageDraw.Draw(im)
        ink = (26, 16, 12, 255)
        w_hi = (146, 94, 52, 255)
        w_mid = (104, 62, 34, 255)
        w_sh = (64, 36, 20, 255)
        # Subtle recessed vertical wood plank stripes in back panel
        for x in range(4, w - 4, 12):
            d.line([(x, 4), (x, h - 4)], fill=(max(0, backing[0] - 12), max(0, backing[1] - 10), max(0, backing[2] - 8), 255))
        # Outer cabinet frame
        d.rectangle([0, 0, w - 1, h - 1], outline=ink)
        d.rectangle([1, 1, w - 2, h - 2], outline=w_sh)
        d.rectangle([2, 2, w - 3, h - 3], outline=w_mid)
        # Horizontal shaded walnut shelves
        for ry in rows_y:
            d.rectangle([3, ry - 4, w - 4, ry], fill=w_mid, outline=ink)
            d.line([(4, ry - 3), (w - 5, ry - 3)], fill=w_hi)
            d.line([(4, ry - 1), (w - 5, ry - 1)], fill=w_sh)
            # Soft cast shadow underneath shelf
            if ry + 1 <= h - 4:
                d.rectangle([3, ry + 1, w - 4, min(h - 4, ry + 3)], fill=(max(0, backing[0] - 20), max(0, backing[1] - 16), max(0, backing[2] - 12), 255))
        return im

    def stamp_item(shelf: Image.Image, item_id: str, cx: int, bottom_y: int, sz: int = 18) -> None:
        src = icons.get(item_id)
        if src is None:
            return
        sp = src.resize((sz, sz), Image.Resampling.LANCZOS)
        sp = polish_pixel_art(sp, False)
        shelf.alpha_composite(sp, (cx - sz // 2, bottom_y - sz))

    # 1. mart_orbs_shelf.png (Illuminated dark-slate glass display case stocked with real HD-2D Poké Balls!)
    s_orb = make_shelf_bg(96, 72, backing=(30, 42, 58), rows_y=[25, 47, 68])
    orb_rows = [
        (21, ["poke_ball", "poke_ball", "premier_ball", "heal_ball"]),
        (43, ["great_ball", "net_ball", "dive_ball", "quick_ball"]),
        (64, ["ultra_ball", "dusk_ball", "timer_ball", "luxury_ball"]),
    ]
    for by, ids in orb_rows:
        for idx, bid in enumerate(ids):
            stamp_item(s_orb, bid, 15 + idx * 22, by, 17)
    # Subtle crisp diagonal glass showcase highlight streaks
    gl = Image.new("RGBA", (96, 72), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gl)
    gd.line([(16, 4), (4, 34)], fill=(220, 244, 255, 58), width=3)
    gd.line([(26, 4), (10, 44)], fill=(220, 244, 255, 36), width=2)
    gd.line([(82, 26), (62, 68)], fill=(220, 244, 255, 34), width=2)
    s_orb = Image.alpha_composite(s_orb, gl)
    s_orb.save(INTERIORS_DIR / "mart_orbs_shelf.png")

    # 2. mart_medicine_berries.png (Potions, Elixirs, Honey on top shelf; overflowing Berry crates on bottom!)
    s_med = make_shelf_bg(96, 72, backing=(54, 38, 28), rows_y=[33, 68])
    for idx, mid in enumerate(["potion", "super_potion", "hyper_potion", "max_potion", "revive"]):
        stamp_item(s_med, mid, 12 + idx * 18, 29, 19)
    for idx, bid in enumerate(["oran_sap_berry", "amber_sitrus_berry", "frost_cheri_berry", "sweet_amber_honey"]):
        stamp_item(s_med, bid, 14 + idx * 22, 64, 22)
    s_med.save(INTERIORS_DIR / "mart_medicine_berries.png")

    # 3. mart_field_gear.png (Repels, Escape Ropes, Paleo Rods, Amber Lures, Relic Cases!)
    s_gear = make_shelf_bg(96, 72, backing=(50, 36, 26), rows_y=[34, 68])
    for idx, gid in enumerate(["repel", "super_repel", "max_repel", "amber_lure"]):
        stamp_item(s_gear, gid, 15 + idx * 22, 30, 20)
    for idx, gid in enumerate(["escape_rope", "old_amber_chart", "good_paleo_rod", "amber_gourd_pail"]):
        stamp_item(s_gear, gid, 15 + idx * 22, 64, 22)
    s_gear.save(INTERIORS_DIR / "mart_field_gear.png")


# ------------------------------------------------------------------------------
# Main Upgrade Pipeline
# ------------------------------------------------------------------------------
def main() -> None:
    VISUAL_DIR.mkdir(parents=True, exist_ok=True)
    OVERWORLD_ITEMS_DIR.mkdir(parents=True, exist_ok=True)

    print("[1/5] Extracting 32 hand-painted HD-2D master sprites from Sheets B & E...")
    sheet_b = Image.open(SHEET_B_PATH).convert("RGB")
    sheet_e = Image.open(SHEET_E_PATH).convert("RGB")
    masters: Dict[str, Image.Image] = {}
    for r in range(4):
        for c in range(4):
            masters[SHEET_B_NAMES[r][c]] = extract_grid_cell(sheet_b, r, c, 4, 4, 32)
            masters[SHEET_E_NAMES[r][c]] = extract_grid_cell(sheet_e, r, c, 4, 4, 32)

    print("[2/5] Fetching official Pokemon pixel-art item bases from PokeAPI (cached)...")
    pokeapi = fetch_all_pokeapi()
    print(f"      Loaded {len(pokeapi)}/{len(POKEAPI_SLUGS_NEEDED)} official PokeAPI sprites.")

    def pk(slug: str, fallback_master: str = "astrolabe_orb") -> Image.Image:
        if slug in pokeapi:
            return normalize_pokeapi_sprite(pokeapi[slug], 32, warm_grade=True)
        return masters[fallback_master].copy()

    # Build complete master upgraded icon dictionary
    upgraded: Dict[str, Image.Image] = {}

    # === A. MEDICINE, RECOVERY, DRINKS, VITAMINS & FIELD SUPPLIES (Sheet B + Hue Shifts!) ===
    upgraded["potion"] = masters["potion"]
    upgraded["super_potion"] = masters["super_potion"]
    upgraded["hyper_potion"] = masters["hyper_potion"]
    upgraded["max_potion"] = masters["max_potion"]
    upgraded["full_restore"] = hsv_recolor(masters["max_potion"], hue_shift_deg=-130.0, sat_mult=1.12, val_mult=1.06)
    upgraded["full_heal"] = hsv_recolor(masters["potion"], target_hue_deg=46.0, sat_mult=1.10, val_mult=1.10)
    upgraded["antidote"] = masters["antidote"]
    upgraded["revive"] = masters["revive"]
    upgraded["max_revive"] = masters["max_revive"]
    upgraded["amber_elixir"] = masters["amber_elixir"]
    upgraded["amber_nectar"] = hsv_recolor(masters["amber_elixir"], hue_shift_deg=14.0, sat_mult=1.15, val_mult=1.04)
    upgraded["amber_tonic"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=38.0, sat_mult=1.12, val_mult=1.08)
    upgraded["thermal_nectar"] = hsv_recolor(masters["amber_elixir"], target_hue_deg=14.0, sat_mult=1.18, val_mult=1.02)
    upgraded["amber_lure"] = hsv_recolor(masters["amber_elixir"], target_hue_deg=26.0, sat_mult=1.20, val_mult=1.05)
    upgraded["super_amber_lure"] = hsv_recolor(masters["max_potion"], target_hue_deg=34.0, sat_mult=1.15, val_mult=1.08)
    upgraded["fresh_water"] = masters["fresh_water"]
    upgraded["soda_pop"] = pk("soda-pop", "fresh_water")
    upgraded["amber_lemonade"] = hsv_recolor(masters["fresh_water"], target_hue_deg=44.0, sat_mult=1.28, val_mult=1.06)
    upgraded["rare_candy"] = masters["rare_candy"]
    upgraded["exp_candy_s"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=186.0, sat_mult=1.05, val_mult=1.05).resize((26, 26), Image.Resampling.LANCZOS)
    # Re-center smaller exp_candy_s
    c_s = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    c_s.alpha_composite(polish_pixel_art(upgraded["exp_candy_s"], False), (3, 3))
    upgraded["exp_candy_s"] = c_s
    upgraded["exp_candy_m"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=145.0, sat_mult=1.10, val_mult=1.04)
    upgraded["exp_candy_l"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=36.0, sat_mult=1.16, val_mult=1.05)
    upgraded["exp_candy_xl"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=284.0, sat_mult=1.18, val_mult=1.06)
    upgraded["escape_rope"] = masters["escape_rope"]
    upgraded["repel"] = masters["repel"]
    upgraded["super_repel"] = hsv_recolor(masters["repel"], target_hue_deg=208.0, sat_mult=1.12, val_mult=1.06)
    upgraded["max_repel"] = hsv_recolor(masters["repel"], target_hue_deg=42.0, sat_mult=1.14, val_mult=1.10)
    upgraded["scent_repel"] = hsv_recolor(masters["repel"], target_hue_deg=142.0, sat_mult=1.08, val_mult=1.06)
    upgraded["sweet_amber_honey"] = masters["sweet_amber_honey"]
    upgraded["spiced_honey_bait"] = hsv_recolor(masters["sweet_amber_honey"], target_hue_deg=16.0, sat_mult=1.22, val_mult=0.98)
    upgraded["nature_mint"] = masters["nature_mint"]
    upgraded["jungle_herb"] = pk("revival-herb", "nature_mint")
    upgraded["rich_volcanic_mulch"] = pk("rich-mulch", "prison_urn")

    # 6 Vitamins (all sculpted vintage apothecary tonic bottles with distinct vibrant color coding!)
    upgraded["hp_up"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=352.0, sat_mult=1.20, val_mult=1.08)
    upgraded["protein"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=24.0, sat_mult=1.18, val_mult=1.06)
    upgraded["iron"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=214.0, sat_mult=0.85, val_mult=1.12)
    upgraded["calcium"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=192.0, sat_mult=1.18, val_mult=1.10)
    upgraded["zinc"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=278.0, sat_mult=1.12, val_mult=1.08)
    upgraded["carbos"] = hsv_recolor(masters["vitamin_bottle"], target_hue_deg=134.0, sat_mult=1.14, val_mult=1.08)

    # === B. ALL 18 ELEMENTAL HOLODISC TMs (Sheet E Holo-TM Disc hue-shifted per element!) ===
    tm_hues: Dict[str, Tuple[Optional[float], float, float]] = {
        "tm_normal":   (38.0,  0.32, 1.08),
        "tm_fire":     (14.0,  1.28, 1.04),
        "tm_water":    (208.0, 1.24, 1.04),
        "tm_grass":    (122.0, 1.18, 1.02),
        "tm_electric": (50.0,  1.32, 1.12),
        "tm_ice":      (184.0, 1.16, 1.12),
        "tm_fighting": (6.0,   1.22, 0.96),
        "tm_poison":   (286.0, 1.20, 1.00),
        "tm_ground":   (32.0,  1.06, 0.96),
        "tm_flying":   (222.0, 0.88, 1.10),
        "tm_psychic":  (332.0, 1.22, 1.06),
        "tm_bug":      (82.0,  1.18, 1.04),
        "tm_rock":     (40.0,  0.76, 0.92),
        "tm_ghost":    (264.0, 1.14, 0.94),
        "tm_dragon":   (244.0, 1.24, 1.02),
        "tm_dark":     (252.0, 0.50, 0.72),
        "tm_steel":    (210.0, 0.28, 1.10),
        "tm_fairy":    (326.0, 0.96, 1.12),
    }
    for tm_id, (th, ts, tv) in tm_hues.items():
        upgraded[tm_id] = hsv_recolor(
            masters["tm_disc_base"],
            target_hue_deg=th,
            sat_mult=ts,
            val_mult=tv,
            preserve_neutral_sat_below=0.10,
            min_luma_recolor=0.18,
        )

    # === C. ALL 13 BERRIES (Hand-painted Sheet E Pear / Round / Cherry Berry Bases!) ===
    upgraded["amber_sitrus_berry"] = masters["pear_berry_base"]
    upgraded["sitrus_berry"] = hsv_recolor(masters["pear_berry_base"], hue_shift_deg=8.0, sat_mult=1.08, val_mult=1.04)
    upgraded["qualot_berry"] = hsv_recolor(masters["pear_berry_base"], hue_shift_deg=-16.0, sat_mult=1.15, val_mult=1.02)
    upgraded["grepa_berry"] = hsv_recolor(masters["pear_berry_base"], hue_shift_deg=14.0, sat_mult=1.18, val_mult=1.06)
    upgraded["oran_sap_berry"] = masters["round_berry_base"]
    upgraded["kelpsy_berry"] = hsv_recolor(masters["round_berry_base"], hue_shift_deg=-18.0, sat_mult=1.05, val_mult=1.06)
    upgraded["hondew_berry"] = hsv_recolor(masters["round_berry_base"], target_hue_deg=108.0, sat_mult=1.05, val_mult=1.06)
    upgraded["lum_amber_berry"] = hsv_recolor(masters["round_berry_base"], target_hue_deg=92.0, sat_mult=1.12, val_mult=1.08)
    upgraded["swift_salac_berry"] = hsv_recolor(masters["round_berry_base"], target_hue_deg=176.0, sat_mult=1.14, val_mult=1.08)
    upgraded["pomeg_berry"] = hsv_recolor(masters["round_berry_base"], target_hue_deg=354.0, sat_mult=1.16, val_mult=1.02)
    upgraded["tamato_berry"] = hsv_recolor(masters["round_berry_base"], target_hue_deg=14.0, sat_mult=1.22, val_mult=1.04)
    upgraded["frost_cheri_berry"] = masters["cherry_berry_base"]
    upgraded["cinder_pecha_berry"] = hsv_recolor(masters["cherry_berry_base"], target_hue_deg=336.0, sat_mult=0.92, val_mult=1.08)

    # === D. ALL COMPETITIVE HELD RELICS & GEAR (Official PokeAPI + Sheet E + Bespoke!) ===
    upgraded["leftovers"] = pk("leftovers")
    upgraded["life_orb"] = pk("life-orb")
    upgraded["focus_sash"] = pk("focus-sash")
    upgraded["assault_vest"] = pk("assault-vest")
    upgraded["choice_band"] = pk("choice-band")
    upgraded["choice_specs"] = pk("choice-specs")
    upgraded["choice_scarf"] = pk("choice-scarf")
    upgraded["rocky_helmet"] = pk("rocky-helmet")
    upgraded["heavy_duty_boots"] = pk("heavy-duty-boots")
    upgraded["scope_lens"] = pk("scope-lens")
    upgraded["ability_capsule"] = pk("ability-capsule")
    upgraded["ability_patch"] = pk("ability-patch")
    upgraded["eviolite"] = pk("eviolite")
    upgraded["everstone"] = pk("everstone")
    upgraded["damp_rock"] = pk("damp-rock")
    upgraded["heat_rock"] = pk("heat-rock")
    upgraded["smooth_rock"] = pk("smooth-rock")
    upgraded["light_clay"] = pk("light-clay")
    upgraded["macho_brace"] = pk("macho-brace")
    upgraded["weakness_policy"] = pk("weakness-policy")
    upgraded["clear_amulet"] = pk("clear-amulet")
    upgraded["booster_energy"] = pk("booster-energy")
    upgraded["razor_claw"] = pk("razor-claw")
    upgraded["shed_shell"] = pk("shed-shell")
    upgraded["terrain_extender"] = pk("terrain-extender")
    upgraded["lucky_egg"] = pk("lucky-egg")
    upgraded["amulet_coin"] = pk("amulet-coin")
    upgraded["destiny_knot"] = masters["fate_knot"]
    upgraded["conduit_knot"] = hsv_recolor(masters["fate_knot"], target_hue_deg=194.0, sat_mult=1.14, val_mult=1.08)

    # Bespoke Amber Epoch Paleo-Tech & Superboss Held Relics (ZERO flat boxes/diamonds!)
    upgraded["amber_heart"] = make_hd2d_amber_heart(masters["astrolabe_orb"], 34.0)
    upgraded["apex_heart"] = make_hd2d_amber_heart(masters["astrolabe_orb"], 352.0)
    upgraded["molten_core"] = make_hd2d_amber_heart(masters["astrolabe_orb"], 14.0)
    upgraded["volcanic_core"] = pk("magma-stone", "evo_stone_base")
    upgraded["primal_fang"] = hsv_recolor(pk("dragon-fang"), target_hue_deg=32.0, sat_mult=1.18, val_mult=1.06, warm_gold_tint=(255, 196, 88), tint_strength=0.18)
    upgraded["amber_claw"] = hsv_recolor(pk("razor-claw"), target_hue_deg=34.0, sat_mult=1.22, val_mult=1.08, preserve_neutral_sat_below=0.04, warm_gold_tint=(248, 172, 54), tint_strength=0.45)
    upgraded["chrono_capacitor"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=192.0, sat_mult=1.12, val_mult=1.06)
    upgraded["apex_scarf"] = hsv_recolor(pk("choice-scarf"), target_hue_deg=12.0, sat_mult=1.24, val_mult=1.05)
    upgraded["geyser_feather"] = masters["plume_feather"]
    upgraded["lunar_feather"] = hsv_recolor(masters["plume_feather"], target_hue_deg=262.0, sat_mult=0.92, val_mult=1.08)
    upgraded["resonance_amp"] = pk("metronome", "astrolabe_orb")
    upgraded["suppressor_armor"] = masters["crest_shield"]
    upgraded["suppressor_plate"] = hsv_recolor(masters["crest_shield"], target_hue_deg=258.0, sat_mult=0.88, val_mult=0.92)
    upgraded["shadow_mantle"] = hsv_recolor(pk("covert-cloak"), target_hue_deg=274.0, sat_mult=1.12, val_mult=0.92)
    upgraded["dragons_cape"] = hsv_recolor(pk("covert-cloak"), target_hue_deg=354.0, sat_mult=1.28, val_mult=1.04)
    upgraded["grand_accord_crown"] = pk("relic-crown", "bronze_medallion")
    upgraded["grand_champions_seal"] = masters["bronze_medallion"]
    upgraded["summit_crest"] = pk("leaders-crest", "crest_shield")
    upgraded["monarchs_band"] = pk("relic-band", "bronze_medallion")
    upgraded["kanto_badge_case"] = masters["badge_case"]
    upgraded["apex_emblem_case"] = hsv_recolor(masters["badge_case"], hue_shift_deg=16.0, sat_mult=1.10, val_mult=1.04)
    upgraded["arcade_token_case"] = hsv_recolor(masters["badge_case"], hue_shift_deg=-24.0, sat_mult=1.12, val_mult=1.06)
    upgraded["sinnoh_mythic_slate"] = pk("scroll-of-waters", "odd_keystone")
    upgraded["starlight_tablet"] = pk("scroll-of-darkness", "odd_keystone")
    upgraded["meteorite_core"] = pk("meteorite", "astrolabe_orb")
    upgraded["trophy_plaque"] = hsv_recolor(masters["bronze_medallion"], hue_shift_deg=-10.0, sat_mult=1.18, val_mult=1.06)
    upgraded["outpost_unlock"] = masters["map_compass"]
    upgraded["old_amber_chart"] = hsv_recolor(masters["map_compass"], hue_shift_deg=10.0, sat_mult=1.08, val_mult=1.02)
    upgraded["accord_prism"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=156.0, sat_mult=1.20, val_mult=1.10)
    upgraded["ultranecrozium_z"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=46.0, sat_mult=1.22, val_mult=1.14, preserve_neutral_sat_below=0.06, warm_gold_tint=(255, 224, 92), tint_strength=0.30)
    upgraded["ultranecrozium_relic"] = add_pixel_glint(hsv_recolor(masters["max_revive"], hue_shift_deg=24.0, sat_mult=1.18, val_mult=1.12), 16, 16, (255, 255, 240))

    # === E. EVOLUTION STONES, SHARDS, CORES & ELEMENTAL RELICS (Sheet E Evo Stone + PokeAPI!) ===
    upgraded["amber_catalyst"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=38.0, sat_mult=1.22, val_mult=1.10)
    upgraded["ember_relic"] = pk("fire-stone", "evo_stone_base")
    upgraded["tidal_relic"] = pk("water-stone", "evo_stone_base")
    upgraded["canopy_relic"] = masters["evo_stone_base"]
    upgraded["cryo_shard"] = pk("ice-stone", "evo_stone_base")
    upgraded["storm_glass_prism"] = pk("thunder-stone", "evo_stone_base")
    upgraded["sky_stone"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=198.0, sat_mult=1.15, val_mult=1.12)
    upgraded["deep_core_stone"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=16.0, sat_mult=1.24, val_mult=1.02)
    upgraded["amber_shard"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=36.0, sat_mult=1.26, val_mult=1.06)
    upgraded["ember_shard"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=10.0, sat_mult=1.28, val_mult=1.04)
    upgraded["damp_amber_shard"] = hsv_recolor(masters["exp_candy_crystal"], target_hue_deg=196.0, sat_mult=1.18, val_mult=1.08)
    upgraded["charred_relic"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=8.0, sat_mult=1.26, val_mult=0.92)
    upgraded["conductive_core"] = pk("electirizer", "astrolabe_orb")
    upgraded["sonic_breaker"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=26.0, sat_mult=1.22, val_mult=1.06)
    upgraded["sun_forged_relic"] = pk("sun-stone", "bronze_medallion")
    upgraded["synapse_shard"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=288.0, sat_mult=1.24, val_mult=1.08)
    upgraded["synapse_dampener"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=212.0, sat_mult=1.14, val_mult=1.05)
    upgraded["hive_mind_master_emblem"] = hsv_recolor(masters["bronze_medallion"], target_hue_deg=284.0, sat_mult=1.18, val_mult=1.06)
    upgraded["rift_biomass"] = hsv_recolor(masters["evo_stone_base"], target_hue_deg=162.0, sat_mult=1.26, val_mult=1.06)
    upgraded["prime_amber"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=36.0, sat_mult=1.16, val_mult=1.08)
    upgraded["amber_relic"] = masters["astrolabe_orb"]
    upgraded["obsidian_lens"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=274.0, sat_mult=1.15, val_mult=0.92)
    upgraded["epoch_orb"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=258.0, sat_mult=1.18, val_mult=1.06)
    upgraded["abyssal_tide_orb"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=214.0, sat_mult=1.22, val_mult=1.04)
    upgraded["canopy_orb"] = hsv_recolor(masters["astrolabe_orb"], target_hue_deg=134.0, sat_mult=1.18, val_mult=1.05)

    # === F. ALL FOSSILS & TREASURES (Official PokeAPI Fossils + Amber Warm Grading!) ===
    upgraded["ammonite_coil_fossil"] = pk("helix-fossil")
    upgraded["spiral_fossil"] = hsv_recolor(pk("helix-fossil"), hue_shift_deg=12.0, sat_mult=1.12, val_mult=1.05)
    upgraded["rare_fossil"] = hsv_recolor(pk("helix-fossil"), target_hue_deg=40.0, sat_mult=1.26, val_mult=1.10)
    upgraded["dome_fossil"] = pk("dome-fossil")
    upgraded["jaw_fossil"] = pk("jaw-fossil")
    upgraded["tyrant_skull_fossil"] = pk("skull-fossil")
    upgraded["sail_fossil"] = pk("sail-fossil")
    upgraded["plume_fossil"] = pk("plume-fossil")
    upgraded["storm_wing_fossil"] = pk("fossilized-bird", "plume-fossil")
    upgraded["amber_claw_fossil"] = pk("claw-fossil")
    upgraded["raptor_amber_fossil"] = hsv_recolor(pk("claw-fossil"), target_hue_deg=30.0, sat_mult=1.24, val_mult=1.06)
    upgraded["blade_fossil"] = pk("root-fossil")
    upgraded["crest_fossil"] = pk("cover-fossil")
    upgraded["crest_storm_fossil"] = pk("fossilized-drake", "cover-fossil")
    upgraded["basalt_crest_fossil"] = pk("fossilized-dino", "armor-fossil")
    upgraded["horn_iron_fossil"] = pk("fossilized-fish", "skull-fossil")
    upgraded["shield_basalt_fossil"] = pk("armor-fossil")
    upgraded["tectonic_plate_fossil"] = pk("peat-block", "armor-fossil")
    upgraded["focus_fossil"] = pk("old-amber")
    upgraded["amber_mosquito"] = hsv_recolor(pk("old-amber"), hue_shift_deg=-4.0, sat_mult=1.22, val_mult=1.08)
    upgraded["fossilized_sap_chunk"] = hsv_recolor(pk("big-nugget"), target_hue_deg=34.0, sat_mult=1.22, val_mult=1.06)

    # === G. KEY ITEMS, CHARMS, SPLICERS & TOOLS (Official PokeAPI + Sheet E + Bespoke!) ===
    upgraded["shiny_charm"] = pk("shiny-charm", "max_revive")
    upgraded["relic_finder_charm"] = pk("catching-charm", "revive")
    upgraded["prismatic_amber_charm"] = pk("glimmering-charm", "max_revive")
    upgraded["dna_splicers"] = pk("dna-splicers")
    upgraded["amber_splicer"] = hsv_recolor(pk("dna-splicers"), target_hue_deg=36.0, sat_mult=1.24, val_mult=1.08)
    upgraded["prime_splicer"] = hsv_recolor(pk("dna-splicers"), target_hue_deg=278.0, sat_mult=1.18, val_mult=1.06)
    upgraded["helix_reverser"] = hsv_recolor(pk("dna-splicers"), target_hue_deg=182.0, sat_mult=1.20, val_mult=1.08)
    upgraded["resin_extractor"] = hsv_recolor(pk("dna-splicers"), target_hue_deg=126.0, sat_mult=1.16, val_mult=1.06)
    upgraded["n_solarizer"] = add_pixel_glint(hsv_recolor(masters["astrolabe_orb"], target_hue_deg=24.0, sat_mult=1.28, val_mult=1.08), 16, 16, (255, 244, 180))
    upgraded["n_lunarizer"] = add_pixel_glint(hsv_recolor(masters["astrolabe_orb"], target_hue_deg=232.0, sat_mult=1.18, val_mult=1.02), 16, 16, (210, 232, 255))
    upgraded["reins_of_unity"] = pk("reins-of-unity", "fate_knot")
    upgraded["reveal_glass"] = pk("reveal-glass", "astrolabe_orb")
    upgraded["prison_bottle"] = masters["prison_urn"]
    upgraded["red_scale"] = pk("red-scale")
    upgraded["bicycle"] = pk("bicycle")
    upgraded["running_shoes"] = make_hd2d_running_shoes(32)
    upgraded["old_paleo_rod"] = pk("old-rod")
    upgraded["good_paleo_rod"] = pk("good-rod")
    upgraded["super_paleo_rod"] = pk("super-rod")
    upgraded["amber_gourd_pail"] = hsv_recolor(pk("wailmer-pail", "amber_elixir"), target_hue_deg=36.0, sat_mult=1.22, val_mult=1.06)
    upgraded["bone_flute"] = pk("poke-flute", "ornate_key")
    upgraded["mount_whistle"] = pk("blue-flute", "ornate_key")
    upgraded["apex_resonance_key"] = masters["ornate_key"]
    upgraded["amber_anchor"] = masters["forged_anchor"]
    upgraded["conduit_grapple"] = hsv_recolor(masters["forged_anchor"], target_hue_deg=194.0, sat_mult=1.16, val_mult=1.08)
    upgraded["cliff_claw"] = hsv_recolor(masters["forged_anchor"], hue_shift_deg=-18.0, sat_mult=1.12, val_mult=1.02)
    upgraded["amber_cutter"] = pk("black-augurite", "forged_anchor")
    upgraded["amber_drive_sprocket"] = make_hd2d_gear_sprocket(32)
    upgraded["challenger_beacon"] = pk("vs-seeker", "astrolabe_orb")
    upgraded["tidal_shell"] = pk("shoal-shell", "astrolabe_orb")
    upgraded["thermal_skimmer"] = pk("prism-scale", "evo_stone_base")
    upgraded["tide_raft"] = make_hd2d_tide_raft(32)

    # === H. POKÉ BALLS & CAPTURE ORBS (Crisp 32x32 Official + Shaded HD-2D Orbs!) ===
    if BALLS_DIR.is_dir():
        for bpath in sorted(BALLS_DIR.glob("*.png")):
            bid = bpath.stem
            bim = Image.open(bpath).convert("RGBA")
            upgraded[bid] = normalize_pokeapi_sprite(bim, 32, warm_grade=True)
    # Give classic poke_ball crisp crimson-and-ivory HD-2D shading (distinct from golden amber_orb!)
    upgraded["poke_ball"] = make_hd2d_pokeball(32, ("#FFA694", "#E63E38", "#B82228", "#74141C"), ("#FFFBF2", "#E6E0D6", "#B6AEA2"), "#1B1822", "#FFFDF4", "#FFA694", "classic")
    # Also ensure crisp HD-2D Amber Epoch Orb aliases (NO crude flat ovals like old master_orb!)
    upgraded["amber_orb"] = make_hd2d_pokeball(32, ("#FFF2A2", "#FFB842", "#E28422", "#9A4812"), ("#FFF9EC", "#E8DFCE", "#B8AC96"), "#241D1B", "#FFFDF4", "#FFE47C", "amber")
    upgraded["great_orb"] = upgraded.get("great_ball", make_hd2d_pokeball(32, ("#7EC4FF", "#3A84E8", "#2058B8", "#123274"), ("#FFF9EC", "#E4E0D8", "#B4B0A8"), "#1B1E28", "#FFFDF4", "#E63B32", "great"))
    upgraded["ultra_orb"] = upgraded.get("ultra_ball", make_hd2d_pokeball(32, ("#5A5E6C", "#383C48", "#242630", "#14161E"), ("#FFF9EC", "#E4E0D8", "#B4B0A8"), "#181A22", "#FFFDF4", "#F6C832", "ultra"))
    upgraded["master_orb"] = upgraded.get("master_ball", make_hd2d_pokeball(32, ("#D284FF", "#9A42E0", "#6E24B2", "#421270"), ("#FFF9EC", "#E4E0D8", "#B4B0A8"), "#181622", "#FFFDF4", "#F05AA8", "master"))
    upgraded["apex_orb"] = upgraded.get("master_ball", upgraded["master_orb"])
    upgraded["beast_orb"] = upgraded.get("beast_ball", upgraded["ultra_orb"])
    upgraded["chrono_orb"] = upgraded.get("timer_ball", upgraded["ultra_orb"])
    upgraded["dusk_orb"] = upgraded.get("dusk_ball", upgraded["ultra_orb"])
    upgraded["heavy_orb"] = upgraded.get("heavy_ball", upgraded["great_orb"])
    upgraded["lure_orb"] = upgraded.get("lure_ball", upgraded["great_orb"])
    upgraded["nest_orb"] = upgraded.get("nest_ball", upgraded["great_orb"])
    upgraded["quick_orb"] = upgraded.get("quick_ball", upgraded["great_orb"])

    # === I. 6 NEW PHASE-5 FUSED RELICS (No more missing icons!) ===
    upgraded["aegis_root"] = make_hd2d_fused_relic(upgraded["leftovers"], upgraded["focus_sash"], (118, 240, 168))
    upgraded["apex_fang_lens"] = make_hd2d_fused_relic(upgraded["primal_fang"], upgraded["scope_lens"], (255, 158, 68))
    upgraded["chrono_treads"] = make_hd2d_fused_relic(upgraded["chrono_capacitor"], upgraded["heavy_duty_boots"], (90, 232, 255))
    upgraded["volcanic_carapace"] = make_hd2d_fused_relic(upgraded["assault_vest"], upgraded["rocky_helmet"], (240, 138, 75))
    upgraded["storm_capacitor"] = make_hd2d_fused_relic(upgraded["choice_scarf"], upgraded["conductive_core"], (255, 224, 90))
    upgraded["sovereign_heart"] = make_hd2d_fused_relic(upgraded["amber_heart"], upgraded["life_orb"], (255, 100, 120))

    # === J. ALL 13 ORIGINAL LEGENDARY PLAQUES (plaque_orig_*) ===
    orig_species = [
        "accordia", "aetherwing", "ambrix", "bronzolith", "chicxulux", "fulguiraptor",
        "glaciopleur", "kretaclaw", "mireloth", "ochregeist", "pyrotitan", "sylvasaur", "zephyrodon",
    ]
    for sp_id in orig_species:
        pl = make_hd2d_orig_plaque(sp_id)
        if pl is not None:
            upgraded[f"plaque_orig_{sp_id}"] = pl

    print(f"[3/5] Writing {len(upgraded)} upgraded HD-2D UI item icons to assets/ui/icons/ & assets/icons/relics/...")
    written = 0
    for item_id, im in sorted(upgraded.items()):
        if item_id in KEEP_UNTOUCHED:
            continue
        out_p = ICONS_DIR / f"{item_id}.png"
        im.save(out_p)
        written += 1

    # Sync all 12 legacy assets/icons/relics/*.png with their upgraded 32x32 HD-2D counterparts!
    relic_synced = 0
    for rpath in sorted(LEGACY_RELICS_DIR.glob("*.png")):
        rid = rpath.stem
        if rid in upgraded:
            upgraded[rid].save(rpath)
            relic_synced += 1

    # Check if ANY existing icon in assets/ui/icons/ was missed!
    all_existing = {p.stem for p in ICONS_DIR.glob("*.png")}
    missed = sorted(all_existing - set(upgraded.keys()) - KEEP_UNTOUCHED)
    print(f"      Written {written} UI icons, synced {relic_synced} legacy relic icons. Untouched AAA: {len(KEEP_UNTOUCHED)}. Missed: {missed}")

    print("[4/5] Building HD-2D Overworld & Interior 3D Item Billboards + Stocked Tech-Mart Shelves...")
    # Overworld & Interior HD-2D Item Billboards (replacing ALL 3D primitive item meshes!)
    make_hd2d_pokeball(
        32, ("#FFF2A2", "#FFB842", "#E28422", "#9A4812"), ("#FFF9EC", "#E8DFCE", "#B8AC96"), "#241D1B", "#FFFDF4", "#FFE47C", "amber"
    ).save(OVERWORLD_ITEMS_DIR / "item_ball_amber.png")
    make_hd2d_pokeball(
        32, ("#FFA694", "#E63E38", "#B82228", "#74141C"), ("#FFFBF2", "#E6E0D6", "#B6AEA2"), "#1B1822", "#FFFDF4", "#FFA694", "classic"
    ).save(OVERWORLD_ITEMS_DIR / "item_ball_pokeball.png")
    make_hd2d_pokeball(
        32, ("#7EC4FF", "#3A84E8", "#2058B8", "#123274"), ("#FFFBF2", "#E6E0D6", "#B6AEA2"), "#1B1E28", "#FFFDF4", "#E63B32", "great"
    ).save(OVERWORLD_ITEMS_DIR / "item_ball_great.png")
    make_hd2d_pokeball(
        32, ("#5A5E6C", "#383C48", "#242630", "#14161E"), ("#FFFBF2", "#E6E0D6", "#B6AEA2"), "#181A22", "#FFFDF4", "#F6C832", "ultra"
    ).save(OVERWORLD_ITEMS_DIR / "item_ball_ultra.png")

    make_hd2d_tm_capsule_prop(masters["tm_disc_base"], 48).save(PROPS_DIR / "tm_capsule_relic.png")
    make_hd2d_tm_capsule_prop(masters["tm_disc_base"], 48).save(OVERWORLD_ITEMS_DIR / "item_tm_capsule.png")
    make_hd2d_relic_chest(False, 48).save(PROPS_DIR / "relic_chest_closed.png")
    make_hd2d_relic_chest(True, 48).save(PROPS_DIR / "relic_chest_open.png")
    make_hd2d_relic_chest(False, 48).save(OVERWORLD_ITEMS_DIR / "item_relic_chest_closed.png")
    make_hd2d_relic_chest(True, 48).save(OVERWORLD_ITEMS_DIR / "item_relic_chest_open.png")

    upgraded["focus_fossil"].save(OVERWORLD_ITEMS_DIR / "item_fossil_amber.png")
    upgraded["amber_elixir"].save(OVERWORLD_ITEMS_DIR / "item_potion_flask.png")
    make_hd2d_berry_basket(masters["pear_berry_base"], masters["round_berry_base"], masters["cherry_berry_base"], 32).save(
        OVERWORLD_ITEMS_DIR / "item_berry_basket.png"
    )
    masters["astrolabe_orb"].save(OVERWORLD_ITEMS_DIR / "item_key_reliquary.png")
    upgraded["bone_flute"].save(OVERWORLD_ITEMS_DIR / "item_amber_flute.png")
    masters["odd_keystone"].save(OVERWORLD_ITEMS_DIR / "item_odd_keystone.png")
    make_hd2d_copper_kettle(32).save(OVERWORLD_ITEMS_DIR / "item_copper_kettle.png")
    # Also refresh Lab starter Poké Ball with ultra-clean shaded HD-2D 32x32!
    make_hd2d_pokeball(
        32, ("#FFA694", "#E63E38", "#B82228", "#74141C"), ("#FFFBF2", "#E6E0D6", "#B6AEA2"), "#1B1822", "#FFFDF4", "#FFA694", "classic"
    ).save(INTERIORS_DIR / "lab_starter_pokeball.png")

    # Build stocked HD-2D Tech-Mart shelves
    build_stocked_mart_shelves(upgraded)

    print("[5/5] Exporting AFTER visual QC contact sheets...")
    def save_sheet(paths: List[Path], out_path: Path, cols: int = 14, cell: int = 64, scale: int = 2) -> None:
        rows = math.ceil(len(paths) / cols)
        sheet = Image.new("RGBA", (cols * cell, rows * (cell + 14)), (22, 24, 34, 255))
        dr = ImageDraw.Draw(sheet)
        for i, p in enumerate(paths):
            r, c = divmod(i, cols)
            x0, y0 = c * cell, r * (cell + 14)
            dr.rectangle([x0 + 2, y0 + 2, x0 + cell - 3, y0 + cell - 3], fill=(34, 36, 48, 255), outline=(66, 62, 54, 255))
            im = Image.open(p).convert("RGBA")
            tw, th = im.size[0] * scale, im.size[1] * scale
            if tw > cell - 8 or th > cell - 8:
                f = min((cell - 8) / im.size[0], (cell - 8) / im.size[1])
                tw, th = max(1, int(im.size[0] * f)), max(1, int(im.size[1] * f))
            sheet.alpha_composite(im.resize((tw, th), Image.Resampling.NEAREST), (x0 + (cell - tw) // 2, y0 + (cell - th) // 2))
            dr.text((x0 + 3, y0 + cell), p.stem[:11], fill=(225, 214, 192, 255))
        sheet.save(out_path)

    all_icons = sorted(ICONS_DIR.glob("*.png"))
    mid = len(all_icons) // 2
    save_sheet(all_icons[:mid], VISUAL_DIR / "after_icons_part1.png", cols=14, cell=64, scale=2)
    save_sheet(all_icons[mid:], VISUAL_DIR / "after_icons_part2.png", cols=14, cell=64, scale=2)

    overworld_and_props = (
        sorted(OVERWORLD_ITEMS_DIR.glob("*.png"))
        + sorted(PROPS_DIR.glob("*.png"))
        + [INTERIORS_DIR / "mart_orbs_shelf.png", INTERIORS_DIR / "mart_medicine_berries.png", INTERIORS_DIR / "mart_field_gear.png"]
    )
    save_sheet(overworld_and_props, VISUAL_DIR / "after_props_and_overworld.png", cols=6, cell=112, scale=2)
    print("DONE! Contact sheets saved to", VISUAL_DIR)


if __name__ == "__main__":
    main()
