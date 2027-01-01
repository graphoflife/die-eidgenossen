"""Hair as one soft combed surface: no single plates. A sheet runs from the parting or the whorl to the tips, with a few broad
waves; it sinks into the skin at its edges. The fine strands are painted by include/hair.gdshaderinc (layer 4)."""

import math
import random

from people.locks import cross, smooth, sub, unit, add as plus
from people.painted_hair import KNOT, ROUND, Locks, plait

LAYER = 4
# How often the sheet is smoothed across the strands.
CALM = 4
# So deep it goes below the skin at its edges, metres.
SUNK = 0.0016
# From so far below the eyes hair hangs beside the neck.
FREE = 0.095
WHORL = (0.010, 0.128, 0.040)


def between(guides, u):
    """A smooth curve through values at equal distances, u from 0 to 1."""
    x = min(max(u, 0.0), 1.0) * (len(guides) - 1)
    k = min(int(x), len(guides) - 2)
    t = x - k
    a, b, c, d = (guides[min(max(k + i, 0), len(guides) - 1)] for i in (-1, 0, 1, 2))
    return tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3) for p, q, r, s in zip(a, b, c, d))


def even(path, count):
    """The same way with corners at equal distances."""
    far = [0.0]
    for a, b in zip(path, path[1:]):
        far.append(far[-1] + math.dist(a, b))
    result, k = [], 0
    for i in range(count):
        want = far[-1] * i / (count - 1)
        while k < len(path) - 2 and far[k + 1] < want:
            k += 1
        t = (want - far[k]) / max(far[k + 1] - far[k], 1e-9)
        result.append(tuple(a + (b - a) * t for a, b in zip(path[k], path[k + 1])))
    return result, far[-1]


def waves(count, seed, uneven=0.45):
    """Broad strands of unequal width. Returns wave(u): height 0 to 1, valleys soft; they run together towards the tips."""
    rng = random.Random(seed)
    edges = [0.0]
    for _ in range(count):
        edges.append(edges[-1] + 1.0 + rng.uniform(-uneven, uneven))
    edges = [e / edges[-1] for e in edges]
    tall = [rng.uniform(0.55, 1.0) for _ in range(count)]

    def wave(u):
        u = min(max(u, 0.0), 0.999999)
        k = max(i for i in range(count) if edges[i] <= u)
        x = 2.0 * (u - edges[k]) / (edges[k + 1] - edges[k]) - 1.0
        return tall[k] * (1.0 - x * x) ** 0.8, x, k
    return wave


