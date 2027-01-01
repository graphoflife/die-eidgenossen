"""The net of the way-finding game in the fast aeroplane: data/land/flight_net.json, read by scripts/play/ways/flight_net.gd.
Out of what is there already: heights (wide.png), rivers (streams.land), names (names.json), lakes and today's buildings.

  python3 tools/cover/make_flight_net.py   (from the project folder; about a minute)

Knots: every pass; the largest towns, mountains and mouths of rivers of each region only.
Ways: from each town, mouth and from both sides of each pass water is followed downhill to the next knot: that is the valley.
Mountains are joined to the knots around them in a straight line."""
import bisect
import heapq
import json
import math
import struct
from compression import zstd

from PIL import Image

OUT = "data/land/flight_net.json"
WEST, NORTH, STEP, COLUMNS, ROWS = 480037.5, 301962.5, 100, 3540, 2280   # wide.png
CELL = 200
WIDE, HIGH = COLUMNS // 2, ROWS // 2
TOWN_APART = (7500, 17000)        # metres between two towns: for a large one, for a small one
TOWN_SIZES = (3000, 800)          # so many buildings within 1500 m make a large one, and at least so many a small one
VALLEY_FROM, VALLEY_SIZE = 650, 300   # from this height on, metres, less is enough
ABROAD_APART = 12000              # nobody counted the buildings there: only names of rank 0 to 2
TO_RIVER = 2200                   # a town belongs to the largest river so near, metres
PEAK_APART = 14000
PEAK_FROM = 1900                  # others only if they are famous
FAMOUS = ["Matterhorn", "Rigi Kulm", "Tomlishorn", "Säntis", "Jungfrau", "Eiger", "Titlis", "Napf", "Niesen", "Le Moléson", "Chasseral",
          "Piz Bernina", "Gross Mythen", "Rochers de Naye", "Mont Blanc", "Dufourspitze", "Weisshorn", "Uetliberg", "Monte Generoso",
          "Finsteraarhorn", "Piz Kesch", "Brienzer Rothorn", "Uri Rotstock", "Haldensteiner Calanda", "Stanserhorn", "Hoher Kasten",
          "Pizzo Badile", "Aletschhorn", "Bietschhorn", "Schilthorn", "Le Chasseron", "Dom", "Dent Blanche", "Speer", "Piz Russein"]
CALLED = {"Tomlishorn": "Pilatus (Tomlishorn)", "Piz Russein": "Tödi (Piz Russein)"}
LONGEST = 60                      # km of one way: longer ones lead through land without names
MOUTH_WIDTH = 18                  # metres both rivers have at least where they meet
MOUTH_APART = 5000
LAKE_FROM = 100                   # hectares
SIDE = 900                        # so far from a pass its two sides are looked for, metres
VIEW = 16000                      # a mountain is joined to knots so near, metres
VIEWS = 3
LEADS_ON = 5
PASS_VIEW = 25000                 # a pass whose valley leads nowhere is joined to a knot so near in a straight line
NO_MOUTH = {"Rewag Bach"}         # a canal
SHARE = 0.22                      # so much of a way a second river or lake must have to be told
FALLS = {"Le ", "La ", "Les ", "L'", "Fiume ", "Torrente "}

names = json.load(open("data/land/names.json", encoding="utf-8"))
lakes = sorted((l for l in json.load(open("data/land/water/lakes.json", encoding="utf-8")) if l["ha"] >= LAKE_FROM and l.get("name")), key=lambda l: l["ha"])
image = Image.open("data/land/wide.png").convert("RGB")
low, high = image.getchannel("R").tobytes(), image.getchannel("G").tobytes()


def ground(x, y):
    column, row = min(max(round((x - WEST) / STEP), 0), COLUMNS - 1), min(max(round((NORTH - y) / STEP), 0), ROWS - 1)
    return (low[row * COLUMNS + column] + 256 * high[row * COLUMNS + column]) / 4


