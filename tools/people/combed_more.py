"""More combed hair: page, curls, a friar's ring, and the beards. See combed_hair.py."""
import math

from people.combed_hair import LAYER, WHORL, Combed, sheet, waves
from people.locks import Scalp, smooth
from people.numbers import normals_of

# Beard: from this share of hair on the skin on it grows; thickness by kind, metres.
BEARD_EDGE = 0.30
BEARD_HIGH = {"short": 0.0060, "long": 0.0100, "moustache": 0.0060}
# How far the long beard hangs below the chin, and over what width, metres.
HANGS = 0.060
CHIN_WIDE = 0.034
# The skin that hair is laid on has no ears: the page cut keeps so far away from them, metres.
OVER_EAR = 0.012


def turned(u):
    """0 = ahead, pi = behind, for a strand of a whole ring."""
    return abs(math.remainder(math.tau * u, math.tau))


def on_skin(scalp, p, high=0.0):
    _, _, n, off = scalp.surface(p)
    return tuple(a + b * (high - off) for a, b in zip(p, n))


def from_whorl(a, eye, end, t):
    """A place on the way from the whorl over the widest part of the head to `end`."""
    start = (WHORL[0] + 0.0004 * math.sin(a), eye + WHORL[1], WHORL[2] - 0.0004 * math.cos(a))
    high = (0.066 * math.sin(a) + 0.004, eye + 0.098, 0.022 - 0.080 * math.cos(a))
    return tuple((1 - t) ** 2 * x + 2 * t * (1 - t) * (1.55 * y - 0.275 * (x + z)) + t * t * z for x, y, z in zip(start, high, end))


def page(scalp):
    """Cut round the head at one height, a fringe over the forehead; the ends turn in."""
    hair, eye = Combed(scalp, 4), scalp.eye
    strands = waves(15, 9)

    def floor(a):
        return 0.036 - 0.104 * smooth(0.62, 0.92, a) - 0.008 * smooth(1.6, 2.6, a)

    def strand(u):
        a, far = math.tau * u, turned(u)
        side = smooth(0.62, 0.92, far)
        _, x, _ = strands(u)
        # Down to the height of the eyes on the head, from there free.
        rim = (0.094 * math.sin(a), eye + (0.036 + 0.004 * x * x) * (1.0 - side) + 0.022 * side, 0.016 - (0.112 - 0.004 * side) * math.cos(a))
        path = []
        for i in range(25):
            t = i / 24
            down = 0.72
            if side < 0.02 or t < down:
                p = from_whorl(a, eye, rim, min(t / down, 1.0) if side >= 0.02 else t)
                path.append(on_skin(scalp, p))
            else:
                s = (t - down) / (1.0 - down)
                low = floor(far) + 0.006 * x * x
                turn = 1.0 - 0.10 * s * s
                at = on_skin(scalp, rim, 0.009)
                at = (at[0] + math.copysign(OVER_EAR * smooth(0.0, 0.4, s) * math.exp(-((at[2] - 0.015) / 0.035) ** 2), at[0]), at[1], at[2])
                path.append((at[0] * turn, eye + 0.022 + (low - 0.022) * s, 0.016 + (at[2] - 0.016) * turn))
        return path

    def high(u, v):
        front = smooth(0.92, 0.62, turned(u))
        body = 0.0150 - 0.0040 * smooth(0.4, 0.8, v) + 0.0020 * smooth(0.7, 0.95, v)
        return body * (1.0 - front * smooth(0.70, 1.0, v)) + 0.0010 * front * smooth(0.70, 1.0, v)
    sheet(hair, strand, high, 150, 26, strands, lambda u, v: 0.0065 * smooth(0.03, 0.35, v) * smooth(1.05, 0.80, v), ring=True, fade=lambda u: 0.13)
    return hair


def curls(scalp):
    """Curly hair: one full form, its strands swing from side to side and end in soft tufts."""
    hair, eye = Combed(scalp, 7), scalp.eye
    strands = waves(17, 4)

    def swing(a, t):
        return 0.15 * smooth(0.10, 0.35, t) * math.sin(15.0 * t + 1.7 * math.sin(2.0 * a) + 0.8 * math.sin(5.0 * a))

    def floor(a):
        return 0.052 + 0.006 * math.sin(7.0 * a) - 0.048 * smooth(0.80, 1.15, a) - 0.010 * smooth(1.3, 1.6, a) - 0.066 * smooth(1.8, 2.5, a)

    def strand(u):
        a, path = math.tau * u, []
        _, x, _ = strands(u)
        for i in range(37):
            t = i / 36
            b = a + swing(a, t)
            end = (0.090 * math.sin(b), eye + floor(turned(u)) + 0.010 * x * x, 0.015 - 0.105 * math.cos(b))
            path.append(on_skin(scalp, from_whorl(b, eye, end, t)))
        return path

    def high(u, v):
        a = math.tau * u
        roll = math.sin(21.0 * v + 3.0 * math.sin(3.0 * a) + 1.5 * math.sin(7.0 * a))
        body = 0.0210 + 0.0035 * roll * smooth(0.05, 0.25, v)
        return body * (1.0 - 0.80 * smooth(0.72, 1.0, v)) - 0.004 * smooth(0.88, 1.0, v) * smooth(0.9, 1.3, turned(u))
    sheet(hair, strand, high, 170, 40, strands, lambda u, v: 0.0080 * smooth(0.02, 0.25, v) * smooth(1.0, 0.75, v), ring=True, fade=lambda u: 0.22)
    return hair


