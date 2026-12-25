"""Grows short hair on a head, lock by lock: every lock starts at a root in the
skin, follows the way it is combed and lies over those that start below it.
Towards the hairline locks get thin, short and rare. All made for this game."""
import math
import random

from PIL import Image, ImageDraw

# Hairline from the front to the nape, metres from the eyes: how far back
# (z, front is negative) hair begins at this height.
FRONT = [(-0.034, 0.004), (-0.012, -0.008), (0.012, -0.020), (0.030, -0.038), (0.044, -0.052), (0.054, -0.061), (0.063, -0.078), (0.070, -0.200)]
# Lower edge: how far back, and height over the eyes. In between is the ear.
BELOW = [(-0.100, -0.028), (0.004, -0.028), (0.008, 0.022), (0.030, 0.020), (0.040, -0.012), (0.052, -0.045), (0.070, -0.074), (0.120, -0.084)]
# Over so many metres the hair gets dense.
SOFT = 0.015
# The hairline is never a clean curve: it wanders by so many metres.
WANDER = 0.0034
# Share of thin loose hairs that stand off the others, and how far, metres.
LOOSE = 0.07
LOOSE_OFF = 0.006
# Where the hair turns: aside, height over the eyes, back.
CROWN = (0.012, 0.118, 0.058)
STEP = 0.011
# Columns of the picture: full locks first, then thin ones for the edges.
COLUMNS = 8
FULL = 5
PICTURE = 2048

# apart: metres between two roots; long: length at the front, on top, at the
# sides and at the nape; wide: of a lock; lift: how far hair stands off;
# wave: how far a lock swings aside; sweep: the fringe falls to one side;
# down: height over the eyes where all hair ends at front and sides (None = by length).
STYLES = {
    "short": dict(apart=0.0070, long=(0.050, 0.068, 0.042, 0.032), wide=0.0120, lift=0.011, wave=0.0016, sweep=0.55, down=None),
    "curls": dict(apart=0.0076, long=(0.052, 0.068, 0.062, 0.056), wide=0.0100, lift=0.019, wave=0.0062, sweep=0.35, down=None),
    "page": dict(apart=0.0096, long=(0.3, 0.3, 0.3, 0.3), wide=0.0185, lift=0.016, wave=0.0020, sweep=0.10, down=(0.034, -0.082)),
    "ring": dict(apart=0.0072, long=(0.038, 0.040, 0.038, 0.030), wide=0.0145, lift=0.010, wave=0.0018, sweep=0.10, down=None),
}
# Long hair, parted in the middle. down: height over the eyes where it ends; back: 0 = it falls
# to the sides, 1 = it is gathered at the nape; more: what hangs or sits there.
PARTED = {
    "parted": dict(apart=0.0100, wide=0.0195, lift=0.016, wave=0.0036, down=-0.118, back=0.0, more=None),
    "jaw": dict(apart=0.0100, wide=0.0190, lift=0.015, wave=0.0028, down=-0.076, back=0.0, more=None),
    "long": dict(apart=0.0112, wide=0.0220, lift=0.015, wave=0.0038, down=-0.330, back=0.0, more=None),
    "tied": dict(apart=0.0098, wide=0.0180, lift=0.015, wave=0.0024, down=None, back=1.0, more="knot"),
    "tail": dict(apart=0.0098, wide=0.0180, lift=0.014, wave=0.0024, down=None, back=1.0, more="plait"),
    "crown": dict(apart=0.0098, wide=0.0180, lift=0.011, wave=0.0018, down=None, back=1.0, more="crown"),
}
# Styles of women: the forehead is lower by so many metres, and the hair goes over the ears.
WOMEN = ("long", "tied", "tail", "crown")
LOWER = 0.005
OVER_EAR = (0.080, -0.020, 0.026)
# Fine short hairs along the forehead.
BABY = 150
# Fine strands that have come loose at each temple.
WISPS = 7
# A plait: half width, how thick a strand is, metres between two crossings; radius of the crown.
PLAIT = (0.0125, 0.017, 0.030)
# The crown: height over the eyes, how much higher in front, how far off the skin.
CROWN = (0.066, 0.034, 0.0125)
# Where gathered hair meets: height over the eyes, back.
NAPE = (-0.050, 0.104)
KNOT = 0.031
TAIL = 0.24
# Below this height over the eyes long hair hangs in front of or behind clothes.
SHOULDERS = -0.125
# Below this no skin is known; hair hangs straight down.
KNOWN = -0.235
# Round the turning point locks lie across each other, metres; else the skin shows.
TURN = 0.022
# A friar's shaved crown: middle (back) and radius, metres, seen from above.
SHAVED = (0.012, 0.064)


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def line(points, x):
    if x <= points[0][0]:
        return points[0][1]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return points[-1][1]


