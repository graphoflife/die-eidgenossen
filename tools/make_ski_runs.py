#!/usr/bin/env python3
"""Cuts the ground of the three ski runs out of swisstopo's swissALTI3D (2 m).

data/land/fine/<run>.png:  red + 256 * green = height above `base` in steps of `unit`,
                           blue = how much it counts against the coarser land, 0-255.
data/land/fine/<run>_around.png: the same every 25 m for the land around it, where the
                           game knows only one height every 100 m: too coarse to meet the strip.
data/land/fine/<run>.json: where it lies, the line of the course and its passages.
Coordinates are Swiss ones (LV03): metres east and north. The source is in LV95,
which is LV03 + 2000000 / + 1000000 to within about two metres.

CANNOT RUN AGAIN AS IT IS: the 75 source tiles (84 MB) were deleted on 23 December
2026, as the user wished. They would have to be downloaded again (ask first). The
script stays as the record of how the pictures were made.
Needs PIL; run it with python3 -I from another folder, see PROJECT.
"""
import glob
import json
import math
import os
import re
import struct
import sys
import zlib

from PIL import Image

SOURCE = "/tmp/claude-1000/s/311720028685/scratchpad/ski_heights_raw/"  # one folder per run
PROJECT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT = PROJECT + "/data/land/fine/"
STEP = 2                 # metres between two values
UNIT = 0.025             # metres per stored step
CORE = 150.0             # so far from the line only the fine heights count, metres
SOFT = 110.0             # then they melt into the coarse land within so many metres
AROUND = 26              # metres between two values of the land around (a multiple of STEP)
AROUND_SOFT = 300.0      # it melts into the land of the game within so many metres of its rim
EVERY = 4                # the distance to the line is worked out for every 4th value

# The line of each course: [east, north] or [east, north, passage, how sure we are of the place].
# "shape" = the height published for it and the form of the ground agree; "height" = only the height;
# "guessed" = from the order of the passages. The racing line itself changes every year.
RUNS = {
    "lauberhorn": {
        "name": "Lauberhorn", "year": 2025, "published": {"start": 2315, "finish": 1287, "length": 4480},
        "line": [[639000, 159605, "Start", "height"], [639035, 159490], [639015, 159370], [638970, 159295], [638915, 159258, "Obere Kurve", "shape"],
                 [638850, 159225], [638780, 159190, "Russisprung", "guessed"], [638700, 159140, "Traversenschuss", "height"], [638620, 159070],
                 [638560, 158985], [638520, 158890], [638480, 158800, "Traverse", "height"], [638455, 158720, "Panoramakurve", "height"], [638400, 158672],
                 [638338, 158665, "Hundschopf", "shape"], [638270, 158640], [638210, 158600, "Minschkante", "height"],
                 [638150, 158560, "Canadian Corner", "height"], [638105, 158545, "Alpweg", "shape"], [638060, 158590], [638020, 158650],
                 [638025, 158705, "Kernen-S", "shape"], [637985, 158740], [637890, 158790, "Wasserstation", "shape"], [637800, 158880],
                 [637720, 158990, "Langentrejen", "height"], [637660, 159090], [637600, 159200], [637540, 159300, "Haneggschuss", "height"],
                 [637490, 159400], [637460, 159500], [637430, 159600], [637390, 159690, "Seilersboden", "height"], [637330, 159760],
                 [637270, 159820, "Silberhornsprung", "height"], [637225, 159900, "Wegscheide", "height"], [637215, 159990],
                 [637240, 160045, "Ziel-S", "height"], [637225, 160170], [637190, 160230, "Zielschuss", "height"], [637165, 160335, "Finish", "height"]]},
    "corviglia": {
        "name": "Corviglia", "year": 2023, "published": {"start": 2840, "finish": 2040, "length": 2774},
        "around": True,
        # The start could also be a little further west on the crest; the strip covers both.
        "also": [[780898, 153352], [780945, 153180], [781120, 153020], [781300, 152980]],
        "line": [[781112, 153400, "Free Fall", "shape"], [781112, 153300], [781130, 153210], [781200, 153120], [781330, 153030],
                 [781500, 152950], [781700, 152900], [781900, 152820], [782050, 152740], [782200, 152680], [782400, 152600], [782600, 152530],
                 [782800, 152450], [783000, 152400], [783150, 152350], [783260, 152350], [783370, 152370, "Finish", "height"]]},
    "piste_nationale": {
        "name": "Piste Nationale", "year": 2024, "published": {"start": 2514, "finish": 1545, "length": 3670}, "around": True,
        "line": [[603620, 132655, "Bella Lui", "height"], [603560, 132500], [603470, 132330], [603350, 132150], [603220, 131990], [603110, 131840],
                 [603080, 131740, "Cry d'Er", "shape"], [603200, 131640], [603350, 131530], [603500, 131450], [603660, 131370],
                 [603800, 131290, "Plat des Houles", "guessed"], [603860, 131150], [603900, 131000], [603980, 130860, "Mur des Melezes", "guessed"],
                 [604060, 130720], [604130, 130560], [604180, 130400], [604240, 130250], [604320, 130120], [604425, 129990, "Finish", "height"]]},
}


