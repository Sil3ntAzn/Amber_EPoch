"""Generate reusable carved aged-bronze & dark-basalt pixel-art 9-slice UI assets.

Outputs crisp nearest-neighbor PNGs into:
  D:/Amber Epoch/amber_epoch_bw2_godot/assets/ui/paleo_tech/
    - frame_bronze_outer.png        (64x64, patch_margin=20)
    - header_bronze_bar.png         (48x24, patch_margin=12,6)
    - plaque_slate_row.png          (48x32, patch_margin=12,9)
    - plaque_slate_hover.png        (48x32, patch_margin=12,9)
    - plaque_amber_selected.png     (48x32, patch_margin=12,9)
    - btn_crimson_bronze.png        (48x26, patch_margin=12,7)
    - btn_crimson_bronze_focus.png  (48x26, patch_margin=12,7)
    - recessed_slate_pill.png       (32x20, patch_margin=8,5)

Also writes a zoomed 4x composite preview to _visual_check/80_paleo_tech_9slice_sheet.png
for direct visual inspection.
"""
from __future__ import annotations

import os
from pathlib import Path
from PIL import Image

OUT_DIR = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\ui\paleo_tech")
PREVIEW_PATH = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\80_paleo_tech_9slice_sheet.png")


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def lerp_rgba(c1: tuple[int, int, int, int], c2: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        int(round(c1[3] + (c2[3] - c1[3]) * t)),
    )