def density(p, eye, low=0.0):
    """0 = skin, 1 = full hair, for a point on the head. low: the forehead is so much lower."""
    x, y, z = abs(p[0]), p[1] - eye, p[2]
    y += low * smooth(0.0, 0.03, y)
    z += 0.35 * low * smooth(0.05, -0.02, z)
    if y > 0.070:
        inside = SOFT if y > 0.070 + low * 0.5 or low == 0.0 else SOFT * 0.8
    else:
        inside = z - line(FRONT, y) + WANDER * (0.6 * math.sin(p[0] * 230.0 + 1.3) + 0.4 * math.sin(p[0] * 97.0 - y * 310.0))
    return smooth(-0.004, SOFT, min(inside, y - line(BELOW, z)))


def shaved(p):
    return smooth(SHAVED[1] + 0.003, SHAVED[1] - 0.003, math.hypot(p[0], p[2] - SHAVED[0])) if p[1] > 1.72 else 0.0


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b, s=1.0):
    return (a[0] + b[0] * s, a[1] + b[1] * s, a[2] + b[2] * s)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    size = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / size, a[1] / size, a[2] / size)


class Scalp:
    """The skin of the head, with quick answers to "what is nearest"."""
    CELL = 0.012

    def __init__(self, points, normals, triangles, eye):
        self.points, self.normals, self.triangles, self.eye = points, normals, triangles, eye
        self.cells, self.beside = {}, {}
        for k, triangle in enumerate(triangles):
            for i in triangle:
                self.beside.setdefault(i, []).append(k)
        for i in self.beside:
            self.cells.setdefault(self._cell(points[i]), []).append(i)

    def _cell(self, p):
        return tuple(int(math.floor(c / self.CELL)) for c in p)

    def nearest(self, p):
        middle = self._cell(p)
        best, found = 9.0, None
        for ring in range(1, 24):
            for a in range(-ring, ring + 1):
                for b in range(-ring, ring + 1):
                    for c in range(-ring, ring + 1):
                        if ring > 1 and max(abs(a), abs(b), abs(c)) < ring:
                            continue
                        for i in self.cells.get((middle[0] + a, middle[1] + b, middle[2] + c), ()):
                            q = self.points[i]
                            d = (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 + (q[2] - p[2]) ** 2
                            if d < best:
                                best, found = d, i
            if found is not None and best < (ring * self.CELL) ** 2:
                break
        return found

    def surface(self, p):
        """Triangle below a point, its shares, the soft normal and the height over it."""
        near = self.nearest(p)
        best = None
        for k in self.beside[near]:
            a, b, c = self.triangles[k]
            pa, u, v = self.points[a], sub(self.points[b], self.points[a]), sub(self.points[c], self.points[a])
            w = sub(p, pa)
            uu, uv, vv, wu, wv = dot(u, u), dot(u, v), dot(v, v), dot(w, u), dot(w, v)
            whole = uu * vv - uv * uv
            if whole <= 1e-18:
                continue
            s, t = (vv * wu - uv * wv) / whole, (uu * wv - uv * wu) / whole
            out = max(-s, -t, s + t - 1.0, 0.0)
            s, t = max(s, 0.0), max(t, 0.0)
            if s + t > 1.0:
                s, t = s / (s + t), t / (s + t)
            if best is None or out < best[0]:
                best = (out, (a, b, c), (1.0 - s - t, s, t))
        _, ids, shares = best
        n, q = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)
        for i, share in zip(ids, shares):
            n = add(n, self.normals[i], share)
            q = add(q, self.points[i], share)
        n = unit(n)
        return ids, shares, n, dot(sub(p, q), n)


