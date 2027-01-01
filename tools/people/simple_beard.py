"""Beards in the simple manner: like the hair a few broad soft clumps with a clean edge, laid round jaw and chin. They hang on the
skin of the head of the player and move with it."""

import math

from people.locks import Scalp, smooth, unit
from people.numbers import normals_of
from people.simple_hair import Simple, on_hair, shell

# For every kind that goes round the jaw: how far to the side it begins, degrees from the front; thickness at cheek and chin;
# how far it hangs below the chin, metres; broad clumps, their depth; so much higher on the cheek and lower on the neck, metres.
KINDS = {
    "goatee": (31.0, 0.0030, 0.0085, 0.014, [0.9, 1.1, 1.1, 0.9], 0.0015, (-0.014, 0.0)),
    "short": (99.0, 0.0042, 0.0066, -0.002, [1.0] * 8, 0.0, (0.0, 0.006)),
    "full": (99.0, 0.0060, 0.0130, 0.018, [0.9, 1.0, 1.0, 1.1, 1.1, 1.0, 1.0, 0.9], 0.002, (0.007, 0.018)),
    "long": (99.0, 0.0060, 0.0140, 0.080, [0.9, 1.0, 1.0, 1.2, 1.2, 1.0, 1.0, 0.9], 0.003, (0.007, 0.018))}
ALL = ("moustache", *KINDS)
# Upper edge, metres over the eyes, at 0 (below the lip), 20, 45, 70 and 97 degrees; and the lower one under the jaw.
UPPER = ((0.0, -0.084), (14.0, -0.082), (24.0, -0.066), (50.0, -0.054), (74.0, -0.034), (85.0, -0.002), (99.0, 0.008))
LOWER = ((0.0, -0.112), (27.0, -0.109), (50.0, -0.099), (75.0, -0.084), (90.0, -0.056), (99.0, -0.024))
# How far the middle of the head lies behind the pupils in this drawing, metres.
MIDDLE = -0.010
# The moustache lies so deep in the skin, share of its thickness: never a shelf over the lip.
LIES = 0.20
# Its width in the middle and how much of it is left at the parting below the nose, share.
MOUSTACHE_WIDE = 0.0195
PARTED = 0.42
# Moustache: half length of one side, height of its middle over the mouth, how far the ends droop, half thickness, metres.
MOUSTACHE = (0.038, 0.0142, 0.0250, 0.0052)


def line(points, x):
    for (a, p), (b, q) in zip(points, points[1:]):
        if x <= b:
            t = (x - a) / (b - a)
            return p + (q - p) * t * t * (3.0 - 2.0 * t)
    return points[-1][1]


def face_of(head):
    points = [head.points[i] for i in head.first]
    triangles = [tuple(head.same[i] for i in t) for t in head.order if not any(head.inside[i] for i in t)]
    triangles = [t for t in triangles if len(set(t)) == 3]
    return Scalp(points, normals_of(points, triangles), triangles, head.pupil[1])


def beard(head, kind):
    hair = Simple(face_of(head), 9)
    if kind != "moustache":
        round_the_jaw(hair, *KINDS[kind])
    moustache(hair, head, 0.62 if kind in ("short", "goatee") else 1.0)
    return hair


def on_face(hair, angle, up, back=0.0):
    a = math.radians(angle)
    (x, y, z), _ = on_hair(hair, (0.075 * math.sin(a), up, MIDDLE + back - 0.090 * math.cos(a)), 0.0)
    return x, y, z


def round_the_jaw(hair, wide, cheek, chin, hangs, sizes, deep, more):
    eye = hair.scalp.eye

    def way(u):
        angle = wide * (2.0 * u - 1.0)
        far = abs(angle)
        side = smooth(14.0, 45.0, far)
        top, low = line(UPPER, far) + more[0] * side, line(LOWER, far) - more[1] * smooth(20.0, 60.0, far)
        path = [on_face(hair, angle, top + (low - top) * k / 7) for k in range(8)]
        middle = math.exp(-(far / 34.0) ** 2)
        x, y, z = path[-1]
        if hangs > 0.0 and middle > 0.05:
            # From the chin it falls down, narrower at the end.
            path += [(x * (1.0 - 0.45 * t * middle), y - hangs * middle * t, z + (0.012 + 0.10 * hangs) * t * t) for t in (0.25, 0.5, 0.75, 1.0)]
        else:
            path += [on_face(hair, angle * 0.96, low - 0.006 * t, 0.010 * t) for t in (0.5, 1.0)]
        return path

    def high(u, v):
        ahead = math.exp(-(wide * (2.0 * u - 1.0) / 40.0) ** 2)
        return (cheek + (chin - cheek) * ahead) * smooth(0.0, 0.42, v) * smooth(1.0, 0.86 if wide > 45.0 else 0.55, abs(2.0 * u - 1.0))
    shell(hair, way, high, sizes, lambda u, v: deep * smooth(0.1, 0.6, v), point=0.004 if deep else 0.0, least=0.0004)


def ahead(scalp, x, y):
    """The foremost skin at this place, seen from the front."""
    best = 0.0
    for t in scalp.triangles:
        a, b, c = (scalp.points[i] for i in t)
        whole = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(whole) < 1e-12 or min(a[2], b[2], c[2]) > best:
            continue
        s = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / whole
        r = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / whole
        if s >= 0.0 and r >= 0.0 and s + r <= 1.0:
            best = min(best, a[2] + s * (b[2] - a[2]) + r * (c[2] - a[2]))
    return best


def moustache(hair, head, much):
    long, up, droop, thick = MOUSTACHE
    mouth = head.middle - hair.scalp.eye
    for side in (1.0, -1.0):
        path = []
        for i in range(9):
            t = i / 8
            x, y = side * (long * t - 0.0020), mouth + up - droop * t ** 2.2
            path.append(((x, hair.scalp.eye + y, ahead(hair.scalp, x, hair.scalp.eye + y) + LIES * thick), unit((0.9 * x / long, 0.0, -1.0))))
        hair.lock(path, MOUSTACHE_WIDE * (0.7 + 0.3 * much), 2.0 * thick * (0.4 + 0.6 * much), start=PARTED, point=2.0)
