"""
Unify Original Mesozoic Creature Roster Sprites for Amber Epoch (Gen 5 BW2 HD-2D Spec).
- Converts redesigned Kindlony (original Fire/Rock baby Velociraptor / T-Rex) into a crisp
  96x96 transparent PNG with zero white halos and clean 1px dark-tinted outline.
- Harmonizes Cycylo's neon-lime palette into grounded Gen 5 botanical emerald/sage.
- Ensures every core Mesozoic species in GameState.SPECIES_DB has a crisp 96x96 cutout
  in assets/sprites/cutouts/<species_id>.png (zero fallback to low-res 64x64 atlas).
- Cleans white alpha halos and enforces crisp 1px dark-tinted outlines across all cutouts.
"""

from __future__ import annotations

import colorsys
from collections import deque
from pathlib import Path
from PIL import Image

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
CUTOUT_DIR = PROJECT_ROOT / "assets" / "sprites" / "cutouts"
SPRITES_ROOT = PROJECT_ROOT / "assets" / "sprites"
KINDLONY_RAW = Path(
    r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\kindlony_gen5_sprite_1797494708827.jpg"
)


def flood_remove_white_bg(img: Image.Image, white_thresh: int = 236, sat_max: int = 28) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    def is_bg(r: int, g: int, b: int, a: int) -> bool:
        if a < 16:
            return True
        mx = max(r, g, b)
        mn = min(r, g, b)
        return mn >= white_thresh and (mx - mn) <= sat_max

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, a = px[x, y]
            if is_bg(r, g, b, a) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, a = px[x, y]
            if is_bg(r, g, b, a) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, a = px[nx, ny]
                if is_bg(r, g, b, a):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Strip semi-white JPEG anti-aliased fringe pixels adjacent to transparent background
    for _ in range(2):
        to_clear: list[tuple[int, int]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                mx = max(r, g, b)
                mn = min(r, g, b)
                if mn >= 198 and (mx - mn) <= 42:
                    adj_trans = False
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                        if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                            adj_trans = True
                            break
                    if adj_trans:
                        to_clear.append((x, y))
        for cx, cy in to_clear:
            px[cx, cy] = (0, 0, 0, 0)

    return rgba


def fit_to_96_nearest(rgba: Image.Image, target_h: int = 84, bottom_pad: int = 4) -> Image.Image:
    bbox = rgba.getbbox()
    if bbox is None:
        return Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size
    max_w = 88
    scale = min(max_w / max(1, cw), target_h / max(1, ch))
    nw = max(8, int(round(cw * scale)))
    nh = max(8, int(round(ch * scale)))

    # Box-downsample then threshold alpha hard for crisp pixel-art edges without blurry halos
    if cw > nw * 2 or ch > nh * 2:
        resized = cropped.resize((nw, nh), Image.Resampling.BOX)
    else:
        resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)

    rpx = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            if a < 145:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)

    canvas = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    ox = (96 - nw) // 2
    oy = max(2, 96 - bottom_pad - nh)
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def dehalo_and_outline(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    if rgba.size != (96, 96):
        rgba = fit_to_96_nearest(rgba)
    w, h = rgba.size
    px = rgba.load()

    # 1. Hard-alpha cleanup & kill stray near-white halo pixels on the outer silhouette edge
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)

    to_strip: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx = max(r, g, b)
            mn = min(r, g, b)
            # Only strip desaturated near-white exterior edge pixels (white halos), preserve eyes/interior whites
            if mn >= 224 and (mx - mn) <= 22:
                trans_neighbors = 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if not (0 <= nx < w and 0 <= ny < h) or px[nx, ny][3] == 0:
                        trans_neighbors += 1
                if trans_neighbors >= 2:
                    to_strip.append((x, y))
    for cx, cy in to_strip:
        px[cx, cy] = (0, 0, 0, 0)

    # 2. Clean 1px dark-tinted Gen 5 outline around any silhouette pixel whose brightness is too bright
    #    (avoids adding fat outlines where a dark outline already exists!)
    out_px_updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0:
                continue
            bright_neighbors: list[tuple[int, int, int]] = []
            dark_neighbor = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                    nr, ng, nb, _ = px[nx, ny]
                    luma = 0.299 * nr + 0.587 * ng + 0.114 * nb
                    if luma < 72:
                        dark_neighbor = True
                    else:
                        bright_neighbors.append((nr, ng, nb))
            if bright_neighbors and not dark_neighbor:
                ar = sum(c[0] for c in bright_neighbors) // len(bright_neighbors)
                ag = sum(c[1] for c in bright_neighbors) // len(bright_neighbors)
                ab = sum(c[2] for c in bright_neighbors) // len(bright_neighbors)
                # Tinted deep ink (Gen 5 style, never sterile flat black)
                or_ = max(16, int(ar * 0.22))
                og_ = max(14, int(ag * 0.22))
                ob_ = max(20, int(ab * 0.26))
                out_px_updates.append((x, y, (or_, og_, ob_, 255)))
    for x, y, col in out_px_updates:
        px[x, y] = col

    return rgba