def roots(scalp, rng, apart, bald, thick_at=None, parted=False, low=0.0):
    """Places on the skin, evenly spread; fewer where the hair thins out."""
    sizes, picked = [], []
    for a, b, c in scalp.triangles:
        pa, pb, pc = scalp.points[a], scalp.points[b], scalp.points[c]
        n = cross(sub(pb, pa), sub(pc, pa))
        middle = tuple((pa[k] + pb[k] + pc[k]) / 3.0 for k in range(3))
        some = max(thick_at[a], thick_at[b], thick_at[c]) if thick_at else density(middle, scalp.eye, low)
        sizes.append(math.sqrt(dot(n, n)) if some > 0.02 else 0.0)
    cells = {}
    for k in rng.choices(range(len(sizes)), sizes, k=52000):
        s, t = rng.random(), rng.random()
        if s + t > 1.0:
            s, t = 1.0 - s, 1.0 - t
        a_, b_, c_ = scalp.triangles[k]
        a, b, c = scalp.points[a_], scalp.points[b_], scalp.points[c_]
        p = tuple(a[i] + (b[i] - a[i]) * s + (c[i] - a[i]) * t for i in range(3))
        thick = thick_at[a_] * (1.0 - s - t) + thick_at[b_] * s + thick_at[c_] * t if thick_at else density(p, scalp.eye, low)
        if thick < 0.06 or (bald and shaved(p) > 0.5):
            continue
        # The edge has more roots, but thin locks.
        crown = not thick_at and not bald and math.dist(p, (CROWN[0], CROWN[1] + scalp.eye, CROWN[2])) < TURN
        crown = crown and not parted or parted and abs(p[0]) < 0.014 and p[1] > scalp.eye + 0.05 and p[2] < 0.06
        space = apart * (0.62 if crown or (thick < 0.9 and not thick_at) else 1.0)
        cell = tuple(int(math.floor(v / 0.012)) for v in p)
        if any(math.dist(p, q) < min(space, o) for i in range(-1, 2) for j in range(-1, 2) for h in range(-1, 2) for q, o in cells.get((cell[0] + i, cell[1] + j, cell[2] + h), ())):
            continue
        cells.setdefault(cell, []).append((p, space))
        picked.append((p, thick))
    return picked


def comb(p, n, name, style, aside):
    """The way hair lies here."""
    if name == "ring":
        fall = smooth(0.10, 0.05, p[1] - 1.682)
        way = (p[0], -0.02 - 0.16 * fall, p[2] - SHAVED[0] + 0.02 * fall)
    else:
        way = sub(p, (CROWN[0], CROWN[1] + 1.682, CROWN[2]))
        fall = smooth(0.09, 0.02, p[1] - 1.682)
        way = add(way, (0.0, -0.10, 0.012), fall)
        ahead = smooth(-0.045, -0.085, p[2]) * smooth(0.02, 0.06, p[1] - 1.682)
        way = add(way, (0.10 * style["sweep"], -0.02, 0.0), ahead)
    way = add(way, cross(n, unit(way)), aside * 0.10)
    return unit(sub(way, tuple(c * dot(way, n) for c in n)))


