"""Hair and beards of the painted heads: few large closed locks over one modelled cap. See painted.py."""

import math
import random

from people.locks import FRONT, Scalp, add as plus, cross, line, smooth, sub, unit
from people.numbers import normals_of

# Left or right of the middle where the hair of a man parts, metres.
PARTING = 0.022
# The knot at the nape: height over the eyes, depth, radius.
KNOT = (-0.030, 0.112, 0.030)
ROUND = 8
# The hair ends below at this height over the eyes, by depth; round the ear it leaves an oval free: height, depth, half sizes.
BELOW = [(-0.100, -0.024), (0.000, -0.030), (0.045, -0.046), (0.070, -0.074), (0.120, -0.084)]
EAR = (-0.016, 0.018, 0.031, 0.020)
SOFT = 0.042
# All these lines were measured before the ear came ahead by so much.
AHEAD = 0.013
# Where the hair turns: aside, height over the eyes, back.
WHORL = (0.010, 0.112, 0.045)


def forward(z):
    """How much a place of the head comes ahead with the ear, 0 to 1."""
    return smooth(-0.058, 0.004, z) * smooth(0.100, 0.030, z)


def grown(p, eye, low=0.008):
    """0 = skin, 1 = full hair, with a calm hairline. low: so much lower than usual, and further forward at the temples."""
    up, z = p[1] - eye, p[2]
    z += AHEAD * forward(z + AHEAD * forward(z)) + low * smooth(0.055, 0.02, up)
    ahead_up = up + low * smooth(0.0, 0.035, up)
    ahead = 1.0 if ahead_up > 0.074 else z - line(FRONT, min(ahead_up, 0.069))
    free = 1.0
    if abs(p[0]) > 0.045:
        free = (math.hypot((up - EAR[0]) / EAR[2], (z - EAR[1]) / EAR[3]) - 1.0) * EAR[3]
    return smooth(-0.004, SOFT, min(ahead, up - line(BELOW, z), free))


