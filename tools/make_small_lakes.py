#!/usr/bin/env python3
"""Marks lakes that are too small for tools/make_land.py (below 0.15 km2) but
lie in front of one of the famous benches. In the measured heights such a lake
is an exactly level patch: this looks for it around a given point and writes the
marks as a patch (scripts/land/land_patches.gd). The heights stay as they are.
Run from the project folder with: python3 -I tools/make_small_lakes.py"""
import json
import struct
import zlib

SOURCE = "data/land/middle.png"
OUTPUT = "data/land/patches/"
CORNER = (608800, 256200)          # of the source, north-west
STEP = 25
UNIT = 0.25
MARGIN = 2                         # points around the lakes
# Name, file and a point in each water: Swiss coordinates (LV03).
LAKES = [("Bachalpsee", "bachalpsee", [(644650, 168900), (644875, 168650)])]


def read_png(path):
    data = open(path, "rb").read()
    at, body, width, height = 8, b"", 0, 0
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind == b"IHDR":
            width, height, bits, colour = struct.unpack(">IIBB", data[at + 8:at + 18])
            assert (bits, colour) == (8, 2)
        if kind == b"IDAT":
            body += data[at + 8:at + 8 + size]
        at += size + 12
    raw = zlib.decompress(body)
    line = width * 3
    rows, before = [], bytearray(line)
    for y in range(height):
        how, row = raw[y * (line + 1)], bytearray(raw[y * (line + 1) + 1:(y + 1) * (line + 1)])
        if how == 1:
            for i in range(3, line):
                row[i] = (row[i] + row[i - 3]) & 255
        elif how == 2:
            row = bytearray([(a + b) & 255 for a, b in zip(row, before)])
        elif how == 3:
            for i in range(line):
                row[i] = (row[i] + ((row[i - 3] if i > 2 else 0) + before[i]) // 2) & 255
        elif how == 4:
            for i in range(line):
                a, b, c = row[i - 3] if i > 2 else 0, before[i], before[i - 3] if i > 2 else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                row[i] = (row[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(row)
        before = row
    return rows


def write_png(path, rows):
    raw = b"".join(b"\0" + bytes(row) for row in rows)
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    head = struct.pack(">IIBBBBB", len(rows[0]) // 3, len(rows), 8, 2, 0, 0, 0)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def cell(point):
    return round((point[0] - CORNER[0]) / STEP), round((CORNER[1] - point[1]) / STEP)


def level_patch(rows, start):
    def value(c, r):
        return rows[r][c * 3] + rows[r][c * 3 + 1] * 256
    c0, r0 = start
    found, todo = {(c0, r0)}, [(c0, r0)]
    while todo:
        c, r = todo.pop()
        for near in ((c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)):
            if near not in found and value(*near) == value(c0, r0):
                found.add(near)
                todo.append(near)
    return found, value(c0, r0) * UNIT


if __name__ == "__main__":
    land = read_png(SOURCE)
    for name, file, points in LAKES:
        wet, levels = set(), []
        for point in points:
            cells, level = level_patch(land, cell(point))
            wet |= cells
            levels.append(level)
            print(name, level, "m,", len(cells) * STEP * STEP, "m2")
        west, east = min(c for c, _ in wet) - MARGIN, max(c for c, _ in wet) + MARGIN
        north, south = min(r for _, r in wet) - MARGIN, max(r for _, r in wet) + MARGIN
        rows = []
        for r in range(north, south + 1):
            row = bytearray()
            for c in range(west, east + 1):
                row += bytes([land[r][c * 3], land[r][c * 3 + 1], 255 if (c, r) in wet else 128])
            rows.append(row)
        write_png(OUTPUT + file + ".png", rows)
        with open(OUTPUT + file + ".json", "w") as out:
            json.dump({"name": name, "over": "middle", "corner": [CORNER[0] + west * STEP, CORNER[1] - north * STEP], "picture": file + ".png",
                       "source": "swisstopo DHM25: exactly level ground at %s m, made by tools/make_small_lakes.py" % " and ".join(map(str, levels))}, out, ensure_ascii=False)
