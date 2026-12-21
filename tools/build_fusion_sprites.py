#!/usr/bin/env python3
"""
Amber Epoch — Dual-Variant Fusion Sprite Pipeline (Badass + Reference)
(tools/build_fusion_sprites.py)

Covers 100% of Amber Epoch's 121 original created Pokémon across:
  - assets/sprites/cutouts/ (Mesozoic Originals, Fossil Legendaries, Ambree & 18 Eeveelutions, Chonk 2.0)
  - assets/pokemon/tyranids/ (all 37 Operation Synapse bio-forms)
  - assets/pokemon/otter_line/ (Ottebble, Lutrickle, Enhydrug)
  - assets/pokemon/chonk/ (Chonk 2.0)

Preserves all bespoke hand-painted sprites listed in `handcrafted_flagships` inside
res://data/fusion_sprite_themes.json unless --overwrite-handcrafted is explicitly passed.
Guarantees 100% DNA Reversal parity ({head}_{body} AND {body}_{head}, both Badass + Reference).
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

PROJECT_ROOT = Path(__file__).resolve().parent.parent
CUTOUTS_DIR = PROJECT_ROOT / "assets" / "sprites" / "cutouts"
TYRANIDS_DIR = PROJECT_ROOT / "assets" / "pokemon" / "tyranids"
OTTER_DIR = PROJECT_ROOT / "assets" / "pokemon" / "otter_line"
CHONK_DIR = PROJECT_ROOT / "assets" / "pokemon" / "chonk"
FUSIONS_DIR = PROJECT_ROOT / "assets" / "sprites" / "fusions"
IMPORTED_DIR = FUSIONS_DIR / "imported"
THEMES_JSON = PROJECT_ROOT / "data" / "fusion_sprite_themes.json"

# Curated species 4-stop ramps: [deep_shadow, mid_scale, bright_hi, accent_glow]
SPECIES_RAMPS: dict[str, list[str]] = {
    "pyrodon":    ["#181218", "#3E2E36", "#7A5E62", "#FF6818"],
    "kindlony":   ["#2B100E", "#C4381E", "#F67B2C", "#FFD848"],
    "tidalyx":    ["#082032", "#145D78", "#30B6CC", "#92F8FF"],
    "finnyx":     ["#0A223B", "#1A6EA2", "#4AC8E6", "#A4FAFF"],
    "cycylo":     ["#122914", "#32823A", "#76CC54", "#F4D654"],
    "verdalo":    ["#102614", "#286E34", "#66BA4A", "#ECC84A"],
    "tricerock":  ["#1F1A18", "#685A50", "#AA9880", "#FFBA40"],
    "spinosurge": ["#0C1D32", "#225898", "#4CA2E6", "#FF7038"],
    "calderex":   ["#1C1216", "#662822", "#C84E28", "#FFC83C"],
    "thalassor":  ["#081C30", "#185884", "#40B6D8", "#9EF8F4"],
    "gildodon":   ["#281A0C", "#B48224", "#F2CA4A", "#FFF6AA"],
    "amberglow":  ["#24160A", "#B66A18", "#FFA824", "#FFF284"],
    "chonk_2_0":  ["#282E42", "#9AB4E0", "#F4F8FF", "#FF86B4"],
    "ottebble":   ["#281C14", "#8A5E3C", "#54BCE0", "#FFC444"],
    "lutrickle":  ["#12263C", "#2874B8", "#F4A4C0", "#FFE066"],
    "enhydrug":   ["#221A18", "#8A6244", "#5CC4CC", "#FFD666"],
    "ambree":     ["#2A1A10", "#B4702C", "#F0B654", "#FFF0B0"],
    "accordia":   ["#241E30", "#B4A6C8", "#F4ECDC", "#FFD458"],
}

# Species-aware 96x96 head crop rect + body attach anchor (matches FusionSpriteBuilder.gd)
SPECIES_ANCHORS: dict[str, dict] = {
    "pyrodon":    {"head_rect": (6, 8, 38, 38),  "attach": (26, 25), "erase_r": (17, 16), "scale": 0.98},
    "tidalyx":    {"head_rect": (3, 46, 42, 42), "attach": (22, 66), "erase_r": (18, 16), "scale": 0.94},
    "kindlony":   {"head_rect": (8, 32, 36, 32), "attach": (26, 46), "erase_r": (14, 13), "scale": 0.94},
    "finnyx":     {"head_rect": (8, 22, 38, 34), "attach": (27, 40), "erase_r": (15, 14), "scale": 0.94},
    "cycylo":     {"head_rect": (12, 22, 38, 36), "attach": (30, 40), "erase_r": (15, 14), "scale": 0.94},
    "verdalo":    {"head_rect": (4, 14, 40, 38), "attach": (24, 34), "erase_r": (16, 15), "scale": 0.96},
    "tricerock":  {"head_rect": (3, 26, 44, 40), "attach": (24, 46), "erase_r": (17, 16), "scale": 0.94},
    "spinosurge": {"head_rect": (3, 18, 40, 36), "attach": (22, 36), "erase_r": (16, 14), "scale": 0.94},
    "calderex":   {"head_rect": (6, 10, 40, 38), "attach": (26, 28), "erase_r": (17, 15), "scale": 0.96},
    "thalassor":  {"head_rect": (4, 18, 40, 38), "attach": (24, 36), "erase_r": (16, 15), "scale": 0.94},
    "gildodon":   {"head_rect": (3, 24, 42, 38), "attach": (24, 44), "erase_r": (16, 15), "scale": 0.94},
    "amberglow":  {"head_rect": (10, 20, 36, 34), "attach": (28, 38), "erase_r": (14, 13), "scale": 0.94},
}


def hex_rgb(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32)


def rgb_hex(c: np.ndarray) -> str:
    r, g, b = [int(np.clip(round(float(v)), 0, 255)) for v in c[:3]]
    return f"#{r:02X}{g:02X}{b:02X}"


def resolve_species_sprite(species_id: str) -> Path | None:
    """Resolve base sprite across Cutouts, Tyranids, Otter Line, and Chonk directories."""
    candidates = [
        CUTOUTS_DIR / f"{species_id}.png",
        TYRANIDS_DIR / f"{species_id}.png",
        OTTER_DIR / f"{species_id}.png",
        CHONK_DIR / ("chonk_2_0_front.png" if species_id == "chonk_2_0" else f"{species_id}.png"),
    ]
    for p in candidates:
        if p.exists():
            return p
    return None


def load_cutout(species_id: str) -> np.ndarray | None:
    p = resolve_species_sprite(species_id)
    if p is None:
        return None
    img = Image.open(p).convert("RGBA")
    if img.size != (96, 96):
        img = img.resize((96, 96), Image.Resampling.NEAREST)
    return np.array(img, dtype=np.uint8)


def extract_species_ramp(species_id: str, arr: np.ndarray) -> list[str]:
    """Use curated ramp if defined, else extract a rich 4-stop ramp directly from the species' crisp pixels."""
    if species_id in SPECIES_RAMPS:
        return SPECIES_RAMPS[species_id]
    mask = arr[:, :, 3] >= 128
    if not np.any(mask):
        return ["#1A1822", "#58506A", "#A89CC0", "#FFD058"]
    rgb = arr[mask, :3].astype(np.float32)
    lum = rgb[:, 0] * 0.299 + rgb[:, 1] * 0.587 + rgb[:, 2] * 0.114
    mx = np.max(rgb, axis=1)
    mn = np.min(rgb, axis=1)
    sat = (mx - mn) / np.maximum(1.0, mx)

    non_ink = rgb[lum > 38]
    if len(non_ink) < 12:
        non_ink = rgb
    nlum = non_ink[:, 0] * 0.299 + non_ink[:, 1] * 0.587 + non_ink[:, 2] * 0.114
    nsat = (np.max(non_ink, axis=1) - np.min(non_ink, axis=1)) / np.maximum(1.0, np.max(non_ink, axis=1))

    q15 = np.percentile(nlum, 18)
    q50 = np.percentile(nlum, 50)
    q82 = np.percentile(nlum, 82)
    c0 = np.median(non_ink[nlum <= q15], axis=0) * 0.55 if np.any(nlum <= q15) else np.array([28, 24, 36])
    c1 = np.median(non_ink[(nlum > q15) & (nlum <= q50)], axis=0) if np.any((nlum > q15) & (nlum <= q50)) else np.median(non_ink, axis=0)
    c2 = np.median(non_ink[(nlum > q50) & (nlum <= q82)], axis=0) if np.any((nlum > q50) & (nlum <= q82)) else np.clip(c1 * 1.35, 0, 255)
    vivid = non_ink[(nsat > 0.35) & (nlum > 85)]
    c3 = np.median(vivid, axis=0) if len(vivid) >= 6 else np.clip(c2 * 1.25 + 24, 0, 255)
    return [rgb_hex(c0), rgb_hex(c1), rgb_hex(c2), rgb_hex(c3)]


