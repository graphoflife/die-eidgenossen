"""All standing water of the country, natural and dammed, for scripts/land/standing_water.gd.

Shores and levels come from the measured heights (every 2 m): level_water.c finds the regions that are level to the
millimetre. The map (swissTLMRegio) says what is a lake or a reservoir and what it is called; it knows nothing below
one hectare. Smaller water counts if it is no pool of a river: compact, no step of the river beside it.

  1. gcc -O2 -w -o .godot/geo/level_water tools/cover/level_water.c -lm
     gcc -O2 -w -o .godot/geo/shore_distance tools/cover/shore_distance.c -lm
     gcc -O2 -w -o .godot/geo/heights_under tools/cover/heights_under.c -lm
  2. one line "<km east> <km north>" per raw tile into level_water, output to .godot/geo/water/*.bin
  3. python3 tools/cover/make_waters.py (from the project folder; needs Pillow)
     The first run sorts the regions and keeps them in .godot/geo/water/lakes.pickle; it needs about 6 GB of memory.
     Later runs start from that file and take about two minutes. Delete it after a change of step 1 or 2.

Reservoirs with "full" in data/land/lake_years.json stood nearly empty when they were measured and are filled to that level.

Writes data/land/water/water_<column>_<row>.png, the tiles of CoverMap: 128 = shore, one step more = STEP metres further
out on the water, 0 = no water near. And data/land/water/lakes.json: name, level, size, and for lakes with a beginning
(data/land/lake_years.json) their part of the picture, so that they can be left out in earlier years."""
import array
import base64
import glob
import json
import math
import os
import pickle
import struct
import subprocess
import zipfile
from collections import Counter, defaultdict

from PIL import Image, ImageDraw

import make_cover as cover

FOUND = ".godot/geo/water/*.bin"
DISTANCE = ".godot/geo/shore_distance"
UNDER = ".godot/geo/heights_under"
OUT = "data/land/water/"
SORTED = ".godot/geo/water/lakes.pickle"   # what lakes() found; delete it to sort again
YEARS = "data/land/lake_years.json"
OLD_LAKES = "data/land/lakes.json"
WEST, TOP = 2474000, 1306000              # metres, LV95; points of 2 m are counted from here
STEP = 0.5                                # metres per value of the picture
JOIN = 0.03                               # metres of height between two pieces of one lake
SMALLEST = 250                            # points of 4 m2: a pond of 1000 m2, about 35 m across; the picture has a value every 25 m
MAPPED = 2500                             # points: from one hectare up the map knows every lake
STEP_OF_RIVER = 3.0                       # metres: a level region lower or higher by less right beside is the next pool
COMPACT = 0.22                            # 1 = a circle
ON_RIVER = 0.30                           # share of its cells on the line of a river
CLEAR_OF_RIVER = 0.04                     # the same for large water that the map does not know
WHOLE = 0.95                              # less of a lake of the map found level: the rest comes from its outline
ROUGH = 0.40                              # metres: there a point so close to the level is water
MIDDLE = (608800, 256200, 4096, 25)       # west, north (LV03), values, metres: middle.png
WIDE = (480037.5, 301962.5, 3540, 2280, 100)   # the same and height: wide.png
SEAM = 800                                # metres inside the middle picture where its own marks begin to count