def main():
    os.makedirs(OUTPUT, exist_ok=True)
    coarse = Coarse()
    for run, about in RUNS.items():
        coarse.around = None
        cut(run, about, coarse)


def cut(run, about, coarse):
    tiles = {}
    for file in glob.glob(SOURCE + run + "/*.tif"):
        east, north = map(int, re.search(r"_(\d{4})-(\d{4})_", file).groups())
        tiles[east * 1000 - 2000000, north * 1000 - 1000000] = Image.open(file)
    assert tiles, "no tiles in " + SOURCE + run
    line = [point[:2] for point in about["line"]]
    pieces = [pair for way in (line, about.get("also", [])) for pair in zip(way, way[1:])]
    every_point = line + about.get("also", [])
    reach = CORE + SOFT
    grid = STEP * EVERY
    west = math.floor((min(p[0] for p in every_point) - reach) / grid) * grid
    east = math.ceil((max(p[0] for p in every_point) + reach) / grid) * grid
    south = math.floor((min(p[1] for p in every_point) - reach) / grid) * grid
    north = math.ceil((max(p[1] for p in every_point) + reach) / grid) * grid
    wide, high = (east - west) // STEP, (north - south) // STEP
    ground = Image.new("F", (wide, high), -9999.0)
    for (tile_west, tile_south), tile in tiles.items():
        ground.paste(tile, ((tile_west - west) // STEP, (north - tile_south - 1000) // STEP))
    small = Image.new("F", (wide // EVERY, high // EVERY))
    small.putdata([share(pieces, west + (x + 0.5) * grid, north - (y + 0.5) * grid) for y in range(high // EVERY) for x in range(wide // EVERY)])
    shares = list(small.resize((wide, high), Image.BILINEAR).get_flattened_data())
    heights = list(ground.get_flattened_data())
    kept = [h for h, s in zip(heights, shares) if s > 0.002]
    base = math.floor(min(kept)) - 1
    assert base > 0, run + ": the strip leaves the tiles"
    assert max(kept) - base < 65535 * UNIT, run + ": too high for 16 bits"

    rows, marks = [], []
    for y in range(high):
        row, mark = [], bytearray(wide)
        for x in range(wide):
            i = y * wide + x
            keep = shares[i] > 0.002
            row.append(round((heights[i] - base) / UNIT) if keep else 0)
            mark[x] = max(1, round(shares[i] * 255)) if keep else 0
        rows.append(row)
        marks.append(mark)
    write(OUTPUT + run + ".png", rows, marks)
    with open(OUTPUT + run + ".png.import", "w") as out:
        out.write('[remap]\n\nimporter="image"\ntype="Image"\n')

    # The first value lies in the middle of its square of 2 x 2 metres.
    corner = [west + STEP / 2, north - STEP / 2]
    at = lambda e, n: bilinear(heights, wide, high, (e - corner[0]) / STEP, (corner[1] - n) / STEP)
    points, long = [], 0.0
    for i, point in enumerate(about["line"]):
        here = {"at": point[:2], "height": round(at(*point[:2]), 1)}
        if len(point) > 2:
            here["passage"], here["place_from"] = point[2], point[3]
        if i:
            long += math.dist(point[:2] + [here["height"]], points[-1]["at"] + [points[-1]["height"]])
        here["along"] = round(long)
        points.append(here)
    with open(OUTPUT + run + ".json", "w") as out:
        head = {"name": about["name"], "picture": run + ".png", "corner": corner, "step": STEP, "base": base, "unit": UNIT,
                **({"around": lay_around(run, tiles, coarse)} if about.get("around") else {}), "source": "swissALTI3D 2 m, %d, ©swisstopo" % about["year"], "published": about["published"]}
        out.write(json.dumps(head, ensure_ascii=False)[:-1] + ',\n "line": [\n  ' + ",\n  ".join(json.dumps(p, ensure_ascii=False) for p in points) + "\n ]}\n")
    check(run, about, points, long, line, heights, shares, wide, high, corner, coarse)


def lay_around(run, tiles, coarse):
    """The whole square of tiles, one mean height for every AROUND metres."""
    west, south = min(t[0] for t in tiles), min(t[1] for t in tiles)
    east, north = max(t[0] for t in tiles) + 1000, max(t[1] for t in tiles) + 1000
    ground = Image.new("F", ((east - west) // STEP, (north - south) // STEP))
    for (tile_west, tile_south), tile in tiles.items():
        ground.paste(tile, ((tile_west - west) // STEP, (north - tile_south - 1000) // STEP))
    every = AROUND // STEP
    wide, high = ground.width // every, ground.height // every
    heights = list(ground.crop((0, 0, wide * every, high * every)).resize((wide, high), Image.BOX).get_flattened_data())
    corner = [west + AROUND / 2, north - AROUND / 2]
    base = math.floor(min(heights)) - 1
    rows, marks = [], []
    for y in range(high):
        rows.append([round((v - base) / 0.05) for v in heights[y * wide:(y + 1) * wide]])
        t = [min(min(x, y, wide - 1 - x, high - 1 - y) * AROUND / AROUND_SOFT, 1.0) for x in range(wide)]
        marks.append(bytearray(round(v * v * (3 - 2 * v) * 255) for v in t))
    assert max(map(max, rows)) < 65536
    write(OUTPUT + run + "_around.png", rows, marks)
    with open(OUTPUT + run + "_around.png.import", "w") as out:
        out.write('[remap]\n\nimporter="image"\ntype="Image"\n')
    print("%s, around: %d x %d values, %.2f MB" % (run, wide, high, os.path.getsize(OUTPUT + run + "_around.png") / 1e6))
    coarse.around = (heights, [v / 255 for mark in marks for v in mark], wide, high, corner)
    return {"picture": run + "_around.png", "corner": corner, "step": AROUND, "base": base, "unit": 0.05}


def share(pieces, east, north):
    """1 near the course, softly down to 0."""
    away = min(distance(east, north, a, b) for a, b in pieces)
    t = min(max((away - CORE) / SOFT, 0.0), 1.0)
    return 1.0 - t * t * (3.0 - 2.0 * t)


def distance(x, y, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = min(max(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy), 0.0), 1.0)
    return math.hypot(x - a[0] - t * dx, y - a[1] - t * dy)


def bilinear(values, wide, high, x, y):
    ix, iy = min(max(int(x), 0), wide - 2), min(max(int(y), 0), high - 2)
    fx, fy, i = x - ix, y - iy, iy * wide + ix
    return (values[i] * (1 - fx) + values[i + 1] * fx) * (1 - fy) + (values[i + wide] * (1 - fx) + values[i + wide + 1] * fx) * fy


def check(run, about, points, long, line, heights, shares, wide, high, corner, coarse):
    said = about["published"]
    print("%s: %d x %d values, %.2f MB" % (run, wide, high, os.path.getsize(OUTPUT + run + ".png") / 1e6))
    print("  start %.0f (published %d), finish %.0f (%d), drop %.0f (%d), line %.0f m (race about %d m)" % (points[0]["height"], said["start"],
          points[-1]["height"], said["finish"], points[0]["height"] - points[-1]["height"], said["start"] - said["finish"], long, said["length"]))
    # On the seam: how far the two models lie apart, and what that does to the slope.
    apart, tilt, worst = [], [], 0.0
    for y in range(0, high - 1, 3):
        for x in range(0, wide - 1, 3):
            i = y * wide + x
            if 0.01 < shares[i] < 0.99:
                gap = heights[i] - coarse.height(corner[0] + x * STEP, corner[1] - y * STEP)
                apart.append(abs(gap))
                tilt.append(abs(gap) * math.hypot(shares[i + 1] - shares[i], shares[i + wide] - shares[i]) / STEP)
                if shares[i] < 0.05:
                    worst = max(worst, abs(gap) * 0.004)
    apart.sort()
    tilt.sort()
    print("  seam: models apart by %.1f m (half), %.1f m (95 of 100), %.1f m (most); slope added %.2f (95 of 100), %.2f (most); step at the rim %.2f m" % (
          apart[len(apart) // 2], apart[len(apart) * 95 // 100], apart[-1], tilt[len(tilt) * 95 // 100], tilt[-1], worst))


class Coarse:
    """The land of the game as SwissLand.height_at reads it."""

    def __init__(self):
        self.around = None
        self.pictures = [(Image.open(PROJECT + "/data/land/middle.png"), 608800.0, 256200.0, 25.0), (Image.open(PROJECT + "/data/land/wide.png"), 480037.5, 301962.5, 100.0)]

    def height(self, east, north):
        low = self.plain(east, north)
        if not self.around:
            return low
        heights, shares, wide, high, corner = self.around
        x, y = (east - corner[0]) / AROUND, (corner[1] - north) / AROUND
        return low + (bilinear(heights, wide, high, x, y) - low) * bilinear(shares, wide, high, x, y)

    def plain(self, east, north):
        for picture, west, top, step in self.pictures:
            x, y = (east - west) / step, (top - north) / step
            if 2 < x < picture.width - 3 and 2 < y < picture.height - 3:
                ix, iy = int(x), int(y)
                v = [(lambda p: (p[0] + 256 * p[1]) * 0.25)(picture.getpixel((ix + a, iy + b))) for b in (0, 1) for a in (0, 1)]
                fx, fy = x - ix, y - iy
                return (v[0] * (1 - fx) + v[1] * fx) * (1 - fy) + (v[2] * (1 - fx) + v[3] * fx) * fy
        raise ValueError("outside")


def write(target, rows, marks):
    """PNG; each row gets the filter that packs best: the difference to the left, above, or foretold from both."""
    wide = len(rows[0])
    above = bytes(wide * 3)
    raw = []
    for row, mark in zip(rows, marks):
        line = bytearray(wide * 3)
        line[0::3] = bytes(v & 255 for v in row)
        line[1::3] = bytes(v >> 8 for v in row)
        line[2::3] = mark
        left = bytes(3) + bytes(line[:-3])
        corner = bytes(3) + bytes(above[:-3])
        tries = [b"\1" + bytes((a - b) & 255 for a, b in zip(line, left)), b"\2" + bytes((a - b) & 255 for a, b in zip(line, above)),
                 b"\4" + bytes((a - paeth(b, c, d)) & 255 for a, b, c, d in zip(line, left, above, corner))]
        raw.append(min(tries, key=lambda t: sum(min(v, 256 - v) for v in t[1:])))
        above = bytes(line)
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    with open(target, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, len(rows), 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(raw), 9)) + chunk(b"IEND", b""))


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if pa <= pb and pa <= pc else (b if pb <= pc else c)


if __name__ == "__main__":
    sys.exit(main())