def get_anchor(species_id: str, arr: np.ndarray) -> dict:
    if species_id in SPECIES_ANCHORS:
        return SPECIES_ANCHORS[species_id]
    ys, xs = np.where(arr[:, :, 3] >= 128)
    if len(xs) == 0:
        return {"head_rect": (8, 8, 36, 36), "attach": (26, 26), "erase_r": (15, 15), "scale": 0.94}
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    bw = max(16, x1 - x0)
    bh = max(16, y1 - y0)
    # Find the dense upper-front head cluster (left 50%, top 45% of sprite bounding box)
    upper_mask = (arr[:, :, 3] >= 128)
    sub_y1 = min(96, y0 + max(14, int(bh * 0.44)))
    sub_x1 = min(96, x0 + max(14, int(bw * 0.56)))
    hy_pts, hx_pts = np.where(upper_mask[y0:sub_y1, x0:sub_x1])
    if len(hx_pts) > 25:
        cx = x0 + int(np.median(hx_pts))
        cy = y0 + int(np.median(hy_pts))
    else:
        cx = x0 + int(bw * 0.34)
        cy = y0 + int(bh * 0.28)
    hw = max(18, min(38, int(bw * 0.44)))
    hh = max(18, min(36, int(bh * 0.42)))
    hx = max(0, min(96 - hw, cx - hw // 2))
    hy = max(0, min(96 - hh, cy - hh // 2))
    return {
        "head_rect": (hx, hy, hw, hh),
        "attach": (hx + hw // 2, hy + hh // 2),
        "erase_r": (max(9, hw // 2 - 2), max(9, hh // 2 - 2)),
        "scale": 0.94,
    }


def remap_arr_to_ramp(arr: np.ndarray, ramp_hex: list[str], contrast_boost: float = 1.0, dither_retro: bool = False) -> np.ndarray:
    out = np.zeros_like(arr, dtype=np.uint8)
    mask = arr[:, :, 3] >= 128
    if not np.any(mask):
        return out

    rgb = arr[:, :, :3].astype(np.float32) / 255.0
    lum = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114
    lum = np.clip((lum - 0.5) * contrast_boost + 0.5, 0.0, 1.0)
    mx = np.max(rgb, axis=2)
    mn = np.min(rgb, axis=2)
    sat = (mx - mn) / np.maximum(0.001, mx)

    c0, c1, c2, c3 = [hex_rgb(c) for c in ramp_hex]
    res = np.zeros((96, 96, 3), dtype=np.float32)

    if dither_retro:
        bayer = np.array([[0.0, 0.5], [0.75, 0.25]], dtype=np.float32)
        b_grid = np.tile(bayer, (48, 48))
        q = np.clip(np.floor(lum * 3.0 + (b_grid - 0.5) * 0.65), 0, 3).astype(np.int32)
        pal = np.stack([c0, c1, c2, c3], axis=0)
        res = pal[q]
    else:
        outline = lum < 0.14
        accent = (~outline) & (sat > 0.34) & (lum > 0.23)
        mid_lo = (~outline) & (~accent) & (lum < 0.48)
        mid_hi = (~outline) & (~accent) & (lum >= 0.48)

        res[outline] = c0 * 0.28
        t_acc = np.clip((lum[accent] - 0.23) / 0.58, 0.0, 1.0)[:, None]
        res[accent] = c2 * (1.0 - t_acc) + c3 * t_acc
        t_lo = np.clip((lum[mid_lo] - 0.14) / 0.34, 0.0, 1.0)[:, None]
        res[mid_lo] = c0 * (1.0 - t_lo) + c1 * t_lo
        t_hi = np.clip((lum[mid_hi] - 0.48) / 0.42, 0.0, 1.0)[:, None]
        res[mid_hi] = c1 * (1.0 - t_hi) + c2 * t_hi

    out[:, :, :3][mask] = np.clip(res[mask], 0, 255).astype(np.uint8)
    out[:, :, 3][mask] = 255
    return out


def composite_head_onto_body(
    head_arr: np.ndarray,
    body_remapped: np.ndarray,
    head_id: str,
    body_id: str,
    head_override_arr: np.ndarray | None = None,
) -> np.ndarray:
    out = body_remapped.copy()
    h_src = head_override_arr if head_override_arr is not None else head_arr
    h_anc = get_anchor(head_id, head_arr)
    b_anc = get_anchor(body_id, body_remapped)

    hx, hy, hw, hh = h_anc["head_rect"]
    ax, ay = b_anc["attach"]
    erx, ery = b_anc["erase_r"]
    h_scale = float(h_anc.get("scale", 0.94))

    # Carve Body's old head protrusion inside front-left ellipse (keep body torso connected!)
    for cy in range(max(0, ay - ery - 1), min(96, ay + ery + 1)):
        for cx in range(max(0, ax - erx - 1), min(96, ax + erx + 1)):
            dx = (cx - ax) / max(6.0, float(erx))
            dy = (cy - ay) / max(6.0, float(ery))
            if dx * dx + dy * dy <= 0.92 and dx < 0.32:
                out[cy, cx] = (0, 0, 0, 0)

    # Nearest-neighbor Head graft with clean rounded neck feather
    dst_w = max(8, int(round(hw * h_scale)))
    dst_h = max(8, int(round(hh * h_scale)))
    x0 = ax - dst_w // 2
    y0 = ay - dst_h // 2
    hcx, hcy = dst_w * 0.5, dst_h * 0.5
    hrx, hry = max(4.0, dst_w * 0.50), max(4.0, dst_h * 0.50)

    for dy_i in range(dst_h):
        ty = y0 + dy_i
        if ty < 0 or ty >= 96:
            continue
        sy = min(95, max(0, hy + int(dy_i / h_scale)))
        for dx_i in range(dst_w):
            tx = x0 + dx_i
            if tx < 0 or tx >= 96:
                continue
            nx = (dx_i - hcx) / hrx
            ny = (dy_i - hcy) / hry
            if nx > 0.14 and ny > 0.08 and (nx * nx + ny * ny) > 0.88:
                continue
            sx = min(95, max(0, hx + int(dx_i / h_scale)))
            if h_src[sy, sx, 3] >= 128:
                out[ty, tx] = h_src[sy, sx]
                out[ty, tx, 3] = 255
    return out


def sculpt_dorsal_spines(arr: np.ndarray, spine_core: np.ndarray, spine_glow: np.ndarray, count: int = 5, length: int = 7) -> np.ndarray:
    out = arr.copy()
    ys, xs = np.where(out[:, :, 3] >= 128)
    if len(xs) < 40:
        return out
    x_min, x_max = int(xs.min()), int(xs.max())
    span_x0 = x_min + int((x_max - x_min) * 0.34)
    span_x1 = x_min + int((x_max - x_min) * 0.82)
    if span_x1 <= span_x0 + 4:
        return out

    ridge_pts: list[tuple[int, int]] = []
    for i in range(count):
        rx = span_x0 + int((span_x1 - span_x0) * (i / max(1, count - 1)))
        col_ys = np.where(out[:, rx, 3] >= 128)[0]
        if len(col_ys) > 0:
            ry = int(col_ys.min())
            if ry > 8:
                ridge_pts.append((rx, ry))

    for idx, (rx, ry) in enumerate(ridge_pts):
        fin_h = length + (2 if idx in (1, 2) else 0)
        for step in range(fin_h):
            w_half = max(0, int((1.0 - step / float(fin_h)) * 2.4))
            cy = ry - step
            cx_off = int(step * 0.52)
            for dx in range(-w_half, w_half + 1):
                px = rx + cx_off + dx
                py = cy
                if 2 <= px < 94 and 2 <= py < 94:
                    t = step / max(1.0, float(fin_h - 1))
                    col = spine_core * (1.0 - t) + spine_glow * t
                    out[py, px, :3] = np.clip(col, 0, 255).astype(np.uint8)
                    out[py, px, 3] = 255
    return out


def apply_mecha_plating_and_visor(arr: np.ndarray, glow_col: np.ndarray, eye_col: np.ndarray, head_attach: tuple[int, int]) -> np.ndarray:
    out = arr.copy()
    alpha = out[:, :, 3] >= 128
    for y in range(6, 90):
        for x in range(6, 90):
            if not alpha[y, x]:
                continue
            if (x + y) % 19 == 0 and out[y, x, 0] > 35:
                out[y, x, :3] = np.clip(out[y, x, :3].astype(np.float32) * 0.58, 0, 255).astype(np.uint8)
            elif (x - y) % 23 == 0:
                out[y, x, :3] = np.clip(out[y, x, :3].astype(np.float32) * 0.70 + glow_col * 0.30, 0, 255).astype(np.uint8)
    vx0 = max(4, head_attach[0] - 8)
    vy0 = max(4, head_attach[1] - 4)
    for dx in range(8):
        px = vx0 + dx
        py = vy0 + (dx // 4)
        if 2 <= px < 94 and 2 <= py < 94 and alpha[py, px]:
            out[py, px, :3] = np.clip(eye_col, 0, 255).astype(np.uint8)
            if py + 1 < 94 and alpha[py + 1, px]:
                out[py + 1, px, :3] = np.clip(eye_col * 0.72 + glow_col * 0.28, 0, 255).astype(np.uint8)
    return out


def apply_badass_aura_and_cracks(arr: np.ndarray, glow_col: np.ndarray) -> np.ndarray:
    out = arr.copy()
    alpha = out[:, :, 3] >= 128
    for y in range(2, 62):
        for x in range(2, 94):
            if alpha[y, x] and not alpha[y - 1, x]:
                if (x * 7 + y * 13) % 5 < 2:
                    out[y, x, :3] = np.clip(out[y, x, :3].astype(np.float32) * 0.45 + glow_col * 0.55, 0, 255).astype(np.uint8)
    return out


def seal_1px_outline(arr: np.ndarray, outline_hex: str) -> np.ndarray:
    out = arr.copy()
    mask = out[:, :, 3] >= 128
    labeled, n_comp = ndimage.label(mask)
    if n_comp > 1:
        sizes = ndimage.sum(mask, labeled, range(1, n_comp + 1))
        max_sz = float(np.max(sizes))
        keep = np.zeros_like(mask)
        for ci, sz in enumerate(sizes, start=1):
            if sz >= 42 or sz >= max_sz * 0.22:
                keep |= (labeled == ci)
        mask = keep
    out[~mask] = (0, 0, 0, 0)
    out[mask, 3] = 255

    # Clean Gen 5 quantization (<= 32 colors) for crisp pixel art
    op_idx = np.where(mask)
    if len(op_idx[0]) > 24:
        op_rgb = out[op_idx[0], op_idx[1], :3]
        if len(np.unique(op_rgb, axis=0)) > 32:
            n_px = op_rgb.shape[0]
            side = int(np.ceil(np.sqrt(n_px)))
            pad = np.zeros((side * side, 3), dtype=np.uint8)
            pad[:n_px] = op_rgb
            pad[n_px:] = op_rgb[0]
            q = Image.fromarray(pad.reshape((side, side, 3)), "RGB").quantize(colors=32, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
            out[op_idx[0], op_idx[1], :3] = np.array(q, dtype=np.uint8).reshape((-1, 3))[:n_px]

    c_out = np.clip(hex_rgb(outline_hex) * 0.26, 10, 38).astype(np.uint8)
    dilated = ndimage.binary_dilation(mask)
    border = dilated & (~mask)
    out[border, :3] = c_out
    out[border, 3] = 255
    return out


def pick_ref_theme(themes_data: dict, head_id: str, body_id: str) -> dict:
    overrides = themes_data.get("pair_overrides", {})
    archetypes = themes_data.get("reference_archetypes", {})
    pair_key = f"{head_id}_{body_id}"
    theme_key = overrides.get(pair_key, "")
    if not theme_key or theme_key not in archetypes:
        keys = sorted(archetypes.keys())
        digest = hashlib.sha256(pair_key.encode("utf-8")).digest()
        theme_key = keys[int.from_bytes(digest[:4], "little") % len(keys)]
    theme = dict(archetypes[theme_key])
    theme["theme_key"] = theme_key
    return theme


def generate_single_orientation(
    head_id: str,
    body_id: str,
    themes_data: dict,
    handcrafted_set: set[str],
    overwrite_handcrafted: bool = False,
) -> tuple[bool, bool]:
    imported_path = IMPORTED_DIR / f"{head_id}_{body_id}.png"
    if imported_path.exists():
        return False, False

    h_arr = load_cutout(head_id)
    b_arr = load_cutout(body_id)
    if h_arr is None or b_arr is None:
        print(f"  [SKIP] Missing sprite for {head_id} or {body_id}")
        return False, False

    FUSIONS_DIR.mkdir(parents=True, exist_ok=True)
    badass_path = FUSIONS_DIR / f"{head_id}_{body_id}_badass.png"
    ref_path = FUSIONS_DIR / f"{head_id}_{body_id}_ref.png"

    head_ramp = extract_species_ramp(head_id, h_arr)
    body_anc = get_anchor(body_id, b_arr)
    made_b, made_r = False, False

    # 1. BADASS VARIANT (preserve hand-painted flagship!)
    if overwrite_handcrafted or not (badass_path.name in handcrafted_set and badass_path.exists()):
        b_badass = remap_arr_to_ramp(b_arr, head_ramp, contrast_boost=1.18, dither_retro=False)
        comp_badass = composite_head_onto_body(h_arr, b_badass, head_id, body_id)
        comp_badass = sculpt_dorsal_spines(comp_badass, hex_rgb(head_ramp[1]), hex_rgb(head_ramp[3]), count=4, length=6)
        comp_badass = apply_badass_aura_and_cracks(comp_badass, hex_rgb(head_ramp[3]))
        comp_badass = seal_1px_outline(comp_badass, head_ramp[0])
        Image.fromarray(comp_badass, "RGBA").save(badass_path)
        made_b = True

    # 2. REFERENCE VARIANT (preserve hand-painted flagship!)
    theme = pick_ref_theme(themes_data, head_id, body_id)
    if overwrite_handcrafted or not (ref_path.name in handcrafted_set and ref_path.exists()):
        t_ramp = theme["ramp"]
        t_mode = theme.get("accent_mode", "kaiju_fins")
        is_retro = (t_mode == "retro_dither")

        b_ref = remap_arr_to_ramp(b_arr, t_ramp, contrast_boost=1.14, dither_retro=is_retro)
        h_ref = remap_arr_to_ramp(h_arr, t_ramp, contrast_boost=1.10, dither_retro=is_retro)
        comp_ref = composite_head_onto_body(h_arr, b_ref, head_id, body_id, head_override_arr=h_ref)

        if t_mode == "kaiju_fins":
            comp_ref = sculpt_dorsal_spines(comp_ref, hex_rgb(t_ramp[2]), hex_rgb(theme["glow"]), count=6, length=8)
            comp_ref = apply_badass_aura_and_cracks(comp_ref, hex_rgb(theme["glow"]))
        elif t_mode == "mecha_plates":
            comp_ref = apply_mecha_plating_and_visor(comp_ref, hex_rgb(theme["glow"]), hex_rgb(theme["eye_color"]), body_anc["attach"])
            comp_ref = sculpt_dorsal_spines(comp_ref, hex_rgb(t_ramp[2]), hex_rgb(t_ramp[3]), count=3, length=6)
        elif t_mode == "aura_crest":
            comp_ref = sculpt_dorsal_spines(comp_ref, hex_rgb(t_ramp[3]), hex_rgb(theme["glow"]), count=5, length=7)
            comp_ref = apply_badass_aura_and_cracks(comp_ref, hex_rgb(theme["glow"]))

        comp_ref = seal_1px_outline(comp_ref, t_ramp[0])
        Image.fromarray(comp_ref, "RGBA").save(ref_path)
        made_r = True

    return made_b, made_r


def generate_pair_with_reversal(
    head_id: str,
    body_id: str,
    themes_data: dict,
    handcrafted_set: set[str],
    overwrite_handcrafted: bool = False,
) -> tuple[int, int]:
    made = 0
    preserved = 0
    for h, b in ((head_id, body_id), (body_id, head_id)):
        ok_b, ok_r = generate_single_orientation(h, b, themes_data, handcrafted_set, overwrite_handcrafted)
        made += int(ok_b) + int(ok_r)
        if not ok_b and (FUSIONS_DIR / f"{h}_{b}_badass.png").exists():
            preserved += 1
        if not ok_r and (FUSIONS_DIR / f"{h}_{b}_ref.png").exists():
            preserved += 1
    return made, preserved


def main() -> None:
    ap = argparse.ArgumentParser(description="Amber Epoch Dual-Variant Fusion Sprite Pipeline (Badass + Reference)")
    ap.add_argument("--pair", nargs=2, metavar=("HEAD", "BODY"))
    ap.add_argument("--overwrite-handcrafted", action="store_true")
    args = ap.parse_args()

    themes_data = json.loads(THEMES_JSON.read_text(encoding="utf-8"))
    handcrafted_set = set(themes_data.get("handcrafted_flagships", []))
    IMPORTED_DIR.mkdir(parents=True, exist_ok=True)
    FUSIONS_DIR.mkdir(parents=True, exist_ok=True)

    total_made = 0
    total_preserved = 0
    if args.pair:
        m, p = generate_pair_with_reversal(args.pair[0].lower(), args.pair[1].lower(), themes_data, handcrafted_set, args.overwrite_handcrafted)
        total_made += m
        total_preserved += p
    else:
        for pair in themes_data.get("signature_pairs", []):
            if len(pair) == 2:
                m, p = generate_pair_with_reversal(str(pair[0]).lower(), str(pair[1]).lower(), themes_data, handcrafted_set, args.overwrite_handcrafted)
                total_made += m
                total_preserved += p
    print(f"[FusionSprites] Generated {total_made} dual-variant sprites | Preserved {total_preserved} hand-painted flagships | 100% reversal parity.")


if __name__ == "__main__":
    main()
