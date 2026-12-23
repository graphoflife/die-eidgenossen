#!/usr/bin/env python3
"""The land around Goldau before the rockslide of 2 September 1806, made from
today's heights, and the bare ground it left behind. Run from the project
folder with: python3 -I tools/make_goldau.py

data/land/patches/goldau_before_1806.png  heights and lake (see land_patches.gd)
data/land/patches/goldau_bare_1807.png    ground cover: fresh rock, earth and mud
data/land/patches/goldau_bare_1851.png    the same when woods had come back: the scar
data/land/rivers.json                     the Rigi-Aa before the slide; after it, today's course

What is known and what is guessed: docs/GOLDAU.md. Swiss coordinates (LV03).
"""
import json
import math
import struct
import zlib

SOURCE = "data/land/middle.png"
OUTPUT = "data/land/patches/"
CORNER = (608800, 256200)         # of the source, north-west
STEP = 25
WEST, NORTH, EAST, SOUTH = 682800, 215500, 688000, 209100   # of the patches

# --- The scar below the Gnipen: what is missing there today -----------------
CREST = 215075                    # north, where it broke off
SCAR_LENGTH = 1300                # metres downhill, from the section of Berner 2004
SCAR_WEST = [(215100, 685090), (214400, 685060), (213700, 685060)]   # (north, east)
SCAR_EAST = [(215100, 685500), (214800, 685470), (214400, 685540), (213700, 685600)]   # foot of the wall
# Thickness of the missing rock along the slope, read from the same section.
SCAR_DEPTH = [(0, 0), (60, 6), (200, 34), (300, 70), (420, 104), (600, 112), (850, 112), (1000, 106), (1150, 62), (1300, 0)]
SCAR_MILLIONS = 36.0              # million m3, Thuro, Berner, Eberhardt 2006
SCAR_RIM = 130.0                  # the older slope began again within so many metres

# --- The debris: outline after the dotted line on Zay's map -----------------
DEBRIS = [(685080, 213750), (684960, 213300), (684820, 212850), (684740, 212370), (684420, 212080), (684050, 211980), (683780, 211900), (683850, 211650),
          (683940, 211300), (683960, 210960), (684180, 210680), (684480, 210540), (685050, 210470), (685320, 210150), (685600, 210050), (686000, 210050),
          (686400, 209950), (686800, 209780), (687250, 209600), (687120, 210000), (687050, 210400), (687180, 210700), (687260, 211100),
          (687200, 211340), (686900, 211340), (686560, 211400), (686300, 211720), (686080, 212250), (685880, 212800), (685700, 213350), (685600, 213750)]
DEBRIS_MILLIONS = 37.0            # with the filled bay it becomes about 44: broken rock takes a fifth more room; guessed
DEBRIS_EDGE = 260.0               # it thins out over so many metres
DEBRIS_TOP = 640.0                # above this height the slide ran through and left little
# Where it lies thickest: east, north, reach, share.
HEAPS = [(684450, 211350, 620, 1.0), (685150, 211150, 700, 1.0), (685500, 211700, 600, 0.75), (686100, 210700, 700, 0.40)]
THIN = 0.10                       # share everywhere else: mud and scattered blocks
SMOOTHING = 90                    # rounds; takes today's debris hills away

# --- Lake Lauerz: the shallow bay in the west -------------------------------
LAKE_LEVEL = 447.0
BAY = [(687260, 211330), (687020, 211250), (686830, 211090), (686700, 210850), (686640, 210600), (686700, 210350), (686800, 210120), (686940, 209900),
       (687080, 209720), (687260, 209640), (687700, 209700), (687700, 211100)]
SHORE_RISE = 0.004                # the swamp behind the shore, metres per metre
SWAMP = 420.0                     # its width
LAKE_LOST = 1.0 / 7.0             # of the older lake, all sources

# --- The Rigi-Aa through the old village, by hand; then it meets today's bed --
RIVERS = "data/land/rivers.json"
AA = [(684460, 210690), (684410, 210810), (684380, 210920), (684330, 211030), (684262, 211140), (684212, 211250), (684194, 211340), (684190, 211412), (684186, 211490),
      (684180, 211570), (684172, 211650), (684150, 211720), (684118, 211770)]
