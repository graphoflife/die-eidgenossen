"""Hair of the painted heads: where it grows, single locks and plaits. The styles: combed_hair.py, combed_more.py."""

import math
import random

from people.locks import FRONT, add as plus, cross, line, smooth, sub, unit
from people.numbers import normals_of

# The knot at the nape: height over the eyes, depth, radius.
KNOT = (-0.030, 0.112, 0.030)
ROUND = 8
# The hair ends below at this height over the eyes, by depth; round the ear it leaves an oval free: height, depth, half sizes.
BELOW = [(-0.100, -0.024), (0.000, -0.030), (0.045, -0.046), (0.070, -0.074), (0.120, -0.084)]
EAR = (-0.016, 0.018, 0.031, 0.020)
SOFT = 0.042
# How fast the hair gets dense round the ear.
NARROW = 1.0
# All these lines were measured before the ear came ahead by so much.
AHEAD = 0.013
# How much higher the hairline is in the middle of the forehead, and over what width it falls to the temples, metres.
ARCH = (0.0, 0.034)


def forward(z):
    """How much a place of the head comes ahead with the ear, 0 to 1."""
    return smooth(-0.058, 0.004, z) * smooth(0.100, 0.030, z)


def grown(p, eye, low=0.008):
    """0 = skin, 1 = full hair, with a calm hairline. low: so much lower than usual, and further forward at the temples."""
    up, z = p[1] - eye, p[2]
    z += AHEAD * forward(z + AHEAD * forward(z)) + low * smooth(0.055, 0.02, up)
    ahead_up = up + low * smooth(0.0, 0.035, up) - ARCH[0] * math.exp(-(p[0] / ARCH[1]) ** 2)
    ahead = 1.0 if ahead_up > 0.074 else z - line(FRONT, min(ahead_up, 0.069))
    free = 1.0
    if abs(p[0]) > 0.045:
        free = (math.hypot((up - EAR[0]) / EAR[2], (z - EAR[1]) / EAR[3]) - 1.0) * EAR[3] * NARROW
    return smooth(-0.004, SOFT, min(ahead, up - line(BELOW, z), free))


class Locks:
    """Hair as solid locks: closed forms that run to a point."""

    def __init__(self, scalp, seed):
        self.scalp, self.rng = scalp, random.Random(seed)
        self.points, self.normals, self.uvs, self.tones, self.order = [], [], [], [], []
        self.bare = lambda p: 1.0
        self.layer = 3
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
        return {"uvs": store.add(self.uvs), "order": store.add(self.order, "i"), "normals": store.add(self.normals), "tones": store.add(self.tones), "layer": self.layer,
            "where": store.add([ids if same is None else tuple(same[i] for i in ids) for ids, _ in spots], "i"), "shares": store.add([w for _, w in spots]), "off": store.add([sub(p, q) for p, q in zip(self.points, below)])}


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