def grow(scalp, name, seed):
    """Points, normals, texture places, (tone, way to the tip, light), and triangles."""
    style = STYLES[name]
    rng = random.Random(seed)
    eye = scalp.eye
    out = dict(points=[], normals=[], uvs=[], tones=[], order=[])
    for root, thick in roots(scalp, rng, style["apart"], name == "ring"):
        up = root[1] - eye
        front = smooth(-0.045, -0.080, root[2])
        nape = smooth(0.050, 0.085, root[2]) * smooth(0.03, -0.03, up)
        top = smooth(0.060, 0.095, up) * (1.0 - front)
        parts = style["long"]
        length = parts[2] + (parts[1] - parts[2]) * top
        length += (parts[0] - length) * front + (parts[3] - length) * nape
        length *= rng.uniform(0.72, 1.22) * (0.55 + 0.45 * thick)
        edge = thick < 0.80
        wide = style["wide"] * rng.uniform(0.75, 1.25) * (0.50 if edge else 1.0)
        aside = rng.gauss(0.0, 0.22 if name != "curls" else 0.5)
        turned = math.dist(root, (CROWN[0], CROWN[1] + eye, CROWN[2])) < TURN and name != "ring"
        if turned:
            aside, length = rng.uniform(-9.0, 9.0), max(length, 0.055)
        phase, swing, turns = rng.uniform(0, math.tau), style["wave"] * rng.uniform(0.4, 1.4), rng.uniform(0.7, 1.4) / 0.055
        off = style["lift"] * rng.uniform(0.55, 1.15) * (0.45 + 0.55 * thick)
        end = None
        if style["down"]:
            end = rng.gauss(0.0, 0.0050)
        p, gone = root, 0.0
        way = comb(root, scalp.surface(root)[2], name, style, aside)
        path = []
        while True:
            ids, shares, n, high = scalp.surface(p)
            free = style["down"] and p[1] - eye < 0.010
            over_face = p[2] < -0.052 - 0.10 * max(p[1] - eye - 0.03, 0.0)
            want = -0.0015 + off * smooth(0.0, 0.034, gone)
            if free:
                want = max(want, min(high, 0.030))
            p = add(p, n, want - high)
            path.append((p, n))
            if gone >= length or (end is not None and p[1] - eye <= end + style["down"][0 if over_face else 1]) or len(path) > 26:
                break
            step = min(STEP * (0.75 if name == "curls" else 1.0 if length < 0.1 else 1.5), max(length - gone, 0.002))
            now = comb(p, n, name, style, aside) if not free else unit((-0.10 * math.copysign(1.0, p[0]) * smooth(-0.03, -0.09, p[1] - eye), -1.0, 0.0))
            way = unit(add(tuple(c * 0.45 for c in way), now, 0.55))
            p = add(p, way, step)
            gone += step
        if len(path) < 3:
            continue
        # Locks beside the face are thin and many, no ribbons.
        beside = name == "long" and root[2] < 0.0 and abs(root[0]) > 0.030
        for _ in range(2 if beside else 0):
            shift, slip = rng.uniform(-0.007, 0.007), rng.uniform(0.0, 0.004)
            ribbon(out, rng, [(add(q, (0.3 * side, 0.0, 1.0), shift * smooth(0.0, 4.0, k)), n) for k, (q, n) in enumerate(path[:max(5, int(len(path) * rng.uniform(0.6, 1.0)))])], gone, rng.randrange(FULL, COLUMNS), 0.0105, (rng.uniform(0, math.tau), style["wave"] * rng.uniform(0.6, 1.5) + slip * 0.2, rng.uniform(7.0, 15.0)))
        edge = edge or beside
        loose = not edge and rng.random() < LOOSE
        column = rng.randrange(FULL, COLUMNS) if edge or loose or rng.random() < 0.12 else rng.randrange(FULL)
        ribbon(out, rng, stand_off(path) if loose else path, gone, column, wide * (0.6 if loose else 1.0), (phase, swing, turns))
    return out


def stand_off(path):
    """A lock that does not quite lie with the others."""
    return [(add(p, n, LOOSE_OFF * smooth(0.1, 0.7, k / len(path))), n) for k, (p, n) in enumerate(path)]