def sheet(hair, strand, high, columns, rows, wave, deep, ring=False, parting=None, fade=None, free=False, soft_root=False):
    """strand(u): the way of one strand over the head as points, root to tip. high(u, v): thickness over the skin.
    deep(v): height of the waves. ring: the last strand is the first one again.
    parting(u): how clearly skin shows at the root; fade(u): over which share of the length the tips run out.
    free: the points are already in their place, nothing is laid on the skin.
    soft_root: it begins in thin strands, for a hairline from which the hair is combed back."""
    scalp, hair.layer = hair.scalp, LAYER
    grid, long = [], []
    for c in range(columns + 1):
        points, far = even(strand(c / columns), rows + 1)
        grid.append(points)
        long.append(far)
    if ring:
        grid[-1], long[-1] = list(grid[0]), long[0]
    laid, out = [], []
    for c, column in enumerate(grid):
        u = c / columns
        one, normals = [], []
        for r, p in enumerate(column):
            _, _, n, off = scalp.surface(p)
            if free:
                one.append(p)
                normals.append(unit(sub(p, free)))
                continue
            if p[1] < scalp.eye - FREE:
                one.append(p)
                normals.append(unit((p[0], 0.0, p[2])))
                continue
            want = high(u, r / rows)
            # Below the ear it hangs free, never closer than it is thick.
            one.append(plus(p, n, want + max(off - want, 0.0) * smooth(0.050, 0.010, p[1] - scalp.eye) - off))
            normals.append(n)
        laid.append(one)
        out.append(normals)
    last = columns if ring else columns + 1

    def side(c, step):
        return (c + step) % columns if ring else min(max(c + step, 0), columns)
    for _ in range(CALM):
        laid = [[tuple(0.5 * m + 0.25 * (a + b) for m, a, b in zip(laid[c][r], laid[side(c, -1)][r], laid[side(c, 1)][r])) if ring or 0 < c < columns else laid[c][r] for r in range(rows + 1)] for c in range(last)]
    if ring:
        laid.append(list(laid[0]))

    # At the whorl all strands meet: the normal of the skin, turned like the sheet.
    k = columns // 2
    lean = 1.0 if sum(x * y for x, y in zip(cross(sub(laid[k + 1][rows // 2], laid[k - 1][rows // 2]), sub(laid[k][rows // 2 + 1], laid[k][rows // 2 - 1])), out[k][rows // 2])) > 0.0 else -1.0

    def normals_of_grid():
        result = []
        for c in range(columns + 1):
            for r in range(rows + 1):
                a, b = laid[side(c if c < columns or not ring else 0, -1)][r], laid[side(c if c < columns or not ring else 0, 1)][r]
                d, e = laid[c][max(r - 1, 0)], laid[c][min(r + 1, rows)]
                n = cross(sub(b, a), sub(e, d))
                if sum(x * x for x in n) < 1e-16:
                    n = tuple(x * lean for x in out[c][r])
                result.append(unit(n))
        # One side of the whole sheet is the outer one, also where it rolls in.
        turn = 1.0 if sum(sum(x * y for x, y in zip(n, o)) for n, o in zip(result, (n for one in out for n in one))) > 0.0 else -1.0
        return [tuple(turn * x for x in n) for n in result]
    calm = normals_of_grid()
    shades = []
    for c in range(columns + 1):
        for r in range(rows + 1):
            v = r / rows
            rise, _, _ = wave(c / columns)
            laid[c][r] = plus(laid[c][r], calm[c * (rows + 1) + r], deep(c / columns, v) * (rise - 0.55))
            shades.append(rise)
    base = len(hair.points)
    normals = normals_of_grid()
    for c in range(columns + 1):
        for r in range(rows + 1):
            i, v = c * (rows + 1) + r, r / rows
            hair.points.append(laid[c][r])
            # Half of the waves in the light: soft, no ribs.
            n = unit(plus(normals[i], calm[i], 0.8))
            # The rolled edge takes the light of the hair beside it, or it shines as a pale seam.
            rim = 0.0 if ring else 0.85 * smooth(0.30, 0.08, c / columns)
            hair.normals.append(unit(plus(tuple(x * (1.0 - rim) for x in n), out[c][r], rim)))
            hair.uvs.append((c / columns * columns * 0.0042, v * long[c]))
            hair.tones.append((0.0 if soft_root else 0.5 + 0.5 * (parting(c / columns) if parting else 0.0), 1.0 - (1.0 - v) * min(0.30 / (fade(c / columns) if fade else 0.30), 6.0), (0.60 + 0.40 * smooth(0.0, 0.55, shades[i]) if v > 0.04 else 0.9) * (1.0 - 0.35 * rim * smooth(0.25, 0.45, v))))
    for c in range(columns):
        for r in range(rows):
            a = base + c * (rows + 1) + r
            b = a + rows + 1
            hair.order += [(a, b, a + 1), (b, b + 1, a + 1)] if lean > 0.0 else [(a, a + 1, b), (b, a + 1, b + 1)]


def loose(hair, side, way, wide):
    """One soft strand beside the face, a closed form. way: aside, over the eyes, back."""
    eye, path = hair.scalp.eye, []
    for i in range(29):
        t = i / 28
        p = between(way, t)
        q = (side * p[0], eye + p[1], p[2] + 0.004 * math.sin(t * 9.0) * t)
        _, _, n, off = hair.scalp.surface(q)
        path.append((plus(q, n, max(-0.0060 + 0.0125 * smooth(0.0, 0.40, t), off * smooth(0.3, 0.7, t)) - off), unit((side, 0.0, -0.25))))
    hair.lock(path, wide, 0.0075, start=0.8, point=2.0)


def short(scalp):
    """Short hair of a man: from the whorl to all sides, a soft fringe swept aside, close round the ears."""
    hair = Combed(scalp, 3)
    eye = scalp.eye
    # Half way round the head, a = 0 ahead, pi behind: height of the tips over the eyes.
    ends = [(0.0, 0.052), (0.50, 0.056), (0.86, 0.050), (1.06, 0.022), (1.24, -0.012), (1.42, -0.012), (1.60, 0.010), (1.90, -0.004), (2.20, -0.054), (math.pi, -0.076)]

    def end(a):
        a = abs(math.remainder(a, math.tau))
        for (x, y), (z, w) in zip(ends, ends[1:]):
            if a <= z:
                t = (a - x) / (z - x)
                return y + (w - y) * t * t * (3 - 2 * t)
        return ends[-1][1]
    strands = waves(13, 5)

    def strand(u):
        a = math.tau * u
        ahead = smooth(1.3, 0.3, abs(math.remainder(a, math.tau)))
        b = a - 0.62 * ahead
        _, x, _ = strands(u)
        up = end(b) + 0.014 * x * x * (0.20 + ahead) + 0.012 * ahead * math.sin(1.6 * math.remainder(b, math.tau))
        q = (0.090 * math.sin(b), eye + up, 0.015 - 0.105 * math.cos(b))
        start = (WHORL[0] + 0.0004 * math.sin(a), eye + WHORL[1], WHORL[2] - 0.0004 * math.cos(a))
        high = (0.066 * math.sin(a + 0.10) + 0.004, eye + 0.098, 0.022 - 0.080 * math.cos(a + 0.10))
        path = []
        for i in range(25):
            t = i / 24
            p = tuple((1 - t) ** 2 * x0 + 2 * t * (1 - t) * (1.55 * x1 - 0.275 * (x0 + x2)) + t * t * x2 for x0, x1, x2 in zip(start, high, q))
            _, _, n, off = scalp.surface(p)
            path.append(plus(p, n, -off))
        return path

    def high(u, v):
        a = abs(math.remainder(math.tau * u, math.tau))
        top = 0.0135 + 0.0110 * smooth(1.4, 0.2, a) * math.sin(math.pi * min(v / 0.9, 1.0))
        low = 0.0085 + 0.0060 * smooth(1.1, 0.4, a) - 0.0030 * smooth(0.9, 1.3, a) * smooth(2.4, 1.9, a)
        tip = 0.0006 * smooth(1.2, 0.5, a)
        body = top + (low - top) * smooth(0.25, 0.75, v)
        return body * (1.0 - smooth(0.66, 1.0, v)) + tip * smooth(0.66, 1.0, v) - (2.0 * SUNK + 0.004 * smooth(2.0, 2.8, a)) * smooth(0.86, 1.0, v) * smooth(0.5, 1.2, a)
    sheet(hair, strand, high, 136, 22, lambda u: strands(u), lambda u, v: (0.0050 + 0.0035 * smooth(1.4, 0.6, abs(math.remainder(math.tau * u, math.tau)))) * smooth(0.02, 0.35, v) * smooth(0.98, 0.68, v), ring=True,
        fade=lambda u: 0.30 + 0.30 * smooth(0.95, 1.20, abs(math.remainder(math.tau * u, math.tau))) * smooth(2.0, 1.7, abs(math.remainder(math.tau * u, math.tau))))
    return hair


class Combed(Locks):
    """Also its single strands, for plaits, are painted like the sheet."""

    def lock(self, path, wide, thick, tone=None, start=0.35, point=2.2):
        base = len(self.points)
        super().lock(path, wide, thick, tone, start, point)
        far = sum(math.dist(a[0], b[0]) for a, b in zip(path, path[1:]))
        for i in range(base, len(self.points)):
            (x, v), light = self.uvs[i], self.tones[i][2]
            self.uvs[i] = (x * wide * 1.4 + 0.013 * (base % 97), v * far)
            self.tones[i] = (0.5, 0.70 * v, 0.45 + 0.55 * light)


def edge_of(hair):
    """The hairline as a calm curve: the middle of neighbouring places, no steps."""
    def edge(a, up=0.0):
        near = [hair.hairline(a + 0.05 * k, 0.10) for k in range(-3, 4)]
        p = tuple(sum(q[k] for q in near) / len(near) for k in range(3))
        return max(p[0], 0.0) * smooth(0.0, 0.06, a), p[1] - hair.scalp.eye + up, p[2] + 0.6 * up
    return edge


def curtain(hair, side, guides, high, strands, deep, columns, rows, swing=0.0055, shift=0.0, uneven=0.022, **more):
    """One side of parted hair. guides: single strands from the forehead to the middle of the back: aside, over the eyes, back.
    shift: the parting lies so far to the right."""
    eye = hair.scalp.eye

    def strand(u):
        ways = [between([g[k] for g in guides], u) for k in range(len(guides[0]))]
        _, x, _ = strands(u)
        path = []
        for i in range(41):
            t = i / 40
            p = between(ways, t)
            w = swing * smooth(0.45, 0.70, t) * math.sin(t * 13.0 + 1.5 * u)
            # At the parting both sides overlap a little: no gap.
            path.append((side * (p[0] + w - 0.0012 * smooth(0.03, 0.0, t)) + shift * smooth(0.30, 0.0, t) * smooth(1.0, 0.75, u), eye + p[1] + uneven * x * x * t ** 6, p[2] + 0.6 * w))
        return path
    sheet(hair, strand, high, columns, rows, strands, deep, **more)


def long(scalp):
    """Long hair of a woman: parted in the middle, over the tips of the ears, soft down the back, some of it beside the face."""
    hair = Combed(scalp, 5)
    edge = edge_of(hair)
    guides = [
        [edge(0.02), edge(0.40), edge(0.70), edge(0.92), (0.083, 0.024, -0.010), (0.088, 0.000, 0.012), (0.080, -0.042, 0.034), (0.070, -0.105, 0.050), (0.066, -0.175, 0.050), (0.056, -0.240, 0.048)],
        [edge(0.02, 0.014), edge(0.40, 0.014), edge(0.70, 0.014), edge(0.92, 0.014), (0.084, 0.038, 0.002), (0.090, 0.012, 0.026), (0.084, -0.036, 0.046), (0.074, -0.105, 0.054), (0.073, -0.180, 0.048), (0.063, -0.250, 0.045)],
        [(0.0, 0.106, -0.052), (0.026, 0.101, -0.054), (0.050, 0.085, -0.046), (0.070, 0.066, -0.026), (0.082, 0.053, 0.010), (0.087, 0.012, 0.038), (0.079, -0.045, 0.058), (0.072, -0.115, 0.066), (0.070, -0.181, 0.060), (0.060, -0.250, 0.052)],
        [(0.0, 0.120, -0.022), (0.030, 0.114, -0.024), (0.056, 0.095, -0.018), (0.074, 0.072, 0.000), (0.081, 0.049, 0.030), (0.083, 0.002, 0.050), (0.074, -0.052, 0.070), (0.066, -0.120, 0.078), (0.063, -0.186, 0.072), (0.053, -0.258, 0.066)],
        [(0.0, 0.130, 0.012), (0.030, 0.124, 0.016), (0.055, 0.104, 0.028), (0.071, 0.074, 0.044), (0.078, 0.038, 0.060), (0.076, -0.004, 0.074), (0.066, -0.058, 0.086), (0.055, -0.125, 0.092), (0.050, -0.191, 0.086), (0.042, -0.264, 0.080)],
        [(0.0, 0.130, 0.036), (0.022, 0.122, 0.058), (0.038, 0.101, 0.082), (0.047, 0.070, 0.100), (0.050, 0.034, 0.109), (0.047, -0.008, 0.110), (0.039, -0.062, 0.104), (0.032, -0.128, 0.102), (0.028, -0.194, 0.096), (0.023, -0.268, 0.089)],
        [(0.0, 0.130, 0.044), (0.0, 0.119, 0.076), (0.0, 0.096, 0.104), (0.0, 0.064, 0.119), (0.0, 0.028, 0.125), (0.0, -0.012, 0.121), (0.0, -0.064, 0.110), (0.0, -0.130, 0.106), (0.0, -0.196, 0.100), (0.0, -0.270, 0.092)]]

    def high(u, v):
        body = 0.0150 - 0.0080 * smooth(0.18, 0.40, v) + 0.0050 * smooth(0.55, 0.75, v)
        # In front it lies on the forehead without a step, at the temples it is full at once.
        return body * (0.02 + 0.98 * smooth(0.0, 0.26 - 0.14 * smooth(0.15, 0.40, v), u)) - SUNK * smooth(0.05, 0.0, u) * smooth(0.45, 0.30, v)
    for side in (1.0, -1.0):
        curtain(hair, side, guides, high, waves(9, 11), lambda u, v: 0.0070 * smooth(0.03, 0.30, v) * smooth(0.12, 0.30, u) * smooth(1.0, 0.90, u), 76, 34,
            parting=lambda u: smooth(0.70, 0.50, u))
        loose(hair, side, [(0.060, 0.064, -0.056), (0.070, 0.050, -0.050), (0.078, 0.032, -0.044), (0.083, -0.012, -0.032), (0.077, -0.055, -0.038), (0.069, -0.098, -0.046), (0.067, -0.140, -0.040)], 0.026)
    return hair


def parted(scalp, shift=0.003, floor=-0.122, swing=0.0035, deep=0.0085):
    """Hair of a man that falls from a parting over the ears to the height `floor`; its ends turn in a little. swing, deep: how wavy."""
    hair = Combed(scalp, 5)
    edge = edge_of(hair)
    low = floor

    def down(top, x, z, turn=0.010):
        """From the height of the eyes to the ends."""
        return top + [(x, 0.55 * low, z), (x - 0.25 * turn, 0.80 * low, z), (x - turn, low, z - 0.2 * turn)]
    guides = [
        down([edge(0.02), edge(0.40), edge(0.68), (0.075, 0.040, -0.044), (0.083, 0.004, -0.030)], 0.084, -0.022),
        down([edge(0.02, 0.014), edge(0.40, 0.014), edge(0.68, 0.014), (0.079, 0.046, -0.028), (0.089, 0.006, -0.012)], 0.091, -0.004),
        down([(0.0, 0.106, -0.052), (0.030, 0.100, -0.050), (0.058, 0.080, -0.038), (0.081, 0.046, -0.008), (0.091, 0.004, 0.012)], 0.092, 0.018),
        down([(0.0, 0.122, -0.018), (0.034, 0.113, -0.014), (0.062, 0.090, -0.002), (0.082, 0.050, 0.018), (0.089, 0.002, 0.036)], 0.086, 0.042),
        down([(0.0, 0.130, 0.014), (0.034, 0.121, 0.022), (0.060, 0.096, 0.038), (0.075, 0.052, 0.058), (0.078, 0.000, 0.070)], 0.070, 0.074),
        down([(0.0, 0.130, 0.036), (0.024, 0.120, 0.062), (0.040, 0.095, 0.088), (0.048, 0.050, 0.108), (0.047, -0.002, 0.109)], 0.040, 0.094),
        down([(0.0, 0.130, 0.044), (0.0, 0.117, 0.080), (0.0, 0.090, 0.108), (0.0, 0.046, 0.123), (0.0, -0.004, 0.119)], 0.0, 0.100, 0.0)]

    def high(u, v):
        body = 0.0150 - 0.0030 * smooth(0.14, 0.40, v) + 0.0030 * smooth(0.45, 0.65, v)
        return body * (0.02 + 0.98 * smooth(0.0, 0.26 - 0.14 * smooth(0.15, 0.40, v), u)) - SUNK * smooth(0.05, 0.0, u) * smooth(0.40, 0.25, v)
    for side in (1.0, -1.0):
        curtain(hair, side, guides, high, waves(8, 21 + int(side)), lambda u, v: deep * smooth(0.03, 0.30, v) * smooth(0.08, 0.22, u) * smooth(1.0, 0.90, u), 70, 30, swing=swing,
            shift=shift, uneven=0.016, parting=lambda u: smooth(0.70, 0.50, u))
    return hair


def gathered(scalp, crown=False, tail=False):
    """Women: softly combed back into a knot or a plait, on request with a plait round the head."""
    hair = Combed(scalp, 8)
    edge, eye = edge_of(hair), scalp.eye
    # From the hairline all round to the knot: over the head, the temple, the ear, and up from the nape.
    guides = [
        [edge(0.0, -0.005), (0.0, 0.108, -0.045), (0.0, 0.128, 0.000), (0.0, 0.124, 0.045), (0.0, 0.095, 0.095), (0.0, 0.045, 0.120), (0.0, 0.000, 0.122), (0.0, -0.026, 0.124)],
        [edge(0.45, -0.005), (0.040, 0.094, -0.042), (0.050, 0.105, 0.000), (0.050, 0.099, 0.045), (0.043, 0.070, 0.090), (0.027, 0.030, 0.113), (0.012, -0.006, 0.121), (0.004, -0.025, 0.124)],
        [edge(0.85, -0.004), (0.069, 0.060, -0.030), (0.077, 0.060, 0.004), (0.076, 0.050, 0.042), (0.062, 0.030, 0.078), (0.038, 0.006, 0.105), (0.018, -0.016, 0.118), (0.006, -0.027, 0.123)],
        [(0.077, -0.012, -0.013), (0.079, 0.016, -0.010), (0.081, 0.028, 0.012), (0.078, 0.022, 0.040), (0.064, 0.006, 0.074), (0.040, -0.011, 0.101), (0.019, -0.023, 0.116), (0.006, -0.029, 0.123)],
        [(0.075, -0.004, 0.034), (0.072, -0.006, 0.046), (0.065, -0.012, 0.062), (0.055, -0.018, 0.077), (0.043, -0.023, 0.092), (0.028, -0.027, 0.106), (0.015, -0.030, 0.116), (0.005, -0.031, 0.122)],
        [(0.050, -0.048, 0.064), (0.045, -0.049, 0.073), (0.038, -0.051, 0.083), (0.031, -0.046, 0.092), (0.024, -0.042, 0.101), (0.016, -0.038, 0.110), (0.009, -0.034, 0.118), (0.003, -0.032, 0.122)],
        [(0.0, -0.068, 0.090), (0.0, -0.065, 0.094), (0.0, -0.062, 0.098), (0.0, -0.055, 0.104), (0.0, -0.049, 0.109), (0.0, -0.043, 0.114), (0.0, -0.037, 0.119), (0.0, -0.033, 0.122)]]

    def high(u, v):
        top = smooth(0.62, 0.30, u)
        body = 0.0060 + 0.0085 * top * smooth(1.0, 0.7, v)
        return body * smooth(0.0, 0.12 + 0.14 * top, v) ** 0.8 - SUNK * smooth(0.012, 0.0, v)
    for side in (1.0, -1.0):
        curtain(hair, side, guides, high, waves(10, 14), lambda u, v: 0.0050 * smooth(0.05, 0.30, v) * smooth(1.0, 0.8, v) * smooth(0.0, 0.06, u) * smooth(1.0, 0.94, u), 72, 24, swing=0.0, uneven=0.0,
            fade=lambda u: 0.05, soft_root=True)
    if crown:
        count, middle = 90, []
        for i in range(count):
            a = math.tau * (1.06 * i / (count - 1) - 0.03)
            q = (0.080 * math.sin(a), eye + 0.070 - 0.030 * math.cos(a), 0.022 + 0.084 * math.cos(a))
            _, _, n, off = scalp.surface(q)
            middle.append((plus(q, n, 0.0165 - off), n))
        plait(hair, middle, 0.0068, 0.0110)
    if tail:
        path = [((0.0, eye - 0.034 - 0.0042 * i, 0.104 + 0.020 * smooth(0, 10, i) - 0.012 * smooth(10, 40, i)), (0.0, 0.1, 1.0)) for i in range(70)]
        plait(hair, path, 0.0120, 0.0190, 0.75)
        return hair
    # The knot: one round form, its strands wound to the middle.
    at = (0.0, eye + KNOT[0], KNOT[1] + 0.022)
    turns = waves(5, 2)

    def wound(u):
        path = []
        for i in range(25):
            t = i / 24
            a, down = math.tau * u + 2.6 * t, math.pi * (0.80 * (1.0 - t))
            path.append((at[0] + 0.033 * math.sin(down) * math.sin(a), at[1] + 0.030 * math.sin(down) * math.cos(a), at[2] + 0.024 * math.cos(down)))
        return path
    sheet(hair, wound, lambda u, v: 0.0, 40, 18, turns, lambda u, v: 0.0065 * smooth(1.0, 0.75, v), ring=True, fade=lambda u: 0.05, free=at)
    return hair
