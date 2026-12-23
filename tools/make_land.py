#!/usr/bin/env python3
"""Cuts the land of the one big map out of swisstopo's height model DHM25.

data/land/middle.png: every 25 m, from the Emmental to the Lake of Lauerz.
data/land/wide.png:   every 100 m, all of Switzerland.
Red + 256 * green = height above the sea in 0.25 m.
Blue = 255 on natural lakes, 128 = abroad: soft hills made up here.
data/land/lakes.json lists the natural lakes. Reservoirs became land again.
Coordinates are Swiss ones (LV03): metres east and north.

The source (269 MB) is not part of the project:
https://cms.geo.admin.ch/ogd/topography/DHM25_MM_ASCII_GRID.zip
"""
import json
import math
import struct
import time
import zipfile
import zlib
from itertools import groupby

SOURCE = "/tmp/claude-1000/s/311720028685/scratchpad/dhm25/DHM25_MM_ASCII_GRID.zip"  # where you saved the download
GRID = "ASCII_GRID_1part/dhm25_grid_raster.asc"
OUTPUT = "data/land/"
UNIT = 0.25
LEFT, BOTTOM, CELL, ROWS, COLUMNS = 480000, 74000, 25, 9121, 14161
MIDDLE = (608800, 256200, 4096)   # west edge, north edge, values per side
EVERY = 4                         # the wide picture takes the mean of so many values
SMALLEST_LAKE = 240               # cells of 25 m: 0.15 square kilometres
SHORTEST_RUN = 4                  # equal heights in a row that may be water
FILL_CELL = 8                     # values of the wide picture per cell of the land abroad
PLAIN = 420.0                     # height of the plain far abroad
HILLS = 160.0                     # and of its hills
# A point in each natural lake, kilometres. Everything else that is level is a
# reservoir, a gravel pit or a plain, and none of these was water in 1478.
NATURAL_LAKES = {
    "Lake Geneva": (530.1, 135.0), "Lake Constance": (740.5, 279.1), "Lake Neuchatel": (554.5, 194.4), "Lake Maggiore": (700.1, 100.6),
    "Lake Lucerne": (677.2, 204.4), "Lake Zurich": (698.6, 237.2), "Lake Thun": (622.2, 172.2), "Lake Biel": (577.1, 214.9),
    "Lake Zug": (679.8, 219.5), "Lake Brienz": (640.4, 174.8), "Walensee": (733.7, 220.9), "Lake Morat": (573.0, 197.8),
    "Lake Lugano": (718.2, 90.5), "Lake Lugano, north": (726.0, 97.5), "Lake Como": (740.9, 101.0), "Lake Como, west": (730.0, 80.4), "Lake Sempach": (654.5, 221.9),
    "Lake Hallwil": (658.8, 237.1), "Lac de Joux": (511.8, 166.0), "Greifensee": (693.8, 244.8), "Lake Sarnen": (659.3, 191.0),
    "Lake Aegeri": (689.3, 219.5), "Lake Baldegg": (662.3, 227.7), "Lake Sils": (776.1, 143.6), "Lake Silvaplana": (780.7, 146.8),
    "Pfaeffikersee": (701.4, 245.3), "Kloentalersee": (716.9, 209.7), "Lake Lauerz": (688.6, 210.2), "Lake Lungern": (655.3, 183.3),
    "Oeschinensee": (622.0, 149.7), "Mauensee": (648.3, 224.7), "Melchsee": (663.6, 180.2), "Tuerlersee": (680.6, 235.8), "Rotsee": (666.4, 213.5),
    "Engstlensee": (670.0, 180.6), "Lake Amsoldingen": (610.5, 174.8), "Moossee": (603.1, 207.9), "Truebsee": (672.6, 182.9), "Gerzensee": (608.3, 186.5),
    "Soppensee": (648.7, 215.6), "Obersee": (719.6, 216.2), "Burgaeschisee": (617.4, 224.3), "Lake Seelisberg": (686.3, 201.4), "Luetzelsee": (700.9, 235.2),
    "Oberblegisee": (719.8, 204.4), "Huettnersee": (693.6, 226.5),
}


