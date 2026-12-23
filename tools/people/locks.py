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
SOFT = 0.013
# Where the hair turns: aside, height over the eyes, back.
CROWN = (0.012, 0.118, 0.058)
STEP = 0.011
# Columns of the picture: full locks first, then thin ones for the edges.
COLUMNS = 8
FULL = 5
PICTURE = 1024

# apart: metres between two roots; long: length at the front, on top, at the
# sides and at the nape; wide: of a lock; lift: how far hair stands off;
# wave: how far a lock swings aside; sweep: the fringe falls to one side;
# down: height over the eyes where all hair ends at front and sides (None = by length).
STYLES = {
    "short": dict(apart=0.0092, long=(0.042, 0.058, 0.036, 0.028), wide=0.017, lift=0.012, wave=0.0022, sweep=0.55, down=None),
    "curls": dict(apart=0.0098, long=(0.046, 0.062, 0.056, 0.050), wide=0.0165, lift=0.019, wave=0.0075, sweep=0.35, down=None),
    "page": dict(apart=0.0122, long=(0.3, 0.3, 0.3, 0.3), wide=0.023, lift=0.017, wave=0.0032, sweep=0.10, down=(0.034, -0.082)),
    "ring": dict(apart=0.0090, long=(0.034, 0.036, 0.034, 0.028), wide=0.017, lift=0.011, wave=0.0025, sweep=0.10, down=None),
}
# Long hair, parted in the middle. down: height over the eyes where it ends; back: 0 = it falls
# to the sides, 1 = it is gathered at the nape; more: what hangs or sits there.
PARTED = {
    "parted": dict(apart=0.0128, wide=0.024, lift=0.017, wave=0.0052, down=-0.118, back=0.0, more=None),
    "jaw": dict(apart=0.0125, wide=0.023, lift=0.016, wave=0.0040, down=-0.076, back=0.0, more=None),
    "long": dict(apart=0.0140, wide=0.028, lift=0.015, wave=0.0050, down=-0.330, back=0.0, more=None),
    "tied": dict(apart=0.0120, wide=0.021, lift=0.011, wave=0.0014, down=None, back=1.0, more="knot"),
    "tail": dict(apart=0.0120, wide=0.021, lift=0.011, wave=0.0014, down=None, back=1.0, more="tail"),
}
# Where gathered hair meets: height over the eyes, back.
NAPE = (-0.050, 0.104)
KNOT = 0.031
TAIL = 0.24
# Below this height over the eyes long hair hangs in front of or behind clothes.
SHOULDERS = -0.125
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


def density(p, eye):
    """0 = skin, 1 = full hair, for a point on the head."""
    x, y, z = abs(p[0]), p[1] - eye, p[2]
    if y > 0.070:
        inside = SOFT
    else:
        inside = z - line(FRONT, y)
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
        for ring in range(1, 16):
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


def roots(scalp, rng, apart, bald, thick_at=None, parted=False):
    """Places on the skin, evenly spread; fewer where the hair thins out."""
    sizes, picked = [], []
    for a, b, c in scalp.triangles:
        pa, pb, pc = scalp.points[a], scalp.points[b], scalp.points[c]
        n = cross(sub(pb, pa), sub(pc, pa))
        middle = tuple((pa[k] + pb[k] + pc[k]) / 3.0 for k in range(3))
        some = max(thick_at[a], thick_at[b], thick_at[c]) if thick_at else density(middle, scalp.eye)
        sizes.append(math.sqrt(dot(n, n)) if some > 0.02 else 0.0)
    cells = {}
    for k in rng.choices(range(len(sizes)), sizes, k=26000):
        s, t = rng.random(), rng.random()
        if s + t > 1.0:
            s, t = 1.0 - s, 1.0 - t
        a_, b_, c_ = scalp.triangles[k]
        a, b, c = scalp.points[a_], scalp.points[b_], scalp.points[c_]
        p = tuple(a[i] + (b[i] - a[i]) * s + (c[i] - a[i]) * t for i in range(3))
        thick = thick_at[a_] * (1.0 - s - t) + thick_at[b_] * s + thick_at[c_] * t if thick_at else density(p, scalp.eye)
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
        column = rng.randrange(FULL, COLUMNS) if edge or rng.random() < 0.12 else rng.randrange(FULL)
        ribbon(out, rng, path, gone, column, wide, (phase, swing, turns))
    return out


