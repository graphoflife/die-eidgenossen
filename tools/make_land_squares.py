#!/usr/bin/env python3
"""Cuts small squares of measured heights, 25 m apart, for places outside
data/land/middle.png out of swisstopo's DHM25. Writes data/land/squares/.
Red + 256 * green = height above the sea in 0.25 m, blue = 255 on natural lakes.
Packed as WebP without loss, a third smaller than PNG. Needs Pillow.

Run from the project folder: python3 -I tools/make_land_squares.py
The source (269 MB) is not part of the project:
https://cms.geo.admin.ch/ogd/topography/DHM25_MM_ASCII_GRID.zip
"""
import json
import os
import zipfile
from multiprocessing import Pool

from PIL import Image

SOURCE = os.path.expanduser("~/.cache/die_eidgenossen_dhm25/DHM25_MM_ASCII_GRID.zip")  # where you saved the download
GRID = "ASCII_GRID_1part/dhm25_grid_raster.asc"
OUTPUT = "data/land/squares/"
WIDE = "data/land/wide.png"
WIDE_CORNER, WIDE_STEP = (480037.5, 301962.5), 100.0
STEP, UNIT = 25, 0.25
PROCESSES = 4
SMALLEST_LAKE = 12   # cells
ONLY = []            # names of squares; empty = all
# Name: first value in the north-west (LV03), values per side, points in small lakes.
SQUARES = {
    "oeschinensee": ((616100, 156900), 512, [(622100, 149700)]),
    "jungfrau": ((628000, 168500), 768, []),          # Lauberhorn, Eiger, Moench, Jungfrau, Harder's view
    "aletsch": ((637000, 156000), 768, []),
    "stellisee": ((613000, 104000), 768, [(628050, 95850)]),
    "crans_montana": ((594500, 140500), 640, []),
    "engadin": ((769000, 158000), 768, [(784785, 152000)]),           # Marmore above Sils, Corviglia
    "palpuogna": ((775000, 167000), 512, [(779750, 161650)]),
    "monte_bre": ((710500, 102000), 640, []),
    "murten": ((569000, 204500), 512, []),
}


def read_grid():
    """Lines of all squares in one pass; other columns are thrown away at once."""
    kept = {name: [] for name in SQUARES}
    with zipfile.ZipFile(SOURCE) as packed, packed.open(GRID) as lines:
        head = {}
        for _ in range(6):
            key, value = lines.readline().split()
            head[key.decode().lower()] = float(value)
        print(head, flush=True)
        left = head["xllcenter"] if "xllcenter" in head else head["xllcorner"] + STEP / 2  # of the outer edge of the first cell
        low = head["yllcenter"] if "yllcenter" in head else head["yllcorner"] + STEP / 2
        top = low + (head["nrows"] - 1) * STEP
        for number, line in enumerate(lines):
            north = top - number * STEP
            wanted = [n for n, (corner, side, _) in SQUARES.items() if corner[1] - side * STEP < north <= corner[1]]
            if not wanted:
                continue
            words = line.split()
            for name in wanted:
                corner, side, _ = SQUARES[name]
                column = round((corner[0] - left) / STEP)
                kept[name].append([float(v) if float(v) > 0.0 else None for v in words[column:column + side]])
    return kept


def wide_window(name):
    """The 100 m picture under a square: heights and lake marks."""
    corner, side, _ = SQUARES[name]
    Image.MAX_IMAGE_PIXELS = None
    c, r = int((corner[0] - WIDE_CORNER[0]) / WIDE_STEP), int((WIDE_CORNER[1] - corner[1]) / WIDE_STEP)
    many = side * STEP // int(WIDE_STEP) + 3
    picture = Image.open(WIDE).convert("RGB").crop((c, r, c + many, r + many)).load()

    def at(i, j):
        x = (corner[0] + i * STEP - WIDE_CORNER[0]) / WIDE_STEP - c
        y = (WIDE_CORNER[1] - corner[1] + j * STEP) / WIDE_STEP - r
        a, b = int(x), int(y)
        def h(p, q):
            red, green, _ = picture[p, q]
            return (red + 256 * green) * UNIT
        u, v = x - a, y - b
        height = (h(a, b) * (1 - u) + h(a + 1, b) * u) * (1 - v) + (h(a, b + 1) * (1 - u) + h(a + 1, b + 1) * u) * v
        return height, picture[round(x), round(y)][2] == 255
    return at


def flood(rows, side, start, seen):
    level, found, todo = rows[start[1]][start[0]], [], [start]
    seen.add(start)
    while todo:
        c, r = todo.pop()
        found.append((c, r))
        for near in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
            if near not in seen and 0 <= near[0] < side and 0 <= near[1] < side and abs(rows[near[1]][near[0]] - level) < 0.15:
                seen.add(near)
                todo.append(near)
    return level, found


def pack(job):
    name, rows = job
    corner, side, points = SQUARES[name]
    if len(rows) != side or any(len(row) != side for row in rows):
        raise SystemExit("%s: square reaches over the edge of the grid, %d lines" % (name, len(rows)))
    at = wide_window(name)
    holes, marked = 0, []
    for r in range(side):
        for c in range(side):
            height, lake = at(c, r)
            if rows[r][c] is None:
                holes += 1
                rows[r][c] = height
            elif lake:
                marked.append((c, r))
    near_points = []
    for x, y in points:
        i, j = round((x - corner[0]) / STEP), round((corner[1] - y) / STEP)
        near_points += [(i + a, j + b) for a in range(-6, 7) for b in range(-6, 7)]
    seen, lakes, blue = set(), [], set()
    for start in marked + near_points:
        if start not in seen:
            level, found = flood(rows, side, start, seen)
            if len(found) >= SMALLEST_LAKE:
                lakes.append((round(level, 1), round(len(found) * STEP * STEP / 1e6, 3)))
                blue.update(found)
    data = bytearray()
    for r in range(side):
        for c in range(side):
            value = round(rows[r][c] / UNIT)
            data += bytes([value & 255, value >> 8, 255 if (c, r) in blue else 0])
    picture = Image.frombytes("RGB", (side, side), bytes(data))
    path = OUTPUT + name + ".webp"
    picture.save(path, "WEBP", lossless=True, quality=100, method=6, exact=True)
    same = Image.open(path).convert("RGB").tobytes() == bytes(data)
    with open(OUTPUT + name + ".json", "w") as out:
        json.dump({"corner": corner, "picture": name + ".webp", "measured": True, "source": "swisstopo DHM25, every 25 m"}, out)
    flat = [v for row in rows for v in row]
    return "%-14s %4d kB, %s, %.0f to %.0f m, made up beyond the border %.1f %%, lakes (level, km2) %s" % (
        name, os.path.getsize(path) // 1024, "without loss" if same else "DAMAGED", min(flat), max(flat), 100.0 * holes / side / side, sorted(lakes, key=lambda l: -l[1])[:6])


if __name__ == "__main__":
    if ONLY:
        SQUARES = {name: SQUARES[name] for name in ONLY}
    os.makedirs(OUTPUT, exist_ok=True)
    squares = read_grid()
    with Pool(PROCESSES) as pool:
        for line in pool.imap_unordered(pack, squares.items()):
            print(line, flush=True)
