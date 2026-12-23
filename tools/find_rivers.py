"""Lays out the rivers of the big map and writes data/land/rivers.json.

Between the points given below each river follows the lowest ground of the
height model (data/land/middle.png). In flat valleys that is only a guess: today's
rivers are straightened, and the old ones wandered. A river that is known
better can be written into the file by hand under "by_hand": true; this tool keeps it.

Run: python3 -I tools/find_rivers.py      (one to two minutes, most of it for reading the picture)
"""
import heapq
import json
import os
import struct
import zlib

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HEIGHTS = os.path.join(HERE, "data/land/middle.png")
OUT = os.path.join(HERE, "data/land/rivers.json")
CORNER = (608800, 256200)
STEP = 25.0
AROUND = 60            # cells to look at beside the straight way
LOWEST_WITHIN = 5      # cells; how much higher than the lowest ground near by costs extra
SPACING = 30.0         # metres between the points that are written

# name, width, depth, points as latitude and longitude, upstream first. All widths are guesses.
RIVERS = [
    ("Reuss, above the lake", 34, 2.0, [(46.819, 8.652), (46.863, 8.632), (46.901, 8.606)]),
    ("Reuss, below the lake", 46, 2.4, [(47.0520, 8.3080), (47.0527, 8.3010), (47.0690, 8.2850), (47.0730, 8.2770), (47.1250, 8.4040), (47.1900, 8.3990), (47.3490, 8.3430)]),
    ("Kleine Emme", 24, 1.0, [(47.060, 8.073), (47.037, 8.180), (47.050, 8.260), (47.073, 8.277)]),
    ("Waldemme", 14, 0.9, [(46.823, 8.034), (46.884, 8.015), (46.952, 8.022), (46.995, 8.066), (47.060, 8.073)]),
    ("Muota", 22, 1.1, [(46.976, 8.757), (47.011, 8.645), (46.995, 8.598)]),
    ("Engelberger Aa", 16, 0.9, [(46.820, 8.400), (46.875, 8.375), (46.976, 8.411)]),
    ("Sarner Aa", 18, 1.2, [(46.892, 8.243), (46.952, 8.287)]),
    ("Seeweren", 12, 1.0, [(47.030, 8.617), (47.011, 8.645)]),
    ("Steiner Aa", 11, 0.7, [(47.058, 8.618), (47.040, 8.612)]),
    ("Rigiaa", 7, 0.6, [(47.047, 8.548), (47.064, 8.522)]),
    ("Aare", 60, 2.4, [(46.760, 7.625), (46.870, 7.550), (46.945, 7.452), (46.950, 7.461), (46.954, 7.445), (46.975, 7.450), (47.045, 7.275)]),
    ("Limmat", 50, 2.2, [(47.3680, 8.5430), (47.3780, 8.5410), (47.4730, 8.3100)]),
]