def grow_parted(scalp, name, seed):
    """Like grow(), for long hair that falls from a parting."""
    style = PARTED[name]
    rng = random.Random(seed)
    eye = scalp.eye
    nape = (0.0, eye + NAPE[0], NAPE[1])
    out = dict(points=[], normals=[], uvs=[], tones=[], order=[])
    for root, thick in roots(scalp, rng, style["apart"], False, None, True):
        # Roots at the parting sit close to it, so that it is a line and not a bald strip.
        side = math.copysign(1.0, root[0]) if abs(root[0]) > 0.004 else rng.choice((-1.0, 1.0))
        edge = thick < 0.75
        turn = rng.gauss(0.0, 0.07 if style["back"] else 0.11)
        off = style["lift"] * rng.uniform(0.5, 1.15) * (0.45 + 0.55 * thick)
        end = None if style["back"] else style["down"] + rng.gauss(0.0, 0.010 if style["down"] > -0.2 else 0.03)
        short = rng.uniform(0.05, 0.13) if edge and rng.random() < 0.35 else 9.0
        p, gone, path, way = root, 0.0, [], None
        while len(path) < 30 and gone < short:
            _, _, n, high = scalp.surface(p)
            up = p[1] - eye
            want = -0.0015 + off * smooth(-0.004, 0.022, gone)
            hangs = not style["back"] and up < 0.005
            if hangs:
                want = max(want, min(high, 0.034)) if up > SHOULDERS else 0.018 + 0.032 * smooth(SHOULDERS, SHOULDERS - 0.05, up)
            if style["back"]:
                want *= smooth(0.02, 0.07, math.dist(p, nape)) * 0.5 + 0.5
            p = add(p, n, want - high)
            path.append((p, n))
            if end is not None and p[1] - eye <= end:
                break
            if style["back"] and math.dist(p, nape) < 0.020:
                break
            low = smooth(0.075, 0.020, up)
            if style["back"]:
                now = unit(add((side * (1.0 - low), 0.10 * (1.0 - low), 0.75 * (1.0 - low)), unit(sub(nape, p)), low + 0.15))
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
        column = rng.randrange(FULL, COLUMNS) if edge or rng.random() < 0.15 else rng.randrange(FULL)
        ribbon(out, rng, path, gone, column, style["wide"] * rng.uniform(0.75, 1.25) * (0.55 if edge else 1.0), (rng.uniform(0, math.tau), style["wave"] * rng.uniform(0.4, 1.3), rng.uniform(0.6, 1.2) / 0.075))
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
    elif style["more"] == "tail":
        for k in range(46):
            a, lies = rng.uniform(0, math.tau), rng.uniform(0.6, 1.0)
            long = TAIL * rng.uniform(0.75, 1.0)
            path = []
            for i in range(11):
                t = i / 10
                thick = (0.013 + 0.012 * smooth(0.0, 0.25, t) - 0.012 * smooth(0.5, 1.0, t)) * lies
                n = (math.cos(a + 0.8 * t), 0.0, math.sin(a + 0.8 * t))
                q = (n[0] * thick, nape[1] + 0.008 - long * t, nape[2] - 0.022 + 0.030 * smooth(0.0, 0.3, t) + n[2] * thick)
                _, _, skin, high = scalp.surface(q)
                q = add(q, skin, max(0.020 * smooth(0.05, 0.3, t) + thick * (1.0 + n[2]) - high, 0.0))
                path.append((q, n))
            ribbon(out, rng, path, long, rng.randrange(FULL), 0.021, (rng.uniform(0, math.tau), 0.003, 9.0))
    return out


def ribbon(out, rng, path, gone, column, wide, wave):
    """One lock along a path of (point, normal of the skin)."""
    phase, swing, turns = wave
    # Corners in the way would show against the sky.
    for _ in range(2):
        path = [path[0]] + [(tuple(0.25 * a + 0.5 * b + 0.25 * c for a, b, c in zip(path[k - 1][0], path[k][0], path[k + 1][0])), unit(add(add(path[k - 1][1], path[k + 1][1]), path[k][1], 2.0))) for k in range(1, len(path) - 1)] + [path[-1]]
    tone = min(max(rng.gauss(0.5, 0.17), 0.0), 1.0)
    base = len(out["points"])
    mirrored = rng.random() < 0.5
    for k, (q, n) in enumerate(path):
        t = k / (len(path) - 1)
        along = unit(sub(path[min(k + 1, len(path) - 1)][0], path[max(k - 1, 0)][0]))
        side = unit(cross(along, n))
        at = t * gone
        q = add(q, side, swing * (math.sin(phase + at * turns * math.tau) - math.sin(phase)) * smooth(0.0, 0.02, at))
        q = add(q, n, swing * 0.35 * (1.0 + math.cos(phase * 1.7 + at * turns * math.tau)) * smooth(0.01, 0.03, at))
        half = 0.5 * wide * (0.40 + 0.60 * smooth(0.0, 0.3, t)) * (1.0 - 0.25 * t)
        facing = unit(add(n, along, 0.10))
        for s in (-1.0, 1.0):
            # A lock is round: its edges lie lower and look aside.
            spot = add(add(q, side, s * half), n, -0.16 * half)
            out["points"].append(spot)
            out["normals"].append(unit(add(facing, side, s * 0.38)))
            u = (0.5 + (0.5 if mirrored else -0.5) * s * 0.96)
            out["uvs"].append(((column + u) / COLUMNS, 1.0 - 0.995 * t))
            out["tones"].append((tone, t, 0.40 + 0.60 * smooth(0.0, 0.028, at)))
        if k:
            a = base + k * 2
            out["order"] += [(a - 2, a - 1, a), (a - 1, a + 1, a)]


