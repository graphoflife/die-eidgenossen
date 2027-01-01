"""The Alps abroad, from Copernicus GLO-30 (a height every 30 m, forests and roofs included; credit in docs/ASSETS.md).

data/land/wide.png:  its made-up hills abroad become real land, softly joined to what swisstopo measured.
data/land/alps.png:  every 200 m, the whole Alps and a band around them, for what lies far away.
The same every 32 m goes thinned into the .land files, by tools/alti/thin_blocks.py afterwards.
data/land/alps_water.png: white = lakes and sea there.
Both: red + 256 * green = height in 0.25 m, blue 255 = water, 64 = measured abroad, 128 = nobody knows.

  python3 -I tools/cover/make_alps.py      (from the project folder; three minutes)
It needs the wide.png of tools/make_land.py: before a second time bring that one back with git.
The tiles are not part of the project: 55 files from https://copernicus-dem-30m.s3.amazonaws.com/"""
import glob
import os
import re
import subprocess

from PIL import Image

SOURCE = os.path.expanduser("~/Documents/CodingProjects/copernicus_data/glo30/")
RAW = os.path.expanduser("~/Documents/CodingProjects/copernicus_data/raw/")     # unpacked, 2.9 GB, may be deleted afterwards
WORK = ".godot/geo/"
WIDE, ALPS = "data/land/wide.png", "data/land/alps.png"
COLUMNS, ROWS = 5040, 3360     # as in alps_heights.c
FINE = os.path.expanduser("~/Documents/CodingProjects/copernicus_data/alps32.raw")     # every 32 m, for tools/alti/thin_blocks.py, 1.3 GB

Image.MAX_IMAGE_PIXELS = None
os.makedirs(RAW, exist_ok=True)
for path in sorted(glob.glob(SOURCE + "*.tif")):
    lat, lon = re.search(r"_N(\d+)_00_E(\d+)_00", path).groups()
    target = f"{RAW}N{lat}_E{lon}.raw"
    if not os.path.exists(target) or os.path.getsize(target) != 3600 * 3600 * 4:
        tile = Image.open(path)
        assert tile.size == (3600, 3600) and tile.mode == "F", path
        open(target, "wb").write(tile.tobytes())
print(len(glob.glob(RAW + "*.raw")), "tiles")
subprocess.run(["gcc", "-O2", "-fopenmp", "-o", WORK + "alps_heights", "tools/cover/alps_heights.c", "-lm"], check=True)
wide = Image.open(WIDE).convert("RGB")
assert not wide.getchannel("B").histogram()[64], "wide.png has its land abroad already"
open(WORK + "wide_in.raw", "wb").write(wide.tobytes())
subprocess.run(["nice", "-n", "19", WORK + "alps_heights", RAW, WORK + "wide_in.raw", WORK + "wide_out.raw", WORK + "alps_out.raw", FINE], check=True)
Image.frombytes("RGB", wide.size, open(WORK + "wide_out.raw", "rb").read()).save(WIDE, optimize=True)
alps = Image.frombytes("RGB", (COLUMNS, ROWS), open(WORK + "alps_out.raw", "rb").read())
alps.save(ALPS, optimize=True)
alps.getchannel("B").point(lambda value: 255 if value == 255 else 0).save(ALPS.replace(".png", "_water.png"), optimize=True)
for name in ("wide_in", "wide_out", "alps_out"):
    os.remove(WORK + name + ".raw")
print(os.path.getsize(WIDE) // 1000, "KB wide,", os.path.getsize(ALPS) // 1000, "KB alps")
