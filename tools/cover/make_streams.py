"""All rivers and streams that swissTLMRegio knows, with their names: data/land/streams.land, read by
scripts/land/stream_net.gd. Courses of today, also some way beyond the border. Out of the map itself come course, name
and class of width; the metres of each class (WIDTHS) are guesses. Left out: covered stretches.
The map is a coarse one (1:200000): into_channels.c moves each line into the channel that the measured heights show.
Where they end, abroad, it stays as it is.

  gcc -O2 -w -o .godot/geo/into_channels tools/cover/into_channels.c -lm
  python3 tools/cover/make_streams.py   (from the project folder; a few minutes, all but two cores)

The file: "STR1", number of names, each as length (1 byte) and UTF-8; number of pieces, then for each piece: number of
its name (2 bytes, 0 = none), width in decimetres (2), kind (1), number of points (1), first point east and north
(4 + 4, half metres LV03), then the way to each next point (2 + 2, half metres). Downstream; the pieces of one line
follow each other. kind 1 = dug by people, 2 = the axis of a reservoir, for years in which it does not stand yet; 4 more = rivers.json has this river."""
import concurrent.futures
import json
import math
import os
import pickle
import struct
import subprocess
import zipfile

from PIL import Image

import make_cover as cover

OUT = "data/land/streams.land"
CHANNELS = ".godot/geo/into_channels"
MOVED = ".godot/geo/streams.pickle"   # what came out of it; delete it to work it out again
RIVERS = "data/land/rivers.json"
LAKES = "data/land/water/lakes.json"
SAME = 60              # metres: a line of the same name so close to a river of rivers.json is that river
# Class of the map -> metres. 11 to 20 are canals of the same widths; 80 more = abroad, less exact.
WIDTHS = {1: 130, 2: 90, 3: 65, 4: 46, 5: 30, 6: 20, 7: 13, 8: 8, 9: 4.5, 10: 2.8}
AREA = (480100, 74100, 834000, 301900)
MOST = 200             # points of one piece; neighbours share a point
LONGEST = 2500         # metres of one piece, see StreamNet.LONGEST
BUNDLE = 400           # lines for one core at a time
WIDE = (480037.5, 301962.5, 100, 3540, 2280)


def lines():
    with zipfile.ZipFile(cover.SOURCE) as zipped:
        name = next(n for n in zipped.namelist() if n.endswith("FlowingWater.dbf"))
        table, shapes = zipped.read(name), zipped.read(name[:-3] + "shp")
    count, head, line = struct.unpack("<IHH", table[4:12])
    fields, at, place = {}, 32, 1
    while table[at] != 13:
        fields[table[at:at + 11].split(b"\0")[0].decode()] = (place, table[at + 16])
        place += table[at + 16]
        at += 32
    at = 100
    for i in range(count):
        row = {k: table[head + i * line + a:head + i * line + a + n].decode("utf-8").strip() for k, (a, n) in fields.items()}
        body = shapes[at + 8:at + 8 + 2 * struct.unpack_from(">i", shapes, at + 4)[0]]
        at += 8 + len(body)
        if struct.unpack_from("<i", body)[0] not in (3, 13, 23):
            continue
        parts, points = struct.unpack_from("<2i", body, 36)
        firsts = list(struct.unpack_from("<%di" % parts, body, 44)) + [points]
        flat = struct.unpack_from("<%dd" % (2 * points), body, 44 + 4 * parts)
        for a, b in zip(firsts, firsts[1:]):
            yield row, [(flat[2 * k] - 2000000, flat[2 * k + 1] - 1000000) for k in range(a, b)]


image = Image.open("data/land/wide.png").convert("RGB")
low, high = image.getchannel("R").tobytes(), image.getchannel("G").tobytes()


def height(point):
    column = min(max(round((point[0] - WIDE[0]) / WIDE[2]), 0), WIDE[3] - 1)
    row = min(max(round((WIDE[1] - point[1]) / WIDE[2]), 0), WIDE[4] - 1)
    i = row * WIDE[3] + column
    return (low[i] + 256 * high[i]) / 4


def moved(bundle):
    data = b"".join(struct.pack("<id", len(points), width) + struct.pack("<%dd" % (2 * len(points)), *(v + (1000000 if i % 2 else 2000000) for i, v in enumerate(sum(points, ()))))
                    for width, points in bundle)
    out = subprocess.run([CHANNELS], input=data, stdout=subprocess.PIPE, check=True).stdout
    found, at = [], 0
    for _ in bundle:
        count, mean, most = struct.unpack_from("<iff", out, at)
        flat = struct.unpack_from("<%dd" % (2 * count), out, at + 12)
        at += 12 + 16 * count
        found.append((mean, most, [(flat[2 * k] - 2000000, flat[2 * k + 1] - 1000000) for k in range(count)]))
    return found


