"""Puts the houses of Lucerne in 1478 along its streets: data/lucerne_1478_houses.json.

Start: python3 tools/lay_out_lucerne_1478.py   (after make_lucerne_1478.py)

Nobody knows the plots of 1478 one by one. Known is the number (about 400 to 500
houses for some 3500 people) and the way: narrow fronts, wall to wall, gardens and
yards behind. So the houses follow a rule here, along streets that are real.
"""
import json
import math
import os
import random

DATA = os.path.join(os.path.dirname(__file__), "..", "data")
SEED = 1478
FRONT_GAP = 0.55          # from the paving to the wall, metres
WATER_GAP = 1.6           # houses keep this far from the edge of the quay
DEPTHS = [15.0, 13.0, 11.5, 10.0, 8.6, 7.4]

# Kind of street: share of the front that is built, chance of a gap after a house, floors.
STYLES = {
    "core": dict(built=1.0, gap=0.04, floors=(3, 4), widths=(5.2, 8.6)),
    "lane": dict(built=1.0, gap=0.10, floors=(2, 4), widths=(5.0, 7.6)),
    "back": dict(built=0.85, gap=0.35, floors=(2, 3), widths=(5.4, 8.6)),
    "suburb": dict(built=0.75, gap=0.55, floors=(2, 3), widths=(6.4, 9.6)),
    "road": dict(built=0.16, gap=1.0, floors=(1, 2), widths=(8.0, 11.5)),
}
# The first in the list takes the best plots. Streets that are not named get no houses.
ORDER = [
    ("Weinmarktgasse", "core"), ("Kramgasse", "core"), ("Kapellgasse", "core"), ("Weggisgasse", "core"), ("Roessligasse", "core"), ("Reussgasse", "core"),
    ("Furrengasse", "core"), ("Krongasse", "core"), ("Burgergasse", "core"), ("Pfistergasse", "core"), ("Hirschengasse", "lane"), ("Eisengasse", "lane"), ("Sternengasse", "lane"),
    ("Theilinggasse", "lane"), ("Graggengasse", "lane"), ("Metzgerrainli", "lane"), ("Rathaussteig", "lane"), ("Vordere Muehlengasse", "lane"), ("Muehlegasse", "lane"), ("Hintere Ledergasse", "back"),
    ("Reusssteg", "lane"), ("Barfuessergasse", "lane"), ("Rosengasse", "back"), ("Muenzgasse", "lane"), ("Bruchgasse", "back"), ("Lower brook bridge", "lane"),
    ("To the Kriens gate", "back"), ("Behind the lake wall", "back"), ("Hertensteinstrasse", "suburb"), ("Hof suburb", "suburb"), ("To Basel", "suburb"), ("To Kriens", "suburb"),
    ("Bruch road", "road"), ("Musegg lane", "road"), ("To Zurich", "road"), ("To Kuessnacht", "road"), ("To the Schirmer gate", "road"),
]
# Suburbs thin out: from this distance to the gate on (metres along the street) few houses.
THINS_AFTER = {"To Kriens": 130.0, "To Basel": 190.0, "Hof suburb": 400.0, "Hertensteinstrasse": 330.0}
# Kept free: middle, half width across, half depth, turn in degrees.
KEPT = {
    "hofkirche": (27.0, 58.0, 0.0), "franciscans": (22.0, 40.0, 0.0), "peterskapelle": (6.5, 11.0, 0.0), "rathaus": (11.0, 14.0, 20.0), "hospital": (16.0, 11.0, 0.0), "freienhof": (12.0, 9.0, 0.0),
}
FRONT, BACK, LEFT, RIGHT = 0, 1, 2, 3
COVERED, OPEN, SHOWN = 0, 1, 2


# The nine wooden houses between the mill lanes (Kueng, Abb. 9): middle, length, depth, direction.
MILL_ROW = ((-298.0, 1.5), 47.0, 15.0, math.radians(9.8), 9)
# Along the Reuss the houses stand almost in the water (woodcut of 1507). Only a strand is left.
STRAND = 2.3
FRONTS = [("right_bank", (-255.0, 80.0))]
CLOSED = [(-122.0, -98.0), (-80.0, -44.0)]       # x of the landing places between the houses


def sub(a, b):
    return a[0] - b[0], a[1] - b[1]


