#!/usr/bin/env python3
"""Finds a glacier in a square of measured heights and writes what the shader of
the far land needs to paint ice: data/land/squares/<name>_ice.webp.

  red    ice (above 170), and the bare band the ice has left (10 to 130)
  green  where across the glacier, 0 = right-hand shore, 255 = left-hand shore.
         Lines of equal green are the lines along which the ice flows.
  blue + 256 * (255 - alpha)   metres of ice down to the tongue

Nothing is drawn by hand: ice is what is smooth and joined to SEED. The heights
are older than today's ice, so the edge is taken in by TAKEN_IN.
Run from the project folder: python3 -I tools/make_ice.py . Needs Pillow; takes about a minute.
Run it again after make_land_squares.py, which writes the .json anew.
"""
import heapq
import json
import math

from PIL import Image

FOLDER = "data/land/squares/"
NAME = "aletsch"
SEED = (404, 596)                # column and row of a point on the ice
SMOOTH = 0.30                    # slope up to which it counts as ice
HEIGHTS = (1500.0, 3500.0)       # metres above the sea
TAKEN_IN = 2                     # cells, only below ...
TAKEN_IN_BELOW = 2700.0          # ... metres: higher up less has melted
BARE_HIGH, BARE_WIDE = 130.0, 11 # bare band: metres above the ice, cells wide
TURNS = 260                      # rounds of smoothing the flow lines
# Rock between two arms of the glacier: value across, and points (column, row) in it.
# Below its tip a dark middle moraine runs down the whole ice at that value.
ROCKS = [
    (0.00, [(100, 370), (200, 365), (300, 315), (370, 330), (415, 400), (425, 480), (405, 540), (380, 600), (335, 650), (330, 690)]),
    (0.36, [(250, 215), (295, 205), (230, 185), (205, 175)]),   # Kranzberg
    (0.64, [(290, 60), (330, 120), (360, 165), (290, 110), (270, 60)]),   # Trugberg
    (0.90, [(440, 60), (440, 130), (430, 175), (460, 170)]),    # Gruenegg
    (1.00, [(440, 260), (470, 230), (500, 330), (530, 430), (530, 510), (490, 590), (440, 660), (380, 700)]),
]
STEP, UNIT = 25.0, 0.25