names, numbers, streams, turned = [""], {"": 0, "N_P": 0, "N_A": 0}, [], 0
for row, points in lines():
    if row["OBJVAL"] not in ("Fluss", "Seeachse") or not all(AREA[0] < x < AREA[2] and AREA[1] < y < AREA[3] for x, y in points):
        continue
    kind = int(row["BREITE"]) % 80
    dug = kind > 10 or row["HOC"] == "Man-made"
    if height(points[-1]) > height(points[0]) + 15:
        points.reverse()
        turned += 1
    if row["NAMN"] not in numbers:
        numbers[row["NAMN"]] = len(names)
        names.append(row["NAMN"])
    streams.append((numbers[row["NAMN"]], WIDTHS[kind - 10 if kind > 10 else kind], 2 if row["OBJVAL"] == "Seeachse" else int(dug), points))

# Neighbours together, so that each core reads few squares. Nobody moves a line through a lake.
order = sorted((i for i in range(len(streams)) if streams[i][2] != 2), key=lambda i: (streams[i][3][0][0] // 8000, streams[i][3][0][1] // 8000, streams[i][3][0][0] // 1000))
bundles = [order[i:i + BUNDLE] for i in range(0, len(order), BUNDLE)]
way = []
if os.path.exists(MOVED):
    streams, way = pickle.load(open(MOVED, "rb"))
else:
    with concurrent.futures.ThreadPoolExecutor(max(os.cpu_count() - 2, 1)) as cores:
        for bundle, found in zip(bundles, cores.map(moved, [[streams[i][1:4:2] for i in bundle] for bundle in bundles])):
            for i, (mean, most, points) in zip(bundle, found):
                way.append((mean, i))
                streams[i] = streams[i][:3] + (points,) + streams[i][3:]
    pickle.dump((streams, way), open(MOVED, "wb"))

# Where lines meet they meet again: at the end of the widest one.
ends = {}
for stream in sorted(streams, key=lambda one: one[1]):
    for k in (0, -1):
        ends[tuple(round(v) for v in stream[-1][k])] = stream[3][k]
near = {}
for river in json.load(open(RIVERS)):
    for a, b in zip(river["points"], river["points"][1:]):
        steps = max(int(math.dist(a[:2], b[:2]) / 30), 1)
        for k in range(steps + 1):
            x, y = a[0] + (b[0] - a[0]) * k / steps, a[1] + (b[1] - a[1]) * k / steps
            for i in (-1, 0, 1):
                for j in (-1, 0, 1):
                    near.setdefault((int(x // SAME) + i, int(y // SAME) + j), set()).add(river["name"].split(",")[0])
young = [lake["box"] for lake in json.load(open(LAKES)) if "from" in lake]


def in_rivers(name, run):
    return name and sum(names[name] in near.get((int(x // 2 // SAME), int(y // 2 // SAME)), ()) for x, y in run) > len(run) * 0.6


pieces, metres = [], 0.0
for name, width, kind, points, *before in streams:
    before = before[0] if before else points
    points = [ends[tuple(round(v) for v in before[0])]] + points[1:-1] + [ends[tuple(round(v) for v in before[-1])]]
    points = [(round(2 * x), round(2 * y)) for x, y in points]
    points = [points[0]] + [b for a, b in zip(points, points[1:]) if a != b]
    run, length = [points[0]], 0.0
    for i, point in enumerate(points[1:]):
        step = math.dist(run[-1], point) / 2
        if len(run) > 1 and (len(run) >= MOST or length + step > LONGEST):
            pieces.append((name, round(width * 10), kind, run))
            run, length = [run[-1]], 0.0
        run.append(point)
        length += step
        metres += step
    if len(run) > 1:
        pieces.append((name, round(width * 10), kind, run))

kept = []
for name, width, kind, run in pieces:
    x, y = run[len(run) // 2][0] / 2, run[len(run) // 2][1] / 2
    # Through a lake that has always been there nobody asks for the way.
    if kind != 2 or any(box[0] <= x <= box[2] and box[1] <= y <= box[3] for box in young):
        kept.append((name, width, kind + (4 if in_rivers(name, run) else 0), run))
pieces = kept
data = bytearray(b"STR1" + struct.pack("<I", len(names)))
for name in names:
    data += bytes([len(name.encode())]) + name.encode()
data += struct.pack("<I", len(pieces))
for name, width, kind, run in pieces:
    data += struct.pack("<2H2B2i", name, width, kind, len(run), *run[0])
    for a, b in zip(run, run[1:]):
        data += struct.pack("<2h", b[0] - a[0], b[1] - a[1])
open(OUT, "wb").write(data)
way.sort()
print(len(names) - 1, "names,", len(pieces), "pieces,", sum(len(one[3]) for one in pieces), "points,", round(metres / 1000), "km,", turned, "turned round,", len(data) // 1024, "KB")
print(sum(one[2] >= 4 for one in pieces), "pieces in rivers.json; moved by", [round(way[int(len(way) * share)][0], 1) for share in (0.25, 0.5, 0.75, 0.95)], "metres on average (a quarter, half, three quarters, nearly all of the lines)")