def grow_parted(scalp, name, seed):
    """Like grow(), for long hair that falls from a parting."""
    style = PARTED[name]
    rng = random.Random(seed)
    eye = scalp.eye
    nape = (0.0, eye + NAPE[0], NAPE[1])
    out = dict(points=[], normals=[], uvs=[], tones=[], order=[])
    for root, thick in roots(scalp, rng, style["apart"], False, None, True, LOWER if name in WOMEN else 0.0):
        # Roots at the parting sit close to it, so that it is a line and not a bald strip.
        side = math.copysign(1.0, root[0]) if abs(root[0]) > 0.004 else rng.choice((-1.0, 1.0))
        edge = thick < (0.95 if root[2] < -0.03 else 0.75)
        turn = rng.gauss(0.0, 0.07 if style["back"] else 0.11)
        off = style["lift"] * rng.uniform(0.5, 1.15) * (0.45 + 0.55 * thick)
        end = None if style["back"] else style["down"] + rng.gauss(0.0, 0.010 if style["down"] > -0.2 else 0.03)
        short = rng.uniform(0.05, 0.13) if edge and rng.random() < 0.35 else 9.0
        p, gone, path, way = root, 0.0, [], None
        while len(path) < 30 and gone < short:
            up = p[1] - eye
            if up < KNOWN:
                path.append((p, path[-1][1]))
                if up <= end:
                    break
                p, gone = add(p, (0.0, -1.0, 0.0), STEP * 2.8), gone + STEP * 2.8
                continue
            _, _, n, high = scalp.surface(p)
            want = -0.0015 + off * smooth(-0.004, 0.022, gone)
            hangs = not style["back"] and up < 0.005
            if hangs:
                want = max(want, min(high, 0.034)) if up > SHOULDERS else 0.018 + 0.032 * smooth(SHOULDERS, SHOULDERS - 0.05, up)
            if name in WOMEN:  # fuller at the sides, flat at the parting
                top = smooth(0.060, 0.095, up)
                want = 0.0006 + off * smooth(-0.002, 0.032, gone) * (0.62 + 0.38 * smooth(0.012, 0.055, abs(p[0])))
                want *= 1.0 - 0.45 * top * smooth(0.012, 0.030, abs(p[0]))  # no two humps beside the parting
                want += 0.0045 * top * smooth(0.030, 0.008, abs(p[0])) * smooth(0.0, 0.008, gone)
            if style["back"]:
                want *= smooth(0.02, 0.07, math.dist(p, nape)) * 0.5 + 0.5
            p = add(p, n, want - high)
            path.append((p, n))
            if end is not None and up <= end:
                break
            if style["back"] and math.dist(p, nape) < 0.020:
                break
            low = smooth(0.075, 0.020, up)
            if name in WOMEN and not style["back"] and p[2] < 0.0:  # nothing falls into the face
                low *= smooth(0.050, 0.072, abs(p[0]))
            if style["back"]:
                goal = nape
                if p[2] < OVER_EAR[2]:  # first in a soft bow over the ear, then to the nape
                    goal = (side * OVER_EAR[0], eye + OVER_EAR[1] + 0.35 * max(root[1] - eye, 0.0), OVER_EAR[2] + 0.01)
                now = unit(add((side * (1.0 - low), 0.10 * (1.0 - low), 0.55 * (1.0 - low)), unit(sub(goal, p)), low + 0.15))
            else:
                now = (side * (1.0 - low) + side * 0.10 * low, -0.1 - 1.0 * low, (0.42 - 0.20 * low) * smooth(0.07, 0.0, p[2]))
                if name == "long" and up < 0.0:
                    now = (-0.6 * side * smooth(-0.03, -0.11, up) * smooth(0.03, 0.07, abs(p[0])), -1.0, 1.1 * smooth(0.07, 0.01, p[2]))
            now = add(now, cross(n, unit(now)), turn)
            now = unit(add(now, n, -dot(now, n))) if not hangs or up < SHOULDERS else unit(now)
            way = unit(add(tuple(c * 0.4 for c in way), now, 0.6)) if way else now
            step = STEP * (1.25 if up > -0.02 else 1.8 if up > SHOULDERS else 2.8)
            p = add(p, way, step)
            gone += step
        if len(path) < 4:
            continue
        loose = not edge and rng.random() < LOOSE
        column = rng.randrange(FULL, COLUMNS) if edge or loose or rng.random() < 0.10 else rng.randrange(FULL)
        ribbon(out, rng, stand_off(path) if loose else path, gone, column, style["wide"] * rng.uniform(0.75, 1.25) * (0.55 if edge or loose else 1.0), (rng.uniform(0, math.tau), style["wave"] * rng.uniform(0.4, 1.3), rng.uniform(0.6, 1.2) / 0.075))
    if name in WOMEN:
        wisps(out, rng, scalp)
        baby_hair(out, rng, scalp)
    if style["more"] == "crown":
        crown(out, rng, scalp)
    if style["more"] == "knot":
        middle = add(nape, (0.0, 0.004, KNOT * 0.10 - 0.010))
        for k in range(64):
            axis = unit((rng.gauss(0.0, 0.45), rng.gauss(0.0, 0.45), 1.0))
            across = unit(cross(axis, (0.3, 1.0, 0.1)))
            other = cross(axis, across)
            start, lies = rng.uniform(0, math.tau), rng.uniform(-0.15, 0.95)
            path = []
            for i in range(9):
                a = start + i * 0.29
                n = unit(add(add(tuple(c * math.cos(a) for c in across), other, math.sin(a)), axis, lies * 1.6))
                path.append((add(middle, (n[0] * 1.12, n[1], n[2] * 0.85), KNOT * rng.uniform(0.97, 1.03)), n))
            ribbon(out, rng, path, 0.075, rng.randrange(FULL), 0.019, (0.0, 0.0, 1.0))
    elif style["more"] == "plait":
        line = []
        for i in range(34):
            t = i / 33
            q = (0.0, nape[1] + 0.012 - TAIL * t, nape[2] + 0.004)
            if q[1] - eye > KNOWN:
                _, _, skin, high = scalp.surface(q)
                q = add(q, skin, PLAIT[0] * 0.9 + 0.004 - high)
            else:
                q = (0.0, q[1], line[-1][0][2])
            line.append((q, (0.0, 0.0, 1.0), (1.0, 0.0, 0.0)))
        plait(out, rng, line, TAIL)
    return out