def put(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def draw_rivet_2x2(img: Image.Image, x: int, y: int, hi, mid, lo) -> None:
    put(img, x, y, hi)
    put(img, x + 1, y, mid)
    put(img, x, y + 1, mid)
    put(img, x + 1, y + 1, lo)


def draw_rivet_3x3(img: Image.Image, cx: int, cy: int, ink, hi, mid, lo) -> None:
    # Crisp 3x3 circular-ish studded brass rivet with top-left specular dot
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if abs(dx) == 1 and abs(dy) == 1:
                put(img, cx + dx, cy + dy, ink)
            elif dx == -1 or dy == -1:
                put(img, cx + dx, cy + dy, mid)
            elif dx == 0 and dy == 0:
                put(img, cx + dx, cy + dy, hi)
            else:
                put(img, cx + dx, cy + dy, lo)


def make_frame_bronze_outer() -> Image.Image:
    """64x64 thick aged-bronze outer frame with bold 5px chamfered corners,
    multi-tone metallic bevels, engraved corner scrollwork, brass studs,
    and glowing amber corner diamonds. Patch margins = 20 all around.
    """
    W, H = 64, 64
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    INK = hex_rgba("#09090D")
    BRZ_SPEC = hex_rgba("#F5D48E")   # top-left bright specular bevel
    BRZ_HI = hex_rgba("#CA9A56")     # sunlit hammered bronze
    BRZ_MID = hex_rgba("#946638")    # aged bronze core
    BRZ_SH = hex_rgba("#5B3A1B")     # shadowed bronze bevel
    BRZ_DEEP = hex_rgba("#2E1C0C")   # carved groove / deep undercut
    BASALT_1 = hex_rgba("#181A22")   # dark basalt interior
    BASALT_2 = hex_rgba("#1D202A")   # subtle woven slate highlight
    BASALT_3 = hex_rgba("#13151C")   # subtle slate shadow
    WELL_LIP_TOP = hex_rgba("#0B0C11")
    WELL_LIP_BOT = hex_rgba("#2B2F3D")

    CHAMFER = 5  # Bold 5px diagonal corner cut (unmistakably chamfered!)

    for y in range(H):
        for x in range(W):
            dx = min(x, W - 1 - x)
            dy = min(y, H - 1 - y)
            md = dx + dy
            if md < CHAMFER:
                continue  # transparent chamfered corner

            d = min(dx, dy)
            is_top_or_left = (y == dy and y < H // 2) or (x == dx and x < W // 2)
            # Distance from the outer chamfered octagon boundary
            edge_dist = min(d, md - CHAMFER)

            if edge_dist == 0:
                col = INK
            elif edge_dist == 1:
                # Outer raised metallic bevel lip
                if y == 1 or x == 1 or (md == CHAMFER + 1 and (x < W // 2 or y < H // 2)):
                    col = BRZ_SPEC
                elif y == H - 2 or x == W - 2:
                    col = BRZ_SH
                else:
                    col = BRZ_HI
            elif edge_dist == 2:
                # Primary hammered bronze band
                if y == 2 or x == 2:
                    col = BRZ_HI
                elif y == H - 3 or x == W - 3:
                    col = BRZ_SH
                else:
                    col = BRZ_MID
            elif edge_dist == 3:
                # Mid bronze body with subtle hammered variation
                col = BRZ_MID if ((x + y) % 4 != 0) else BRZ_HI
                if y == H - 4 or x == W - 4:
                    col = BRZ_SH
            elif edge_dist == 4:
                # Recessed bronze decorative groove
                col = BRZ_DEEP
            elif edge_dist == 5:
                # Inner bronze molding ridge catching light
                if y == H - 6 or x == W - 6:
                    col = BRZ_HI
                elif y == 5 or x == 5:
                    col = BRZ_SH
                else:
                    col = BRZ_MID
            elif edge_dist == 6:
                # Crisp dark step down into basalt basin
                col = INK
            elif edge_dist == 7:
                # Recessed inner basalt shadow/catchlight rim
                if y == 7 or x == 7:
                    col = WELL_LIP_TOP
                elif y == H - 8 or x == W - 8:
                    col = WELL_LIP_BOT
                else:
                    col = BASALT_3
            else:
                # Subtle dark carved-basalt diagonal stone weave
                m = (x + y) % 6
                if m == 0:
                    col = BASALT_2
                elif m == 3:
                    col = BASALT_3
                else:
                    col = BASALT_1

            put(img, x, y, col)

    # Subtle riveted bronze edge ticks along the center straight border bands (for tiling beauty!)
    for pos in (24, 32, 40):
        # Top & bottom bronze channel ornaments
        put(img, pos, 4, BRZ_HI)
        put(img, pos + 1, 4, BRZ_MID)
        put(img, pos, H - 5, BRZ_SH)
        put(img, pos + 1, H - 5, BRZ_MID)
        # Left & right bronze channel ornaments
        put(img, 4, pos, BRZ_HI)
        put(img, 4, pos + 1, BRZ_MID)
        put(img, W - 5, pos, BRZ_SH)
        put(img, W - 5, pos + 1, BRZ_MID)

    # Four Sculpted Corner Clasp Plates + Engraved Scrollwork + Glowing Amber Diamonds!
    # Each corner is drawn symmetrically from corner anchor (ox, oy) with directions (sx, sy).
    AMB_CORE = hex_rgba("#FFFAD4")
    AMB_HI = hex_rgba("#FFD55A")
    AMB_MID = hex_rgba("#F4A236")
    AMB_LO = hex_rgba("#9E5010")
    AMB_RIM = hex_rgba("#381B08")

    corners = [
        (0, 0, 1, 1),
        (W - 1, 0, -1, 1),
        (0, H - 1, 1, -1),
        (W - 1, H - 1, -1, -1),
    ]
    for ox, oy, sx, sy in corners:
        # 1) Sculpted L-clasp reinforcing bracket extending to 17px along each edge, 9px thick near corner
        for ly in range(18):
            for lx in range(18):
                if lx + ly < CHAMFER:
                    continue
                # Stepped bronze clasp silhouette: thick octagonal hub (lx<10 & ly<10, lx+ly<16) + tapered arms
                in_hub = (lx < 10 and ly < 10 and (lx + ly) <= 15)
                in_arm_x = (lx < 17 and ly < 7 and (lx < 15 or ly < 6))
                in_arm_y = (ly < 17 and lx < 7 and (ly < 15 or lx < 6))
                if not (in_hub or in_arm_x or in_arm_y):
                    continue
                px = ox + lx * sx
                py = oy + ly * sy
                # Keep the outer chamfer outline crisp
                if lx == 0 or ly == 0 or lx + ly == CHAMFER:
                    put(img, px, py, INK)
                    continue
                # Determine if this pixel is on the inner boundary of the clasp
                def inside_clasp(ax: int, ay: int) -> bool:
                    if ax < 0 or ay < 0 or ax + ay < CHAMFER:
                        return False
                    return (
                        (ax < 10 and ay < 10 and (ax + ay) <= 15)
                        or (ax < 17 and ay < 7 and (ax < 15 or ay < 6))
                        or (ay < 17 and ax < 7 and (ay < 15 or ax < 6))
                    )
                is_inner_edge = not (
                    inside_clasp(lx + 1, ly)
                    and inside_clasp(lx, ly + 1)
                    and inside_clasp(lx + 1, ly + 1)
                )
                if is_inner_edge:
                    put(img, px, py, INK)
                elif lx == 1 or ly == 1 or lx + ly == CHAMFER + 1:
                    put(img, px, py, BRZ_SPEC if (sy > 0 or sx > 0) else BRZ_HI)
                elif lx == 2 or ly == 2 or lx + ly == CHAMFER + 2:
                    put(img, px, py, BRZ_HI)
                else:
                    # Subtle metallic sheen across clasp face
                    c = BRZ_MID
                    if (lx + ly) % 4 == 0:
                        c = BRZ_HI
                    elif not (inside_clasp(lx + 2, ly) and inside_clasp(lx, ly + 2)):
                        c = BRZ_SH
                    put(img, px, py, c)

        # 2) Subtle engraved prehistoric scrollwork curls along both clasp arms
        # Scroll channel on X-arm (lx=9..14, ly=3..4) and Y-arm (ly=9..14, lx=3..4)
        scroll_dark = [
            (9, 4), (10, 4), (11, 3), (12, 3), (13, 4), (12, 4),
            (4, 9), (4, 10), (3, 11), (3, 12), (4, 13), (4, 12),
        ]
        scroll_hi = [
            (9, 3), (10, 3), (11, 2), (12, 2), (13, 3),
            (3, 9), (3, 10), (2, 11), (2, 12), (3, 13),
        ]
        for lx, ly in scroll_hi:
            put(img, ox + lx * sx, oy + ly * sy, BRZ_SPEC)
        for lx, ly in scroll_dark:
            put(img, ox + lx * sx, oy + ly * sy, BRZ_DEEP)

        # 3) Glowing Amber Corner Diamond (7x7 beveled gem centered at (5, 5))
        dcx, dcy = 5, 5
        for ddy in range(-3, 4):
            for ddx in range(-3, 4):
                dist = abs(ddx) + abs(ddy)
                if dist > 3:
                    continue
                lx, ly = dcx + ddx, dcy + ddy
                if lx <= 0 or ly <= 0 or lx + ly <= CHAMFER:
                    continue
                px = ox + lx * sx
                py = oy + ly * sy
                if dist == 3:
                    put(img, px, py, AMB_RIM)
                elif dist == 2:
                    put(img, px, py, AMB_MID if (ddx <= 0 and ddy <= 0) else AMB_LO)
                elif dist == 1:
                    put(img, px, py, AMB_HI if (ddx <= 0 and ddy <= 0) else AMB_MID)
                else:
                    put(img, px, py, AMB_CORE)

        # 4) Gleaming Brass Rivet Studs terminating each clasp arm
        for rlx, rly in ((14, 3), (3, 14)):
            # Center 2x2 stud
            rx = ox + rlx * sx
            ry = oy + rly * sy
            put(img, rx, ry, AMB_CORE)
            put(img, rx - sx, ry, BRZ_SPEC)
            put(img, rx, ry - sy, BRZ_HI)
            put(img, rx - sx, ry - sy, BRZ_DEEP)

    return img


def make_header_bronze_bar() -> Image.Image:
    """48x24 solid sculpted carved-bronze top header plate with 3px chamfered corners,
    warm metallic gradient, side engraved studs, and deep bottom undercut.
    Patch margins: left=12, right=12, top=6, bottom=6.
    """
    W, H = 48, 24
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    INK = hex_rgba("#0B0806")
    RIM_SPEC = hex_rgba("#F7DA96")
    RIM_HI = hex_rgba("#CE9E58")
    RIM_MID = hex_rgba("#926436")
    RIM_LO = hex_rgba("#4E3016")
    FILL_TOP = hex_rgba("#6A4723")
    FILL_MID = hex_rgba("#4E3218")
    FILL_BOT = hex_rgba("#34200E")
    SHEEN = hex_rgba("#8A5E30")
    CHAMFER = 3

    for y in range(H):
        for x in range(W):
            dx = min(x, W - 1 - x)
            dy = min(y, H - 1 - y)
            md = dx + dy
            if md < CHAMFER:
                continue
            d = min(dx, dy)
            edge_dist = min(d, md - CHAMFER)
            t = max(0.0, min(1.0, (y - 3) / float(H - 7)))
            base = lerp_rgba(FILL_TOP, FILL_MID, t * 2.0) if t < 0.5 else lerp_rgba(FILL_MID, FILL_BOT, (t - 0.5) * 2.0)
            # Subtle brushed bronze texture
            if (x + y * 2) % 7 == 0:
                base = lerp_rgba(base, RIM_HI, 0.10)

            if edge_dist == 0:
                col = INK
            elif edge_dist == 1:
                if y == 1 or x == 1 or (md == CHAMFER + 1 and (x < W // 2 or y < H // 2)):
                    col = RIM_SPEC
                elif y == H - 2 or x == W - 2:
                    col = RIM_LO
                else:
                    col = RIM_HI
            elif edge_dist == 2:
                if y == 2:
                    col = SHEEN
                elif y == H - 3:
                    col = hex_rgba("#241408")
                elif x == 2:
                    col = RIM_MID
                elif x == W - 3:
                    col = RIM_LO
                else:
                    col = base
            else:
                col = base
            put(img, x, y, col)

    # Decorative carved bronze studs at left/right corner insets
    for rx, ry in ((4, 4), (W - 6, 4), (4, H - 6), (W - 6, H - 6)):
        draw_rivet_2x2(img, rx, ry, hex_rgba("#FFF5C0"), hex_rgba("#E0A244"), hex_rgba("#3D220B"))

    # Subtle engraved notch ticks along top/bottom bronze rim center
    for px in (16, 23, 24, 31):
        put(img, px, 2, RIM_HI)
        put(img, px, H - 3, RIM_LO)

    return img


def make_notched_plaque(
    W: int,
    H: int,
    ink_hex: str,
    rim_hi_hex: str,
    rim_mid_hex: str,
    rim_lo_hex: str,
    fill_top_hex: str,
    fill_mid_hex: str,
    fill_bot_hex: str,
    sheen_hex: str,
    rivet_hi_hex: str,
    rivet_mid_hex: str,
    rivet_lo_hex: str,
    notch_size: int = 3,
    glow_inner: bool = False,
) -> Image.Image:
    """Crisp beveled pixel-art plaque with UNMISTAKABLE INSET NOTCHED CORNERS
    (stepped concave corner cutouts + thick metallic bevels + corner rivets).
    Zero sharp 90-degree corners!
    """
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    INK = hex_rgba(ink_hex)
    RIM_HI = hex_rgba(rim_hi_hex)
    RIM_MID = hex_rgba(rim_mid_hex)
    RIM_LO = hex_rgba(rim_lo_hex)
    FILL_TOP = hex_rgba(fill_top_hex)
    FILL_MID = hex_rgba(fill_mid_hex)
    FILL_BOT = hex_rgba(fill_bot_hex)
    SHEEN = hex_rgba(sheen_hex)
    RIV_HI = hex_rgba(rivet_hi_hex)
    RIV_MID = hex_rgba(rivet_mid_hex)
    RIV_LO = hex_rgba(rivet_lo_hex)

    # Inset corner notch mask: cut out a stepped notch of size (notch_size x notch_size)
    # minus its inner corner (creating a tactile carved bracket notch at all 4 corners!)
    def inside(x: int, y: int) -> bool:
        if x < 0 or y < 0 or x >= W or y >= H:
            return False
        dx = min(x, W - 1 - x)
        dy = min(y, H - 1 - y)
        # Concave stepped notch cutout: remove (dx < notch_size and dy < notch_size) EXCEPT when dx == notch_size-1 and dy == notch_size-1?
        # Even cleaner: a crisp 3x3 inset square notch (dx < notch_size and dy < notch_size) so the outer outline
        # literally steps inward 3px horizontally and vertically at every single corner!
        if dx < notch_size and dy < notch_size:
            return False
        return True

    # Compute exact pixel distance to exterior (Chebyshev-ish 8-neighbor distance so borders wrap notches cleanly!)
    dist_map = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if not inside(x, y):
                dist_map[y][x] = 0
                continue
            # Check rings 1, 2, 3, 4
            dval = 5
            for r in (1, 2, 3, 4):
                hit = False
                for oy in range(-r, r + 1):
                    for ox in range(-r, r + 1):
                        if max(abs(ox), abs(oy)) != r:
                            continue
                        if not inside(x + ox, y + oy):
                            hit = True
                            break
                    if hit:
                        break
                if hit:
                    dval = r
                    break
            dist_map[y][x] = dval

    for y in range(H):
        for x in range(W):
            d = dist_map[y][x]
            if d == 0:
                continue
            dx = min(x, W - 1 - x)
            dy = min(y, H - 1 - y)
            t = max(0.0, min(1.0, (y - 3) / float(max(1, H - 7))))
            base = lerp_rgba(FILL_TOP, FILL_MID, t * 2.0) if t < 0.5 else lerp_rgba(FILL_MID, FILL_BOT, (t - 0.5) * 2.0)
            if (x + y) % 6 == 0:
                base = lerp_rgba(base, RIM_HI, 0.05)

            if d == 1:
                col = INK
            elif d == 2:
                # Raised metallic outer bevel hugging the stepped notch contour!
                # Top-left faces catch bright specular light; bottom-right catch deep shadow
                top_exposed = (not inside(x, y - 2)) or (not inside(x, y - 1))
                left_exposed = (not inside(x - 2, y)) or (not inside(x - 1, y))
                bot_exposed = (not inside(x, y + 2)) or (not inside(x, y + 1))
                right_exposed = (not inside(x + 2, y)) or (not inside(x + 1, y))
                if top_exposed or left_exposed:
                    col = RIM_HI
                elif bot_exposed or right_exposed:
                    col = RIM_LO
                else:
                    col = RIM_MID
            elif d == 3:
                # Secondary bevel / metallic sheen step
                top_near = not inside(x, y - 3)
                bot_near = not inside(x, y + 3)
                if top_near:
                    col = SHEEN
                elif bot_near:
                    col = lerp_rgba(FILL_BOT, INK, 0.45)
                else:
                    col = RIM_MID if glow_inner else lerp_rgba(RIM_MID, FILL_MID, 0.55)
            else:
                col = base
                if glow_inner and y == 4:
                    col = lerp_rgba(base, SHEEN, 0.35)
            put(img, x, y, col)

    # Crisp corner rivets tucked cleanly inside each notched corner shoulder (keeping bevel rim 100% unbroken!)
    rx_l = notch_size + 2
    rx_r = W - notch_size - 4
    ry_t = notch_size + 2
    ry_b = H - notch_size - 4
    for rx, ry in ((rx_l, ry_t), (rx_r, ry_t), (rx_l, ry_b), (rx_r, ry_b)):
        draw_rivet_2x2(img, rx, ry, RIV_HI, RIV_MID, RIV_LO)

    return img


def make_recessed_slate_pill() -> Image.Image:
    """32x20 recessed beveled dark-obsidian well with 2px chamfered corners,
    sunken top-left inner shadow, and warm bronze bottom-right catchlight.
    Patch margins: left=8, right=8, top=5, bottom=5.
    """
    W, H = 32, 20
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    INK = hex_rgba("#06070B")
    TOP_SHADOW = hex_rgba("#4E351D")   # sunken top-left aged-bronze rim (visible on both bronze & basalt!)
    BOT_CATCH = hex_rgba("#C69454")    # warm sunlit bottom-right bronze catchlight
    MID_RIM = hex_rgba("#7C5832")
    WELL_TOP = hex_rgba("#090B10")
    WELL_MID = hex_rgba("#10131C")
    WELL_BOT = hex_rgba("#151924")
    CHAMFER = 2

    for y in range(H):
        for x in range(W):
            dx = min(x, W - 1 - x)
            dy = min(y, H - 1 - y)
            md = dx + dy
            if md < CHAMFER:
                continue
            d = min(dx, dy)
            edge_dist = min(d, md - CHAMFER)
            t = max(0.0, min(1.0, (y - 3) / float(H - 7)))
            well = lerp_rgba(WELL_TOP, WELL_MID, t * 2.0) if t < 0.5 else lerp_rgba(WELL_MID, WELL_BOT, (t - 0.5) * 2.0)
            if edge_dist == 0:
                # Outer recessed bevel (dark top-left, warm catchlight bottom-right!)
                if y == 0 or x == 0 or (md == CHAMFER and x < W // 2 and y < H // 2):
                    col = TOP_SHADOW
                elif y == H - 1 or x == W - 1 or (md == CHAMFER and x >= W // 2 and y >= H // 2):
                    col = BOT_CATCH
                else:
                    col = MID_RIM
            elif edge_dist == 1:
                col = INK
            elif edge_dist == 2:
                if y == 2 or x == 2:
                    col = hex_rgba("#06080C")  # deep inner recess shadow
                elif y == H - 3 or x == W - 3:
                    col = hex_rgba("#222634")  # soft inner lower rim
                else:
                    col = well
            else:
                col = well
            put(img, x, y, col)

    return img


def make_portrait_bezel(amber_highlight: bool = False) -> Image.Image:
    """32x32 recessed, deeply beveled square portrait bezel with bold 3px notched/chamfered corners,
    thick multi-tone bronze (or burnished gold-amber) rim, 4 gleaming corner rivets, and deep
    recessed dark-obsidian inner shadow well. Patch margins = 9 all around.
    """
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    INK = hex_rgba("#09090D")
    if amber_highlight:
        RIM_SPEC = hex_rgba("#FFF7C4")
        RIM_HI = hex_rgba("#FFD45C")
        RIM_MID = hex_rgba("#E0942A")
        RIM_LO = hex_rgba("#7C440E")
        WELL_TOP = hex_rgba("#121016")
        WELL_MID = hex_rgba("#1B171D")
        WELL_BOT = hex_rgba("#231D22")
        WELL_SH = hex_rgba("#09080C")
        WELL_CATCH = hex_rgba("#52391C")
        RIV_HI = hex_rgba("#FFFAD6")
        RIV_MID = hex_rgba("#F4A236")
        RIV_LO = hex_rgba("#623008")
    else:
        RIM_SPEC = hex_rgba("#EBC47D")
        RIM_HI = hex_rgba("#B9894C")
        RIM_MID = hex_rgba("#8A5E35")
        RIM_LO = hex_rgba("#462C15")
        WELL_TOP = hex_rgba("#0D0F16")
        WELL_MID = hex_rgba("#141722")
        WELL_BOT = hex_rgba("#1A1E2B")
        WELL_SH = hex_rgba("#07080D")
        WELL_CATCH = hex_rgba("#2E3345")
        RIV_HI = hex_rgba("#F7D892")
        RIV_MID = hex_rgba("#AE7C42")
        RIV_LO = hex_rgba("#38220D")

    CHAMFER = 3

    for y in range(H):
        for x in range(W):
            dx = min(x, W - 1 - x)
            dy = min(y, H - 1 - y)
            md = dx + dy
            if md < CHAMFER:
                continue
            d = min(dx, dy)
            edge_dist = min(d, md - CHAMFER)
            t = max(0.0, min(1.0, (y - 5) / float(H - 11)))
            well = lerp_rgba(WELL_TOP, WELL_MID, t * 2.0) if t < 0.5 else lerp_rgba(WELL_MID, WELL_BOT, (t - 0.5) * 2.0)

            if edge_dist == 0:
                col = INK
            elif edge_dist == 1:
                if y == 1 or x == 1 or (md == CHAMFER + 1 and (x < W // 2 or y < H // 2)):
                    col = RIM_SPEC
                elif y == H - 2 or x == W - 2:
                    col = RIM_LO
                else:
                    col = RIM_HI
            elif edge_dist == 2:
                if y == H - 3 or x == W - 3:
                    col = RIM_LO
                elif y == 2 or x == 2:
                    col = RIM_HI
                else:
                    col = RIM_MID
            elif edge_dist == 3:
                # Crisp dark step down into the recessed square well
                col = INK
            elif edge_dist == 4:
                # Deep top-left inner drop shadow, subtle bottom-right inner catchlight
                if y == 4 or x == 4:
                    col = WELL_SH
                elif y == H - 5 or x == W - 5:
                    col = WELL_CATCH
                else:
                    col = WELL_TOP
            elif edge_dist == 5:
                if y == 5 or x == 5:
                    col = lerp_rgba(WELL_SH, well, 0.45)
                else:
                    col = well
            else:
                col = well
            put(img, x, y, col)

    # 4 Gleaming Corner Rivets set cleanly onto the thick bronze bevel corners
    for rx, ry in ((3, 3), (W - 5, 3), (3, H - 5), (W - 5, H - 5)):
        draw_rivet_2x2(img, rx, ry, RIV_HI, RIV_MID, RIV_LO)

    return img


def make_aurora_redcap_avatar() -> Image.Image:
    """Crisp 16x16 pixel-art portrait icon of Aurora wearing her classic red-and-white cap,
    copper-red hair, bright teal eyes, and dark-green explorer jacket collar.
    """
    rows = [
        "0000111111110000",
        "0001RRRRRRRR1000",
        "001RRWWWWWWRR100",
        "001RRWWKKWWRR100",
        "01RRRRRRRRRRRR10",
        "0111DDDDDDDD1110",
        "001HHHSSSSHHH100",
        "01HHSSSTTSSSHH10",
        "01HHSSTSSSTSHH10",
        "01HHSSESSSESHH10",
        "01HHSSSSSSSSHH10",
        "001HSSSMMSSSH100",
        "001HHSSSSSSHH100",
        "0001GG1AA1GG1000",
        "001GGG1GG1GGG100",
        "0011111111111100",
    ]
    pal = {
        "1": hex_rgba("#120C14"),  # crisp dark ink outline
        "R": hex_rgba("#D93832"),  # classic red cap dome
        "D": hex_rgba("#8F1F22"),  # red cap brim shadow
        "W": hex_rgba("#F8F4EA"),  # crisp white front cap panel
        "K": hex_rgba("#F4A236"),  # amber fossil crest on cap
        "H": hex_rgba("#C45B38"),  # Aurora's copper-red hair
        "S": hex_rgba("#F7C8A6"),  # warm skin tone
        "T": hex_rgba("#6E3220"),  # eyebrows / upper lash
        "E": hex_rgba("#248C8E"),  # bright teal eyes
        "M": hex_rgba("#D28B72"),  # gentle smile
        "G": hex_rgba("#1E6446"),  # dark green explorer coat
        "A": hex_rgba("#F4B63E"),  # golden amber pendant
    }
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                img.putpixel((x, y), pal[ch])
    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)

    assets: dict[str, Image.Image] = {
        "frame_bronze_outer.png": make_frame_bronze_outer(),
        "header_bronze_bar.png": make_header_bronze_bar(),
        "plaque_slate_row.png": make_notched_plaque(
            48, 32,
            ink_hex="#090A0F",
            rim_hi_hex="#C89858",
            rim_mid_hex="#8C6239",
            rim_lo_hex="#472E16",
            fill_top_hex="#232632",
            fill_mid_hex="#191C26",
            fill_bot_hex="#12141C",
            sheen_hex="#363B4C",
            rivet_hi_hex="#F4D288",
            rivet_mid_hex="#A8763C",
            rivet_lo_hex="#3A230E",
            notch_size=3,
            glow_inner=False,
        ),
        "plaque_slate_hover.png": make_notched_plaque(
            48, 32,
            ink_hex="#0B090D",
            rim_hi_hex="#F0C676",
            rim_mid_hex="#BA8440",
            rim_lo_hex="#5A3A18",
            fill_top_hex="#382C20",
            fill_mid_hex="#29211A",
            fill_bot_hex="#1D1713",
            sheen_hex="#705634",
            rivet_hi_hex="#FFE89C",
            rivet_mid_hex="#CC8E3E",
            rivet_lo_hex="#482A0E",
            notch_size=3,
            glow_inner=False,
        ),
        "plaque_amber_selected.png": make_notched_plaque(
            48, 32,
            ink_hex="#120A04",
            rim_hi_hex="#FFF5BC",
            rim_mid_hex="#F4A236",
            rim_lo_hex="#8E4E10",
            fill_top_hex="#7A4F1C",
            fill_mid_hex="#583713",
            fill_bot_hex="#38220B",
            sheen_hex="#F0B248",
            rivet_hi_hex="#FFFAD4",
            rivet_mid_hex="#F4A236",
            rivet_lo_hex="#68350A",
            notch_size=3,
            glow_inner=True,
        ),
        "btn_crimson_bronze.png": make_notched_plaque(
            48, 26,
            ink_hex="#12070A",
            rim_hi_hex="#E2B46E",
            rim_mid_hex="#9A6B3A",
            rim_lo_hex="#4D2F15",
            fill_top_hex="#6E242B",
            fill_mid_hex="#4D171D",
            fill_bot_hex="#300D11",
            sheen_hex="#A43D44",
            rivet_hi_hex="#FFF0A8",
            rivet_mid_hex="#D08E3E",
            rivet_lo_hex="#46220C",
            notch_size=3,
            glow_inner=False,
        ),
        "btn_crimson_bronze_focus.png": make_notched_plaque(
            48, 26,
            ink_hex="#140709",
            rim_hi_hex="#FFF5BC",
            rim_mid_hex="#F4A236",
            rim_lo_hex="#944E12",
            fill_top_hex="#8B2E37",
            fill_mid_hex="#661F27",
            fill_bot_hex="#401218",
            sheen_hex="#D25458",
            rivet_hi_hex="#FFFAD4",
            rivet_mid_hex="#F4A236",
            rivet_lo_hex="#622A0C",
            notch_size=3,
            glow_inner=True,
        ),
        "recessed_slate_pill.png": make_recessed_slate_pill(),
        "portrait_bezel_bronze.png": make_portrait_bezel(False),
        "portrait_bezel_amber.png": make_portrait_bezel(True),
        "avatar_aurora_redcap.png": make_aurora_redcap_avatar(),
    }

    for fname, im in assets.items():
        p = OUT_DIR / fname
        im.save(p, "PNG")
        print(f"Wrote {p} ({im.width}x{im.height})")

    # Build a crisp 4x nearest-neighbor composite sheet for visual inspection
    scale = 4
    pad = 16
    sheet_w = 64 * scale + 48 * scale * 2 + pad * 4
    sheet_h = 64 * scale + 32 * scale * 2 + pad * 4
    sheet = Image.new("RGBA", (sheet_w, sheet_h), hex_rgba("#243028"))
    placements = [
        ("frame_bronze_outer.png", pad, pad),
        ("header_bronze_bar.png", pad * 2 + 64 * scale, pad),
        ("recessed_slate_pill.png", pad * 2 + 64 * scale, pad * 2 + 24 * scale),
        ("plaque_slate_row.png", pad * 3 + 64 * scale + 48 * scale, pad),
        ("plaque_slate_hover.png", pad * 3 + 64 * scale + 48 * scale, pad * 2 + 32 * scale),
        ("plaque_amber_selected.png", pad, pad * 2 + 64 * scale),
        ("btn_crimson_bronze.png", pad * 2 + 48 * scale, pad * 2 + 64 * scale),
        ("btn_crimson_bronze_focus.png", pad * 3 + 48 * scale * 2, pad * 2 + 64 * scale),
    ]
    for fname, px, py in placements:
        im = assets[fname]
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        sheet.alpha_composite(big, (px, py))
    sheet.save(PREVIEW_PATH, "PNG")
    print(f"Wrote preview {PREVIEW_PATH} ({sheet.width}x{sheet.height})")


if __name__ == "__main__":
    main()
