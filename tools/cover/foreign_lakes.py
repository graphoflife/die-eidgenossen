"""Adds the lakes abroad to what tools/cover/make_waters.py made: that one knows only what swissALTI3D has measured.

Shores and names come from the map (swissTLMRegio, which goes some way beyond the border), levels from
Copernicus GLO-30. Reservoirs stand there in all years: when they were built nobody has looked up.
Run after make_waters.py and tools/cover/make_alps.py, from the project folder. Once: it adds to
the pictures, so before a second time make_waters.py or git has to bring the old ones back:

    python3 tools/cover/foreign_lakes.py"""
import json
import math
import mmap
import os
import statistics
import struct
from collections import defaultdict

from PIL import Image, ImageDraw

import make_cover as cover
import make_waters as waters

FINE = os.path.expanduser("~/Documents/CodingProjects/copernicus_data/alps32.raw")   # tools/cover/alps_heights.c
FINE_WEST, FINE_NORTH, FINE_STEP, FINE_ACROSS = 330000, 434000, 32, 31500            # LV03
CELL = 25                # metres of the picture
REACH = 64.0             # metres from the shore that the picture knows
COUNTRY = "data/land/switzerland.png"    # inside white, every 200 m, from the same corner
SMALLEST = 3             # cells of the picture
SHORE = 128              # its value on the shore, StandingWater.SHORE
LAKES = waters.OUT + "lakes.json"


def distances(rings):
    """{(column, row): metres}, above 0 on the water, for all values of the picture near the lake or on it."""
    points = [p for ring in rings for p in ring]
    pad = math.ceil(REACH / CELL) + 1
    left, top = int(min(x for x, _ in points)) - pad, int(min(y for _, y in points)) - pad
    wide, high = int(max(x for x, _ in points)) + pad + 1 - left, int(max(y for _, y in points)) + pad + 1 - top
    mask = Image.new("L", (wide, high))
    pen = ImageDraw.Draw(mask)
    for holes in (False, True):
        for ring in rings:
            if len(ring) > 2 and cover.is_hole(ring) == holes:
                pen.polygon([(x - left, y - top) for x, y in ring], fill=0 if holes else 1)
    inside, near, reach = mask.load(), {}, REACH / CELL
    for ring in rings:
        for (ax, ay), (bx, by) in zip(ring, ring[1:]):
            dx, dy = bx - ax, by - ay
            long = dx * dx + dy * dy
            for y in range(math.ceil(min(ay, by) - reach), math.floor(max(ay, by) + reach) + 1):
                for x in range(math.ceil(min(ax, bx) - reach), math.floor(max(ax, bx) + reach) + 1):
                    t = min(max(((x - ax) * dx + (y - ay) * dy) / long, 0.0), 1.0) if long else 0.0
                    off = math.hypot(x - ax - t * dx, y - ay - t * dy)
                    if off < near.get((x, y), reach):
                        near[x, y] = off
    found = {}
    for y in range(high):
        for x in range(wide):
            at = (left + x, top + y)
            if inside[x, y]:
                found[at] = min(near.get(at, reach) * CELL, 63.5)
            elif at in near:
                found[at] = -near[at] * CELL
    return found


def main():
    tiles, changed = {}, set()

    def tile(x, y):
        key = x // cover.TILE, y // cover.TILE
        if key not in tiles:
            path = waters.OUT + "water_%d_%d.png" % key
            picture = Image.open(path).convert("L") if os.path.exists(path) else Image.new("L", (cover.TILE, cover.TILE))
            tiles[key] = (picture, picture.load())
        return key, tiles[key][1]

    known = json.load(open(LAKES))
    if any(lake.get("abroad") for lake in known):
        raise SystemExit("the lakes abroad are there already")
    heights = mmap.mmap(os.open(FINE, os.O_RDONLY), 0, prot=mmap.PROT_READ)
    west, north = waters.WEST - 2000000, waters.TOP - 1000000
    country = Image.open(COUNTRY).convert("L")
    new, shores = [], []
    for kind, name, rings in waters.named(cover.LAYER, ["OBJVAL", "NAMN1"]):
        if kind not in ("See", "Stausee") or not rings:
            continue
        shore = distances(rings)
        wet = [at for at, metres in shore.items() if metres > 0 and 0 <= at[0] < cover.WIDE and 0 <= at[1] < cover.HIGH]
        if len(wet) < SMALLEST:
            continue

        sample = wet[::max(len(wet) // 300, 1)]
        # What lies in Switzerland make_waters.py has looked at, even if it left it out.
        if any(country.getpixel((x // 8, y // 8)) > 127 for x, y in sample):
            continue
        levels = []
        for x, y in wet[::max(len(wet) // 2000, 1)]:
            column, row = int((west + (x + 0.5) * CELL - FINE_WEST) / FINE_STEP), int((FINE_NORTH - north + (y + 0.5) * CELL) / FINE_STEP)
            value = struct.unpack_from("<H", heights, (row * FINE_ACROSS + column) * 2)[0]
            if value:
                levels.append(value * 0.25)
        if not levels:
            continue
        xs, ys = [x for x, _ in wet], [y for _, y in wet]
        center = sum(xs) / len(xs), sum(ys) / len(ys)
        deep = max(wet, key=lambda at: (shore[at], -abs(at[0] - center[0]) - abs(at[1] - center[1])))
        new.append({"name": "" if name in ("N_A", "N_P") else name, "level": round(statistics.median(levels), 2), "ha": round(len(wet) * CELL * CELL / 1e4, 2),
                    "middle": [round(west + (deep[0] + 0.5) * CELL), round(north - (deep[1] + 0.5) * CELL)],
                    "box": [west + min(xs) * CELL, north - (max(ys) + 1) * CELL, west + (max(xs) + 1) * CELL, north - min(ys) * CELL], "abroad": True})
        shores.append(shore)
    for shore in shores:
        for (x, y), metres in shore.items():
            if 0 <= x < cover.WIDE and 0 <= y < cover.HIGH:
                key, values = tile(x, y)
                value = min(max(round(SHORE + metres / waters.STEP), 0), 255)
                if value > values[x % cover.TILE, y % cover.TILE]:
                    values[x % cover.TILE, y % cover.TILE] = value
                    changed.add(key)
    for key in changed:
        path = waters.OUT + "water_%d_%d.png" % key
        tiles[key][0].save(path, optimize=True)
        if not os.path.exists(path + ".import"):
            open(path + ".import", "w").write(cover.IMPORT)
    every = sorted(known + new, key=lambda lake: -lake["ha"])
    with open(LAKES, "w") as file:
        file.write("[\n" + ",\n".join(json.dumps(lake, ensure_ascii=False, separators=(",", ":")) for lake in every) + "\n]\n")
    print(len(new), "lakes abroad,", len(changed), "pictures changed; the largest:", [(lake["name"], lake["level"], lake["ha"]) for lake in sorted(new, key=lambda one: -one["ha"])[:12]])




if __name__ == "__main__":
    main()