def wisps(out, rng, scalp):
    """Short fine strands in front of the ears."""
    for side in (-1.0, 1.0):
        for _ in range(WISPS):
            p = (side * rng.uniform(0.060, 0.072), scalp.eye + rng.uniform(0.006, 0.046), rng.uniform(-0.040, -0.016))
            end, lean, off = scalp.eye - rng.uniform(0.020, 0.095), rng.uniform(-0.25, 0.5), rng.uniform(0.003, 0.010)
            path, gone = [], 0.0
            while p[1] > end and len(path) < 16:
                _, _, n, high = scalp.surface(p)
                want = off * smooth(0.0, 0.02, gone)
                p = add(p, n, (want if gone < 0.03 else max(want, min(high, 0.012))) - high)
                path.append((p, n))
                p = add(p, unit((side * 0.15 * smooth(0.03, 0.0, gone), -1.0, lean * smooth(0.0, 0.05, gone) + 0.25)), 0.009)
                gone += 0.009
            if len(path) > 3:
                ribbon(out, rng, path, gone, rng.randrange(FULL, COLUMNS), 0.0085, (rng.uniform(0, math.tau), 0.0030, rng.uniform(9.0, 16.0)))


def baby_hair(out, rng, scalp):
    """Short soft hairs along the forehead and the temples, so that the line has no edge."""
    made = 0
    for _ in range(BABY * 60):
        x = rng.uniform(-0.070, 0.070)
        p = (x, scalp.eye + rng.uniform(0.010, 0.085), -0.09 + 0.06 * (abs(x) / 0.07) ** 2)
        _, _, n, high = scalp.surface(p)
        p = add(p, n, -high)
        if not 0.04 < density(p, scalp.eye, LOWER) < 0.55 or p[2] > 0.0:
            continue
        side = math.copysign(1.0, x)
        way, path, long = unit((side * 1.0, rng.uniform(-0.5, 0.7), rng.uniform(0.1, 0.8))), [], rng.uniform(0.014, 0.030)
        for k in range(5):
            _, _, n, high = scalp.surface(p)
            p = add(p, n, 0.0005 + 0.0016 * math.sin(k * 0.7) - high)
            path.append((p, n))
            way = unit(add(way, (0.0, -0.12, 0.10)))
            p = add(p, unit(add(way, n, -dot(way, n))), long / 4)
        ribbon(out, rng, path, long, rng.randrange(FULL, COLUMNS), 0.0060, (rng.uniform(0, math.tau), 0.0010, 20.0))
        made += 1
        if made >= BABY:
            return


def plait(out, rng, line, long):
    """Three strands that cross, along a line of (point, outwards, aside)."""
    half, wide, crossing = PLAIT
    for strand in range(3):
        for k in range(9):
            lies, phase = rng.uniform(-0.4, 0.4), math.tau * strand / 3.0
            path = []
            for i, (q, out_way, side) in enumerate(line):
                t = i / (len(line) - 1)
                a = phase + t * long / crossing * math.pi
                thin = half * (1.0 - 0.45 * smooth(0.55, 1.0, t))
                x, z = math.sin(a), 0.62 * math.sin(2.0 * a)
                roll = math.tau * k / 9.0
                spot = add(add(q, side, thin * (x + 0.50 * math.cos(roll))), out_way, thin * (z + 0.50 * math.sin(roll) + lies * 0.1))
                n = unit(add(add(tuple(c * math.sin(roll) for c in out_way), side, math.cos(roll)), out_way, 0.25))
                path.append((spot, n))
            ribbon(out, rng, path, long, rng.randrange(FULL), wide * 0.62, (0.0, 0.0, 1.0))