def main():
    info = json.load(open(FOLDER + NAME + ".json"))
    source = Image.open(FOLDER + info["picture"]).convert("RGB")
    wide, deep = source.size
    raw = source.tobytes()
    high = [[(raw[(j * wide + i) * 3] + raw[(j * wide + i) * 3 + 1] * 256) * UNIT for i in range(wide)] for j in range(deep)]

    def slope(i, j, k):
        a, b, c, d = max(i - k, 0), min(i + k, wide - 1), max(j - k, 0), min(j + k, deep - 1)
        return math.hypot((high[j][b] - high[j][a]) / ((b - a) * STEP), (high[d][i] - high[c][i]) / ((d - c) * STEP))

    around = ((1, 0), (-1, 0), (0, 1), (0, -1))
    ice, todo = {SEED}, [SEED]
    while todo:
        i, j = todo.pop()
        for a, b in around:
            at = (i + a, j + b)
            if at in ice or not (0 <= at[0] < wide and 0 <= at[1] < deep) or not HEIGHTS[0] < high[at[1]][at[0]] < HEIGHTS[1]:
                continue
            if max(slope(*at, 1), slope(*at, 2)) < SMOOTH:
                ice.add(at)
                todo.append(at)
    for _ in range(2):   # close small holes
        ring = {(i + a, j + b) for i, j in ice for a, b in around} - ice
        ice |= {at for at in ring if sum((at[0] + a, at[1] + b) in ice for a, b in around) >= 3}
    for _ in range(TAKEN_IN):
        ice = {at for at in ice if high[at[1]][at[0]] > TAKEN_IN_BELOW or all((at[0] + a, at[1] + b) in ice or not (0 <= at[0] + a < wide and 0 <= at[1] + b < deep) for a, b in around)}
    print("ice: %.1f km2" % (len(ice) * STEP * STEP / 1e6))

    # Metres down to the tongue, by the shortest way over the ice.
    tongue = min(ice, key=lambda at: high[at[1]][at[0]])
    along, queue = {tongue: 0.0}, [(0.0, tongue)]
    steps = [(a, b, math.hypot(a, b) * STEP) for a in range(-2, 3) for b in range(-2, 3) if (a, b) != (0, 0) and (abs(a) < 2 and abs(b) < 2 or abs(a) + abs(b) == 3)]
    while queue:
        far, at = heapq.heappop(queue)
        if far > along[at]:
            continue
        for a, b, cost in steps:
            to = (at[0] + a, at[1] + b)
            if to in ice and far + cost < along.get(to, 1e9):
                along[to] = far + cost
                heapq.heappush(queue, (far + cost, to))
    ice = {at for at in ice if at in along}

    # Across: a stretched skin between the shores. Its lines of equal value follow them.
    def shore(at):
        return min((math.hypot(at[0] - x, at[1] - y), value) for value, points in ROCKS for x, y in points)[1]
    edge = {}
    for i, j in ice:
        for a, b in around:
            at = (i + a, j + b)
            if at not in ice and at not in edge and 0 <= at[0] < wide and 0 <= at[1] < deep and high[at[1]][at[0]] < 3150.0:
                edge[at] = shore(at)
    across = {at: shore(at) for at in ice}
    links = [(at, [(at[0] + a, at[1] + b) for a, b in around]) for at in sorted(ice)]
    for turn in range(TURNS):
        for at, sides in (links if turn % 2 == 0 else reversed(links)):
            sum_, many = 0.0, 0
            for side in sides:
                value = across.get(side, edge.get(side))
                if value is not None:
                    sum_ += value
                    many += 1
            if many:
                across[at] += (sum_ / many - across[at]) * 1.85
    # The bare band above the ice: young moraine without grass.
    picture = Image.new("RGBA", (wide, deep), (0, 0, 0, 255))
    pixels = picture.load()
    ring, seen = {at: high[at[1]][at[0]] for at in ice}, set(ice)
    for far in range(1, BARE_WIDE + 1):
        outer = {}
        for (i, j), level in ring.items():
            for a, b in around:
                at = (i + a, j + b)
                if at in seen or not (0 <= at[0] < wide and 0 <= at[1] < deep):
                    continue
                above = high[at[1]][at[0]] - level
                if above < BARE_HIGH:
                    outer[at] = max(level, outer.get(at, 0.0))
                    share = min((BARE_HIGH - above) / 35.0, 1.0)
                    if HEIGHTS[0] < level < 2900.0:
                        pixels[at] = (int(20 + 110 * share), 0, 0, 255)
        seen |= set(outer)
        ring = outer
    for at in ice:
        far = int(along[at])
        pixels[at] = (255, int(max(0.0, min(1.0, across[at])) * 255), far % 256, 255 - far // 256)
    # Values go on beyond the edge, or they would bend to zero there.
    for _ in range(3):
        for i, j in sorted({(i + a, j + b) for i, j in along for a, b in around if 0 <= i + a < wide and 0 <= j + b < deep} - set(along)):
            near = next((i + a, j + b) for a, b in around if (i + a, j + b) in along)
            along[i, j] = along[near]
            pixels[i, j] = (pixels[i, j][0],) + pixels[near][1:]
    picture.save(FOLDER + NAME + "_ice.webp", lossless=True, exact=True, quality=100, method=6)
    info["ice"] = NAME + "_ice.webp"
    json.dump(info, open(FOLDER + NAME + ".json", "w"))
    print("longest way over the ice: %.1f km" % (max(along.values()) / 1000))


main()
