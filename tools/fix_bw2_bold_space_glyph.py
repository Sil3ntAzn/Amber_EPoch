#!/usr/bin/env python3
"""Cleanly strips the stray 1-bit baseline contour from glyph U+0020 (space)
inside res://assets/fonts/pokemon_bw2_bold.ttf while preserving exact advance width
and every other glyph byte-for-byte.

Why: In Godot 4 with FONT_ANTIALIASING_NONE (monochrome FreeType rasterizer),
the degenerate contour in space (0x20) rendered stray 1px underscore dots beneath
spaces in "YOUR GOLD: 2,450 G", "AMBER SYNDICATE GRUNT A", etc.
"""

from __future__ import annotations

import struct
from pathlib import Path
from PIL import ImageFont

FONT_PATH = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\fonts\pokemon_bw2_bold.ttf")


def calc_checksum(data: bytes) -> int:
    pad = (4 - (len(data) % 4)) % 4
    padded = data + b"\x00" * pad
    total = 0
    for i in range(0, len(padded), 4):
        total = (total + struct.unpack(">I", padded[i : i + 4])[0]) & 0xFFFFFFFF
    return total


def find_space_glyph_id(cmap_data: bytes) -> int:
    _ver, num_tables = struct.unpack(">HH", cmap_data[:4])
    for i in range(num_tables):
        pid, eid, offset = struct.unpack(">HHI", cmap_data[4 + i * 8 : 12 + i * 8])
        fmt = struct.unpack(">H", cmap_data[offset : offset + 2])[0]
        if fmt == 4:
            length, _lang, seg_count_x2 = struct.unpack(">HHH", cmap_data[offset + 2 : offset + 8])
            seg_count = seg_count_x2 // 2
            end_codes_off = offset + 14
            start_codes_off = end_codes_off + seg_count * 2 + 2
            id_delta_off = start_codes_off + seg_count * 2
            id_range_off = id_delta_off + seg_count * 2
            for s in range(seg_count):
                end_c = struct.unpack(">H", cmap_data[end_codes_off + s * 2 : end_codes_off + s * 2 + 2])[0]
                start_c = struct.unpack(">H", cmap_data[start_codes_off + s * 2 : start_codes_off + s * 2 + 2])[0]
                if start_c <= 0x20 <= end_c:
                    id_delta = struct.unpack(">h", cmap_data[id_delta_off + s * 2 : id_delta_off + s * 2 + 2])[0]
                    id_ro = struct.unpack(">H", cmap_data[id_range_off + s * 2 : id_range_off + s * 2 + 2])[0]
                    if id_ro == 0:
                        return (0x20 + id_delta) & 0xFFFF
                    ro_pos = id_range_off + s * 2 + id_ro + (0x20 - start_c) * 2
                    gid = struct.unpack(">H", cmap_data[ro_pos : ro_pos + 2])[0]
                    return (gid + id_delta) & 0xFFFF if gid != 0 else 0
    raise RuntimeError("Could not locate space glyph (U+0020) in cmap format 4 table.")


def strip_space_contours(raw: bytes) -> bytes:
    sfnt_ver, num_tables, search_range, entry_sel, range_shift = struct.unpack(">IHHHH", raw[:12])
    tables: dict[str, bytes] = {}
    order: list[str] = []
    for i in range(num_tables):
        rec = raw[12 + i * 16 : 28 + i * 16]
        tag_b, _csum, offset, length = struct.unpack(">4sIII", rec)
        tag = tag_b.decode("ascii")
        tables[tag] = raw[offset : offset + length]
        order.append(tag)

    head = bytearray(tables["head"])
    index_to_loc_format = struct.unpack(">h", head[50:52])[0]
    num_glyphs = struct.unpack(">H", tables["maxp"][4:6])[0]
    space_gid = find_space_glyph_id(tables["cmap"])

    loca = tables["loca"]
    if index_to_loc_format == 0:
        offsets = [struct.unpack(">H", loca[i * 2 : i * 2 + 2])[0] * 2 for i in range(num_glyphs + 1)]
    else:
        offsets = [struct.unpack(">I", loca[i * 4 : i * 4 + 4])[0] for i in range(num_glyphs + 1)]

    g_start = offsets[space_gid]
    g_end = offsets[space_gid + 1]
    if g_start == g_end:
        print(f"[FONT FIX] Glyph {space_gid} (U+0020) is already empty (0 bytes).")
        return raw

    removed = g_end - g_start
    glyf = tables["glyf"]
    new_glyf = glyf[:g_start] + glyf[g_end:]
    new_offsets = list(offsets)
    for k in range(space_gid + 1, len(new_offsets)):
        new_offsets[k] -= removed

    if index_to_loc_format == 0:
        new_loca = b"".join(struct.pack(">H", off // 2) for off in new_offsets)
    else:
        new_loca = b"".join(struct.pack(">I", off) for off in new_offsets)

    tables["glyf"] = new_glyf
    tables["loca"] = new_loca
    # Zero out head.checkSumAdjustment before assembling full file checksum
    head[8:12] = b"\x00\x00\x00\x00"
    tables["head"] = bytes(head)

    # Assemble valid OpenType/TrueType binary with 4-byte aligned tables & exact checksums
    sorted_tags = sorted(order)
    header_size = 12 + len(sorted_tags) * 16
    cur_off = header_size
    dir_entries = []
    body_chunks = []
    head_offset = 0
    for tag in sorted_tags:
        tdata = tables[tag]
        csum = calc_checksum(tdata)
        if tag == "head":
            head_offset = cur_off
        dir_entries.append(struct.pack(">4sIII", tag.encode("ascii"), csum, cur_off, len(tdata)))
        pad = (4 - (len(tdata) % 4)) % 4
        body_chunks.append(tdata + b"\x00" * pad)
        cur_off += len(tdata) + pad

    out = bytearray(struct.pack(">IHHHH", sfnt_ver, len(sorted_tags), search_range, entry_sel, range_shift))
    out.extend(b"".join(dir_entries))
    out.extend(b"".join(body_chunks))

    whole_csum = calc_checksum(bytes(out))
    adj = (0xB1B0AFBA - whole_csum) & 0xFFFFFFFF
    out[head_offset + 8 : head_offset + 12] = struct.pack(">I", adj)
    print(f"[FONT FIX] Stripped {removed} stray contour bytes from space glyph gid={space_gid}.")
    return bytes(out)


def main() -> None:
    raw = FONT_PATH.read_bytes()
    before_f = ImageFont.truetype(str(FONT_PATH), 27)
    before_adv = before_f.getlength(" ")
    before_text_mask = list(before_f.getmask("YOURGOLD:2,450G", mode="1"))
    del before_f

    fixed = strip_space_contours(raw)
    FONT_PATH.write_bytes(fixed)

    for sz in (9, 10, 16, 27, 30):
        af = ImageFont.truetype(str(FONT_PATH), sz)
        sp_bbox = af.getmask(" ", mode="1").getbbox()
        assert sp_bbox is None, f"Space still has ink at size {sz}: {sp_bbox}"
    after_f = ImageFont.truetype(str(FONT_PATH), 27)
    assert abs(after_f.getlength(" ") - before_adv) < 0.01, "Space advance changed!"
    assert list(after_f.getmask("YOURGOLD:2,450G", mode="1")) == before_text_mask, "Visible glyphs changed!"
    print(f"[FONT FIX] Verified OK! Space advance={after_f.getlength(' ')}px, 1-bit space ink=None across all sizes!")


if __name__ == "__main__":
    main()
