"""Gives the rivers of data/land/rivers.json their course from the map (data/land/streams.land), wherever no modelled
place stands on them: tools/find_rivers.py and follow_rivers.gd only knew the lowest ground near by and led some into a
canal or an old arm. In the squares of data/regions/ every point stays to the letter. Heights: never uphill, the game
lays them on the measured ground anyway.

  python3 tools/cover/true_rivers.py   (from the project folder; after make_streams.py; then make_streams.py once more)"""
import glob
import heapq
import json
import math
import struct

from PIL import Image

RIVERS = "data/land/rivers.json"
STREAMS = "data/land/streams.land"
LEAVES = ["Rigiaa", "Rigiaa, before the slide", "Rotbach", "Seebach", "Sattelbach"]   # brooks of the modelled valleys
AROUND = 150           # metres around a modelled square that stay too
FAR = 700              # metres: further away the map means another river
SHORTEST = 600         # metres of a stretch worth changing
SPACING = 20           # metres between two points
WIDE = (480037.5, 301962.5, 100, 3540, 2280)

image = Image.open("data/land/wide.png").convert("RGB")
low, high = image.getchannel("R").tobytes(), image.getchannel("G").tobytes()


def height(point):
    column = min(max(round((point[0] - WIDE[0]) / WIDE[2]), 0), WIDE[3] - 1)
    row = min(max(round((WIDE[1] - point[1]) / WIDE[2]), 0), WIDE[4] - 1)
    return (low[row * WIDE[3] + column] + 256 * high[row * WIDE[3] + column]) / 4


squares = []
for path in glob.glob("data/regions/*.json"):
    region = json.load(open(path))
    half = region.get("size", 1024) / 2 + AROUND
    squares.append((region["middle"][0], region["middle"][1], half))


def modelled(point):
    return any(max(abs(point[0] - x), abs(point[1] - y)) < half for x, y, half in squares)


def ways_of(wanted):
    """The lines with this name as a net: point -> neighbours."""
    data = open(STREAMS, "rb").read()
    count, at, names = struct.unpack_from("<I", data, 4)[0], 8, []
    for _ in range(count):
        names.append(data[at + 1:at + 1 + data[at]].decode())
        at += 1 + data[at]
    count, at = struct.unpack_from("<I", data, at)[0], at + 4
    net = {}
    for _ in range(count):
        name, _width, _kind, points, x, y = struct.unpack_from("<2H2B2i", data, at)
        steps = struct.unpack_from("<%dh" % (2 * points - 2), data, at + 14)
        at += 14 + 4 * (points - 1)
        if names[name] != wanted:
            continue
        for k in range(points - 1):
            a, x, y = (x, y), x + steps[2 * k], y + steps[2 * k + 1]
            net.setdefault(a, []).append((x, y))
            net.setdefault((x, y), []).append(a)
    return net


def way(net, start, goal):
    open_, came = [(0.0, start, None)], {}
    while open_:
        far, here, before = heapq.heappop(open_)
        if here in came:
            continue
        came[here] = before
        if here == goal:
            found = [here]
            while came[found[-1]] is not None:
                found.append(came[found[-1]])
            return [(x / 2, y / 2) for x, y in reversed(found)]
        for other in net[here]:
            if other not in came:
                heapq.heappush(open_, (far + math.dist(here, other) / 2, other, here))
    return None


rivers = json.load(open(RIVERS))
for river in rivers:
    if river["name"] in LEAVES:
        continue
    net = ways_of(river["name"].split(",")[0])
    old, new, i, changed = river["points"], [], 0, 0.0
    while i < len(old):
        k = i
        while k < len(old) and modelled(old[k]) == modelled(old[i]):
            k += 1
        run = old[i:k]
        i = k
        length = sum(math.dist(a[:2], b[:2]) for a, b in zip(run, run[1:]))
        found = None
        if not modelled(run[0]) and length > SHORTEST and net:
            ends = [min(net, key=lambda p: math.dist((p[0] / 2, p[1] / 2), end[:2])) for end in (run[0], run[-1])]
            if all(math.dist((p[0] / 2, p[1] / 2), end[:2]) < FAR for p, end in zip(ends, (run[0], run[-1]))):
                found = way(net, *ends)
                if found and not 0.6 < sum(math.dist(a, b) for a, b in zip(found, found[1:])) / length < 1.6:
                    print("   ", river["name"], "another length, left:", round(length), "m")
                    found = None
        if not found:
            new += run
            continue
        points = []
        for a, b in zip(found, found[1:]):
            steps = max(math.ceil(math.dist(a, b) / SPACING), 1)
            points += [(a[0] + (b[0] - a[0]) * s / steps, a[1] + (b[1] - a[1]) * s / steps) for s in range(steps)]
        points.append(found[-1])
        # Between the heights known at both ends, on the ground and never uphill.
        level, last = run[0][2], run[-1][2]
        for point in points:
            level = min(level, max(height(point), last))
            new.append([round(point[0], 1), round(point[1], 1), round(level, 2)])
        changed += length
    river["points"] = new
    print(river["name"], len(old), "->", len(new), "points,", round(changed), "m from the map")
text = "[\n" + ",\n".join(json.dumps(river, ensure_ascii=False, separators=(",", ":")) for river in rivers) + "\n]\n"
open(RIVERS, "w", encoding="utf-8").write(text)