AA_JOINS = 211790                 # north
AA_BED = 0.5                      # the water lies so far below the fields

# --- Ground cover: 0 bare, 64 cleared, 128 by rule, 255 wood ----------------
BY_RULE = 128
TRACK = [(685060, 215090), (685520, 215100), (685600, 214300), (685640, 213600), (685900, 212950), (686150, 212400), (686350, 211900), (685500, 211500),
         (684500, 212300), (684800, 212900), (685000, 213500), (685040, 214300)]


def main():
    heights, lakes = read_window()
    rows, columns = len(heights), len(heights[0])
    before = [row[:] for row in heights]
    marks = [bytearray([BY_RULE]) * columns for _ in heights]
    points = [[(WEST + x * STEP, NORTH - y * STEP) for x in range(columns)] for y in range(rows)]
    cell = STEP * STEP / 1e6

    # The rock that slid away is put back.
    missing = fill_scar(heights, cell)
    # The debris is taken away and the ground below it evened out.
    border = [[edge_distance(DEBRIS, e, n) for e, n in row] for row in points]
    inside = [[max(d, 0.0) for d in row] for row in border]
    even = heights
    for _ in range(SMOOTHING):
        even = smooth(even)
    share = [[thickness(e, n, inside[y][x], heights[y][x]) for x, (e, n) in enumerate(row)] for y, row in enumerate(points)]
    press = debris_factor(heights, even, inside, share, cell)
    for y in range(rows):
        for x in range(columns):
            if missing[y][x] > 0:
                before[y][x] = heights[y][x] + missing[y][x]
            elif inside[y][x] > 0 and lakes[y][x] != 255:
                before[y][x] = old_floor(heights[y][x], even[y][x], inside[y][x], share[y][x] * press)

    # The bay, and the flat swamp behind it.
    new_lake = 0
    for y in range(rows):
        for x in range(columns):
            if lakes[y][x] == 255:
                continue
            out = -edge_distance(BAY, *points[y][x])
            if out < 0:
                before[y][x] = LAKE_LEVEL
                marks[y][x] = 255
                new_lake += 1
            elif inside[y][x] > 0:
                swamp = LAKE_LEVEL + 0.75 + out * SHORE_RISE
                before[y][x] = max(mix(swamp, before[y][x], max(ease(out / SWAMP), 1.0 - ease(inside[y][x] / 220.0))), LAKE_LEVEL + 0.5)

    # Only what really differs belongs to the patch.
    filled = taken = largest = 0.0
    changed = 0
    for y in range(rows):
        for x in range(columns):
            before[y][x] = round(before[y][x] * 4) / 4
            other = before[y][x] - heights[y][x]
            if marks[y][x] != 255 and other != 0:
                marks[y][x] = 0
            if marks[y][x] != BY_RULE:
                changed += 1
                filled += max(other, 0) * cell * (missing[y][x] > 0)
                taken += max(-other, 0) * cell
                largest = min(largest, other)
    area = sum(d > 0 for row in inside for d in row) * cell
    today = 3.01
    print("scar: %.1f million m3 on %.2f km2, up to %.0f m thick" % (filled, sum(m > 0 for r in missing for m in r) * cell, max(map(max, missing))))
    print("debris: %.1f million m3 on %.2f km2, up to %.0f m thick; scar, track and debris %.2f km2" % (taken, area, -largest, area + sum(m > 0 for r in missing for m in r) * cell))
    print("lake: %.2f km2 more, %.3f of the older lake (1/7 = %.3f)" % (new_lake * cell, new_lake * cell / (today + new_lake * cell), LAKE_LOST))
    print("%d of %d points changed" % (changed, rows * columns))
    write("goldau_before_1806", before, marks)
    write_river(before)
    for year, fresh in ((1807, True), (1851, False)):
        cover = [bytes(ground_cover(e, n, border[y][x], share[y][x], fresh) for x, (e, n) in enumerate(row)) for y, row in enumerate(points)]
        write_png(OUTPUT + "goldau_bare_%d.png" % year, columns, rows, 0, cover)