def read_png(path):
    data = open(path, "rb").read()
    at, packed, width, height = 8, b"", 0, 0
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind == b"IHDR":
            width, height, _depth, colours = struct.unpack(">IIBB", data[at + 8:at + 18])
            assert colours == 2, "expected RGB"
        elif kind == b"IDAT":
            packed += data[at + 8:at + 8 + size]
        at += size + 12
    raw, line = zlib.decompress(packed), width * 3
    above, rows = bytearray(line), []
    for y in range(height):
        kind = raw[y * (line + 1)]
        row = bytearray(raw[y * (line + 1) + 1:(y + 1) * (line + 1)])
        if kind == 1:
            for i in range(3, line):
                row[i] = (row[i] + row[i - 3]) & 255
        elif kind == 2:
            row = bytearray((a + b) & 255 for a, b in zip(row, above))
        elif kind == 3:
            for i in range(line):
                row[i] = (row[i] + ((row[i - 3] if i > 2 else 0) + above[i]) // 2) & 255
        elif kind == 4:
            for i in range(line):
                a, b, c = (row[i - 3] if i > 2 else 0), above[i], (above[i - 3] if i > 2 else 0)
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                row[i] = (row[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(row)
        above = row
    return rows


def to_swiss(lat, lon):
    p, l = (lat * 3600 - 169028.66) / 10000, (lon * 3600 - 26782.5) / 10000
    return (600072.37 + 211455.93 * l - 10938.51 * l * p - 0.36 * l * p * p - 44.54 * l ** 3,
            200147.07 + 308807.95 * p + 3745.25 * l * l + 76.63 * p * p - 194.56 * l * l * p + 119.79 * p ** 3)


def lowest_way(rows, start, end):
    def height(c, r):
        return (rows[r][c * 3] + 256 * rows[r][c * 3 + 1]) * 0.25
    left, right = min(start[0], end[0]) - AROUND, max(start[0], end[0]) + AROUND
    top, bottom = min(start[1], end[1]) - AROUND, max(start[1], end[1]) + AROUND
    known = {}

    def above_lowest(c, r):
        if (c, r) not in known:
            n = LOWEST_WITHIN
            low = min(height(x, y) for y in range(r - n, r + n + 1, 1) for x in range(c - n, c + n + 1, 1))
            known[(c, r)] = height(c, r) - low
        return known[(c, r)]
    best, before, queue = {start: 0.0}, {}, [(0.0, start)]
    while queue:
        cost, at = heapq.heappop(queue)
        if at == end:
            break
        if cost > best[at]:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            to = (at[0] + dx, at[1] + dy)
            if not (left <= to[0] <= right and top <= to[1] <= bottom):
                continue
            up = max(height(*to) - height(*at), 0.0)
            price = cost + (dx * dx + dy * dy) ** 0.5 * (1.0 + 0.35 * above_lowest(*to)) + up * 1.5
            if price < best.get(to, 1e18):
                best[to], before[to] = price, at
                heapq.heappush(queue, (price, to))
    way = [end]
    while way[-1] != start:
        way.append(before[way[-1]])
    return way[::-1]


def smooth(line, times):
    for _ in range(times):
        line = [line[0]] + [tuple((a + 2 * b + c) / 4 for a, b, c in zip(line[i - 1], line[i], line[i + 1])) for i in range(1, len(line) - 1)] + [line[-1]]
    return line


def main():
    rows = read_png(HEIGHTS)
    kept = []
    if os.path.exists(OUT):
        kept = [river for river in json.load(open(OUT)) if river.get("by_hand")]
    found = []
    for name, width, depth, stops in RIVERS:
        if any(river["name"] == name for river in kept):
            continue
        cells = [(round((e - CORNER[0]) / STEP), round((CORNER[1] - n) / STEP)) for e, n in (to_swiss(*stop) for stop in stops)]
        way = [cells[0]]
        for a, b in zip(cells, cells[1:]):
            way += lowest_way(rows, a, b)[1:]
        # Only the part between the lakes, plus one step into each.
        wet = [rows[r][c * 3 + 2] == 255 for c, r in way]
        middle = len(way) // 2
        first = next((i for i in range(middle, -1, -1) if wet[i]), 0)
        last = next((i for i in range(middle, len(way)) if wet[i]), len(way) - 1)
        way = way[first:last + 1]
        line = smooth([(CORNER[0] + c * STEP, CORNER[1] - r * STEP, (rows[r][c * 3] + 256 * rows[r][c * 3 + 1]) * 0.25) for c, r in way], 4)
        points, level = [], line[0][2]
        for i, (east, north, height) in enumerate(line):
            level = min(level, height)
            if i in (0, len(line) - 1) or ((east - points[-1][0]) ** 2 + (north - points[-1][1]) ** 2) ** 0.5 >= SPACING:
                points.append([round(east, 1), round(north, 1), round(level, 2)])
        found.append({"name": name, "width": width, "depth": depth, "note": "course found by rule, width guessed", "points": points})
        print(name, len(points), "points,", points[0][2], "->", points[-1][2], "m")
    with open(OUT, "w") as file:
        file.write("[\n" + ",\n".join(json.dumps(river) for river in kept + found) + "\n]\n")


main()