# Beards: metres between roots, length on the cheek, over the lip and at the chin, width, how far they stand off.
BEARDS = {
    "short": dict(apart=0.0064, long=(0.020, 0.012, 0.019), wide=0.0080, lift=0.0032),
    "long": dict(apart=0.0070, long=(0.027, 0.017, 0.048), wide=0.0100, lift=0.008),
}


# Where the beard is thinner than this, only its colour shows on the skin.
THIN_BEARD = 0.35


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
        chin = smooth(-0.080, -0.100, up) * smooth(0.050, 0.020, aside)
        length = style["long"][0] + (style["long"][1] - style["long"][0]) * lip
        length = (length + (style["long"][2] - length) * chin) * rng.uniform(0.7, 1.25) * (0.45 + 0.55 * thick)
        edge = thick < 0.8
        wide = style["wide"] * rng.uniform(0.75, 1.25) * (0.75 if edge else 1.0)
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
            way = add((side * 0.75 * smooth(0.0, 0.008, aside), -0.55, 0.0), (0.0, -1.0, -0.15), 0.25) if lip > 0.4 else (-side * 0.22 * chin, -1.0, -0.22 * (1.0 - chin))
            way = add(way, cross(n, way), turn)
            way = add(way, n, -dot(way, n) * (1.0 - free))
            p = add(p, unit(way), length / steps)
            gone += length / steps
        gone = length
        column = rng.randrange(FULL, COLUMNS) if edge or rng.random() < 0.3 else rng.randrange(FULL)
        ribbon(out, rng, path, gone, column, wide, (rng.uniform(0, math.tau), 0.0012, 25.0))
    return out


def picture():
    """Locks side by side, roots at the top: many hairs that gather to a few tips."""
    rng = random.Random(11)
    big = 2
    size = PICTURE * big
    cell = size // COLUMNS
    gray, alpha = Image.new("L", (size, size), 118), Image.new("L", (size, size), 0)
    for column in range(COLUMNS):
        tone, shape = Image.new("L", (cell, size), 118), Image.new("L", (cell, size), 0)
        ink, cut = ImageDraw.Draw(tone), ImageDraw.Draw(shape)
        full = column < FULL
        tips = [(rng.uniform(0.18, 0.82), rng.uniform(0.66, 0.90)) for _ in range(5 if full else 3)]
        tips[0] = (rng.uniform(0.35, 0.65), 0.93)
        for number in range(190 if full else 34):
            start = rng.uniform(0.07, 0.93) if full else rng.uniform(0.22, 0.78)
            tip, reach = min(tips, key=lambda one: abs(one[0] - start) + rng.uniform(0, 0.25))
            finish = tip + rng.gauss(0.0, 0.035)
            long = min(reach * (1.0 - rng.gauss(0.10, 0.13)), 0.985)
            begin = rng.uniform(0.0, 0.07) if full else rng.uniform(0.0, 0.12)
            bend = rng.uniform(-0.05, 0.05)
            light = int(min(max(rng.gauss(128, 52), 20), 245))
            points = []
            for k in range(25):
                t = k / 24
                x = start + (finish - start) * t ** 1.2 + bend * math.sin(t * math.pi)
                points.append((min(max(x, 0.03), 0.97) * cell, (begin + (long - begin) * t) * size))
            for k in range(24):
                thick = (5.5 if full else 4.6) * (1.0 - 0.72 * (k / 23) ** 1.6)
                ink.line([points[k], points[k + 1]], fill=int(light * 0.80), width=max(round(thick + 2), 1))
                cut.line([points[k], points[k + 1]], fill=255, width=max(round(thick), 1))
            for k in range(24):
                ink.line([points[k], points[k + 1]], fill=light, width=max(round(3.0 * (1.0 - 0.6 * k / 23)), 1))
        gray.paste(tone, (column * cell, 0))
        alpha.paste(shape, (column * cell, 0))
    half = (PICTURE, PICTURE)
    return Image.merge("LA", (gray.resize(half, Image.Resampling.LANCZOS), alpha.resize(half, Image.Resampling.LANCZOS)))