def regions():
    """Level regions of all tiles, joined across the borders: [points, sum of levels, runs (row, first, last)]."""
    parts, west, north = [], {}, {}
    for path in sorted(glob.glob(FOUND)):
        data, at = open(path, "rb").read(), 0
        while at < len(data):
            east, south, count, n, low, high = struct.unpack_from("<4i2f", data, at)
            runs = list(struct.iter_unpack("<3h", data[at + 24:at + 24 + 6 * n]))
            at += 24 + 6 * n
            x, y = (east * 1000 - WEST) // 2, (TOP - south * 1000 - 1000) // 2
            i = len(parts)
            parts.append([count, (low + high) / 2, [(y + r, x + a, x + b) for r, a, b in runs]])
            for r, a, b in runs:
                if a == 0:
                    west[(x, y + r)] = i
                if r == 0:
                    for k in range(a, b + 1):
                        north[(x + k, y)] = i
    parent = list(range(len(parts)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for i, (count, level, runs) in enumerate(parts):
        for r, a, b in runs:
            others = [west.get((b + 1, r))] if (b + 1) % 500 == 0 else []
            if (r + 1) % 500 == 0:
                others += [north.get((k, r + 1)) for k in range(a, b + 1)]
            for j in others:
                if j is not None and abs(parts[j][1] - level) < JOIN:
                    parent[find(j)] = find(i)
    joined = {}
    for i, (count, level, runs) in enumerate(parts):
        one = joined.setdefault(find(i), [0, 0.0, []])
        one[0] += count
        one[1] += level * count
        one[2] += runs
    return [[count, total / count, sorted(runs)] for count, total, runs in joined.values() if count >= 60]


def named(layer, wanted):
    """Shapes of a layer of the map with a column of its table."""
    with zipfile.ZipFile(cover.SOURCE) as zipped:
        name = next(n for n in zipped.namelist() if n.endswith(layer + ".shp"))
        table, shapes = zipped.read(name[:-3] + "dbf"), list(cover.shapes(zipped.read(name)))
    count, head, line = struct.unpack("<IHH", table[4:12])
    fields, at, place = {}, 32, 1
    while table[at] != 13:
        fields[table[at:at + 11].split(b"\0")[0].decode()] = (place, table[at + 16])
        place += table[at + 16]
        at += 32
    rows = []
    for i in range(count):
        rows.append([table[head + i * line + fields[k][0]:head + i * line + sum(fields[k])].decode("utf-8").strip() for k in wanted] + [shapes[i]])
    return rows


def compactness(points, runs):
    rows = defaultdict(list)
    for r, a, b in runs:
        rows[r].append((a, b))
    around = 0
    for r, spans in rows.items():
        for a, b in spans:
            around += 2
            for other in (r - 1, r + 1):
                covered = sum(max(0, min(b, d) - max(a, c) + 1) for c, d in rows.get(other, ()))
                around += b - a + 1 - covered
    # Steps on a net make every outline longer by up to 4 / pi.
    return 4 * math.pi * points / (around * math.pi / 4) ** 2


def lakes():
    found = regions()
    print(len(found), "level regions")
    polygons = [row for row in named(cover.LAYER, ["OBJVAL", "NAMN1"]) if row[0] in ("See", "Stausee") and row[2]]
    of_map = Image.new("I", (cover.WIDE, cover.HIGH))
    for i, (_, _, rings) in enumerate(polygons):
        cover.draw(of_map, rings, i + 1)
    water = Image.new("1", (cover.WIDE, cover.HIGH))
    pen = ImageDraw.Draw(water)
    for kind, line in lines("swissTLMRegio_FlowingWater"):
        if kind == "Fluss":
            pen.line(line, fill=1)
    of_map, water = of_map.load(), water.load()
    # Which region lies at which point of a coarse net, to find the pools beside it.
    near = defaultdict(set)
    for i, (_, _, runs) in enumerate(found):
        for r, a, b in runs:
            for k in range(a >> 3, (b >> 3) + 1):
                near[(r >> 3, k)].add(i)
    by_polygon, small, left = defaultdict(list), [], Counter()
    for i, (points, level, runs) in enumerate(found):
        cells = Counter()
        wet = 0
        for r, a, b in runs:
            for k in {a, (a + b) // 2, b}:
                x, y = min(int(k * 2 / 25), cover.WIDE - 1), min(int(r * 2 / 25), cover.HIGH - 1)
                cells[of_map[x, y]] += 1
                wet += water[x, y]
        total = sum(cells.values())
        cells.pop(0, None)
        if cells and cells.most_common(1)[0][1] > 0.25 * total:
            by_polygon[cells.most_common(1)[0][0] - 1].append(i)
            continue
        beside = set()
        for r, a, b in runs:
            for k in range((a >> 3) - 1, (b >> 3) + 2):
                for row in (-1, 0, 1):
                    beside |= near.get(((r >> 3) + row, k), set())
        beside.discard(i)
        if points < SMALLEST:
            left["too small"] += 1
        elif any(abs(found[j][1] - level) < STEP_OF_RIVER for j in beside):
            left["pool of a river"] += 1
        elif wet > ON_RIVER * total and points > MAPPED:
            left["on the line of a river"] += 1
        elif compactness(points, runs) < COMPACT:
            left["long and thin"] += 1
        elif points > MAPPED * 2 and wet > CLEAR_OF_RIVER * total:
            left["large, but not on the map"] += 1
            print("  not on the map: %.1f ha at %d %d, %.1f m, river %.2f" % (points * 4e-4, *middle(runs), level, wet / total))
        else:
            small.append(i)
    print("left out:", dict(left))
    result = []
    filled = missing = 0
    for p, (kind, name, rings) in enumerate(polygons):
        pieces = by_polygon.get(p, [])
        most = max((found[i][0] for i in pieces), default=0)
        level = next((found[i][1] for i in pieces if found[i][0] == most), None)
        # Bridges and piers cut a lake into pieces of the same height.
        runs = sorted(run for i in pieces if abs(found[i][1] - level) < 0.5 for run in found[i][2])
        points = size(runs)
        outline = drawn(rings)
        if points < WHOLE * size(outline):
            level, more = near_level(outline, level if level is not None else old_level(rings))
            more = together(runs, more)
            if size(more) > points:
                points, runs = size(more), more
                filled += 1
        if points >= SMALLEST and points > 0.25 * size(outline):
            result.append({"name": "" if name in ("N_A", "N_P") else name, "dam": kind == "Stausee", "level": round(level, 2), "points": points, "runs": runs})
        elif level is not None:
            missing += 1
            print("  no level water: %s %s, %.1f ha at %d %d, %.1f m, %.0f %% of it" % (kind, name, size(outline) * 4e-4, *middle(outline), level, 100 * points / size(outline)))
    print("on the map: %d in the country, %d of them with the outline of the map, %d without level water; from the heights alone: %d" % (len(result), filled, missing, len(small)))
    for i in small:
        points, level, runs = found[i]
        result.append({"name": "", "dam": False, "level": round(level, 2), "points": points, "runs": runs})
    result.sort(key=lambda lake: -lake["points"])
    return result


def size(runs):
    return sum(b - a + 1 for _, a, b in runs)


def drawn(rings):
    """The points of 2 m inside a shape of the map, as runs; its rings are in pixels of 25 m."""
    fine = [[((x + 0.5) * 12.5 - 0.5, (y + 0.5) * 12.5 - 0.5) for x, y in ring] for ring in rings]
    left, top = int(min(x for ring in fine for x, _ in ring)) - 1, int(min(y for ring in fine for _, y in ring)) - 1
    wide, high = int(max(x for ring in fine for x, _ in ring)) + 2 - left, int(max(y for ring in fine for _, y in ring)) + 2 - top
    mask = Image.new("L", (wide, high))
    pen = ImageDraw.Draw(mask)
    for holes in (False, True):
        for ring, one in zip(rings, fine):
            if len(ring) > 2 and cover.is_hole(ring) == holes:
                pen.polygon([(x - left, y - top) for x, y in one], fill=0 if holes else 1)
    return spans(mask.tobytes(), wide, high, left, top)


def spans(data, wide, high, left, top):
    runs = []
    for y in range(high):
        line, at = data[y * wide:(y + 1) * wide], 0
        while (first := line.find(1, at)) >= 0:
            at = line.find(0, first)
            at = wide if at < 0 else at
            runs.append((top + y, left + first, left + at - 1))
    return runs


def together(one, other):
    rows = []
    for r, a, b in sorted(one + other):
        if rows and rows[-1][0] == r and a <= rows[-1][2] + 1:
            rows[-1][2] = max(rows[-1][2], b)
        else:
            rows.append([r, a, b])
    return [tuple(row) for row in rows]


def old_level(rings):
    """Lakes that lie wholly abroad have no measured heights, but the older table knows the large ones."""
    xs, ys = [x for ring in rings for x, _ in ring], [y for ring in rings for _, y in ring]
    middle_of_map = (WEST - 2000000 + (min(xs) + max(xs)) * 12.5, TOP - 1000000 - (min(ys) + max(ys)) * 12.5)
    for lake in json.load(open(OLD_LAKES)):
        if lake["box"][0] < middle_of_map[0] < lake["box"][2] and lake["box"][1] < middle_of_map[1] < lake["box"][3] and lake["km2"] > 5:
            return lake["level"]
    return None


def near_level(outline, level, below=ROUGH):
    """Those points of an outline that lie at the level of the lake, and those abroad that nobody measured; the level
    that most of them have if none is known."""
    tiles = defaultdict(list)
    for r, a, b in outline:
        while a <= b:
            end = min(b, a // 500 * 500 + 499)
            tiles[(a // 500, r // 500)].append((r % 500, a % 500, end % 500))
            a = end + 1
    order = sorted(tiles)
    asked = b"".join(struct.pack("<3i", (WEST // 1000) + x, TOP // 1000 - 1 - y, len(tiles[(x, y)])) + b"".join(struct.pack("<3i", *run) for run in tiles[(x, y)]) for x, y in order)
    heights = array.array("f", subprocess.run([UNDER], input=asked, stdout=subprocess.PIPE, check=True).stdout)
    if level is None:
        known = Counter(round(h * 5) for h in heights if h > 0)
        if sum(known.values()) < 0.5 * len(heights) or not known:
            return None, []
        level = known.most_common(1)[0][0] / 5
    at, runs = 0, []
    for x, y in order:
        for r, a, b in tiles[(x, y)]:
            first = None
            for k in range(a, b + 2):
                wet = k <= b and (heights[at + k - a] <= 0 or -below < heights[at + k - a] - level < ROUGH)
                if wet and first is None:
                    first = k
                elif not wet and first is not None:
                    runs.append((y * 500 + r, x * 500 + first, x * 500 + k - 1))
                    first = None
            at += b - a + 1
    return level, sorted(runs)


def lines(layer):
    """Kind and pixels of every line of a layer."""
    with zipfile.ZipFile(cover.SOURCE) as zipped:
        name = next(n for n in zipped.namelist() if n.endswith(layer + ".shp"))
        kinds, data = cover.kinds(zipped.read(name[:-3] + "dbf")), zipped.read(name)
    at, i = 100, 0
    while at + 8 <= len(data):
        size = struct.unpack(">i", data[at + 4:at + 8])[0] * 2
        body = data[at + 8:at + 8 + size]
        at += 8 + size
        kind = kinds[i]
        i += 1
        if len(body) < 44 or struct.unpack("<i", body[:4])[0] not in (3, 13, 23):
            continue
        parts, points = struct.unpack("<2i", body[36:44])
        if parts < 1 or points < 2 or 44 + 4 * parts + 16 * points > len(body):
            raise ValueError("broken line")
        firsts = list(struct.unpack("<%di" % parts, body[44:44 + 4 * parts])) + [points]
        flat = struct.unpack("<%dd" % (2 * points), body[44 + 4 * parts:44 + 4 * parts + 16 * points])
        for a, b in zip(firsts, firsts[1:]):
            yield kind, [((flat[2 * k] - WEST) / 25, (TOP - flat[2 * k + 1]) / 25) for k in range(a, b)]


def middle(runs):
    """The middle of the longest run near the middle row, in LV03: always on the water."""
    rows = [r for r, _, _ in runs]
    half = (rows[0] + rows[-1]) // 2
    r, a, b = max(runs, key=lambda run: run[2] - run[1] - 4 * abs(run[0] - half))
    return round(WEST - 2000000 + a + b + 1), round(TOP - 1000000 - r * 2 - 1)


def shores(all_lakes, net, west, north):
    """For every lake the points of a net near or on it: {row: {column: metres}}, above 0 on the water."""
    asked = [struct.pack("<i", len(all_lakes))]
    for lake in all_lakes:
        asked.append(struct.pack("<i", len(lake["runs"])) + lake["runs"].flat.tobytes())
    answer = subprocess.run([DISTANCE, str(net), str(west), str(north)], input=b"".join(asked), stdout=subprocess.PIPE, check=True).stdout
    at = 0
    for _ in all_lakes:
        count = struct.unpack_from("<i", answer, at)[0]
        rows = defaultdict(dict)
        for column, row, metres in struct.iter_unpack("<iif", answer[at + 4:at + 4 + 12 * count]):
            rows[row][column] = metres
        at += 4 + 12 * count
        yield rows


def packed(rows, value, across, down):
    """Pieces of rows as text: uint16 row, column, length, then a byte for each point."""
    out = []
    for row in sorted(rows):
        if not 0 <= row < down:
            continue
        line, first = bytearray(), None
        for column in sorted(rows[row]) + [1 << 30]:
            if line and column != first + len(line):
                out.append(struct.pack("<3H", row, first, len(line)) + line)
                line = bytearray()
            byte = value(rows[row][column]) if 0 <= column < across else 0
            if byte:
                if not line:
                    first = column
                line.append(byte)
            elif line:
                out.append(struct.pack("<3H", row, first, len(line)) + line)
                line = bytearray()
    return base64.b64encode(b"".join(out)).decode()


def marked(lake, picture, west, north, step):
    """Does an older picture of the land show this lake already?"""
    hits = total = 0
    for r, a, b in lake["runs"][::max(len(lake["runs"]) // 200, 1)]:
        x, y = round((WEST - 2000000 + a + b + 1 - west) / step), round((north - (TOP - 1000000 - r * 2 - 1)) / step)
        if 0 <= x < picture.width and 0 <= y < picture.height:
            total += 1
            hits += picture.getpixel((x, y))[2] == 255
    return total > 0 and hits > 0.4 * total


def fill(all_lakes, years):
    """Reservoirs that stood nearly empty when they were measured: all of the outline that lies below their full level."""
    empty = {name: said["full"] for name, said in years.items() if "full" in said}
    for kind, name, rings in named(cover.LAYER, ["OBJVAL", "NAMN1"]):
        if kind == "Stausee" and name in empty and rings:
            outline = drawn(rings)
            _, runs = near_level(outline, empty[name], 1e6)
            all_lakes[:] = [lake for lake in all_lakes if lake["name"] != name]
            all_lakes.append({"name": name, "dam": True, "level": empty[name], "points": size(runs), "runs": array.array("i", [n for run in runs for n in run]), "filled": True})
            print("filled: %s, %.1f of %.1f ha" % (name, size(runs) * 4e-4, size(outline) * 4e-4))


class Runs:
    """A list of runs that takes a tenth of the memory."""
    def __init__(self, flat):
        self.flat = flat

    def __len__(self):
        return len(self.flat) // 3

    def __getitem__(self, i):
        if isinstance(i, slice):
            return [self[k] for k in range(*i.indices(len(self)))]
        i = i % len(self)
        return tuple(self.flat[3 * i:3 * i + 3])

    def __iter__(self):
        return zip(self.flat[0::3], self.flat[1::3], self.flat[2::3])


def main():
    if not os.path.exists(SORTED):
        found = lakes()
        for lake in found:
            lake["runs"] = array.array("i", [n for run in lake["runs"] for n in run])
        with open(SORTED + ".new", "wb") as file:
            pickle.dump(found, file)
        os.rename(SORTED + ".new", SORTED)
        print("sorted; run once more for the pictures")
        return
    all_lakes = pickle.load(open(SORTED, "rb"))
    fill(all_lakes, json.load(open(YEARS)))
    for lake in all_lakes:
        lake["runs"] = Runs(lake["runs"])
    years = json.load(open(YEARS))
    old_middle, old_wide = Image.open("data/land/middle.png").convert("RGB"), Image.open("data/land/wide.png").convert("RGB")
    picture = bytearray(cover.WIDE * cover.HIGH)
    table, too_thin, dated = [], 0, 0
    nets = [shores(all_lakes, 25, 12.5, 12.5), shores(all_lakes, MIDDLE[3], MIDDLE[0] - WEST + 2000000, TOP - 1000000 - MIDDLE[1]),
            shores(all_lakes, WIDE[4], WIDE[0] - WEST + 2000000, TOP - 1000000 - WIDE[1])]
    unused = set(years) - {"*"}
    for lake, fine, near, wide in zip(all_lakes, *nets):
        if max(max(row.values()) for row in fine.values()) <= 0:
            too_thin += 1
            continue
        runs = lake["runs"]
        said = years.get(lake["name"]) or (years["*"] if lake["dam"] else {})
        unused.discard(lake["name"])
        is_old = marked(lake, old_middle, MIDDLE[0], MIDDLE[1], MIDDLE[3])
        if is_old:
            # Inside its own part the older picture draws this lake.
            for row in fine:
                south = row * 25 + 12.5 - (TOP - 1000000 - MIDDLE[1])
                fine[row] = {c: m for c, m in fine[row].items() if min(c * 25 + 12.5 - (MIDDLE[0] - WEST + 2000000), south,
                             MIDDLE[2] * 25 - (c * 25 + 12.5 - (MIDDLE[0] - WEST + 2000000)), MIDDLE[2] * 25 - south) < SEAM}
        box = [WEST - 2000000 + min(a for _, a, _ in runs) * 2, TOP - 1000000 - (runs[-1][0] + 1) * 2, WEST - 2000000 + (max(b for _, _, b in runs) + 1) * 2, TOP - 1000000 - runs[0][0] * 2]
        one = {"name": lake["name"], "level": lake["level"], "ha": round(lake["points"] * 4e-4, 2), "middle": middle(runs), "box": box}
        if lake.get("filled"):
            one["filled"] = True
        shore = lambda metres: min(max(round(128 + metres / STEP), 0), 255)
        if "from" in said:
            dated += 1
            one["from"] = said["from"]
            one["shore"] = packed(fine, shore, cover.WIDE, cover.HIGH)
        else:
            for row, cells in fine.items():
                if 0 <= row < cover.HIGH:
                    for column, metres in cells.items():
                        if 0 <= column < cover.WIDE:
                            i = row * cover.WIDE + column
                            picture[i] = max(picture[i], shore(metres))
        if not is_old:
            one["near"] = packed(near, lambda metres: min(max(round(255 * (0.43 + metres / 50)), 0), 255), MIDDLE[2], MIDDLE[2])
        if lake["points"] > 3 * MAPPED and not marked(lake, old_wide, WIDE[0], WIDE[1], WIDE[4]):
            one["wide"] = packed(wide, lambda metres: 255 if metres > 0 else max(round(255 * (0.43 + metres / 200)), 0), WIDE[2], WIDE[3])
        table.append({key: value for key, value in one.items() if value != ""})
    print("too thin for the picture:", too_thin, " with a beginning:", dated, " names of the years not found:", sorted(unused))
    os.makedirs(OUT, exist_ok=True)
    with open(OUT + "lakes.json", "w") as file:
        file.write("[\n" + ",\n".join(json.dumps(one, ensure_ascii=False, separators=(",", ":")) for one in table) + "\n]\n")
    whole = Image.frombytes("L", (cover.WIDE, cover.HIGH), bytes(picture))
    tiles = 0
    for row in range(cover.HIGH // cover.TILE):
        for column in range(cover.WIDE // cover.TILE):
            tile = whole.crop((column * cover.TILE, row * cover.TILE, (column + 1) * cover.TILE, (row + 1) * cover.TILE))
            path = OUT + "water_%d_%d.png" % (column, row)
            if tile.getbbox() is None:
                continue
            tiles += 1
            tile.save(path, optimize=True)
            if not os.path.exists(path + ".import"):
                with open(path + ".import", "w") as file:
                    file.write(cover.IMPORT)
    print(len(table), "lakes,", tiles, "pictures")


if __name__ == "__main__":
    main()
