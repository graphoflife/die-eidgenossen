"""Hair as in an animated film: a few large soft clumps, one clean outline with a thick rounded rim, no single strands.
A style is made of shells (from a whorl to all sides, or from a parting to one side) and solid locks (painted_hair.Locks)."""

import math

from people.combed_hair import FREE, WHORL, between, edge_of, even
from people.locks import add as plus, cross, smooth, sub, unit
from people.numbers import normals_of
from people.painted_hair import Locks

LAYER = 5
# So deep a closed rim goes below the skin, metres.
SUNK = 0.0020
# Corners across one clump, from valley to valley, and along it, close together at the rounded tip.
ACROSS = (-1.0, -0.62, -0.20, 0.25, 0.65)
ALONG = (0.0, 0.10, 0.20, 0.30, 0.41, 0.52, 0.63, 0.74, 0.85, 0.94, 1.0)
# The same for hair from a parting: closer over the bend of the head.
FALLING = (0.0, 0.06, 0.12, 0.18, 0.24, 0.30, 0.37, 0.45, 0.55, 0.68, 0.82, 0.94, 1.0)
# Never thinner than this, or the skin would come through between two corners, metres.
LEAST = 0.0032
# A round edge on bare skin begins so deep under it, metres.
EDGE = 0.004
# The normals come from a net that is finer by this much: they are smooth where the drawn net is coarse.
FINE = 2
# Every edge is a half round: it stands out so far in its middle, and hanging hair is closed so deep towards the neck, metres.
BULGE = 0.0045
CLOSED = 0.034
# Corners over the round of an edge.
RIM = 3
# So often the way of falling hair is smoothed: no corner where it leaves the forehead.
CALM = 16
# Falling hair is cut round at its lower front corner: so much shorter there, metres, and so far back, share of its breadth.
CORNER = 0.016
CORNER_WIDE = 0.16


class Simple(Locks):
    def __init__(self, scalp, seed):
        super().__init__(scalp, seed)
        self.layer = LAYER

    def save(self, store, *more):
        """The first tone says how far a place looks away from the head: 0 = towards it, 1 = outwards. The shader needs no shadow map there."""
        middle = (0.0, self.scalp.eye + 0.02, 0.015)
        # A beard (it hangs on given corners) lies in front: all of it looks outwards.
        self.tones = [(1.0 if more else t[0] * (0.5 + 0.5 * sum(a * b for a, b in zip(n, unit(sub(p, middle))))), t[1], t[2]) for p, n, t in zip(self.points, self.normals, self.tones)]
        return super().save(store, *more)

    def lock(self, path, wide, thick, tone=None, start=0.35, point=2.2):
        base, before = len(self.points), len(self.order)
        super().lock(path, wide, thick, 0.5, start, point)
        # All faces look outwards, or the lock would show its dark inner side.
        for k in range(before, len(self.order)):
            a, b, c = self.order[k]
            m = cross(sub(self.points[b], self.points[a]), sub(self.points[c], self.points[a]))
            if sum(x * y for x, y in zip(m, plus(plus(self.normals[a], self.normals[b]), self.normals[c]))) < 0.0:
                self.order[k] = (a, c, b)
        for i in range(base, len(self.points)):
            self.tones[i] = (1.0, 0.4 * self.uvs[i][1], 0.55 + 0.45 * self.tones[i][2])


def pillow(x):
    """Height of a clump at x from -1 to 1: round, a little fuller on one side like a tile over the next."""
    return max(1.0 - abs(x + 0.18 * (1.0 - x * x)) ** 2.4, 0.0)


def finer(steps):
    """The same numbers with FINE - 1 more between each two."""
    return [a + (b - a) * i / FINE for a, b in zip(steps, steps[1:]) for i in range(FINE)] + [steps[-1]]


def closing(p, n, inner, off, eye):
    """Where the round of an edge ends inside: in the skin, or for hanging hair somewhere towards the neck; how far the round stands out; 1 = hangs."""
    hangs = smooth(0.35 * FREE, 0.80 * FREE, eye - p[1]) * smooth(0.004, 0.012, off)
    way = unit(tuple(a + (b - a) * hangs for a, b in zip(inner, n)))
    return plus(p, way, -min(off + SUNK, CLOSED)), min(BULGE, 0.6 * max(off, 0.0)), hangs


def calmer(path, times):
    """The same way without kinks; both ends stay."""
    for _ in range(times):
        path = [path[0]] + [tuple(0.25 * a + 0.5 * b + 0.25 * c for a, b, c in zip(*three)) for three in zip(path, path[1:], path[2:])] + [path[-1]]
    return path


