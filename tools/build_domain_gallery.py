"""Build a local album from the Godot captures and measured terrain survey."""
from pathlib import Path
import json
import hashlib
import shutil
import sys
from PIL import Image, ImageStat

root = Path(".godot")
out = Path(sys.argv[1])
old = out.parent / "1.10.7" / "screens"
plans = json.loads((root / "atlas108.json").read_text())
labels = {"Domain":"Domains", "Sanctuary":"Sanctuaries", "Approach":"Summits",
          "Outside":"Town exteriors", "Inside":"Ground floors", "Upstairs":"Lounges"}
records = []
hashes = set()
for folder in ("screens","small","prior"):
    (out/folder).mkdir(exist_ok=True, parents=True)
for batch, size in (("horizons",166), ("sanctuaries",25), ("near",20), ("fronts",42), ("districts",62)):
    source = root / (batch+"108")
    images = sorted((source/"screens").glob("*.png"))
    assert len(images) == size, batch
    for file in images:
        key = file.stem
        kind, name = key.split("__")
        plan = plans.get(key.replace("Approach__", "Domain__"))
        if kind in ("Domain","Sanctuary","Approach"):
            assert plan, key
        raw = hashlib.sha256(file.read_bytes()).hexdigest()
        assert raw not in hashes, key
        hashes.add(raw)
        with Image.open(file) as im:
            im.load()
            assert im.size == (1152,720) and max(ImageStat.Stat(im).stddev[:3]) > 8, key
        for folder in ("screens","small"):
            shutil.copy2(source/folder/file.name,out/folder)
        prev = None
        if kind == "Outside":
            prev = root/"before108/screens"/file.name
        elif kind in ("Domain","Sanctuary","Inside"):
            choices = [old/(prefix+"__"+name+".png") for prefix in
                       {"Domain":["Domain"], "Sanctuary":["Sanctuaries"], "Inside":["Shops","Buildings","Chambers"]}[kind]]
            prev = next((p for p in choices if p.is_file()),None)
        if prev and prev.is_file():
            shutil.copy2(prev,out/"prior"/file.name)
        else:
            prev = None
        records.append([key, labels[kind], bool(prev)])
# Catch mirrored copies as well as identical widths and gaps.
seen = {}
for key, route in plans.items():
    points = tuple(tuple(round(n, 2) for n in p) for p in route[0])
    mirror = tuple((-r, -l, z, gap) for l, r, z, gap in points)
    signature = min(points, mirror)
    assert signature not in seen, (key, seen.get(signature))
    seen[signature] = key
    for rows in route[:2]:
        for p in rows:
            p[:] = [round(v,3) for v in p]
html = Path("tools/domain_gallery.html").read_text(encoding="utf8")
html = html.replace("/*ENTRIES*/",json.dumps(records)).replace("/*SURVEY*/",json.dumps(plans))
(out/"index.html").write_text(html,encoding="utf8")
print(len(records), "distinct captures,",len(plans),"maps,",sum(int(r[2]) for r in records),"comparisons")