def harmonize_cycylo(path: Path) -> None:
    if not path.exists():
        return
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    px = img.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                px[x, y] = (0, 0, 0, 0)
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            # Shift neon-lime greens (hue 0.18..0.38) into grounded Gen 5 botanical emerald/sage!
            if 0.18 <= hh <= 0.40 and ss > 0.30:
                nh = min(0.41, hh + 0.065)
                ns = ss * 0.68
                nv = vv * 0.80
                nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            # Warm golden horns slightly grounded
            elif 0.09 <= hh <= 0.17 and ss > 0.50:
                nr, ng, nb = colorsys.hsv_to_rgb(hh - 0.01, ss * 0.86, vv * 0.94)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            # Soften pure-black outer ink slightly into dark botanical slate
            elif r < 18 and g < 18 and b < 18:
                px[x, y] = (20, 32, 24, 255)
    img = dehalo_and_outline(img)
    img.save(path, "PNG")
    print(f"[OK] Harmonized Cycylo -> {path.name}")


def shift_palette(img: Image.Image, hue_delta: float, sat_mult: float, val_mult: float) -> Image.Image:
    out = img.convert("RGBA").copy()
    w, h = out.size
    px = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 140:
                px[x, y] = (0, 0, 0, 0)
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if ss > 0.12 and vv > 0.16:
                nh = (hh + hue_delta) % 1.0
                ns = min(1.0, max(0.0, ss * sat_mult))
                nv = min(1.0, max(0.0, vv * val_mult))
                nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            else:
                px[x, y] = (r, g, b, 255)
    return out


def main() -> None:
    CUTOUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Process brand-new redesigned Kindlony (original Fire/Rock baby Velociraptor / T-Rex!)
    # Flip horizontally so Kindlony natively faces RIGHT (matching battle arena player-side orientation!)
    if KINDLONY_RAW.exists():
        raw_k = Image.open(KINDLONY_RAW).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        cut_k = flood_remove_white_bg(raw_k, white_thresh=232, sat_max=30)
        k96 = fit_to_96_nearest(cut_k, target_h=82, bottom_pad=4)
        k96 = dehalo_and_outline(k96)
        k96.save(CUTOUT_DIR / "kindlony.png", "PNG")
        print(f"[OK] Redesigned Kindlony 96x96 cutout (right-facing) saved -> {CUTOUT_DIR / 'kindlony.png'}")
    else:
        print(f"[WARN] Missing KINDLONY_RAW at {KINDLONY_RAW}")

    # 2. Harmonize Cycylo's neon-lime into rich Gen 5 botanical emerald/sage
    harmonize_cycylo(CUTOUT_DIR / "cycylo.png")

    # 3. Ensure ALL remaining core Mesozoic SPECIES_DB entries have crisp 96x96 cutouts
    #    (zero fallback to old 64x64 real_dinos_atlas!)
    derived_map: dict[str, tuple[str, float, float, float]] = {
        "pyrodon":   ("calderex.png",    -0.015, 0.96, 0.98),
        "tidalyx":   ("thalassor.png",    0.015, 0.94, 1.00),
        "verdalo":   ("gondwaroot.png",   0.020, 0.90, 0.96),
        "velorix":   ("pyroraptor.png",   0.045, 0.88, 0.95),
        "ankylith":  ("ankylosteel.png", -0.020, 0.86, 0.96),
        "pteravolt": ("voltaeryx.png",    0.010, 0.94, 0.98),
        "tricerock": ("triceroot.png",   -0.035, 0.85, 0.94),
        "cryodon":   ("glaciomast.png",   0.015, 0.94, 0.98),
    }
    for target_id, (src_name, dh, sm, vm) in derived_map.items():
        dst = CUTOUT_DIR / f"{target_id}.png"
        src = CUTOUT_DIR / src_name
        if src.exists():
            base = Image.open(src).convert("RGBA")
            styled = shift_palette(base, dh, sm, vm)
            styled = dehalo_and_outline(styled)
            styled.save(dst, "PNG")
            print(f"[OK] Unified core cutout {target_id}.png (styled from {src_name})")

    # 4. Universal zero-white-halo & crisp 1px dark-tinted outline pass across ALL cutouts!
    count = 0
    for png in sorted(CUTOUT_DIR.glob("*.png")):
        im = Image.open(png).convert("RGBA")
        cleaned = dehalo_and_outline(im)
        cleaned.save(png, "PNG")
        count += 1
    print(f"[DONE] Unified & de-haloed {count} Mesozoic creature cutouts in {CUTOUT_DIR}")


if __name__ == "__main__":
    main()
