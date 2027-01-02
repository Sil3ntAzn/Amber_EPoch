"""Build and verify a supplemental sprite pack without modifying either input.

Run scan_sprite_pack.py on the source archive and installed AESPK001 first.
From the project root run python tools/import_sprite_pack.py <archive.zip>
    <archive.tsv> <installed.tsv> [--verify].
Only credited, finished battlers are eligible. The 96x96 workspace contains
drafts, fragments and stale versions sharing the published file names.
"""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import zipfile
import zlib

from scan_sprite_pack import image_key, FOLDERS

PACK = Path("assets/tributes")
INDEX = Path("data/tribute_index.json")
REPORT = Path("docs/run-1.10.6/import.json")
ROOT = "res://assets/ported_dex/sprites/"
# Canonical IF numbers, independent of national dex / game database IDs.
EXTRA = {"nidoran_f": 29, "nidoran_m": 32, "mr_mime": 122,
         "tornadus": 577, "thundurus": 579, "landorus": 581,
         "tornadus_incarnate": 577, "thundurus_incarnate": 579,
         "landorus_incarnate": 581}
FORMS = {466: 467, 450: 470, 577: 578, 579: 580, 581: 582}


def rows(path):
    with path.open(encoding="utf-8") as f:
        for line in f:
            d, w, h, name = line.rstrip("\n").split("\t")
            yield name, d, int(w), int(h)


def checked_png(raw):
    # Some files have a bad iCCP checksum. Never relax validation on
    # image data, dimensions, transparency, palette or any critical chunk.
    buf = bytearray(raw[:8])
    i = 8
    while i < len(raw):
        n, tag = struct.unpack_from(">I4s", raw, i)
        end = i + 12 + n
        crc = struct.unpack_from(">I", raw, end - 4)[0]
        if zlib.crc32(raw[i + 4:end - 4]) != crc:
            if tag != b"iCCP":
                raise ValueError("bad PNG checksum")
        else:
            buf.extend(raw[i:end])
        if tag == b'IEND':
            break
        i = end
    return bytes(buf)


def write_json(file, data):
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8", newline="\n")