class Locks:
    """Hair as solid locks: closed forms that run to a point."""

    def __init__(self, scalp, seed):
        self.scalp, self.rng = scalp, random.Random(seed)
        self.points, self.normals, self.uvs, self.tones, self.order = [], [], [], [], []
        self.bare = lambda p: 1.0
        self.lowest = min(p[1] for p in scalp.points) + 0.012

    def cap(self, high, flow, along, waves, edge=0.32, dense=None, ragged=0.16):
        """The whole hair as one modelled form with a clean edge.
        high(p): thickness; flow(p): number that stays the same along a hair, along(p): one that grows; waves: depth of the broad strands;
        dense: how much hair every corner has, else as on the head; ragged: how far strands reach into the forehead."""
        s = self.scalp
        thick, whole = {}, []

        def spot(p, n, much=None):
            if much is not None:
                return p, n, much
            # Every strand reaches a little into the forehead.
            much = grown(p, s.eye, s.low) * self.bare(p)
            return p, n, min(max(much + ragged * (abs(math.sin(flow(p) * math.pi)) - 0.6), 0.0), 1.0) if 0.0 < much < 1.0 else much

        def half(a, b):
            return spot(tuple((x + y) / 2 for x, y in zip(a[0], b[0])), unit(plus(a[1], b[1])), None if dense is None else (a[2] + b[2]) / 2)

        for t in s.triangles:
            for i in t:
                if i not in thick:
                    thick[i] = spot(s.points[i], s.normals[i], None if dense is None else dense[i])
            if max(thick[i][2] for i in t) < 0.01:
                continue
            a, b, c = (thick[i] for i in t)
            ab, bc, ca = half(a, b), half(b, c), half(c, a)
            whole += [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
        number, faces, base = {}, [], len(self.points)
        points = []

        def corner(v):
            key = tuple(round(x, 5) for x in v[0])
            if key not in number:
                number[key] = len(points)
                p, n, much = v
                rise = smooth(edge, 1.0, much)
                f = flow(p)
                points.append(plus(p, n, -0.0012 + (high(p) + 0.0012) * rise ** 1.3 + waves * rise * (abs(math.sin(f * math.pi)) - 0.6)))
                self.uvs.append((f * 0.35, along(p)))
                self.tones.append((0.5, 0.25, 0.80 + 0.20 * abs(math.sin(f * math.pi))))
            return number[key]

        for t in whole:
            # Cut off what lies outside the hairline.
            kept = []
            for v, w in zip(t, t[1:] + t[:1]):
                if v[2] >= edge:
                    kept.append(v)
                if (v[2] >= edge) != (w[2] >= edge):
                    share = (edge - v[2]) / (w[2] - v[2])
                    kept.append((tuple(x + (y - x) * share for x, y in zip(v[0], w[0])), unit(plus(tuple(c * (1 - share) for c in v[1]), w[1], share)), edge))
            ids = [corner(v) for v in kept]
            faces += [(ids[0], ids[k], ids[k + 1]) for k in range(1, len(ids) - 1) if len({ids[0], ids[k], ids[k + 1]}) == 3]
        self.points += points
        self.normals += normals_of(points, faces)
        self.order += [tuple(base + i for i in f) for f in faces]

    def hairline(self, a, inside=0.25):
        """Where the hair begins, seen from the middle of the head: a = 0 ahead, pi / 2 at the right ear."""
        s = self.scalp
        for k in range(60):
            up = 0.115 - 0.0025 * k
            q = (0.085 * math.sin(a), s.eye + up, 0.018 - 0.100 * math.cos(a))
            ids, shares, _, _ = s.surface(q)
            p = tuple(sum(s.points[i][j] * w for i, w in zip(ids, shares)) for j in range(3))
            if grown(p, s.eye, s.low) < inside:
                return p
        return p

    def lock(self, path, wide, thick, tone=None, start=0.35, point=2.2):
        """path: (point, outwards). start: share of the width at the root; point: larger = blunter tip."""
        for _ in range(2):
            path = [path[0]] + [(tuple((a + 2 * b + c) / 4 for a, b, c in zip(path[k - 1][0], path[k][0], path[k + 1][0])), unit(plus(plus(path[k - 1][1], path[k + 1][1]), path[k][1], 2.0))) for k in range(1, len(path) - 1)] + [path[-1]]
        base, last = len(self.points), len(path) - 1
        tone = self.rng.uniform(0.30, 0.70) if tone is None else tone
        rings = []
        for k, (q, n) in enumerate(path):
            t = k / last
            along = unit(sub(path[min(k + 1, last)][0], path[max(k - 1, 0)][0]))
            side = unit(cross(along, n))
            out = unit(cross(side, along))
            much = (start + (1.0 - start) * smooth(0.0, 0.35, t)) * max(1.0 - t ** point, 0.0) ** 0.75 + 0.015
            for r in range(ROUND):
                a = math.tau * r / ROUND
                rings.append(plus(plus(q, side, 0.5 * wide * much * math.cos(a)), out, 0.5 * thick * much ** 0.7 * (math.sin(a) if math.sin(a) > 0 else 0.45 * math.sin(a))))
                self.uvs.append((abs(2.0 * r / ROUND - 1.0) if r else 1.0, t))
                self.tones.append((tone, t, 0.62 + 0.38 * smooth(-0.6, 0.6, math.sin(a))))
        faces = []
        for k in range(last):
            for r in range(ROUND):
                a, b = k * ROUND + r, k * ROUND + (r + 1) % ROUND
                faces += [(a, b, a + ROUND), (b, b + ROUND, a + ROUND)]
        normals = normals_of(rings, faces)
        middle = [path[k // ROUND][0] for k in range(len(rings))]
        turn = 1.0 if sum(sum(n[j] * (p[j] - m[j]) for j in range(3)) for n, p, m in zip(normals, rings, middle)) > 0 else -1.0
        self.points += rings
        self.normals += [tuple(c * turn for c in n) for n in normals]
        self.order += [tuple(base + i for i in f) for f in faces]

    def walk(self, start, way_at, long, high, step=0.009, floor=-9.0):
        """A path over the scalp: way_at(point, gone) = where the hair wants to go; high(t) = height over the skin."""
        s, p, gone, path, way = self.scalp, start, 0.0, [], None
        while gone <= long and p[1] > floor:
            t = gone / long
            if p[1] < self.lowest:
                # Below the neck it hangs freely.
                path.append((p, path[-1][1]))
                p = plus(p, (0.0, -1.0, 0.06), step)
                gone += step
                continue
            _, _, n, off = s.surface(p)
            hang = p[1] - s.eye < -0.012
            want = high(t)
            p = plus(p, n, (max(want, min(off, 0.030)) if hang else want) - off)
            path.append((p, n if n[1] > -0.2 else unit((n[0], -0.2, n[2]))))
            wish = unit(way_at(p, t))
            if not hang:
                wish = unit(sub(wish, tuple(c * sum(a * b for a, b in zip(wish, n)) for c in n)))
            way = wish if way is None else unit(plus(tuple(c * 0.5 for c in way), wish, 0.5))
            p = plus(p, way, step)
            gone += step
        return path

    def save(self, store, same=None):
        spots = [self.scalp.surface(p)[:2] for p in self.points]
        below = [tuple(sum(self.scalp.points[i][k] * w for i, w in zip(ids, shares)) for k in range(3)) for ids, shares in spots]
        return {"uvs": store.add(self.uvs), "order": store.add(self.order, "i"), "normals": store.add(self.normals), "tones": store.add(self.tones), "layer": 3,
            "where": store.add([ids if same is None else tuple(same[i] for i in ids) for ids, _ in spots], "i"), "shares": store.add([w for _, w in spots]), "off": store.add([sub(p, q) for p, q in zip(self.points, below)])}


def smooth_cap(hair, high, parting=None, waves=0.0030, turn=26.0):
    """The hair below the locks, combed from the parting to the sides."""
    eye = hair.scalp.eye

    def thick(p):
        if parting is None:
            return high
        return high - 0.010 * math.exp(-((p[0] - parting) / 0.006) ** 2) * smooth(0.05, 0.10, p[1] - eye) * smooth(0.06, 0.03, p[2])
    hair.cap(thick, lambda p: p[2] * turn + 12.0 * (p[1] - eye), lambda p: -p[1] * 6.0, waves)


def falling(scalp, parting=PARTING, floor=-0.088, tucked=0.0, front=True):
    """Parted; a few large locks fall to the height `floor` over the eyes. tucked: 1 = behind the ears. front: strands over the temples."""
    hair = Locks(scalp, 5)
    smooth_cap(hair, 0.011, parting)
    eye = scalp.eye

    def down(side, back):
        def way(p, t):
            up = p[1] - eye
            top = smooth(0.030, 0.105, up)
            behind = smooth(0.05, 0.10, p[2])
            return (side * (1.0 * top - 0.20 * smooth(0.0, -0.07, up) + 0.30 * smooth(0.78, 1.0, t)) * (1.0 - 0.6 * behind), -0.20 - 0.80 * (1.0 - top),
                    back * smooth(-0.03, 0.06, up) + 0.10 - 0.30 * smooth(0.6, 1.0, t) * (1.0 - behind) + 1.3 * tucked * smooth(0.06, 0.02, p[2]))
        return way

    def sweep(side):
        def way(p, t):
            done = smooth(0.030, 0.066, side * p[0])
            return side * (1.0 - done), -0.12 - 0.88 * done, 0.25 + 0.45 * done * (1.0 - t)
        return way

    for side in (-1.0, 1.0):
        reach = abs(side * 0.078 - parting)
        more = -0.088 - floor
        # Below, close together: they close the gaps.
        for k in range(4):
            a = math.pi * (0.42 + 0.18 * k)
            start = (side * 0.074 * math.sin(a), eye + 0.076, 0.018 - 0.088 * math.cos(a))
            hair.lock(hair.walk(start, down(side, 0.0), 0.150 + more, lambda t: 0.001 + 0.011 * smooth(0.0, 0.3, t), floor=eye + floor + 0.012), 0.060, 0.012, point=5.0, start=0.2)
        # The large ones that one sees: wide, one over the other, each with its own length.
        for z, back, end, wide in ((-0.046, 0.22, 0.016, 0.066), (-0.006, 0.12, -0.004, 0.076), (0.044, 0.10, 0.006, 0.078)):
            start = (parting + side * 0.012, eye + 0.12, z)
            hair.lock(hair.walk(start, down(side, back), reach + 0.150 + more, lambda t: 0.006 + 0.015 * smooth(0.0, 0.05 / (reach + 0.15 + more), t), floor=eye + floor + end), wide, 0.016, start=0.45, point=3.6)
        # In front they rise at the parting and sweep over the temple.
        for up, long, wide in ((0.026, 0.150, 0.036), (0.012, 0.128, 0.032), (0.001, 0.100, 0.022)) if front else ():
            begin = plus(hair.hairline(math.asin((parting + side * 0.004) / 0.085)), (0.0, up, 0.3 * up))
            hair.lock(hair.walk(begin, sweep(side), long + 0.35 * (reach - 0.06), lambda t: 0.004 + 0.013 * smooth(0.0, 0.25, t)), wide, 0.013, start=0.35, point=1.8)
    return hair


def whorl(hair, ends, count, wide, thick, twist=0.0, point=2.2, begin=0.004, seed=3, uneven=0.006):
    """Locks from the crown to all sides. ends(a): height over the eyes where they end; a = 0 ahead, pi / 2 at the right ear."""
    s, rng = hair.scalp, random.Random(seed)
    for row, share in ((0, 0.55), (1, 0.0)):
        for k in range(count):
            a = math.tau * (k + 0.5 * row) / count
            out = (math.sin(a), 0.0, -math.cos(a))
            start = plus((WHORL[0], s.eye + WHORL[1], WHORL[2]), out, begin + 0.045 * share)

            def way(p, t, a=a):
                b = a + twist * t
                return math.sin(b), -0.25 - 1.2 * smooth(0.06, 0.02, p[1] - s.eye), -math.cos(b)
            floor = s.eye + ends(a) + rng.uniform(-uneven, uneven) + 2.0 * uneven * share
            hair.lock(hair.walk(start, way, 0.200, lambda t: 0.005 + (0.010 + 0.003 * row) * smooth(0.0, 0.2, t), floor=floor), wide * rng.uniform(0.9, 1.1), thick, start=0.35, point=point)


def ahead_end(front, side, back):
    """Where locks end, by direction."""
    return lambda a: front + (side - front) * smooth(0.55, 1.15, abs(math.remainder(a, math.tau))) + (back - side) * smooth(1.6, 2.4, abs(math.remainder(a, math.tau)))


def short(scalp):
    hair = Locks(scalp, 3)
    smooth_cap(hair, 0.008)
    whorl(hair, ahead_end(0.052, 0.008, -0.050), 9, 0.050, 0.013, twist=0.7, point=1.9)
    return hair


def page(scalp):
    """Cut round the head at one height, a fringe over the forehead."""
    hair = Locks(scalp, 4)
    smooth_cap(hair, 0.010)
    whorl(hair, ahead_end(0.034, -0.066, -0.074), 15, 0.060, 0.012, point=18.0, uneven=0.002)
    return hair


def ring(scalp):
    """A friar: the crown is shaved."""
    hair = Locks(scalp, 6)
    hair.bare = lambda p: smooth(0.090, 0.076, p[1] - scalp.eye) if p[2] > -0.055 else smooth(0.084, 0.070, p[1] - scalp.eye)
    smooth_cap(hair, 0.011, waves=0.0040)
    ends = ahead_end(0.046, 0.002, -0.050)
    for k in range(20):
        a = math.tau * k / 20
        start = (0.055 * math.sin(a), scalp.eye + 0.080, 0.014 - 0.068 * math.cos(a))
        way = lambda p, t, a=a: (0.25 * math.sin(a + 0.5), -1.0, -0.25 * math.cos(a + 0.5))
        hair.lock(hair.walk(start, way, 0.150, lambda t: 0.002 + 0.011 * smooth(0.0, 0.3, t), floor=scalp.eye + ends(a)), 0.032, 0.012, start=0.5, point=2.6)
    return hair


def curls(scalp):
    hair = Locks(scalp, 7)
    smooth_cap(hair, 0.013, waves=0.0050)
    eye = scalp.eye
    # Curls sit evenly over the head: a spiral from the crown.
    for k in range(84):
        t = (k + 0.5) / 84
        a, up = k * 2.39996, 0.112 - 0.170 * t
        far = 0.080 * math.sqrt(max(1.0 - ((up - 0.02) / 0.105) ** 2, 0.02))
        q = (far * math.sin(a), eye + up, 0.014 - 1.15 * far * math.cos(a))
        ids, shares, n, off = scalp.surface(q)
        foot = plus(q, n, -off)
        if grown(foot, eye, scalp.low) < 0.40:
            continue
        side = unit(cross(n, (0.0, 1.0, 0.1)))
        up_way = unit(cross(side, n))
        path, spin = [], 1.0 if k % 2 else -1.0
        for i in range(10):
            b = hair.rng.uniform(-0.05, 0.05) + spin * math.tau * 0.85 * i / 9 + k
            r = 0.0125 * (1.0 - 0.45 * i / 9)
            path.append((plus(plus(plus(foot, n, 0.013 + 0.007 * i / 9), side, r * math.cos(b)), up_way, r * math.sin(b)), n))
        hair.lock(path, 0.0190, 0.0170, start=0.8, point=4.0)
    return hair


def gathered(scalp, crown=False, tail=False, loose=0.092):
    """Women: soft waves back into a knot or a plait, on request with a plait round the head; loose strands at the temples."""
    hair = Locks(scalp, 8)
    eye = scalp.eye

    def full(p):
        part = math.exp(-((p[0] - 0.008) / 0.006) ** 2) * smooth(0.045, 0.08, p[1] - eye) * smooth(0.02, -0.02, p[2])
        # Flat over the forehead, or it would look like the peak of a cap.
        return max(0.0045 + 0.0055 * smooth(-0.095, -0.035, p[2]) + 0.010 * smooth(-0.07, 0.02, p[2]) * smooth(-0.05, 0.03, p[1] - eye) * smooth(0.12, 0.06, p[1] - eye) - 0.009 * part, 0.0030)

    # Combed from the parting backwards into the knot, fuller over the ears.
    hair.cap(full, lambda p: math.atan2(p[0], p[1] - eye - KNOT[0] * smooth(-0.02, 0.10, p[2])) * 2.6, lambda p: p[2] * 6.0, 0.0026, ragged=0.07)
    knot = (0.0, eye + KNOT[0], KNOT[1] - 0.008)
    for side in (-1.0, 1.0):
        for a, long, wide in ((0.86, loose, 0.0085), (0.72, loose * 0.60, 0.0060)):
            way = lambda p, t, side=side: (side * (0.10 + 0.40 * smooth(0.60, 1.0, t)), -1.0, 0.42 * math.cos(t * math.pi * 1.5))
            hair.lock(hair.walk(plus(hair.hairline(side * a), (0.0, 0.016, 0.006)), way, long, lambda t: 0.002 + 0.007 * smooth(0.0, 0.3, t)), wide, 0.005, start=0.15, point=1.8)
    if crown:
        count, line_, long = 90, [], 0.0
        for i in range(count):
            a = math.tau * (1.06 * i / (count - 1) - 0.03)
            q = (0.080 * math.sin(a), eye + 0.070 - 0.030 * math.cos(a), 0.022 + 0.084 * math.cos(a))
            _, _, n, high = scalp.surface(q)
            line_.append((plus(q, n, full(q) + 0.0030 - high), n))
        plait(hair, line_, 0.0085, 0.0135)
    if tail:
        path = [((0.0, eye - 0.034 - 0.0042 * i, 0.100 + 0.020 * smooth(0, 10, i) - 0.012 * smooth(10, 40, i)), (0.0, 0.1, 1.0)) for i in range(70)]
        plait(hair, path, 0.0120, 0.0190, 0.75)
        return hair
    # The knot: one thick lock wound up.
    for turn in range(2):
        path = []
        for i in range(34):
            a, t = math.tau * 1.4 * i / 33 + turn * math.pi, i / 33
            far = KNOT[2] * (1.0 - 0.78 * t)
            out = unit((math.cos(a) * 0.6, math.sin(a) * 0.6, 0.8))
            path.append((plus(knot, (math.cos(a) * far, math.sin(a) * far, 0.004 + 0.022 * t)), out))
        hair.lock(path, 0.024, 0.024, start=0.8, point=6.0)
    return hair


def plait(hair, middle, half, wide, end=1.0):
    """Three strands along a line of (point, outwards). end: how thick it still is at its end."""
    count = len(middle)
    long = sum(math.dist(a[0], b[0]) for a, b in zip(middle, middle[1:]))
    for strand in range(3):
        path = []
        for i, (q, n) in enumerate(middle):
            ahead = unit(sub(middle[min(i + 1, count - 1)][0], middle[max(i - 1, 0)][0]))
            side = unit(cross(n, ahead))
            a = math.tau * strand / 3 + i / (count - 1) * long / (half * 2.5) * math.pi
            thin = 1.0 - (1.0 - end) * i / (count - 1)
            path.append((plus(plus(q, side, half * thin * math.sin(a)), n, half * 0.5 * thin * math.sin(2 * a)), n))
        hair.lock(path, wide, wide * 0.93, tone=0.40 + 0.1 * strand, start=0.9, point=30.0 if end == 1.0 else 9.0)


# Who is the model for every style, and how it is made.
STYLES = {
    "wavy": ("player", falling),
    "short": ("player", short),
    "curls": ("player", curls),
    "page": ("player", page),
    "ring": ("player", ring),
    "parted": ("player", lambda on: falling(on, 0.003, -0.122)),
    "jaw": ("player", lambda on: falling(on, 0.010, -0.074)),
    "long": ("woman_1", lambda on: falling(on, 0.004, -0.300, tucked=1.0)),
    "tied": ("woman_1", gathered),
    "tail": ("woman_1", lambda on: gathered(on, tail=True)),
    "crown": ("woman_1", lambda on: gathered(on, crown=True)),
}


def beard(head, kind):
    """A beard as one soft form with a few large waves, thick where the skin has the most."""
    skin = head.first
    points = [head.points[i] for i in skin]
    triangles = [tuple(head.same[i] for i in t) for t in head.order if not any(head.inside[i] for i in t)]
    triangles = [t for t in triangles if len(set(t)) == 3]
    on = Scalp(points, normals_of(points, triangles), triangles, head.pupil[1])
    on.low = 0.0
    mouth = head.middle
    hair = Locks(on, 9)
    dense = []
    for i, p in zip(skin, points):
        much = min(head.colors[i][1] * 1.6, 1.0) if p[2] < 0.03 else 0.0
        # It thins out towards the ear instead of climbing to the eye.
        top = -0.046 + 0.046 * smooth(-0.045, 0.004, p[2])
        much *= smooth(top + 0.012, top - 0.020, p[1] - on.eye) if abs(p[0]) > 0.036 else 1.0
        much *= smooth(0.036, 0.010, p[2])
        lip = head.lip_place[i]
        # Free lips.
        much *= smooth(0.80, 1.10, math.hypot(lip[0], lip[1] * 0.9)) if abs(lip[0]) < 3.0 and p[2] < -0.05 else 1.0
        upper = p[1] > mouth and abs(p[0]) < 0.036
        dense.append(much if kind != "moustache" else much * smooth(mouth - 0.004, mouth + 0.002, p[1]) * smooth(0.040, 0.030, abs(p[0])) if upper or p[1] > mouth - 0.004 else 0.0)
    high = {"short": 0.0055, "long": 0.011, "moustache": 0.0060}[kind]
    hair.cap(lambda p: high * (0.30 + 0.70 * smooth(-0.025, -0.080, p[1] - on.eye)), lambda p: p[0] * 70.0, lambda p: -p[1] * 8.0, high * 0.35, edge=0.30, dense=dense)
    if kind == "long":
        chin = min((p for p in points if abs(p[0]) < 0.004 and -0.125 < p[1] - on.eye < -0.085), key=lambda p: p[2])
        for x, long, wide in ((-0.030, 0.045, 0.026), (0.030, 0.045, 0.026), (-0.014, 0.062, 0.028), (0.014, 0.064, 0.028), (0.0, 0.074, 0.026)):
            start = (x, chin[1] + 0.012, chin[2] + 0.020 * (abs(x) / 0.03) ** 1.5 + 0.002)
            path = [((x * (1.0 - 0.55 * t), start[1] - long * t, start[2] - 0.006 * math.sin(math.pi * t)), unit((x * 8.0, 0.1, -1.0))) for t in (k / 8 for k in range(9))]
            hair.lock(path, wide, 0.018, start=0.8, point=2.2)
    return hair
