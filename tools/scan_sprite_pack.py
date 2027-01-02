"""Compare decoded front sprites with the installed collection at its display resolution.

The input ZIP is read only. Only image members are decoded. Never execute any pack tools.
"""
import argparse
import collections
import hashlib
import io
from pathlib import Path
import re
import struct
import zipfile
from PIL import Image
import numpy as np

FOLDERS = {"CustomBattlers", "Other/BaseSprites", "Other/Triples",
           "Other/BaseSprites/96x96 sprites + assets"}

def image_key(data):
    with Image.open(io.BytesIO(data)) as image:
        if image.format != "PNG" or max(image.size)>2048:
            raise ValueError("unexpected dimensions or encoding")
        w,h=image.size
        pixels=np.asarray(image.convert("RGBA"))
        # Read the same pixel centers as the game's nearest-neighbor importer.
        if (w,h)!=(96,96):
            pixels=pixels[((np.arange(96)+.5)*h/96).astype(int)[:,None], ((np.arange(96)+.5)*w/96).astype(int)]
        mask=pixels[:,:,3]!=0
        x=np.flatnonzero(mask.any(axis=0))
        y=np.flatnonzero(mask.any(axis=1))
        if not x.size:
            return "blank",w,h
        rect=pixels[y[0]:y[-1]+1,x[0]:x[-1]+1]
        # Treat padding, placement and hidden RGB as irrelevant.
        visible=np.where(rect[:,:,3:4]!=0,rect,0)
        key=hashlib.sha256(bytes(rect.shape[:2])+visible.tobytes()).hexdigest()
        return key,w,h

def scan(items, output):
    count=collections.Counter()
    with open(output,"w",encoding="utf8") as out:
        for i,(name,data) in enumerate(items):
            try:
                key,w,h=image_key(data)
            except Exception as error:
                print("bad file",name,str(error)[:100],flush=True)
                key,w,h="error",0,0
            count[(w,h)]+=1
            out.write(f"{key}\t{w}\t{h}\t{name}\n")
            if i%20000==0: print(i,flush=True)
    print("DONE",sum(count.values()),count.most_common(8))

def archive(path):
    with zipfile.ZipFile(path) as z:
        for member in z.infolist():
            folder,_,name=member.filename.rpartition("/")
            if folder in FOLDERS and name.lower().endswith(".png") and not name.startswith("._"):
                yield member.filename,z.read(member)

def installed(path):
    with open(path,"rb") as f:
        magic,n,width=struct.unpack("<8sII",f.read(16))
        if magic!=b"AESPK001" or width!=36: raise ValueError("unexpected sprite format")
        for key,offset,size in struct.iter_unpack("<36sQI",f.read(n*48)):
            f.seek(offset)
            yield key.rstrip(b"\0").decode("ascii"), f.read(size)
    for folder in ["assets/sprites/infinite_fusion","assets/sprites/battlers","assets/sprites/cutouts","assets/sprites/fusions","assets/sprites/triple_fusions","assets/sprites/shiny"]:
        for name in sorted(Path(folder).rglob("*.png")):
            yield name.as_posix(),name.read_bytes()

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=["archive","installed"])
    parser.add_argument("input")
    parser.add_argument("report")
    args=parser.parse_args()
    scan((archive if args.mode=="archive" else installed)(args.input),args.report)