def cell(x, y):
    return min(max(int((NORTH + 50 - y) // CELL), 0), HIGH - 1) * WIDE + min(max(int((x - WEST + 50) // CELL), 0), WIDE - 1)


def spot(c):
    return WEST + (c % WIDE) * CELL + 50, NORTH - (c // WIDE) * CELL - 50


def plain(name):
    for fall in FALLS:
        if name.startswith(fall):
            return name[len(fall):]
    return name


heights = []
for row in range(HIGH):
    for column in range(WIDE):
        a = row * 2 * COLUMNS + column * 2
        heights.append(min(low[i] + 256 * high[i] for i in (a, a + 1, a + COLUMNS, a + COLUMNS + 1)) / 4)
land = heights[:]

# --- Rivers and lakes on the cells ---------------------------------------------------
river = {}          # cell -> (width, name)
data = open("data/land/streams.land", "rb").read()
count, at, called = struct.unpack_from("<I", data, 4)[0], 8, []
for _ in range(count):
    called.append(data[at + 1:at + 1 + data[at]].decode())
    at += 1 + data[at]
count, at = struct.unpack_from("<I", data, at)[0], at + 4
for _ in range(count):
    name, width, kind, points, x, y = struct.unpack_from("<2H2B2i", data, at)
    steps = struct.unpack_from("<%dh" % (2 * points - 2), data, at + 14)
    at += 14 + 4 * (points - 1)
    for k in range(points):
        if k:
            nx, ny = x + steps[2 * k - 2], y + steps[2 * k - 1]
            parts = int(math.dist((x, y), (nx, ny)) / 2 // 80) + 1
            for p in range(1, parts + 1):
                px, py = (x + (nx - x) * p / parts) / 2, (y + (ny - y) * p / parts) / 2
                if WEST < px < WEST + COLUMNS * STEP and NORTH - ROWS * STEP < py < NORTH and not kind & 1:
                    c = cell(px, py)
                    if (width / 10, name) > river.get(c, (0, 0)):
                        river[c] = (width / 10, name)
            x, y = nx, ny
for c, (width, _) in river.items():
    heights[c] -= 8 + min(width, 60) * 0.5       # the water finds its own river also on flat land
lake_of = {}
for number, lake in enumerate(lakes):
    west, south, east, north = lake["box"]
    for y in range(int(south), int(north) + CELL, CELL):
        for x in range(int(west), int(east) + CELL, CELL):
            if WEST < x < WEST + COLUMNS * STEP and NORTH - ROWS * STEP < y < NORTH and abs(land[cell(x, y)] - lake["level"]) < 1.5:
                lake_of[cell(x, y)] = number

# --- Which way water runs from each cell: flooded from the border -------------------
down, order = [-2] * (WIDE * HIGH), []
queue = []
for c in range(WIDE * HIGH):
    if c % WIDE in (0, WIDE - 1) or c // WIDE in (0, HIGH - 1):
        down[c] = -1
        queue.append((heights[c], c))
heapq.heapify(queue)
while queue:
    level, c = heapq.heappop(queue)
    order.append(c)
    column, row = c % WIDE, c // WIDE
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if 0 <= column + dx < WIDE and 0 <= row + dy < HIGH:
                n = c + dy * WIDE + dx
                if down[n] == -2:
                    down[n] = c
                    heapq.heappush(queue, (max(level, heights[n]), n))
catch = [1] * (WIDE * HIGH)
for c in reversed(order):
    if down[c] >= 0:
        catch[down[c]] += catch[c]

# --- Knots ---------------------------------------------------------------------------
knots = []          # [name, kind, east, north, height, size]


def far(x, y, metres, kinds):
    return all(math.dist((x, y), (k[2], k[3])) >= metres for k in knots if k[1] in kinds)


built = {}
packed = open("data/land/buildings.land", "rb").read()
for i in range(struct.unpack_from("<I", packed, 4)[0]):
    level, column, row, many, offset, size = struct.unpack_from("<4i2I", packed, 8 + 24 * i)
    if level == 0:
        raw = zstd.decompress(packed[offset:offset + size])
        for x, y in zip(struct.unpack_from("<%dH" % many, raw), struct.unpack_from("<%dH" % many, raw, 2 * many)):
            key = (int((474000 + column * 2000 + x * 0.05) // 500), int((306000 - row * 2000 - y * 0.05) // 500))
            built[key] = built.get(key, 0) + 1


def size_at(x, y):
    cx, cy = int(x // 500), int(y // 500)
    return sum(built.get((cx + dx, cy + dy), 0) for dx in range(-3, 4) for dy in range(-3, 4) if dx * dx + dy * dy <= 10)


for name, kind, rank, x, y, height in names:
    if kind == "s" and all(k[0] != name or math.dist((x, y), (k[2], k[3])) > 3000 for k in knots):
        knots.append([name, "pass", x, y, height, 0])
towns = []
for name, kind, rank, x, y, height in names:
    if kind == "t" and rank <= 4:
        size = size_at(x, y)
        if size >= (VALLEY_SIZE if ground(x, y) > VALLEY_FROM else TOWN_SIZES[1]):
            # A quarter has as many houses around it as the town itself: the rank of the map comes first.
            towns.append((size * (4 - rank) / 2 + 1 if rank < 4 else size * 0.4, name, x, y, height, size, 0))
        elif size == 0 and rank <= 2:
            towns.append((400 * (3 - rank), name, x, y, height, 0, 1))
for worth, name, x, y, height, size, abroad in sorted(towns, reverse=True):
    share = min(max((size - TOWN_SIZES[1]) / (TOWN_SIZES[0] - TOWN_SIZES[1]), 0), 1)
    apart = ABROAD_APART if abroad else TOWN_APART[1] + (TOWN_APART[0] - TOWN_APART[1]) * share
    if ground(x, y) > 700:
        apart = min(apart, 9000)      # each valley of the mountains has its own
    if far(x, y, apart, ("town",)):
        knots.append([name, "town", x, y, round(ground(x, y)), size])
peaks = sorted((n for n in names if n[1] == "p"), key=lambda n: (n[0] not in FAMOUS, -n[5]))
taken = set()
for name, kind, rank, x, y, height in peaks:
    famous = name in FAMOUS and name not in taken
    if famous or (rank <= 3 and height >= PEAK_FROM and far(x, y, PEAK_APART, ("peak",))):
        taken.add(name)
        knots.append([CALLED.get(name, name), "peak", x, y, height, 0])

# --- Where each of them lies at the water ------------------------------------------
holds = {}          # cell -> knot


def largest(x, y, metres):
    reach = int(metres // CELL)
    middle = cell(x, y)
    best = middle
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            c = middle + dy * WIDE + dx
            if dx * dx + dy * dy <= reach * reach and 0 <= c < WIDE * HIGH and catch[c] > catch[best] and land[c] < land[middle] + 60:
                best = c
    return best


starts = []         # (knot, cell)
for number, knot in sorted(enumerate(knots), key=lambda one: -one[1][5]):
    if knot[1] == "town":
        c = largest(knot[2], knot[3], TO_RIVER)
        while c in holds and down[c] >= 0:
            c = down[c]
        holds[c] = number
        starts.append((number, c))
into = {}
for c, (width, name) in river.items():
    if width >= MOUTH_WIDTH and down[c] >= 0:
        into.setdefault(down[c], []).append(c)
for c, sources in sorted(into.items(), key=lambda one: -catch[one[0]]):
    if len(sources) < 2 or c in lake_of or c in holds:
        continue
    sources.sort(key=lambda s: -catch[s])
    one, two = (called[river[s][1]] for s in sources[:2])
    # Both really come from afar, and it is no side arm.
    if not one or not two or one == two or plain(two) in NO_MOUTH or catch[sources[1]] < 1500:
        continue
    x, y = spot(c)
    if far(x, y, MOUTH_APART, ("mouth",)) and far(x, y, 3500, ("town",)):
        knots.append(["%s|%s" % (plain(two), plain(one)), "mouth", round(x), round(y), round(land[c]), 0])
        holds[c] = len(knots) - 1
        starts.append((len(knots) - 1, c))


def sides(x, y):
    """The deepest spots on both sides of a pass."""
    ring = [(x + math.sin(a * math.tau / 24) * SIDE, y + math.cos(a * math.tau / 24) * SIDE) for a in range(24)]
    levels = [ground(*p) for p in ring]
    best = None
    for a in range(24):
        for b in range(a + 6, min(24, a + 19)):
            # Between the two sides the ground must rise on both ways round.
            between = min(max(levels[a:b + 1]), max(levels[b:] + levels[:a + 1]))
            worth = levels[a] + levels[b] - between
            if best is None or worth < best[0]:
                best = (worth, ring[a], ring[b])
    return best[1], best[2]


for number, knot in enumerate(knots):
    if knot[1] == "pass":
        for x, y in sides(knot[2], knot[3]):
            starts.append((number, cell(x, y)))

# --- The ways ------------------------------------------------------------------------
ways = []           # [from (upper), to (lower), length, [features], points]


def features(path):
    """What one follows, in this order: [name, r or l], at most two."""
    runs, total = [], len(path)
    for c in path:
        found = None
        if c in lake_of:
            found = (lakes[lake_of[c]]["name"], "l")
        else:
            near = max((river.get(c + dy * WIDE + dx, (0, 0)) for dx in (-1, 0, 1) for dy in (-1, 0, 1)), default=(0, 0))
            if near[1]:
                found = (plain(called[near[1]]), "r")
        if found:
            runs.append(found)
    many = {}
    for one in runs:
        many[one] = many.get(one, 0) + 1
    chosen = sorted(many, key=lambda one: -many[one])[:2]
    chosen = [one for i, one in enumerate(chosen) if i == 0 or many[one] > total * SHARE]
    return [list(one) for one in sorted(chosen, key=lambda one: sum(i for i, r in enumerate(runs) if r == one) / many[one])]


def thin(points, least=130.0):
    if len(points) < 3:
        return points
    (ax, ay), (bx, by) = points[0], points[-1]
    long = math.dist(points[0], points[-1]) or 1
    away = [abs((x - ax) * (by - ay) - (y - ay) * (bx - ax)) / long if long > 1 else math.dist((x, y), (ax, ay)) for x, y in points]
    worst = max(range(len(points)), key=lambda i: away[i])
    if away[worst] < least:
        return [points[0], points[-1]]
    return thin(points[:worst + 1], least)[:-1] + thin(points[worst:], least)


for number, c in starts:
    path = [c]
    while down[c] >= 0:
        c = down[c]
        path.append(c)
        if c in holds and holds[c] != number:
            break
    else:
        continue
    goal = holds[c]
    points = [tuple(knots[number][2:4])] + [spot(p) for p in path[1:-1]] + [tuple(knots[goal][2:4])]
    long = sum(math.dist(points[i], points[i + 1]) for i in range(len(points) - 1))
    if long < LONGEST * 1000:
        ways.append([number, goal, round(long / 100) / 10, features(path), [[round(x), round(y)] for x, y in thin(points)]])

# Two sides of a pass that end in the same knot by the same valley are one way.
unique = {}
for way in ways:
    key = (way[0], way[1], json.dumps(way[3]))
    if key not in unique or unique[key][2] > way[2]:
        unique[key] = way
ways = list(unique.values())
for number, knot in enumerate(knots):
    if knot[1] == "peak":
        near = sorted((math.dist(knot[2:4], other[2:4]), i) for i, other in enumerate(knots) if i != number and other[1] != "pass")
        for metres, i in near[:VIEWS]:
            if metres < VIEW and not (knots[i][1] == "peak" and i < number and [i, number] in [w[:2] for w in ways]):
                ways.append([number, i, round(metres / 100) / 10, [], [knot[2:4], knots[i][2:4]]])
        # The nearest pass as well.
        passes = sorted((math.dist(knot[2:4], other[2:4]), i) for i, other in enumerate(knots) if other[1] == "pass")
        if passes[0][0] < VIEW / 2:
            ways.append([number, passes[0][1], round(passes[0][0] / 100) / 10, [], [knot[2:4], knots[passes[0][1]][2:4]]])

# Every pass leads to two knots at least, the second one on the other side of it.
def reached(number):
    return {w[1] if w[0] == number else w[0] for w in ways if number in w[:2]} - {number}


def straight(number, i):
    ways.append([number, i, round(math.dist(knots[number][2:4], knots[i][2:4]) / 100) / 10, [], [knots[number][2:4], knots[i][2:4]]])


for number, knot in enumerate(knots):
    if knot[1] != "pass":
        continue
    has = reached(number)
    for metres, i in sorted((math.dist(knot[2:4], other[2:4]), i) for i, other in enumerate(knots) if i != number):
        if len(has) >= 2 or metres > PASS_VIEW:
            break
        x, y = knots[i][2] - knot[2], knots[i][3] - knot[3]
        others = [(knots[k][2] - knot[2], knots[k][3] - knot[3]) for k in has]
        if i not in has and all(x * a + y * b < 0.3 * metres * math.hypot(a, b) for a, b in others):
            straight(number, i)
            has.add(i)

# Every knot leads on to several others, or the game would send one to and fro.
for number, knot in enumerate(knots):
    has = reached(number)
    for metres, i in sorted((math.dist(knot[2:4], other[2:4]), i) for i, other in enumerate(knots) if i != number):
        if len(has) >= LEADS_ON or metres > PASS_VIEW:
            break
        if i not in has and metres > 4000:
            straight(number, i)
            has.add(i)

# What hangs loose is joined to the rest in a straight line.
def all_parts():
    beside = {}
    for way in ways:
        beside.setdefault(way[0], set()).add(way[1])
        beside.setdefault(way[1], set()).add(way[0])
    parts, seen = [], set()
    for number in range(len(knots)):
        if number not in seen:
            part, open_ = {number}, [number]
            while open_:
                for other in beside.get(open_.pop(), ()):
                    if other not in part:
                        part.add(other)
                        open_.append(other)
            seen |= part
            parts.append(part)
    return sorted(parts, key=len, reverse=True)


while len(parts := all_parts()) > 1:
    metres, one, other = min((math.dist(knots[i][2:4], knots[k][2:4]), i, k) for i in parts[-1] for k in range(len(knots)) if k not in parts[-1])
    straight(one, other)
print("parts:", [len(p) for p in parts[:12]], "left out:", [knots[i][0] for p in parts[1:] for i in p][:60])
main = sorted(parts[0])
new = {old: i for i, old in enumerate(main)}
with open(OUT, "w", encoding="utf-8") as file:
    dump = lambda one: json.dumps(one, ensure_ascii=False, separators=(",", ":"))
    file.write('{"knots": [\n' + ",\n".join(dump(knots[i][:5]) for i in main) + '\n],\n"ways": [\n')
    file.write(",\n".join(dump([new[w[0]], new[w[1]]] + w[2:]) for w in ways if w[0] in new) + "\n]}\n")
kinds = {}
for i in main:
    kinds[knots[i][1]] = kinds.get(knots[i][1], 0) + 1
print(kinds, len([w for w in ways if w[0] in new]), "ways, longest", sorted((w[2] for w in ways), reverse=True)[:8])