def build(args, z):
    poses = json.loads(Path("data/tribute_poses.json").read_text(encoding="utf8"))
    mapping = {k: v[0] for k, v in poses.items()} | EXTRA
    base = {}
    old = {}
    for name, d, _, _ in rows(args.installed):
        if len(d) == 64:
            base[name] = d
            old.setdefault(d, "res://" + name if name.startswith("assets/") else ROOT + name)
    for folder in ["assets/sprites", "assets/sprites/legendaries"]:
        for file in sorted(Path(folder).glob("*.png")):
            d = image_key(file.read_bytes())[0]
            old.setdefault(d, "res://" + file.as_posix())
    credits = {r[0].lower(): r[1:] for r in csv.reader(io.TextIOWrapper(
        z.open("Sprite_Credits.csv"), encoding="utf-8-sig", errors="strict")) if r}
    pack_files = {f.filename for f in z.infolist() if f.filename.lower().endswith(".png")}
    live = set(mapping.values()) | set(FORMS.values())
    index = {"ids": mapping, "forms": FORMS, "options": defaultdict(list),
             "references": {}, "portraits": {}, "credits": {}}
    selected = {}
    for slug, (num, alt, title) in poses.items():
        name = f"fusions/{num}.{num}_badass{alt if alt > 1 else ''}.png"
        digest = base[name]
        if digest in selected:
            raise ValueError("duplicate tribute " + slug)
        selected[digest] = slug
        index["portraits"][slug] = [title, ROOT + name, "Infinite Fusion community"]
    stats, reasons = Counter(), Counter()
    kinds = Counter()
    added, processed = set(), set()
    parts = [bytearray()]
    missing = set()
    count = 0
    for name, digest, w, h in rows(args.archive):
        folder, _, filename = name.rpartition("/")
        stem = filename[:-4].lower()
        if folder not in FOLDERS or folder.endswith("assets"):
            continue
        if name not in pack_files or (stem in processed and stem != "144.145.146i"):
            raise ValueError("unmatched or ambiguous source " + name)
        count += 1
        processed.add(stem)
        match = re.fullmatch(r"(\d+(?:\.\d+){0,2})[a-z]*", stem)
        if not match:
            raise ValueError(stem)
        key = match[1]
        ids = list(map(int, key.split(".")))
        if key == "0":
            reasons["placeholder"] += 1
            continue
        artist, _, tags = credits.get(stem, ("", "", ""))
        artist = artist or "Infinite Fusion community"
        tag_parts = tags.split(";")
        ref = " · ".join(tag_parts[1:]) or "Tribute" if "reference" in tags.lower() else ""
        if digest == "error":
            digest, w, h = image_key(checked_png(z.read(name)))
            stats["recovered_profiles"] += 1
        if w != h or w not in (96, 288) or len(digest) != 64:
            raise ValueError(name)
        if digest in selected:
            portrait = index["portraits"][selected[digest]]
            portrait[2] = artist
            if ref:
                portrait[0] = ref
        if digest in old:
            reasons["already_installed"] += 1
            path = old[digest]
            if ref:
                index["references"][path] = [ref, artist]
            # Per-variant credit for existing base art.
            if len(ids) == 1:
                index["credits"][path] = artist
            continue
        if digest in added:
            reasons["repeat_in_pack"] += 1
            continue
        raw = checked_png(z.read(name))
        if image_key(raw)[0] != digest:
            raise ValueError("source changed: " + name)
        if len(parts[-1]) + len(raw) > 32 * 1024 * 1024:
            parts.append(bytearray())
        item = [stem + "-" + digest[:12], artist, ref, len(parts) - 1, len(parts[-1]), len(raw)]
        index["options"][key].append(item)
        parts[-1].extend(raw)
        added.add(digest)
        kinds[("base", "fusion", "triple")[len(ids)-1]] += 1
        if set(ids) - live:
            stats["unmatched_parent"] += 1
            missing.update(set(ids) - live)
        if ref:
            stats["new_tagged_references"] += 1
    if processed - credits.keys() != {"296.147a", "0"} or credits.keys() - processed != {"104v", "296.147b"}:
        raise ValueError("incomplete inventory")
    stats.update(dict(production_files=count, all_png=len(pack_files),
                      unique_new=len(added), original_library_distinct=len(old),
                      existing_tagged_references=len(index["references"])))
    assert len(added) + sum(reasons.values()) == count
    raw_json = json.dumps(index, ensure_ascii=False, separators=(",", ":")) + "\n"
    if not args.verify:
        PACK.mkdir(exist_ok=True)
        for i, data in enumerate(parts):
            (PACK / f"november_{i}.bin").write_bytes(data)
        INDEX.write_text(raw_json, encoding="utf8", newline="\n")
    assert INDEX.read_text(encoding="utf8") == raw_json
    loaded = json.loads(INDEX.read_text(encoding="utf8"))
    decoded = set()
    streams = [(PACK / f"november_{i}.bin").read_bytes() for i in range(len(parts))]
    for items in loaded["options"].values():
        for stem, _, _, i, offset, size in items:
            raw = streams[i][offset:offset + size]
            digest = image_key(raw)[0]
            if len(raw) != size or digest in old or digest in decoded:
                raise ValueError("bad or duplicate stored image " + stem)
            decoded.add(digest)
    assert added == decoded
    report = {"archive": args.zip.name, "stats": stats, "excluded": reasons,
              "new_by_type": kinds, "unbound_if_ids": sorted(missing),
              "verified_distinct_new": len(decoded), "duplicates_after_import": 0,
              "sha256": [hashlib.sha256(p).hexdigest() for p in streams]}
    if not args.verify:
        write_json(REPORT, report)
    assert report == json.loads(REPORT.read_text(encoding="utf8"))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("zip", "archive", "installed"):
        cli.add_argument(arg, type=Path)
    cli.add_argument("--verify", action="store_true")
    args = cli.parse_args()
    with zipfile.ZipFile(args.zip) as source:
        build(args, source)
