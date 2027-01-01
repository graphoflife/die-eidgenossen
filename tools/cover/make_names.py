"""Names of towns, villages, mountains, passes and rivers for the view from the air: data/land/names.json,
read by scripts/land/land_names.gd. Out of swissTLMRegio (names of today, also some way beyond the border);
lakes have their names in data/land/water/lakes.json already.

  python3 tools/cover/make_names.py   (from the project folder; a few seconds)

One line each: [name, kind, rank, east, north, metres above the sea], LV03, most important first.
kind: t town or village, p peak, s pass, r river, c castle, church or ruin. rank: 0 = seen from furthest away."""
import json
import math
import struct
import zipfile

from PIL import Image

import make_cover as cover

OUT = "data/land/names.json"
# What the map calls it -> kind and rank. Single farms, tunnels, stations and field names are left out.
KINDS = {"HOrtschaft4": "t0", "HOrtschaft3": "t0", "HOrtschaft2": "t1", "HOrtschaft1": "t2", "GOrtschaft": "t3", "MOrtschaft": "t4",
         "KOrtschaft": "t5", "Weiler": "t5", "HGipfel": "p2", "GGipfel": "p3", "KGipfel": "p4", "Huegel": "p5",
         "Strassenpass": "s3", "Fusspass": "s5", "Wasserfall": "r4",
         "Schloss": "c5", "Ruine": "c5", "Kirche": "c5"}
AREA = (480100, 74100, 834000, 301900)    # west, south, east, north: the land of wide.png
STREAMS = "data/land/streams.land"        # by make_streams.py, run that first
RIVER_WIDTHS = [60, 30, 12, 6, 0]         # metres: from here on rank 1, 2 ...
RIVER_AGAIN = [0, 14000, 10000, 7000, 5000, 3500]   # metres between two names of one river, for each rank
WIDE = (480037.5, 301962.5, 100, 3540, 2280)        # data/land/wide.png: corner, step, size
SAME = 1500                               # metres: the same name of the same kind so close is written once


def rows(layer):
    with zipfile.ZipFile(cover.SOURCE) as zipped:
        name = next(n for n in zipped.namelist() if n.endswith(layer + ".dbf"))
        table, points = zipped.read(name), zipped.read(name[:-3] + "shp")
    count, head, line = struct.unpack("<IHH", table[4:12])
    fields, at, place = {}, 32, 1
    while table[at] != 13:
        fields[table[at:at + 11].split(b"\0")[0].decode()] = (place, table[at + 16])
        place += table[at + 16]
        at += 32
    at = 100
    for i in range(count):
        row = {k: table[head + i * line + a:head + i * line + a + n].decode("utf-8").strip() for k, (a, n) in fields.items()}
        row["at"] = struct.unpack_from("<2d", points, at + 12)
        at += 8 + 2 * struct.unpack_from(">i", points, at + 4)[0]
        yield row


image = Image.open("data/land/wide.png").convert("RGB")
low, high = image.getchannel("R").tobytes(), image.getchannel("G").tobytes()


def height(point):
    column = min(max(round((point[0] - WIDE[0]) / WIDE[2]), 0), WIDE[3] - 1)
    row = min(max(round((WIDE[1] - point[1]) / WIDE[2]), 0), WIDE[4] - 1)
    return (low[row * WIDE[3] + column] + 256 * high[row * WIDE[3] + column]) / 4


found = []
for row in rows("NamedLocation"):
    if row["OBJVAL"] not in KINDS or row["NAMN1"] in ("", "N_A"):
        continue
    east, north = row["at"][0] - 2000000, row["at"][1] - 1000000
    if AREA[0] < east < AREA[2] and AREA[1] < north < AREA[3]:
        kind = KINDS[row["OBJVAL"]]
        found.append([row["NAMN1"], kind[0], int(kind[1]), round(east), round(north), int(float(row["ALTITUDE"] or 0))])


def rivers():
    """Every named river of streams.land, again and again along its course: [name, r, rank, east, north, height]."""
    data = open(STREAMS, "rb").read()
    count, at, names = struct.unpack_from("<I", data, 4)[0], 8, []
    for _ in range(count):
        names.append(data[at + 1:at + 1 + data[at]].decode())
        at += 1 + data[at]
    count, at = struct.unpack_from("<I", data, at)[0], at + 4
    written = {}
    pieces = []
    for _ in range(count):
        name, width, kind, points, x, y = struct.unpack_from("<2H2B2i", data, at)
        steps = struct.unpack_from("<%dh" % (2 * points - 2), data, at + 14)
        at += 14 + 4 * (points - 1)
        line = [(x / 2, y / 2)]
        for k in range(points - 1):
            line.append((line[-1][0] + steps[2 * k] / 2, line[-1][1] + steps[2 * k + 1] / 2))
        if name and not kind & 2:
            pieces.append((name, width / 10, line))
    # The widest stretch of a river gets its name first.
    pieces.sort(key=lambda one: -one[1])
    for name, width, line in pieces:
        rank = next(i for i, least in enumerate(RIVER_WIDTHS) if width >= least) + 1
        middle = line[len(line) // 2]
        near = written.setdefault(name, [])
        if all(math.dist(middle, other) > RIVER_AGAIN[rank] for other in near):
            near.append(middle)
            yield [names[name], "r", rank, round(middle[0]), round(middle[1]), round(height(middle))]


found.extend(rivers())
found.sort(key=lambda one: (one[2], one[0]))
kept, seen = [], {}
for one in found:
    near = seen.setdefault((one[0], one[1]), [])
    if all(abs(one[3] - e) + abs(one[4] - n) > SAME for e, n in near):
        near.append((one[3], one[4]))
        kept.append(one)
with open(OUT, "w", encoding="utf-8") as file:
    file.write("[\n" + ",\n".join(json.dumps(one, ensure_ascii=False, separators=(",", ":")) for one in kept) + "\n]\n")
print(len(kept), "names")