def crown(out, rng, scalp):
    """One long plait round the head; both ends are hidden at the nape."""
    count, line = 84, []
    for i in range(count):
        a = math.tau * (1.12 * i / (count - 1) - 0.06)
        q = (0.080 * math.sin(a), scalp.eye + CROWN[0] - CROWN[1] * math.cos(a), 0.022 + 0.084 * math.cos(a))
        _, _, n, high = scalp.surface(q)
        t = i / (count - 1)
        line.append((add(q, n, CROWN[2] * smooth(0.0, 0.08, min(t, 1.0 - t)) - high), n))
    whole, long = [], 0.0
    for i, (q, n) in enumerate(line):
        ahead = unit(sub(line[min(i + 1, count - 1)][0], line[max(i - 1, 0)][0]))
        long += math.dist(q, line[max(i - 1, 0)][0])
        whole.append((q, n, unit(cross(n, ahead))))
    plait(out, rng, whole, long)


def ribbon(out, rng, path, gone, column, wide, wave):
    """One lock along a path of (point, normal of the skin)."""
    phase, swing, turns = wave
    # Corners in the way would show against the sky.
    for _ in range(2):
        path = [path[0]] + [(tuple(0.25 * a + 0.5 * b + 0.25 * c for a, b, c in zip(path[k - 1][0], path[k][0], path[k + 1][0])), unit(add(add(path[k - 1][1], path[k + 1][1]), path[k][1], 2.0))) for k in range(1, len(path) - 1)] + [path[-1]]
    tone = min(max(rng.gauss(0.5, 0.16), 0.0), 1.0)
    base = len(out["points"])
    out.setdefault("locks", []).append((base, len(path) * 2, path[0][0]))
    mirrored = rng.random() < 0.5
    for k, (q, n) in enumerate(path):
        t = k / (len(path) - 1)
        along = unit(sub(path[min(k + 1, len(path) - 1)][0], path[max(k - 1, 0)][0]))
        side = unit(cross(along, n))
        at = t * gone
        q = add(q, side, swing * (math.sin(phase + at * turns * math.tau) - math.sin(phase)) * smooth(0.0, 0.02, at))
        q = add(q, n, swing * 0.35 * (1.0 + math.cos(phase * 1.7 + at * turns * math.tau)) * smooth(0.01, 0.03, at))
        half = 0.5 * wide * (0.16 + 0.84 * smooth(0.0, 0.30, t)) * (1.0 - 0.45 * t * t)
        facing = unit(add(n, along, 0.10))
        for s in (-1.0, 1.0):
            # A lock is round: its edges lie lower and look aside.
            spot = add(add(q, side, s * half), n, -0.16 * half)
            out["points"].append(spot)
            out["normals"].append(unit(add(facing, side, s * 0.14)))
            u = (0.5 + (0.5 if mirrored else -0.5) * s * 0.96)
            out["uvs"].append(((column + u) / COLUMNS, 1.0 - 0.995 * t))
            out["tones"].append((tone, t, 0.55 + 0.45 * smooth(0.0, 0.022, at)))
        if k:
            a = base + k * 2
            out["order"] += [(a - 2, a - 1, a), (a - 1, a + 1, a)]


# Beards: metres between roots, length on the cheek, over the lip and at the chin, width, how far they stand off.
BEARDS = {
    "moustache": dict(apart=0.0036, long=(0.0, 0.021, 0.0), wide=0.0074, lift=0.0032),
    "short": dict(apart=0.0050, long=(0.018, 0.012, 0.019), wide=0.0078, lift=0.0028),
    "long": dict(apart=0.0056, long=(0.027, 0.017, 0.050), wide=0.0094, lift=0.007),
}


# Where the beard is thinner than this, only its colour shows on the skin.
THIN_BEARD = 0.12