def shell(hair, way, high, sizes, deep, ring=False, point=0.012, turn=0.35, along=ALONG, rim=True, lid=False, wall=False, bright=None, corner=0.0, least=LEAST, fade=None):
    """way(u): from the root to the end of a clump as points; high(u, v): thickness; sizes: how broad the clumps are, in shares;
    deep(u, v): depth of the valleys; ring: closed round the head; along: where the net has corners from root to tip; rim: a closed thick edge at the end; point: how far the middle of a clump reaches beyond its valleys,
    metres, a number or point(u); turn: how far the tip bends to one side, share; lid: it begins in the middle of bare skin with a round edge; wall: closed towards the skin where it begins, for a parting;
    bright(u, v): light on it, instead of dark valleys; corner: how round the lower corner beside the face is cut, metres; least: thinner it never gets, metres;
    fade(u, v): how much of the colour of the skin it has, 0 to 1."""
    scalp, eye = hair.scalp, hair.scalp.eye
    whole, columns, at = sum(sizes), [], 0.0
    for size in sizes:
        columns += [((at + size * (x + 1.0) / 2.0) / whole, x) for x in finer(ACROSS + (1.0,))[:-1]]
        at += size
    columns.append((1.0, 1.0))
    rows = finer(along)
    lead = FINE if wall else 0
    laid, tones, long = [], [], []
    for u, x in columns:
        path = way(u)
        far = sum(math.dist(a, b) for a, b in zip(path, path[1:]))
        fine, _ = even(path, 61)
        tip = max(1.0 - ((point(u) if callable(point) else point) * (1.0 - pillow(x - turn * (1.0 - x * x))) + corner * max(1.0 - u / CORNER_WIDE, 0.0) ** 2) / far, 0.3)
        rise = pillow(x)
        one, light = [], []
        for v in rows:
            s = v * tip * 60
            i = min(int(s), 59)
            p = tuple(a + (b - a) * (s - i) for a, b in zip(fine[i], fine[i + 1]))
            _, _, n, off = scalp.surface(p)
            free = p[1] < eye - FREE
            if free:
                n = unit((p[0], 0.0, p[2]))
            # Rounded at the tip.
            thick = max(high(u, v) - min(deep(u, v), 0.6 * max(high(u, v), 0.0)) * (1.0 - rise), least) * (1.0 - 0.45 * smooth(0.80, 1.0, v) ** 2)
            if lid:
                # Steep out of the skin: a flat beginning would cut through it in teeth.
                thick = (thick + EDGE) * min(v / along[1], 1.0) ** 0.6 - EDGE
            if free:
                p = plus(p, n, thick)
            else:
                # Below the ear it hangs free, never closer than it is thick.
                hang = max(off - thick, 0.0) * smooth(0.050, 0.010, p[1] - eye)
                p = plus(p, n, thick + hang - off)
            one.append((p, n))
            light.append(bright(u, v) if bright else 0.62 + 0.38 * smooth(0.0, 0.7, rise) if deep(u, v) > 0.001 else 1.0)
        if wall:
            p, n = one[0]
            _, _, inner, off = scalp.surface(p)
            low = plus(p, inner, -off - SUNK)
            one = [(tuple(a + (b - a) * i / FINE for a, b in zip(low, p)), n) for i in range(FINE)] + one
            light = [1.0 if fade else 0.75] * FINE + light
        # The rim: hanging hair rolls in, the rest goes into the skin.
        p, n = one[-1]
        _, _, inner, off = scalp.surface(p)
        ahead = unit(sub(p, one[-2][0]))
        if not rim:
            end, out = plus(p, n, -0.004), 0.0
        else:
            end, out, hangs = closing(p, n, inner, off, eye)
            end = plus(end, ahead, -0.003 - 0.006 * hangs)
        for i in range(1, RIM * FINE + 1):
            a = math.pi * i / (RIM * FINE)
            one.append((plus(tuple(x + (y - x) * (0.5 - 0.5 * math.cos(a)) for x, y in zip(p, end)), ahead, out * math.sin(a)), n))
            light.append(1.0 - 0.38 * (0.5 - 0.5 * math.cos(a)))
        laid.append(one)
        tones.append(light)
        long.append(far)
    if ring:
        laid[-1] = list(laid[0])
    else:
        # The edge beside the face is round too.
        edges, first, beside = [], laid[0], laid[1]
        for j, (p, n) in enumerate(first):
            _, _, inner, off = scalp.surface(p)
            t = max(j - (len(first) - 1 - RIM * FINE), 0) / (RIM * FINE)
            way = sub(p, beside[j][0])
            way = unit(way) if sum(x * x for x in way) > 1e-12 else (0.0, 0.0, 0.0)
            # Where it meets the rim below both close the corner together.
            end, out, _ = closing(p, n, inner, off, eye)
            edges.append((first[-1][0] if t > 0.0 else end, way, out * math.cos(0.5 * math.pi * t)))
        # No notch where it changes from closed in the skin to hanging free.
        if rim:
            upper = len(first) - RIM * FINE
            calm = calmer([end for end, _, _ in edges[:upper + 1]], CALM // 2)
            edges = [(calm[j] if j <= upper else end, way, out) for j, (end, way, out) in enumerate(edges)]
        for i in range(1, RIM * FINE + 1):
            a = math.pi * i / (RIM * FINE)
            laid.insert(0, [(plus(tuple(x + (y - x) * (0.5 - 0.5 * math.cos(a)) for x, y in zip(p, end)), way, out * math.sin(a)), n) for (p, n), (end, way, out) in zip(first, edges)])
            tones.insert(0, [1.0 - 0.30 * (0.5 - 0.5 * math.cos(a))] * len(edges))
            long.insert(0, long[0])
            columns.insert(0, columns[0])
    steps, last = len(laid[0]), len(laid) - 1
    lean = 0.0
    for c in range(last):
        for r in range(steps - 1):
            m = cross(sub(laid[c + 1][r + 1][0], laid[c][r][0]), sub(laid[c][r + 1][0], laid[c + 1][r][0]))
            lean += sum(a * b for a, b in zip(m, laid[c][r][1]))
    lean = 1.0 if lean > 0.0 else -1.0
    normals = [[(0.0, 0.0, 0.0)] * steps for _ in laid]
    for c in range(last):
        for r in range(steps - 1):
            a, b, d, e = (laid[i][j][0] for i, j in ((c, r), (c + 1, r), (c, r + 1), (c + 1, r + 1)))
            n = tuple(lean * k for k in cross(sub(e, a), sub(d, b)))
            for i, j in ((c, r), (c + 1, r), (c, r + 1), (c + 1, r + 1)):
                normals[i][j] = plus(normals[i][j], n)
    if ring:
        for r in range(steps):
            normals[0][r] = normals[-1][r] = plus(normals[0][r], normals[-1][r])
    base, kept, down = len(hair.points), range(0, len(laid), FINE), range(0, steps, FINE)
    for c in kept:
        for r in down:
            (p, n), m, v = laid[c][r], normals[c][r], rows[min(max(r - lead, 0), len(rows) - 1)]
            hair.points.append(p)
            # At the whorl and the parting all corners meet: there the normal of the skin.
            hair.normals.append(unit(plus(unit(m), n, 0.5 + 3.0 * (r == lead))) if sum(x * x for x in m) > 1e-18 else n)
            # Below 0 = share of the skin colour, see shaders/include/hair.gdshaderinc.
            hair.uvs.append((-fade(columns[c][0], v) if fade else columns[c][0] * 0.4, (1.0 - v) * long[c]))
            # Its inner sides over neck and shoulders lie in the shade.
            inside = r >= steps - FINE or not ring and c < FINE
            hair.tones.append((smooth(-0.13, -0.08, p[1] - eye) if inside else 1.0, 0.45 * v, tones[c][r]))
    wide = len(down)
    for c in range(len(kept) - 1):
        for r in range(wide - 1):
            a = base + c * wide + r
            b, d, e = a + wide, a + 1, a + wide + 1
            hair.order += [(a, b, d), (b, e, d)] if lean > 0.0 else [(a, d, b), (b, d, e)]


def profile(ends, a):
    """A calm line through (angle, value), angle 0 ahead to pi behind."""
    a = abs(math.remainder(a, math.tau))
    for (x, y), (z, w) in zip(ends, ends[1:]):
        if a <= z:
            t = (a - x) / (z - x)
            return y + (w - y) * t * t * (3 - 2 * t)
    return ends[-1][1]


# Where short hair ends all round, heights over the eyes: from the forehead (0) over temple (0.9), ear (1.2 to 1.6) to the nape.
SHORT = [(0.0, 0.056), (0.50, 0.058), (0.86, 0.050), (1.06, 0.026), (1.24, 0.000), (1.36, -0.012), (1.46, -0.010), (1.55, 0.008), (1.64, 0.019), (1.76, 0.016), (1.88, -0.010), (1.98, -0.040), (2.20, -0.070), (math.pi, -0.084)]
# The same with free ears and a high neck, for shaved sides.
HIGH = [(0.0, 0.056), (0.50, 0.060), (0.86, 0.054), (1.10, 0.040), (1.60, 0.036), (2.20, 0.020), (math.pi, 0.004)]
CLUMPS = [1.25, 1.05, 0.9, 0.8, 0.9, 1.0, 1.0, 0.9, 0.8, 0.85, 1.0, 1.3]
EVEN = [1.0] * 12
# Hair that leaves the ears free ends so high beside them, metres over the eyes.
OVER_THE_EAR = 0.020
# More corners along, for waves.
MANY = (0.0, 0.05, 0.11, 0.18, 0.25, 0.33, 0.41, 0.49, 0.57, 0.65, 0.73, 0.81, 0.89, 0.95, 1.0)


def to_all_sides(hair, ends, sweep=0.0, whorl=WHORL, high=0.098, hole=0.0):
    """Ways from the whorl to where the hair ends, u from 0 to 1 once round the head."""
    scalp, eye = hair.scalp, hair.scalp.eye

    def way(u):
        a = math.tau * u
        b = a - sweep * smooth(1.35, 0.2, abs(math.remainder(a, math.tau)))
        low = profile(ends, b)
        q = (0.090 * math.sin(b), eye + low, 0.015 - 0.105 * math.cos(b))
        start = (whorl[0] + 0.0004 * math.sin(a), eye + whorl[1], whorl[2] - 0.0004 * math.cos(a))
        held = (0.066 * math.sin(a + 0.10) + 0.004, eye + high, 0.022 - 0.080 * math.cos(a + 0.10))
        path = []
        for i in range(25):
            t = hole + (1.0 - hole) * i / 24
            p = tuple((1 - t) ** 2 * x0 + 2 * t * (1 - t) * (1.55 * x1 - 0.275 * (x0 + x2)) + t * t * x2 for x0, x1, x2 in zip(start, held, q))
            _, _, n, off = scalp.surface(p)
            # What reaches below the jaw hangs down, the rest lies on the skin.
            path.append(plus(p, n, -off * (smooth(-0.030, 0.006, p[1] - eye) if low < -0.088 else 1.0)))
        return path
    return way


def crop(hair, ends, thick, sizes=CLUMPS, sweep=0.6, deep=0.007, point=0.016, whorl=WHORL, turn=0.35, top=0.015, hole=0.0, high=0.098, edge=0.55, calm=0.0):
    """Hair from the whorl to all sides. ends: where it ends all round, heights over the eyes; thick: thickness all round;
    sweep: how far the fringe is brushed to one side, radians; top: thickness at the crown; hole: share of the way that is bald;
    high: how far up the middle of a way is held; edge: share of the thickness that is left at the end;
    calm: so much less uneven are the ends round the ears, share."""
    way = to_all_sides(hair, ends, sweep, whorl, high, hole)

    def much(u, v):
        tip = profile(thick, math.tau * u)
        body = top + (tip - top) * smooth(0.15, 0.70, v) - (1.0 - edge) * tip * smooth(0.86 if edge > 0.5 else 0.70, 1.0, v)
        return body * smooth(-0.30, 0.35, v) if hole else body
    shell(hair, way, much, sizes, lambda u, v: deep * smooth(0.04, 0.45, v) * (1.0 - 0.35 * smooth(0.9, 1.0, v)), ring=True, point=lambda u: point * (1.0 - calm * smooth(0.55, 0.95, abs(math.remainder(math.tau * u, math.tau)))), turn=turn, lid=hole > 0.0)
    return hair


def fall(hair, side, guides, sizes, thick=0.017, deep=0.007, shift=0.0, point=0.014, swing=0.004, waves=9.0, ripple=0.0, front=0.0, slim=0.0, corner=CORNER):
    """One side of hair that falls from a parting. guides: single ways from the forehead to the middle of the back: aside, over the eyes, back.
    swing: how far it bends to and fro, waves: how often; ripple: height of waves across it, metres;
    front: how full it stands over the forehead, 0 to 1; slim: how much thinner it gets towards the ends, share."""
    eye = hair.scalp.eye

    def way(u):
        ways = [between([g[k] for g in guides], u) for k in range(len(guides[0]))]
        path = []
        for i in range(41):
            t = i / 40
            p = between(ways, t)
            w = swing * smooth(0.35, 0.60, t) * math.sin(t * waves + 1.0 * u) * smooth(1.0, 0.75, u)
            path.append((side * (p[0] + w - 0.0020 * smooth(0.03, 0.0, t)) + shift * smooth(0.40, 0.0, t) * smooth(1.0, 0.55, u), eye + p[1], p[2] + 0.6 * w))
        return calmer(path, CALM)

    def high(u, v):
        # Flat at the forehead, fuller where it hangs beside the face.
        edge = 0.08 + 0.18 * smooth(0.25, 0.50, v) + front * smooth(0.50, 0.30, v)
        return 0.0015 + (thick - 0.004 * smooth(0.15, 0.45, v)) * smooth(-0.14, 0.08, v) * (edge + (1.0 - edge) * smooth(0.0, 0.32, u)) * (1.0 - 0.35 * smooth(0.84, 1.0, u)) * (1.0 - slim * smooth(0.55, 0.95, v)) + ripple * (0.5 + 0.5 * math.sin(v * waves * 2.2 + 2.0 * u)) * smooth(0.10, 0.35, v)
    shell(hair, way, high, sizes, lambda u, v: deep * smooth(0.10, 0.45, v) * smooth(1.02, 0.94, u), point=point, along=MANY if ripple else FALLING, wall=True, corner=corner)


# In the middle of the forehead the hair begins so much higher, or both sides would meet in a small point, metres.
OPEN = 0.007
# Where long hair ends behind the shoulders, for every guide: aside, back, metres.
BEHIND = ((0.080, 0.074), (0.076, 0.094), (0.060, 0.108), (0.037, 0.114), (-0.008, 0.116))


def hanging(edge, low, wide=1.0, brow=0.0, ears=True, behind=False, tuck=0.0):
    """Guides for hair that falls to the height `low` over the eyes. wide: how far it stands off; brow: how far the front strands
    sweep over the forehead, 0 to 1; ears: covers them; behind: long hair falls behind the shoulders;
    tuck: the front strands go over the ear and hang behind it, 0 to 1."""
    def down(x, z, back, which):
        """From the ear to the ends, seven steps for all."""
        # Free ears: it ends over them.
        end = low if ears or z > 0.03 else OVER_THE_EAR
        top = -0.010 if ears or z > 0.03 else OVER_THE_EAR + 0.012
        # And goes on backwards there: straight down it would end in a hook.
        aback = 0.034 if not ears and z <= 0.03 else 0.0
        way = []
        for t in (0.25, 0.5, 0.75, 1.0):
            much = smooth(0.0, 0.7, t) if behind else 0.0
            way.append((x * wide * (1.0 - 0.10 * smooth(0.5, 1.0, t)) * (1.0 - much) + BEHIND[which][0] * much, top + (end - top) * t, (z + (back + aback) * t) * (1.0 - much) + BEHIND[which][1] * much))
        return way
    over = 1.0 if ears else 0.0
    f = brow
    first = [edge(0.02, OPEN), tuple(a + (b - a) * f for a, b in zip(edge(0.32, -0.003), (0.024, 0.078, -0.078))), tuple(a + (b - a) * f for a, b in zip(edge(0.58, -0.003), (0.047, 0.060, -0.070))),
        (0.066, 0.040 + 0.006 * (1.0 - f), -0.054 + 0.010 * (1.0 - over)), (0.079, 0.012 if ears else OVER_THE_EAR + 0.014, -0.040 + 0.028 * (1.0 - over))]
    if tuck:
        first[3:] = [between([first[3], (0.071, 0.040, -0.034)], tuck), between([first[4], (0.082, 0.026, 0.006)], tuck)]
    return [
        first + down(0.086, -0.032 + 0.030 * (1.0 - over) + 0.076 * tuck, -0.004, 0),
        [(0.0, 0.106, -0.052), (0.030, 0.099, -0.052), (0.054, 0.082, -0.044), (0.076, 0.056, -0.022 + 0.014 * tuck), (0.090, 0.010 + 0.014 * tuck if ears else OVER_THE_EAR + 0.016, 0.026 * tuck)] + down(0.092 - 0.004 * tuck, 0.006 + 0.050 * tuck, 0.002, 1),
        [(0.0, 0.124, -0.012), (0.032, 0.116, -0.010), (0.058, 0.096, 0.000), (0.077, 0.062, 0.020), (0.085, 0.010, 0.044)] + down(0.084, 0.052, 0.006, 2),
        [(0.0, 0.130, 0.022), (0.026, 0.123, 0.042), (0.046, 0.102, 0.064), (0.060, 0.064, 0.084), (0.063, 0.010, 0.096)] + down(0.060, 0.098, -0.010, 3),
        [(0.0, 0.130, 0.044), (-0.005, 0.119, 0.076), (-0.007, 0.096, 0.104), (-0.008, 0.056, 0.121), (-0.010, 0.005, 0.124)] + down(-0.013, 0.120, -0.024, 4)]


def parting(hair, low, shift=0.016, sizes=(1.0, 0.9, 1.05, 0.9, 1.0, 0.9), wide=1.0, brow=0.45, ears=True, behind=False, tuck=0.0, **more):
    edge = edge_of(hair)
    for side in (1.0, -1.0):
        fall(hair, side, hanging(edge, low, wide, brow if side * shift >= 0.0 or shift < 0.004 else 0.6 * brow, ears, behind, tuck), sizes, shift=shift, corner=CORNER if ears else 0.0, **more)
    return hair


# Combed back: how uneven the hairline is, and how much higher at the temples, metres.
UNEVEN = 0.0014
TEMPLE = 0.003
# With a parting: so much of its thickness is left along the forehead, share. More looks like a headband.
THIN = 0.24
# So broad is the edge where combed-back hair takes on the colour of the skin: share across half the head, and along the hair.
FADE_ACROSS, FADE_ALONG = 0.085, 0.055
# Only in front of the ear: from where to where it ends, share of half the head.
TO_THE_EAR = (0.34, 0.46)
# Corners along it, for hair combed back from the whole forehead: one more row for that edge.
COMBED = (0.0, 0.045) + ALONG[1:]


def gathered(hair, at, thick=0.014, sizes=(1.1, 1.0, 0.9, 1.0, 1.1), deep=0.005, part=False):
    """All hair combed to one place, or to one on each side. at: aside, over the eyes, back; part: from a middle parting instead of the forehead."""
    edge = edge_of(hair)
    p, n = on_hair(hair, at, 0.004)
    x, y, z = at = p[0], p[1] - hair.scalp.eye, p[2]
    lift = smooth(-0.04, 0.10, y)

    def way(start, *middle):
        return [start, *middle, at]

    def lay(guides, much, ring=False, sizes=sizes):
        def high(u, v):
            return much * smooth(-0.06, 0.16, v) * (1.0 - 0.35 * smooth(0.7, 1.0, v)) * (THIN + (1.0 - THIN) * smooth(0.0, 0.20, u) if part and much == thick else 1.0) * (1.0 - 0.6 * smooth(0.85, 1.0, u) if part and x > 0.01 else 1.0)

        def strand(u, side):
            ways = [between([g[k] for g in guides], u) for k in range(len(guides[0]))]
            # No ruled line at the forehead: each strand begins a little higher or lower.
            uneven = UNEVEN * (math.sin(9.0 * u + 1.1 * side) + 0.6 * math.sin(23.0 * u + side)) * smooth(0.0, 0.15, u) if ring else 0.0
            return [(side * p[0], hair.scalp.eye + p[1] + uneven * smooth(0.30, 0.0, i / 40), p[2]) for i, p in ((i, between(ways, i / 40)) for i in range(41))]
        if ring:
            shell(hair, lambda u: strand(abs(2.0 * u - 1.0), 1.0 if u > 0.5 else -1.0), high, sizes[::-1] + sizes, lambda u, v: deep * smooth(0.05, 0.30, v) * smooth(1.0, 0.80, v), ring=True, point=0.0, rim=False, along=COMBED, wall=True, fade=lambda u, v: max(1.0 - v / FADE_ALONG, 0.0) * smooth(TO_THE_EAR[1], TO_THE_EAR[0], abs(2.0 * u - 1.0)))
            return
        for side in (1.0, -1.0):
            shell(hair, lambda u, side=side: strand(u, side), high, sizes, lambda u, v: deep * smooth(0.05, 0.30, v) * smooth(1.0, 0.80, v) * smooth(0.0, 0.06, u) * smooth(1.0, 0.94, u), point=0.0, rim=False, least=LEAST,
                fade=(lambda u, v: max(1.0 - u / FADE_ACROSS, 0.0) * smooth(0.85, 0.60, v)) if part and much == thick else None)
    # From the hairline before the ear round to the middle of the nape.
    nape = [
        way((0.077, 0.002, 0.012) if part else (0.077, -0.012, -0.013), (0.080, 0.012, 0.016) if part else (0.080, 0.030, -0.006), (0.080, 0.006, 0.030) if part else (0.081, 0.034 + 0.008 * lift, 0.026), (0.068, -0.006, 0.064) if part else (0.068, 0.012 + 0.040 * lift, 0.066), (0.5 * x + 0.038, 0.5 * y - 0.014, 0.5 * z + 0.030) if part else (0.5 * x + 0.036, 0.5 * (y + 0.000), 0.5 * (z + 0.092))),
        way((0.074, -0.014, 0.036), (0.066, -0.014 + 0.012 * lift, 0.058), (0.055, -0.016 + 0.024 * lift, 0.076), (0.040, -0.016 + 0.045 * lift, 0.094), (0.5 * x + 0.021, 0.5 * (y - 0.016), 0.5 * (z + 0.110))),
        way((0.046, -0.056, 0.066), (0.037, -0.050 + 0.010 * lift, 0.082), (0.028, -0.043 + 0.024 * lift, 0.095), (0.018 + 0.3 * x, -0.030 + 0.045 * lift, 0.108), (0.6 * x + 0.010, 0.5 * (y - 0.026), 0.5 * (z + 0.114))),
        way((0.0, -0.076, 0.086), (0.0, -0.064 + 0.010 * lift, 0.096), (0.0, -0.052 + 0.024 * lift, 0.105), (0.2 * x, -0.032 + 0.045 * lift + (0.016 if x > 0.01 else 0.0), 0.114), (0.6 * x, 0.5 * (y - 0.026), 0.5 * (z + 0.118)))]
    if not part:
        lay([way(edge(0.0, 0.0025), (0.0, 0.112, -0.040), (0.0, 0.130, 0.010), (0.0, 0.118 + 0.012 * lift, 0.062), (0.0, 0.5 * (y + 0.100), 0.5 * (z + 0.100))),
            way(edge(0.42, TEMPLE), (0.040, 0.100, -0.040), (0.050, 0.106, 0.006), (0.046, 0.092 + 0.02 * lift, 0.056), (0.028, 0.5 * (y + 0.070), 0.5 * (z + 0.096))),
            way(edge(0.85, -0.002), (0.069, 0.064, -0.028), (0.077, 0.060 + 0.010 * lift, 0.010), (0.068, 0.045 + 0.030 * lift, 0.054), (0.038, 0.5 * (y + 0.030), 0.5 * (z + 0.090)))] + nape, thick, True)
        return hair
    lay(nape, 0.35 * thick, sizes=(1.0, 1.0, 1.0))
    low = 0.5 * y
    # The first one goes along the hairline and over the ear, the last one down the middle of the back.
    # In the middle of the forehead both sides overlap.
    _, front, ahead = edge(0.02, 0.7 * OPEN)
    lay([way((-0.003, front, ahead), edge(0.34, 0.1 * OPEN), edge(0.62, -0.002), (0.076, 0.020, -0.034), (0.082, 0.000, 0.004), (0.5 * x + 0.050, low - 0.008, 0.5 * z + 0.018)),
        way((0.0, 0.112, -0.040), (0.034, 0.103, -0.040), (0.062, 0.078, -0.026), (0.077, 0.050, 0.000), (0.078, 0.024, 0.036), (0.5 * x + 0.044, low + 0.012, 0.5 * z + 0.030)),
        way((0.0, 0.128, 0.000), (0.030, 0.119, 0.004), (0.056, 0.096, 0.016), (0.072, 0.064, 0.036), (0.066, 0.030, 0.066), (0.6 * x + 0.034, low + 0.016, 0.5 * z + 0.044)),
        way((0.0, 0.128, 0.040), (0.020, 0.120, 0.050), (0.036, 0.100, 0.066), (0.046, 0.070, 0.086), (0.042, 0.034, 0.104), (0.7 * x + 0.020, low + 0.018, 0.5 * z + 0.056)),
        way((-0.004, 0.122, 0.066), (-0.006, 0.108, 0.088), (-0.006, 0.086, 0.106), *(((-0.006, 0.060, 0.119), (-0.006, 0.030, 0.124), (-0.004, low + 0.010, 0.5 * z + 0.064)) if x < 0.01 else ((-0.007, 0.040, 0.122), (-0.007, -0.020, 0.118), (0.25 * x, y - 0.018, z + 0.030))))], thick)
    return hair


def on_hair(hair, at, off):
    """The place over the skull next to this one, so far off it, and the way out."""
    p = (at[0], hair.scalp.eye + at[1], at[2])
    for _ in range(4):
        _, _, n, now = hair.scalp.surface(p)
        p = plus(p, n, off - now)
    return p, n


def ball(hair, at, size, sizes=(1.0, 1.1, 0.9, 1.0), deep=0.12, twist=1.4, off=None):
    """A knot: a round form with a few broad strands wound to its middle. at: aside, over the eyes, back; size: half sizes, the last one
    away from the head; off: so far from the skull is its middle."""
    rows, around, (middle, out) = 6, len(sizes) * 4, on_hair(hair, at, 0.8 * size[2] + 0.008 if off is None else off)
    one = unit(cross((0.0, 1.0, 0.0) if abs(out[1]) < 0.9 else (0.0, 0.0, -1.0), out))
    two = cross(out, one)
    points, faces, whole = [], [], sum(sizes)
    for r in range(rows + 1):
        for c in range(around):
            k, x = divmod(c, 4)
            a = math.tau * (sum(sizes[:k]) + sizes[k] * x / 4) / whole + twist * r / rows
            b = math.pi * r / rows
            much = 1.0 - deep * (1.0 - math.sin(math.pi * x / 4)) * math.sin(b)
            points.append(plus(plus(plus(middle, one, size[0] * much * math.sin(b) * math.sin(a)), two, size[1] * much * math.sin(b) * math.cos(a)), out, size[2] * much * math.cos(b)))
    for r in range(rows):
        for c in range(around):
            a, b = r * around + c, r * around + (c + 1) % around
            faces += ([(a, b, a + around)] if r > 0 else []) + ([(b, b + around, a + around)] if r < rows - 1 else [])
    solid(hair, points, faces, middle)


def solid(hair, points, faces, middle, bright=None, rounded=False):
    """rounded: the normals of a ball instead of those of the faces."""
    normals = [sub(p, middle) for p in points] if rounded else normals_of(points, faces)
    order = sum(sum(a * b for a, b in zip(cross(sub(points[j], points[i]), sub(points[k], points[i])), sub(points[i], middle))) for i, j, k in faces)
    turn = 1.0 if sum(sum(n[k] * (p[k] - middle[k]) for k in range(3)) for n, p in zip(normals, points)) > 0.0 else -1.0
    base = len(hair.points)
    hair.points += points
    hair.normals += [unit(tuple(turn * a + 1e-4 * (b - c) for a, b, c in zip(n, p, middle))) for n, p in zip(normals, points)]
    hair.uvs += [(0.0, 0.0)] * len(points)
    hair.tones += [(1.0, 0.2, 1.0 if bright is None else bright[i]) for i in range(len(points))]
    hair.order += [tuple(base + i for i in (face if order > 0.0 else face[::-1])) for face in faces]


def bundle(hair, way, wide, thick, strands=3, start=0.45, point=3.0, out=(0.0, 0.1, 1.0), count=11):
    """A tail of a few thick locks. way: aside, over the eyes, back."""
    for k in range(strands):
        a = math.tau * k / strands + 0.5
        path = []
        for i in range(count):
            t = i / (count - 1)
            p = between(way, t)
            spread = 0.24 * wide * smooth(0.0, 0.3, t) * (1.0 - 0.5 * t)
            path.append(((p[0] + spread * math.sin(a + 1.2 * t), hair.scalp.eye + p[1], p[2] + spread * math.cos(a + 1.2 * t)), unit(out)))
        hair.lock(path, wide, thick, start=start, point=point + 0.6 * k)


def braid(hair, way, wide=0.017, end=0.75, out=(0.0, 0.1, 1.0), tuft=True):
    """A plait of round lobes that lie left and right in turn. way: aside, over the eyes, back; wide: half of its width; end: width at its end, share."""
    path, long = even([(p[0], hair.scalp.eye + p[1], p[2]) for p in (between(way, i / 80) for i in range(81))], 201)
    count = max(int(long / (0.72 * wide)), 3)
    around, rows = 5, 3
    for k in range(count + 1):
        t = k / count
        i = min(max(int(t * 200), 1), 199)
        p, along = path[int(t * 200)], unit(sub(path[i + 1], path[i - 1]))
        n = unit(out(p) if callable(out) else out)
        side = unit(cross(along, n))
        n = cross(side, along)
        # It grows out of the hair.
        w, left = wide * (1.0 + (end - 1.0) * t) * (0.70 + 0.30 * smooth(0.0, 2.5, k) if tuft else 1.0), 1.0 if k % 2 else -1.0
        # Its long axis goes from outside above to the middle below.
        axis = unit(plus(along, side, -0.75 * left))
        flat = cross(axis, n)
        middle = plus(p, side, 0.32 * w * left)
        points, bright = [], []
        for r in range(rows + 1):
            b = math.pi * r / rows
            for c in range(around):
                a = math.tau * c / around
                points.append(plus(plus(plus(middle, axis, 1.05 * w * math.cos(b)), flat, 0.62 * w * math.sin(b) * math.cos(a)), n, 0.70 * w * math.sin(b) * math.sin(a)))
                bright.append(0.62 + 0.38 * math.sin(b))
        faces = []
        for r in range(rows):
            for c in range(around):
                a, b = r * around + c, r * around + (c + 1) % around
                faces += ([(a, b, a + around)] if r > 0 else []) + ([(b, b + around, a + around)] if r < rows - 1 else [])
        solid(hair, points, faces, middle, bright)
    if tuft:
        # The end below the ribbon.
        p, n = path[-1], unit(out(path[-1]) if callable(out) else out)
        hair.lock([(plus(p, along, wide * 0.5 * i), n) for i in range(6)], wide * 1.5, wide * 1.2, start=0.5, point=2.0)


def cloud(hair, ends, least, size, apart, up=0.45, melt=0.006):
    """One soft surface with round curls that melt into each other. ends: where it ends; least: thickness between them; size: half size of a curl;
    apart: from middle to middle; up: how far the middle of one lies over the skull, share of its size; melt: how softly they join, metres."""
    way, eye = to_all_sides(hair, ends), hair.scalp.eye
    places = [way(k / 40)[i] for k in range(40) for i in range(1, 25, 2)]
    hair.rng.shuffle(places)
    curls = []
    for p in places:
        q, _ = on_hair(hair, (p[0], p[1] - eye, p[2]), up * size)
        if all(math.dist(q, other) > apart for other, _ in curls):
            curls.append((q, size * hair.rng.uniform(0.92, 1.12)))
    kept = {}

    def high(u, v):
        if (u, v) not in kept:
            p, n = on_hair(hair, (lambda q: (q[0], q[1] - eye, q[2]))(between(way(u), v)), 0.0)
            whole = math.exp(least / melt)
            for middle, half in curls:
                d = sub(middle, p)
                ahead = sum(a * b for a, b in zip(d, n))
                inside = half * half - sum(a * a for a in d) + ahead * ahead
                if inside > 0.0:
                    whole += math.exp((ahead + math.sqrt(inside)) / melt)
            kept[u, v] = melt * math.log(whole)
        return kept[u, v] * (0.35 + 0.65 * smooth(1.0, 0.74, v))
    top = (1.0 + up) * size
    shell(hair, way, high, [1.0] * 14, lambda u, v: 0.0, ring=True, point=0.0, turn=0.0, along=MANY, bright=lambda u, v: 0.60 + 0.40 * smooth(0.55 * top, 0.95 * top, high(u, v)))
    return hair