def far(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def smooth(points, step=1.0):
    """The corners of the readings become bends, as in graded_way.gd; one point every metre."""
    for _ in range(3):
        out = [points[0]]
        for i, (a, b) in enumerate(zip(points, points[1:])):
            if i > 0:
                out.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            if i < len(points) - 2:
                out.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        points = out + [points[-1]]
    line = [tuple(points[0])]
    for a, b in zip(points, points[1:]):
        count = max(int(far(a, b) / step), 1)
        line += [(a[0] + (b[0] - a[0]) * k / count, a[1] + (b[1] - a[1]) * k / count) for k in range(1, count + 1)]
    return line


def to_segment(p, a, b):
    ab, ap = sub(b, a), sub(p, a)
    t = max(0.0, min(1.0, (ab[0] * ap[0] + ab[1] * ap[1]) / max(ab[0] ** 2 + ab[1] ** 2, 1e-9)))
    return math.hypot(ap[0] - ab[0] * t, ap[1] - ab[1] * t)


def corners(at, size, facing):
    c, s = math.cos(facing), math.sin(facing)
    across, out = (c * size[0] / 2, -s * size[0] / 2), (s * size[1] / 2, c * size[1] / 2)
    return [(at[0] - across[0] - out[0], at[1] - across[1] - out[1]), (at[0] + across[0] - out[0], at[1] + across[1] - out[1]),
            (at[0] + across[0] + out[0], at[1] + across[1] + out[1]), (at[0] - across[0] + out[0], at[1] - across[1] + out[1])]


def overlap(a, b, slack):
    """Do two rectangles share ground? They may touch, up to `slack` metres."""
    for shape in (a, b):
        for i in range(2):
            edge = sub(shape[i + 1], shape[i])
            long = math.hypot(*edge)
            axis = (-edge[1] / long, edge[0] / long)
            pa = [p[0] * axis[0] + p[1] * axis[1] for p in a]
            pb = [p[0] * axis[0] + p[1] * axis[1] for p in b]
            if min(max(pa), max(pb)) - max(min(pa), min(pb)) < slack:
                return False
    return True


def inside(p, ring):
    hit = False
    for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
        if (az > p[1]) != (bz > p[1]) and p[0] < (bx - ax) * (p[1] - az) / (bz - az) + ax:
            hit = not hit
    return hit


class Town:
    def __init__(self):
        self.plan = json.load(open(os.path.join(DATA, "lucerne_1478.json"), encoding="utf-8"))
        self.random = random.Random(SEED)
        self.houses = []
        self.streets = {name: (half, smooth([tuple(p) for p in line])) for name, half, line in self.plan["streets"] + self.plan["roads"]}
        self.streets.update({"through " + g[0]: (1.7, smooth([tuple(p) for p in g[4]])) for g in self.plan["gates"]})
        self.water = self.plan["right_bank"] + [[-900.0, -200.0], [-900.0, -100.0]] + self.plan["left_bank"] + [[900.0, 320.0], [900.0, -400.0]]
        self.lines = [(0.9 + WATER_GAP, self.plan["right_bank"]), (0.9 + WATER_GAP, self.plan["left_bank"]), (3.6, self.plan["small_town_wall"]),
                      (3.0, self.plan["lake_walls"][0]), (3.0, self.plan["lake_walls"][1]), (3.6, [m[1:3] for m in self.plan["musegg"]] + [self.plan["gates"][4][1:3]]), (self.plan["brook"][0] + 1.0, self.plan["brook"][1]), (self.plan["old_ditch"][0] + 0.5, self.plan["old_ditch"][1])]
        self.lines += [(half + 1.5, line) for half, line in self.plan["ditches"]]
        self.kept = [corners(self.plan["sites"][name], (w * 2, d * 2), math.radians(turn)) for name, (w, d, turn) in KEPT.items()]
        self.kept += [corners(g[1:3], (12.0, 12.0), 0.0) for g in self.plan["gates"]] + [corners(t[1:3], (10.0, 10.0), 0.0) for t in self.plan["small_town_towers"] + self.plan["musegg"] + self.plan["lake_towers"]]

    def free(self, ground, slack=0.12, at_water=False):
        middle = (sum(p[0] for p in ground) / 4, sum(p[1] for p in ground) / 4)
        around = max(far(middle, p) for p in ground)
        if max(abs(p[0]) for p in ground) > 590 or max(abs(p[1]) for p in ground) > 590 or any(inside(p, self.water) for p in ground):
            return False
        edges = list(zip(ground, ground[1:] + ground[:1]))
        spots = ground + [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in edges] + [middle]
        for away, line in self.lines:
            if at_water and line is self.plan["right_bank"]:
                away = STRAND - 0.5
            for a, b in zip(line, line[1:]):
                if to_segment(middle, a, b) < around + away and (min(to_segment(p, a, b) for p in spots) < away or self.crosses(a, b, edges)):
                    return False
        for name, x, z, radius in self.plan["squares"]:
            if far(middle, (x, z)) < around + radius and min(to_segment((x, z), a, b) for a, b in edges) < radius - 0.4:
                return False
        for half, line in self.streets.values():
            for p in line:
                if far(middle, p) < around + half and (inside(p, ground) or min(to_segment(p, a, b) for a, b in edges) < half + 0.25):
                    return False
        if any(overlap(ground, other, 0.0) for other in self.kept):
            return False
        return not any(far(middle, h["at"]) < 22.0 and overlap(ground, h["ground"], slack) for h in self.houses)

    @staticmethod
    def crosses(a, b, edges):
        def side(p, q, r):
            return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
        return any(side(a, b, c) * side(a, b, d) < 0 and side(c, d, a) * side(c, d, b) < 0 for c, d in edges)

    def put(self, middle, size, facing, floors, street):
        self.houses.append(dict(at=middle, size=size, facing=facing, floors=floors, seed=self.random.randrange(1 << 31), ground=corners(middle, size, facing), street=street, farm=False))

    def mill_row(self):
        """Wall to wall, eaves to the front lane, narrow gaps with drains between some."""
        (x, z), long, deep, turn, count = MILL_ROW
        along, at = (math.cos(turn), -math.sin(turn)), -long / 2
        for i in range(count):
            wide = long / count + (0.5 if i % 2 else -0.5)
            gap = 0.5 if i in (3, 5) else 0.04
            middle = (x + along[0] * (at + wide / 2), z + along[1] * (at + wide / 2))
            self.put(middle, (wide - gap, deep), turn, self.random.randint(2, 3), "mill row")
            at += wide

    def waterfront(self):
        for name, (west, east) in FRONTS:
            line = [p for p in smooth(self.plan[name]) if west < p[0] < east]
            at = 0.0
            while at < len(line) - 5:
                wide = self.random.uniform(4.8, 7.4)
                a, b = line[int(at)], line[min(int(at + wide), len(line) - 1)]
                if any(west_end < (a[0] + b[0]) / 2 < east_end for west_end, east_end in CLOSED):
                    at += 1.0
                    continue
                span = max(far(a, b), 0.1)
                out = (-(b[1] - a[1]) / span, (b[0] - a[0]) / span)
                probe = ((a[0] + b[0]) / 2 + out[0] * 4, (a[1] + b[1]) / 2 + out[1] * 4)
                if inside(probe, self.water):
                    out = (-out[0], -out[1])
                bulge = max((p[0] - a[0]) * out[0] + (p[1] - a[1]) * out[1] for p in line[int(at):int(at + wide) + 1])
                placed = False
                for deep in DEPTHS[2:]:
                    away = STRAND + max(bulge, 0.0) + self.random.choice([0.0, 0.1, 0.35]) + deep / 2
                    middle = ((a[0] + b[0]) / 2 + out[0] * away, (a[1] + b[1]) / 2 + out[1] * away)
                    facing = math.atan2(-out[0], -out[1])
                    if self.free(corners(middle, (wide, deep), facing), at_water=True):
                        self.put(middle, (wide, deep), facing, self.random.randint(3, 4), "waterfront")
                        placed = True
                        break
                at += wide + (0.04 if self.random.random() < 0.85 else 0.6) if placed else 1.0

    def line_street(self, name, kind):
        half, line = self.streets[name]
        style = STYLES[kind]
        for hand in (-1.0, 1.0):
            at = self.random.uniform(0.0, 3.0)
            while at < len(line) - 6:
                thin = kind == "suburb" and at > THINS_AFTER.get(name, 1e9)
                now = STYLES["road"] if thin else style
                wide = self.random.uniform(*now["widths"]) + (2.4 if self.random.random() < 0.07 else 0.0)
                if self.random.random() > now["built"]:
                    at += wide + 4.0
                    continue
                a, b = line[int(at)], line[min(int(at + wide), len(line) - 1)]
                long = far(a, b)
                if long < 3.0:
                    break
                along = ((b[0] - a[0]) / long, (b[1] - a[1]) / long)
                out = (-along[1] * hand, along[0] * hand)
                # The middle of the front keeps clear of the inside of a bend.
                bend = max(((p[0] - a[0]) * out[0] + (p[1] - a[1]) * out[1]) for p in line[int(at):int(at + wide) + 1])
                back = half + FRONT_GAP + max(bend, 0.0) + self.random.choice([0.0, 0.0, 0.12, 0.3, 0.5]) + (self.random.uniform(1.5, 5.0) if now["gap"] > 0.5 else 0.0)
                facing = math.atan2(-out[0], -out[1])
                first = self.random.choice([0, 1, 1, 2, 2, 3])
                placed = False
                for deep in DEPTHS[first:]:
                    if now["gap"] > 0.5:
                        deep = min(deep, 12.0)
                    middle = ((a[0] + b[0]) / 2 + out[0] * (back + deep / 2), (a[1] + b[1]) / 2 + out[1] * (back + deep / 2))
                    ground = corners(middle, (wide, deep), facing)
                    if self.free(ground):
                        floors = self.random.randint(*now["floors"])
                        if wide > 8.4 and floors > 3:
                            floors = 3
                        self.houses.append(dict(at=middle, size=(wide, deep), facing=facing, floors=floors, seed=self.random.randrange(1 << 31), ground=ground, street=name, farm=now is STYLES["road"]))
                        placed = True
                        break
                if placed:
                    at += wide + (self.random.uniform(1.4, 3.5) * (3.0 if now["gap"] == 1.0 else 1.0) if self.random.random() < now["gap"] else 0.04)
                else:
                    at += 1.0

    def ring_squares(self):
        """Closes the gaps that the streets left around the squares."""
        for _name, x, z, radius in self.plan["squares"]:
            angle = 0.0
            while angle < 2 * math.pi:
                wide = self.random.uniform(5.6, 8.4)
                out = (math.cos(angle), math.sin(angle))
                turn = 0.04
                for deep in DEPTHS[1:]:
                    away = radius + 0.3 + deep / 2
                    middle, facing = (x + out[0] * away, z + out[1] * away), math.atan2(-out[0], -out[1])
                    ground = corners(middle, (wide, deep), facing)
                    if self.free(ground):
                        self.houses.append(dict(at=middle, size=(wide, deep), facing=facing, floors=self.random.randint(3, 4) if radius > 8 else 3, seed=self.random.randrange(1 << 31), ground=ground, street="square", farm=False))
                        turn = wide / radius
                        break
                angle += turn

    def look_around(self):
        """What lies in front of each side: a neighbour, a street, or a yard."""
        squares = [s for s in self.plan["squares"]]
        for h in self.houses:
            on_square = lambda p, more=5.0: any(far(p, (s[1], s[2])) < s[3] + more for s in squares)
            if on_square(self.beside(h, BACK, 2.0)) and not on_square(self.beside(h, FRONT, 2.0)):
                h["facing"] = (h["facing"] + 2 * math.pi) % (2 * math.pi) - math.pi
            sides = []
            for side in range(4):
                near = self.beside(h, side, 0.9)
                if any(o is not h and far(near, o["at"]) < 14.0 and inside(near, o["ground"]) for o in self.houses):
                    sides.append(COVERED)
                elif side == FRONT or on_square(self.beside(h, side, 2.0)) or self.on_street(self.beside(h, side, 1.8)):
                    sides.append(SHOWN)
                else:
                    sides.append(OPEN)
            h["sides"] = sides
            h["arcade"] = on_square(self.beside(h, FRONT, 2.0), 3.0) and h["size"][0] > 6.2 and h["seed"] % 5 < 3

    @staticmethod
    def beside(h, side, away):
        out = (math.sin(h["facing"]), math.cos(h["facing"]))
        across = (out[1], -out[0])
        way, half = [(out, h["size"][1]), ((-out[0], -out[1]), h["size"][1]), ((-across[0], -across[1]), h["size"][0]), (across, h["size"][0])][side]
        return h["at"][0] + way[0] * (half / 2 + away), h["at"][1] + way[1] * (half / 2 + away)

    def on_street(self, p):
        return any(any(far(p, q) < half + 0.9 for q in line) for half, line in self.streets.values())

    def write(self):
        rows = [[round(h["at"][0], 2), round(h["at"][1], 2), round(h["size"][0], 2), round(h["size"][1], 2), round(h["facing"], 4), h["floors"], h["seed"], int(h["arcade"])] + h["sides"] for h in self.houses if not h["farm"]]
        farms = [[round(h["at"][0], 2), round(h["at"][1], 2), round(h["size"][0], 2), round(h["size"][1], 2), round(h["facing"], 4)] for h in self.houses if h["farm"]]
        with open(os.path.join(DATA, "lucerne_1478_houses.json"), "w", encoding="utf-8") as file:
            file.write('{"source": "tools/lay_out_lucerne_1478.py",\n"fields": "x, z, width, depth, facing, floors, seed, arcade, sides front back left right",\n"houses": [\n')
            file.write(",\n".join(json.dumps(row) for row in rows))
            file.write("\n],\n\"farms\": [\n" + ",\n".join(json.dumps(row) for row in farms) + "\n]}\n")


def main():
    town = Town()
    town.mill_row()
    town.waterfront()
    print("mill row and waterfront %d" % len(town.houses))
    for name, kind in ORDER:
        before = len(town.houses)
        town.line_street(name, kind)
        print("%-22s %d" % (name, len(town.houses) - before))
    before = len(town.houses)
    town.ring_squares()
    print("around the squares      %d" % (len(town.houses) - before))
    town.look_around()
    town.write()
    print(len(town.houses), "houses")


if __name__ == "__main__":
    main()