def grow_beard(scalp, name, seed, thick_at):
    """Like grow(), for the lower half of the face. thick_at: for every point of the skin."""
    style = BEARDS[name]
    rng = random.Random(seed)
    eye = scalp.eye
    out = dict(points=[], normals=[], uvs=[], tones=[], order=[])
    for root, thick in roots(scalp, rng, style["apart"], False, thick_at):
        if thick < THIN_BEARD:
            continue
        up, aside = root[1] - eye, abs(root[0])
        lip = smooth(-0.082, -0.070, up) * smooth(0.034, 0.024, aside)
        if name == "moustache" and (lip < 0.35 or aside < 0.0025):
            continue
        chin = smooth(-0.080, -0.100, up) * smooth(0.050, 0.020, aside)
        length = style["long"][0] + (style["long"][1] - style["long"][0]) * lip
        length = (length + (style["long"][2] - length) * chin) * rng.uniform(0.7, 1.25) * (0.30 + 0.70 * thick)
        edge = thick < 0.85
        wide = style["wide"] * rng.uniform(0.75, 1.25) * (0.40 + 0.35 * thick if edge else 1.0)
        off = style["lift"] * rng.uniform(0.5, 1.2) * (0.3 + 0.7 * thick) * (1.0 - 0.6 * lip)
        turn = rng.gauss(0.0, 0.25)
        side = math.copysign(1.0, root[0])
        p, gone, path = root, 0.0, []
        steps = 3 if length < 0.02 else 5
        for k in range(steps + 1):
            _, _, n, high = scalp.surface(p)
            # Long hair leaves the chin and hangs.
            free = chin * smooth(0.012, 0.024, gone)
            p = add(p, n, (-0.0003 + (off + 0.0012) * smooth(-0.002, 0.007, gone) - high) * (1.0 - free))
            path.append((p, n))
            way = add((side * (1.3 if name == "moustache" else 0.75) * smooth(0.0, 0.008, aside), -0.55 if name != "moustache" else -0.42 + 0.5 * smooth(0.008, 0.017, gone), 0.0), (0.0, -1.0, -0.15), 0.25) if lip > 0.4 else (-side * 0.22 * chin, -1.0, -0.22 * (1.0 - chin))
            way = add(way, cross(n, way), turn)
            way = add(way, n, -dot(way, n) * (1.0 - free))
            p = add(p, unit(way), length / steps)
            gone += length / steps
        gone = length
        column = rng.randrange(FULL, COLUMNS) if edge or rng.random() < 0.3 else rng.randrange(FULL)
        ribbon(out, rng, path, gone, column, wide, (rng.uniform(0, math.tau), 0.0012, 25.0))
    return out


def picture():
    """Locks side by side, roots at the top: very many thin hairs that gather to
    a few tips. The columns after FULL hold only a few hairs, for edges."""
    rng = random.Random(11)
    big = 2
    size = PICTURE * big
    cell = size // COLUMNS
    gray, alpha = Image.new("L", (size, size), 128), Image.new("L", (size, size), 0)
    for column in range(COLUMNS):
        tone, shape = Image.new("L", (cell, size), 128), Image.new("L", (cell, size), 0)
        ink, cut = ImageDraw.Draw(tone), ImageDraw.Draw(shape)
        full = column < FULL
        tips = [(rng.uniform(0.20, 0.80), rng.uniform(0.70, 0.96), rng.gauss(0.0, 9.0)) for _ in range(6 if full else 4)]
        for number in range(330 if full else (52, 34, 20)[column - FULL]):
            # Dense in the middle, single hairs at both sides.
            start = min(max(rng.gauss(0.5, 0.19), 0.05), 0.95) if full else rng.uniform(0.15, 0.85)
            tip, reach, lit = min(tips, key=lambda one: abs(one[0] - start) + rng.uniform(0, 0.22))
            finish = start + (tip - start) * rng.uniform(0.35, 1.0) + rng.gauss(0.0, 0.03)
            long = min(max(reach - abs(rng.gauss(0.0, 0.17)), 0.35), 0.985)
            begin = rng.uniform(0.0, 0.13) if rng.random() < 0.75 else 0.0
            bend, ripple = rng.uniform(-0.06, 0.06), rng.uniform(-0.012, 0.012)
            light = int(min(max(rng.gauss(128 + lit, 27), 40), 225))
            points = []
            for k in range(41):
                t = k / 40
                x = start + (finish - start) * t ** 1.4 + bend * math.sin(t * math.pi) + ripple * math.sin(t * 11.0 + number)
                points.append((min(max(x, 0.02), 0.98) * cell, (begin + (long - begin) * t) * size))
            for k in range(40):
                t = k / 39
                thick = 1.0 + 3.6 * min(t / 0.06, 1.0) * (1.0 - t ** 2.2)
                ink.line([points[k], points[k + 1]], fill=light, width=max(round(thick + 1), 1))
                cut.line([points[k], points[k + 1]], fill=255 if thick > 1.8 else 170, width=max(round(thick), 1))
        gray.paste(tone, (column * cell, 0))
        alpha.paste(shape, (column * cell, 0))
    half = (PICTURE, PICTURE)
    return Image.merge("LA", (gray.resize(half, Image.Resampling.LANCZOS), alpha.resize(half, Image.Resampling.LANCZOS)))