def main():
    start = time.time()
    first_column = (MIDDLE[0] - LEFT) // CELL
    first_row = ROWS - 1 - (MIDDLE[1] - BOTTOM) // CELL
    side = MIDDLE[2]
    middle, wide, block = [], [], []
    runs_above, parents, areas, boxes = [], [], [], []
    lake_runs = []                # row, start, end, number
    with zipfile.ZipFile(SOURCE).open(GRID) as grid:
        header = [grid.readline().split() for _ in range(6)]
        print(b" ".join(b"=".join(pair) for pair in header).decode(), flush=True)
        for y in range(ROWS):
            words = grid.readline().split()
            # Lakes: neighbours with exactly the same height.
            runs = []
            x = 0
            for word, group in groupby(words):
                length = sum(1 for _ in group)
                if length >= SHORTEST_RUN and word[:1] != b"-" and word != b"0":
                    number = -1
                    for above in runs_above:
                        if above[1] <= x:
                            continue
                        if above[0] >= x + length:
                            break
                        if above[2] == word:
                            other = find(parents, above[3])
                            if number < 0:
                                number = other
                            elif other != number:
                                parents[other] = number
                                areas[number] += areas[other]
                                a, b = boxes[number], boxes[other]
                                boxes[number] = [min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3]), a[4]]
                    if number < 0:
                        number = len(parents)
                        parents.append(number)
                        areas.append(0)
                        boxes.append([x, y, x + length, y, float(word)])
                    areas[number] += length
                    box = boxes[number]
                    box[0], box[2], box[3] = min(box[0], x), max(box[2], x + length), y
                    runs.append((x, x + length, word, number))
                    lake_runs.append((y, x, x + length, number))
                x += length
            runs_above = runs
            steps = [0 if word[:1] == b"-" else round(float(word) / UNIT) for word in words]
            if first_row <= y < first_row + side:
                middle.append(steps[first_column:first_column + side])
            block.append(steps)
            if len(block) == EVERY:
                wide.append(shrink(block))
                block = []
    print("read in %.0f s" % (time.time() - start), flush=True)

    names = {}
    for root in range(len(parents)):
        if parents[root] == root and areas[root] >= SMALLEST_LAKE:
            box = boxes[root]
            east, north = LEFT + (box[0] + box[2]) * CELL / 2, BOTTOM + (ROWS - 1) * CELL - (box[1] + box[3]) * CELL / 2
            for name, at in NATURAL_LAKES.items():
                if abs(at[0] * 1000 - east) < 120 and abs(at[1] * 1000 - north) < 120:
                    names[root] = name
    print("not found:", set(NATURAL_LAKES) - set(names.values()) or "none")
    lakes, marks = {}, {}
    for y, begin, end, number in lake_runs:
        root = find(parents, number)
        if root in names:
            lakes[root] = boxes[root]
            marks.setdefault(y, []).append((begin, end))
    found = []
    for root, box in lakes.items():
        west, east = LEFT + box[0] * CELL, LEFT + box[2] * CELL
        north, south = BOTTOM + (ROWS - 1 - box[1]) * CELL, BOTTOM + (ROWS - 1 - box[3]) * CELL
        found.append({"name": names[root], "level": round(box[4], 1), "km2": round(areas[root] * CELL * CELL / 1e6, 2),
                      "middle": [(west + east) // 2, (north + south) // 2], "box": [west, south, east, north]})
    found.sort(key=lambda lake: -lake["km2"])
    with open(OUTPUT + "lakes.json", "w") as out:
        out.write("[\n" + ",\n".join(json.dumps(lake) for lake in found) + "\n]\n")
    print(len(found), "lakes", flush=True)

    small = (COLUMNS - 1) // EVERY
    near_marks = [bytearray(side) for _ in range(side)]
    wide_marks = [bytearray(small) for _ in wide]
    for y, spans in marks.items():
        for begin, end in spans:
            row = y - first_row
            if 0 <= row < side:
                a, b = max(begin - first_column, 0), min(end - first_column, side)
                if b > a:
                    near_marks[row][a:b] = b"\xff" * (b - a)
            if y % EVERY == 1 and y // EVERY < len(wide):
                a, b = (begin + 1) // EVERY, min((end + 1) // EVERY, small)
                if b > a:
                    wide_marks[y // EVERY][a:b] = b"\xff" * (b - a)
    fill_abroad(wide, wide_marks)
    write(OUTPUT + "middle.png", middle, near_marks)
    write(OUTPUT + "wide.png", wide, wide_marks)
    print("done in %.0f s" % (time.time() - start))


def shrink(block):
    """Means of EVERY x EVERY values; 0 where one of them is missing."""
    result = []
    for i in range(0, COLUMNS - 1, EVERY):
        total = 0
        for row in block:
            part = row[i:i + EVERY]
            if 0 in part:
                total = 0
                break
            total += sum(part)
        result.append(round(total / (EVERY * EVERY)))
    return result


def fill_abroad(rows, marks):
    """Lets the land run on behind the border: first as high as there, then down to hills."""
    across, down = (len(rows[0]) - 1) // FILL_CELL + 2, (len(rows) - 1) // FILL_CELL + 2
    cells = []
    for y in range(down):
        for x in range(across):
            total = count = 0
            for row in rows[y * FILL_CELL:(y + 1) * FILL_CELL:3]:
                for value in row[x * FILL_CELL:(x + 1) * FILL_CELL:3]:
                    if value:
                        total += value
                        count += 1
            cells.append((total, count))
    # Halve the picture until no gap is left, then fill each gap from the coarser one.
    levels = [(across, down, cells)]
    while levels[-1][0] > 1 or levels[-1][1] > 1:
        w, h, fine = levels[-1]
        cw, ch = (w + 1) // 2, (h + 1) // 2
        coarse = [[0, 0] for _ in range(cw * ch)]
        for i, (total, count) in enumerate(fine):
            if count:
                cell = coarse[i // w // 2 * cw + i % w // 2]
                cell[0] += total / count
                cell[1] += 1
        levels.append((cw, ch, coarse))
    values = [levels[-1][2][0][0] / levels[-1][2][0][1]]
    for (cw, ch, _), (w, h, fine) in zip(levels[:0:-1], levels[-2::-1]):
        finer = []
        for y in range(h):
            for x in range(w):
                total, count = fine[y * w + x]
                finer.append(total / count if count else bilinear(values, cw, ch, (x - 0.5) / 2, (y - 0.5) / 2))
        values = finer
    # Steps to the border, counted in two sweeps.
    away = [0.0 if count else 1e9 for _, count in cells]
    for order in (1, -1):
        for y in range(down)[::order]:
            for x in range(across)[::order]:
                i = y * across + x
                for dx, dy, cost in ((-1, 0, 1.0), (0, -1, 1.0), (-1, -1, 1.41), (1, -1, 1.41)):
                    nx, ny = x + dx * order, y + dy * order
                    if 0 <= nx < across and 0 <= ny < down:
                        away[i] = min(away[i], away[ny * across + nx] + cost)
    for i, steps in enumerate(away):
        x, y = i % across, i // across
        hills = math.sin(x * 0.55 + 1.3 * math.sin(y * 0.31)) * math.sin(y * 0.47 + 1.7 * math.sin(x * 0.23)) * 0.5 + 0.5
        share = min(steps / 45.0, 1.0)
        values[i] += ((PLAIN + HILLS * hills) / UNIT - values[i]) * share * share * (3 - 2 * share)
    for y, (row, mark) in enumerate(zip(rows, marks)):
        for x, value in enumerate(row):
            if value == 0:
                row[x] = round(bilinear(values, across, down, x / FILL_CELL - 0.5, y / FILL_CELL - 0.5))
                mark[x] = 128


def bilinear(values, width, height, x, y):
    x, y = min(max(x, 0.0), width - 1.0), min(max(y, 0.0), height - 1.0)
    ix, iy = min(int(x), max(width - 2, 0)), min(int(y), max(height - 2, 0))
    right, down = ix + 1 if width > 1 else ix, (iy + 1 if height > 1 else iy) * width
    fx, fy, iy = x - ix, y - iy, iy * width
    top = values[iy + ix] + (values[iy + right] - values[iy + ix]) * fx
    low = values[down + ix] + (values[down + right] - values[down + ix]) * fx
    return top + (low - top) * fy


def find(parents, number):
    while parents[number] != number:
        parents[number] = parents[parents[number]]
        number = parents[number]
    return number


def write(target, rows, marks):
    """PNG filter 2 stores only the difference to the row above."""
    width = len(rows[0])
    above = bytes(width * 3)
    packer = zlib.compressobj(6)
    packed = []
    for row, lake in zip(rows, marks):
        line = bytearray(width * 3)
        line[0::3] = bytes(step & 255 for step in row)
        line[1::3] = bytes(step >> 8 for step in row)
        line[2::3] = lake
        packed.append(packer.compress(b"\2" + bytes((a - b) & 255 for a, b in zip(line, above))))
        above = line
    packed.append(packer.flush())
    data = b"".join(packed)
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    with open(target, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, len(rows), 8, 2, 0, 0, 0))
                  + chunk(b"IDAT", data) + chunk(b"IEND", b""))
    print(target, width, "x", len(rows), len(data) // 1000, "kB, highest %.0f m" % (max(map(max, rows)) * UNIT), flush=True)


main()
