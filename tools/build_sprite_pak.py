#!/usr/bin/env python3
"""
Build Amber Epoch's single-file O(log N) binary sprite archive (`ported_dex_sprites.pak`)
from `assets/ported_dex/sprites/` (all base, 242k Infinite Fusion + 395 handcrafted flagships,
and triple fusion PNGs).

Format (AESPK001):
  Header (16 bytes):
    0..7   : ASCII magic b"AESPK001"
    8..11  : uint32 LE entry count
    12..15 : uint32 LE path field width (36 bytes; record stride = 48 bytes)
  Sorted Index Table (count * 48 bytes, sorted lexicographically by ASCII relpath):
    0..35  : lowercase ASCII relpath (e.g. "fusions/1.100_badass.png"), NUL-padded
    36..43 : uint64 LE byte offset of raw PNG payload in file
    44..47 : uint32 LE byte length of raw PNG payload
  Payload:
    Raw PNG bytes concatenated back-to-back.
"""

import argparse
import hashlib
import os
import struct
import sys
import time

MAGIC = b"AESPK001"
PATH_WIDTH = 36
RECORD_STRUCT = struct.Struct(f"<{PATH_WIDTH}sQI")
HEADER_STRUCT = struct.Struct("<8sII")


def build_pak(sprites_root: str, out_pak: str) -> None:
    t0 = time.perf_counter()
    entries = []
    for dp, _dn, fn in os.walk(sprites_root):
        for f in fn:
            if not f.lower().endswith(".png"):
                continue
            full_path = os.path.join(dp, f)
            rel = os.path.relpath(full_path, sprites_root).replace("\\", "/").lower()
            rel_b = rel.encode("ascii")
            if len(rel_b) > PATH_WIDTH:
                raise ValueError(f"Relative sprite path exceeds {PATH_WIDTH} bytes: {rel}")
            size = os.path.getsize(full_path)
            if size <= 0:
                continue
            entries.append((rel_b, full_path, size))

    entries.sort(key=lambda item: item[0])
    count = len(entries)
    if count == 0:
        raise RuntimeError(f"No PNG sprites found in {sprites_root}")

    index_size = count * RECORD_STRUCT.size
    data_start = HEADER_STRUCT.size + index_size

    os.makedirs(os.path.dirname(os.path.abspath(out_pak)), exist_ok=True)
    tmp_pak = out_pak + ".tmp"

    # Pre-compute offsets
    offset = data_start
    index_records = bytearray(index_size)
    for i, (rel_b, _fp, sz) in enumerate(entries):
        RECORD_STRUCT.pack_into(index_records, i * RECORD_STRUCT.size, rel_b, offset, sz)
        offset += sz

    h = hashlib.sha256()
    with open(tmp_pak, "wb", buffering=4 * 1024 * 1024) as out_f:
        hdr = HEADER_STRUCT.pack(MAGIC, count, PATH_WIDTH)
        out_f.write(hdr)
        h.update(hdr)
        out_f.write(index_records)
        h.update(index_records)

        for _rel_b, fp, expected_sz in entries:
            with open(fp, "rb") as sf:
                raw = sf.read()
            if len(raw) != expected_sz:
                raise IOError(f"Size changed while packing {fp}: {len(raw)} != {expected_sz}")
            out_f.write(raw)
            h.update(raw)

    if os.path.exists(out_pak):
        os.remove(out_pak)
    os.replace(tmp_pak, out_pak)

    elapsed = time.perf_counter() - t0
    total_mb = os.path.getsize(out_pak) / (1024.0 * 1024.0)
    print(f"[SPRITE PAK] Built {out_pak}")
    print(f"  Entries : {count:,} PNGs")
    print(f"  Size    : {total_mb:.2f} MB (index: {index_size / (1024*1024):.2f} MB)")
    print(f"  SHA-256 : {h.hexdigest().upper()}")
    print(f"  Time    : {elapsed:.2f}s")

    # Quick integrity spot check
    with open(out_pak, "rb") as vf:
        vhdr = HEADER_STRUCT.unpack(vf.read(HEADER_STRUCT.size))
        assert vhdr == (MAGIC, count, PATH_WIDTH), f"Header mismatch: {vhdr}"
        for probe_idx in [0, count // 3, (count * 2) // 3, count - 1]:
            vf.seek(HEADER_STRUCT.size + probe_idx * RECORD_STRUCT.size)
            pb, poff, plen = RECORD_STRUCT.unpack(vf.read(RECORD_STRUCT.size))
            vf.seek(poff)
            sig = vf.read(8)
            assert sig == b"\x89PNG\r\n\x1a\n", f"Bad PNG signature at idx {probe_idx}: {pb}"
    print("  Integrity spot-check: PASS (valid PNG signatures across archive)")


def main() -> int:
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    workspace_root = os.path.dirname(project_root)

    parser = argparse.ArgumentParser(description="Build Amber Epoch ported_dex_sprites.pak")
    parser.add_argument(
        "--sprites-dir",
        default=os.path.join(project_root, "assets", "ported_dex", "sprites"),
        help="Root sprites directory (base/, fusions/, triples/)",
    )
    parser.add_argument(
        "--output",
        default=os.path.join(workspace_root, "release", "ported_dex_sprites.pak"),
        help="Destination .pak path",
    )
    args = parser.parse_args()
    build_pak(args.sprites_dir, args.output)
    return 0


if __name__ == "__main__":
    sys.exit(main())