def ring(scalp):
    """A friar: the crown is shaved, round it a ring of short hair."""
    hair, eye = Combed(scalp, 6), scalp.eye
    strands = waves(15, 6)

    def floor(a):
        return 0.050 - 0.040 * smooth(0.75, 1.15, a) - 0.012 * smooth(1.2, 1.4, a) * smooth(1.8, 1.55, a) - 0.066 * smooth(1.8, 2.6, a)

    def strand(u):
        a, path = math.tau * u, []
        _, x, _ = strands(u)
        low = floor(turned(u)) + 0.008 * x * x
        for i in range(21):
            t = i / 20
            b = a + 0.22 * t
            wide = 0.72 + 0.28 * smooth(0.0, 0.5, t)
            path.append(on_skin(scalp, (0.090 * wide * math.sin(b), eye + 0.090 + (low - 0.090) * t, 0.015 - 0.105 * wide * math.cos(b))))
        return path
    sheet(hair, strand, lambda u, v: 0.0120 * smooth(0.0, 0.25, v) ** 0.7 * smooth(1.0, 0.55, v) - 0.003 * smooth(0.88, 1.0, v), 130, 16, strands, lambda u, v: 0.0055 * smooth(0.0, 0.3, v) * smooth(1.0, 0.7, v), ring=True,
        fade=lambda u: 0.30, soft_root=True)
    return hair


def grows(head, on, kind):
    """How much beard every corner of the skin has."""
    mouth, dense = head.middle, []
    for i, p in zip(head.first, on.points):
        much = min(head.colors[i][1] * 1.6, 1.0) if p[2] < 0.03 else 0.0
        # It thins out towards the ear instead of climbing to the eye.
        top = -0.046 + 0.046 * smooth(-0.045, 0.004, p[2])
        much *= smooth(top + 0.012, top - 0.020, p[1] - on.eye) if abs(p[0]) > 0.036 else 1.0
        much *= smooth(0.036, 0.010, p[2])
        lip = head.lip_place[i]
        # Free lips.
        much *= smooth(0.80, 1.10, math.hypot(lip[0], lip[1] * 0.9)) if abs(lip[0]) < 3.0 and p[2] < -0.05 else 1.0
        upper = p[1] > mouth and abs(p[0]) < 0.036
        if kind == "moustache":
            much = much * smooth(mouth - 0.004, mouth + 0.002, p[1]) * smooth(0.040, 0.030, abs(p[0])) if upper or p[1] > mouth - 0.004 else 0.0
        dense.append(much)
    return dense


def beard(head, kind):
    """A beard as one soft form with painted strands that begins in thin hairs; the long one falls from the chin."""
    points = [head.points[i] for i in head.first]
    triangles = [tuple(head.same[i] for i in t) for t in head.order if not any(head.inside[i] for i in t)]
    triangles = [t for t in triangles if len(set(t)) == 3]
    on = Scalp(points, normals_of(points, triangles), triangles, head.pupil[1])
    on.low = 0.0
    hair, high = Combed(on, 9), BEARD_HIGH[kind]
    hair.layer = LAYER
    dense = grows(head, on, kind)
    base = len(hair.points)

    def across(p):
        """Stays the same along a hair: from the ear down the cheek, ahead at the chin."""
        return math.copysign(abs(p[0]) + 0.75 * (p[2] + 0.09), p[0])
    hair.cap(lambda p: high * (0.30 + 0.70 * smooth(-0.025, -0.080, p[1] - on.eye)), lambda p: across(p) * 60.0, lambda p: 0.0, high * 0.22, edge=BEARD_EDGE, dense=dense, ragged=0.0)
    skin = list(hair.points)
    if kind == "long":
        # The same form drawn down at the chin: no second piece, no seam.
        chin = min((p for p in on.points if abs(p[0]) < 0.004 and -0.125 < p[1] - on.eye < -0.085), key=lambda p: p[2])
        for i in range(base, len(hair.points)):
            x, y, z = hair.points[i]
            share = smooth(chin[1] + 0.022, chin[1] - 0.014, y) * math.exp(-(x / CHIN_WIDE) ** 2) * smooth(chin[2] + 0.060, chin[2] + 0.024, z)
            hair.points[i] = (x * (1.0 - 0.35 * share), y - HANGS * share * (1.0 + 0.10 * math.sin(260.0 * x + 1.0)), z + 0.006 * share)
        hair.normals = normals_of(hair.points, hair.order)
    for i in range(base, len(hair.points)):
        p = hair.points[i]
        near = on.surface(skin[i])
        much = sum(dense[k] * w for k, w in zip(near[0], near[1]))
        hair.uvs[i] = (across(p) + 0.5, on.eye - p[1])
        # Thin hairs where it begins.
        hair.tones[i] = (0.5, 1.0 - 0.34 * smooth(BEARD_EDGE, 0.95, much), hair.tones[i][2])
    return hair
