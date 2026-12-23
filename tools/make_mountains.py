#!/usr/bin/env python3
"""Cuts the land around both places out of swisstopo's height model DHM25.

For each place two pictures: the wide land (a value every 50 m) and the near
mountains (every 25 m). Red + 256 * green = height in 0.25 m; lakes that lie
near the level of Lake Lucerne are 0. scripts/world/real_land.gd reads them.

Only needed again when a cut-out changes. The source file is not part of the
project (269 MB): https://cms.geo.admin.ch/ogd/topography/DHM25_MM_ASCII_GRID.zip
"""
import struct
import zipfile
import zlib

SOURCE = "/tmp/DHM25_MM_ASCII_GRID.zip"  # where you saved the download
GRID = "ASCII_GRID_1part/dhm25_grid_raster.asc"
UNIT = 0.25                   # metres per step

# File ending, metres to each side, metres between two values.
CUTS = (("", 36000, 50), ("_near", 16000, 25))
FAR_CUTS = (("", 60000, 100), ("_near", 12000, 25))
# Lakes one sees from the Pilatus, metres above the sea. No reservoirs: Sihlsee,
# Waegitalersee and others did not exist in 1478.
NATURAL_LAKES = (434.0, 413.0, 469.0, 504.0, 463.0, 449.0, 724.0, 564.0, 558.0, 406.0, 447.0, 429.0)

# Name, middle in Swiss coordinates (LV03), levels of the lakes to mark, cuts,
# and whether lakes keep their level (then blue = 255 marks them).
PLACES = (
    ("lucerne", 666000, 211600, (434.0, 413.0), CUTS, False),     # Lake Lucerne, Lake Zug
    ("entlebuch", 645650, 189700, (), CUTS, False),               # the valley south of Fluehli
    ("pilatus", 661075, 202850, NATURAL_LAKES, FAR_CUTS, True),   # Tomlishorn, the highest top
)
ONLY = ()                     # names of places to cut; empty = all
ABROAD = 450.0                # the model ends at the border; plain land behind it

LEFT, BOTTOM, CELL, ROWS = 480000, 74000, 25, 9121


def main():
    places = [place for place in PLACES if not ONLY or place[0] in ONLY]
    north = max(place[2] + cut[1] for place in places for cut in place[4])
    south = min(place[2] - cut[1] for place in places for cut in place[4])
    west = min(place[1] - cut[1] for place in places for cut in place[4])
    east = max(place[1] + cut[1] for place in places for cut in place[4])
    first = (west - LEFT) // CELL
    last = (east - LEFT) // CELL + 1
    rows = []
    with zipfile.ZipFile(SOURCE).open(GRID) as grid:
        for _ in range(6 + ROWS - 1 - (north - BOTTOM) // CELL):
            grid.readline()
        for _ in range((north - south) // CELL + 1):
            values = grid.readline().split(None, last)[first:last]
            rows.append([max(float(value), 0.0) for value in values])
    for name, middle_east, middle_north, lakes, cuts, keep_level in places:
        for ending, side, spacing in cuts:
            every = spacing // CELL
            top = (north - middle_north - side) // CELL
            left = (middle_east - side - west) // CELL
            count = 2 * side // spacing + 1
            cut = [row[left:left + (count - 1) * every + 1:every] for row in rows[top:top + (count - 1) * every + 1:every]]
            write("data/%s_heights%s.png" % (name, ending), cut, lakes, keep_level)


def write(target, rows, lakes, keep_level):
    count = len(rows)
    lines = []
    above = bytes(count * 3)
    for y, row in enumerate(rows):
        line = bytearray()
        for x, height in enumerate(row):
            if keep_level and height <= 0.0:
                height = ABROAD
            steps = round(height / UNIT)
            lake = False
            if any(abs(height - level) < 2.5 for level in lakes):
                near = (rows[max(y - 1, 0)][x], rows[min(y + 1, count - 1)][x], row[max(x - 1, 0)], row[min(x + 1, count - 1)])
                if all(abs(height - other) < 0.05 for other in near):
                    lake = True
            if lake and not keep_level:
                steps = 0
            line += bytes((steps & 255, steps >> 8, 255 if lake and keep_level else 0))
        lines.append(b"\4" + paeth(line, above))
        above = line
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    packed = zlib.compress(b"".join(lines), 9)
    with open(target, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", count, count, 8, 2, 0, 0, 0))
                  + chunk(b"IDAT", packed) + chunk(b"IEND", b""))
    print(target, count, "values per side,", len(packed), "bytes, highest", max(map(max, rows)))


def paeth(line, above):
    """PNG filter 4: only the difference to the most likely neighbour."""
    result = bytearray(len(line))
    for i, value in enumerate(line):
        a = line[i - 3] if i > 2 else 0
        b = above[i]
        c = above[i - 3] if i > 2 else 0
        pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
        result[i] = (value - (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
    return bytes(result)


main()