def write_river(before):
    """The old course of the Aa. Marked "by_hand", so find_rivers.py keeps both."""
    line = AA
    for _ in range(2):            # cuts the corners
        line = [line[0]] + [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(line, line[1:]) for t in (0.25, 0.75)] + [line[-1]]
    rivers = [river for river in json.load(open(RIVERS)) if not river["name"].startswith("Rigiaa,")]
    today = next(river for river in rivers if river["name"] == "Rigiaa")
    today["from"], today["by_hand"] = 1807, True
    rest = [point for point in today["points"] if point[1] >= AA_JOINS]
    points, level = [], 1e9
    for east, north in line:
        x, y = (east - WEST) / STEP, (NORTH - north) / STEP
        i, k = int(x), int(y)
        ground = mix(mix(before[k][i], before[k][i + 1], x - i), mix(before[k + 1][i], before[k + 1][i + 1], x - i), y - k)
        level = max(min(level - 0.02, ground - AA_BED), rest[0][2])
        points.append([round(east, 1), round(north, 1), round(level, 2)])
    rivers.append({"name": "Rigiaa, before the slide", "to": 1806, "width": 6, "depth": 0.6, "by_hand": True,
                   "note": "through Goldau after Zay's map, exact course and width guessed", "points": points + rest})
    with open(RIVERS, "w") as out:
        out.write("[\n" + ",\n".join(json.dumps(river) for river in rivers) + "\n]\n")


def fill_scar(heights, cell):
    """Metres of rock that lay on each point, scaled to the known volume."""
    low, high = 0.3, 3.0
    for _ in range(12):
        middle = (low + high) / 2
        missing = [scar_row(row, NORTH - y * STEP, middle) for y, row in enumerate(heights)]
        low, high = (middle, high) if sum(map(sum, missing)) * cell < SCAR_MILLIONS else (low, middle)
    return missing


def scar_row(row, north, factor):
    down = CREST - north
    if down <= 0 or down >= SCAR_LENGTH:
        return [0.0] * len(row)
    west, east = along(SCAR_WEST, north), along(SCAR_EAST, north)
    column = lambda place: round((place - WEST) / STEP)
    bottom = row[column(west + 100):column(east - 60)]
    surface = sum(bottom) / len(bottom) + along(SCAR_DEPTH, down) * factor
    rim = max(row[column(east):column(east + 90)])   # the wall still shows the old height
    found = []
    for x, today in enumerate(row):
        place = WEST + x * STEP
        if place < west or place > east + 90:
            found.append(0.0)
            continue
        old = mix(surface, max(rim, today), ease((place - east + 220) / 240.0))
        old += (lumps(place, north, 170.0) - 0.5) * 26.0 * ease(down / 200.0)
        found.append(max(mix(today, old, ease((place - west) / SCAR_RIM)) - today, 0.0) * ease((SCAR_LENGTH - down) / 220.0))
    return found


def thickness(east, north, edge, height):
    """Share of the greatest thickness, 0-1."""
    if edge <= 0:
        return 0.0
    heap = max(part * math.exp(-((east - e) ** 2 + (north - n) ** 2) / (reach * reach)) for e, n, reach, part in HEAPS)
    return max(heap, THIN) * ease(edge / DEBRIS_EDGE) * ease((DEBRIS_TOP - height) / 90.0)


def old_floor(today, even, edge, thick):
    evened = ease(edge / 200.0) * ease((DEBRIS_TOP - today) / 90.0)
    return mix(today, even, evened) - thick


def debris_factor(heights, even, inside, share, cell):
    """Metres of the greatest thickness that give the wanted volume."""
    low, high = 1.0, 80.0
    for _ in range(20):
        middle = (low + high) / 2
        total = sum(heights[y][x] - old_floor(heights[y][x], even[y][x], d, share[y][x] * middle) for y, row in enumerate(inside) for x, d in enumerate(row) if d > 0) * cell
        low, high = (middle, high) if total < DEBRIS_MILLIONS else (low, middle)
    return low


def ground_cover(east, north, edge, share, fresh):
    ragged = (lumps(east, north, 210.0) - 0.5) * 170.0 + (lumps(east, north, 70.0) - 0.5) * 90.0
    track = edge_distance(TRACK, east, north) + ragged
    if fresh:
        bare = max(ease(track / 110.0 + 0.3), ease((edge + ragged) / 170.0) * (0.72 + 0.28 * min(share * 2.0, 1.0)))
    else:
        bare = ease(track / 110.0) * ease((north - 213000) / 900.0) * 0.85
    return round(BY_RULE * (1.0 - bare))


def edge_distance(shape, east, north):
    """Metres to the outline, positive inside."""
    nearest, within = 1e18, False
    for (ax, ay), (bx, by) in zip(shape, shape[1:] + shape[:1]):
        dx, dy = bx - ax, by - ay
        t = min(max(((east - ax) * dx + (north - ay) * dy) / (dx * dx + dy * dy), 0.0), 1.0)
        nearest = min(nearest, (ax + dx * t - east) ** 2 + (ay + dy * t - north) ** 2)
        if (ay > north) != (by > north) and east < ax + (north - ay) * dx / dy:
            within = not within
    return math.sqrt(nearest) * (1 if within else -1)


def lumps(east, north, size):
    """Soft random hills, 0-1."""
    x, y = east / size, north / size
    ix, iy = math.floor(x), math.floor(y)
    corner = lambda i, k: math.modf(math.sin(i * 127.1 + k * 311.7) * 43758.5453)[0] % 1.0
    tx, ty = ease(x - ix), ease(y - iy)
    return mix(mix(corner(ix, iy), corner(ix + 1, iy), tx), mix(corner(ix, iy + 1), corner(ix + 1, iy + 1), tx), ty)


def smooth(rows):
    result = [rows[0]]
    for above, row, below in zip(rows, rows[1:], rows[2:]):
        middle = [(a + 2 * b + c) * 0.25 for a, b, c in zip(above, row, below)]
        result.append([middle[0]] + [(a + 2 * b + c) * 0.25 for a, b, c in zip(middle, middle[1:], middle[2:])] + [middle[-1]])
    return result + [rows[-1]]


def along(table, at):
    points = sorted(table)
    if at <= points[0][0]:
        return points[0][1]
    for (a, va), (b, vb) in zip(points, points[1:]):
        if at <= b:
            return va + (vb - va) * (at - a) / (b - a)
    return points[-1][1]


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def read_window():
    """Heights in metres and lake marks of today inside the patch."""
    data = open(SOURCE, "rb").read()
    at, packed, width = 8, b"", 0
    while at < len(data):
        size, = struct.unpack(">I", data[at:at + 4])
        kind, body = data[at + 4:at + 8], data[at + 8:at + 8 + size]
        if kind == b"IHDR":
            width, = struct.unpack(">I", body[:4])
        packed += body if kind == b"IDAT" else b""
        at += 12 + size
    raw = zlib.decompress(packed)
    first, last = (CORNER[1] - NORTH) // STEP, (CORNER[1] - SOUTH) // STEP
    a, b = (WEST - CORNER[0]) // STEP * 3, ((EAST - CORNER[0]) // STEP + 1) * 3
    line, heights, lakes = bytes(b - a), [], []
    for y in range(last + 1):
        start = y * (width * 3 + 1)
        assert raw[start] == 2, "make_land.py writes filter 2 only"
        line = bytes((p + q) & 255 for p, q in zip(raw[start + 1 + a:start + 1 + b], line))
        if y >= first:
            heights.append([(low + 256 * high) * 0.25 for low, high in zip(line[0::3], line[1::3])])
            lakes.append(line[2::3])
    return heights, lakes


def write(name, heights, marks):
    rows = []
    for row, mark in zip(heights, marks):
        line = bytearray(len(row) * 3)
        steps = [round(h * 4) for h in row]
        line[0::3] = bytes(s & 255 for s in steps)
        line[1::3] = bytes(s >> 8 for s in steps)
        line[2::3] = mark
        rows.append(bytes(line))
    write_png(OUTPUT + name + ".png", len(heights[0]), len(heights), 2, rows)


def write_png(path, width, height, color, rows):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    with open(path, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, color, 0, 0, 0))
                  + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows), 9)) + chunk(b"IEND", b""))


main()
