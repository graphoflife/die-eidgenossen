"""All cuts in the simple manner, each a few numbers for the tools in simple_hair.py. A new one: one entry in STYLES."""

import math

from people.combed_hair import between
from people.locks import smooth
from people.simple_hair import EVEN, HIGH, SHORT, Simple, ball, braid, bundle, cloud, crop, gathered, on_hair, parting, shell, to_all_sides

PI = math.pi
SMALL = [1.0] * 14
# Curls end in a round line at the nape.
ROUND = SHORT[:9] + [(1.90, -0.028), (2.20, -0.052), (PI, -0.060)]

# Curls fall unevenly over the forehead.
LOCKS = [(0.0, 0.060), (0.20, 0.050), (0.42, 0.061), (0.62, 0.049)]


def level(thick):
    return [(0.0, thick), (PI, thick)]


def raised(ends, by):
    return [(a, up + by) for a, up in ends]


# --- short, from the whorl ---
def swept(s):
    return crop(Simple(s, 3), SHORT, [(0.0, 0.021), (0.7, 0.019), (1.2, 0.010), (1.7, 0.009), (2.3, 0.012), (PI, 0.013)], calm=0.9)


def buzz(s):
    return crop(Simple(s, 3), raised(SHORT, 0.004), level(0.0045), EVEN, sweep=0.0, deep=0.0, point=0.0, top=0.006)


def fade(s):
    return crop(Simple(s, 3), HIGH, [(0.0, 0.020), (0.8, 0.016), (1.3, 0.007), (PI, 0.006)], sweep=0.35, deep=0.006, point=0.012, top=0.017)


def undercut(s):
    return crop(Simple(s, 3), HIGH, [(0.0, 0.030), (0.7, 0.026), (1.2, 0.012), (PI, 0.007)], [1.5, 1.3, 1.1, 0.9, 0.9, 0.9, 0.9, 0.9, 1.1, 1.4], sweep=1.0, deep=0.009, point=0.024, top=0.020)


def quiff(s):
    ends = [(0.0, 0.066), (0.45, 0.064)] + SHORT[2:]
    return crop(Simple(s, 3), ends, [(0.0, 0.040), (0.5, 0.034), (0.9, 0.013), (1.3, 0.008), (PI, 0.011)], sweep=0.25, deep=0.008, point=0.010, top=0.018)


def messy(s):
    return crop(Simple(s, 3), raised(SHORT, -0.012), [(0.0, 0.026), (0.9, 0.024), (1.5, 0.020), (PI, 0.020)], [1.3, 0.8, 1.1, 0.7, 1.0, 1.2, 0.8, 1.1, 0.8, 1.2, 0.9, 1.1], sweep=0.45, deep=0.011, point=0.020, top=0.022, turn=0.6, calm=0.6)


def bowl(s):
    ends = [(0.0, 0.050), (0.35, 0.046), (0.8, 0.034), (1.1, 0.012), (1.6, -0.006), (2.2, -0.030), (PI, -0.040)]
    return crop(Simple(s, 3), ends, level(0.019), EVEN, sweep=0.0, deep=0.004, point=0.004, top=0.013, turn=0.0)


def page(s):
    ends = [(0.0, 0.052), (0.30, 0.050), (0.62, 0.038), (0.92, -0.006), (1.15, -0.098), (1.6, -0.112), (PI, -0.118)]
    return crop(Simple(s, 3), ends, [(0.0, 0.016), (0.8, 0.017), (1.2, 0.022), (PI, 0.020)], SMALL, sweep=0.0, deep=0.005, point=0.0015, top=0.013, turn=0.0)


def ring(s):
    return crop(Simple(s, 3), raised(SHORT, 0.004), level(0.017), EVEN, sweep=0.0, deep=0.004, point=0.006, whorl=(0.0, 0.128, 0.010), top=0.014, hole=0.52)


def rim(s):
    """Bald, with a rim of hair from ear to ear."""
    hair = Simple(s, 3)
    whole = to_all_sides(hair, raised(SHORT, 0.004))

    def way(u):
        # Low at the temples, higher behind.
        path = whole(0.205 + 0.59 * u)
        begin = 12.0 + 6.0 * smooth(0.22, 0.0, min(u, 1.0 - u))
        return [between(path, (begin + (24.0 - begin) * i / 14) / 24.0) for i in range(15)]
    shell(hair, way, lambda u, v: 0.0105 * smooth(-0.25, 0.45, v), [1.0] * 9, lambda u, v: 0.002 * smooth(0.1, 0.5, v), point=0.004, lid=True)
    return hair


def curls(s):
    return cloud(Simple(s, 3), LOCKS + raised(ROUND[2:], -0.004), 0.014, 0.024, 0.036, up=0.40, melt=0.003)


def afro(s):
    """One large soft cloud."""
    return cloud(Simple(s, 3), LOCKS + raised(ROUND[2:], 0.002), 0.030, 0.034, 0.048, up=0.60, melt=0.005)


def pixie(s):
    ends = [(0.0, 0.034), (0.55, 0.040), (0.90, 0.030), (1.10, -0.004), (1.26, -0.026), (1.45, -0.020), (1.70, -0.010), (2.10, -0.056), (PI, -0.080)]
    return crop(Simple(s, 3), ends, [(0.0, 0.017), (0.9, 0.016), (1.5, 0.012), (PI, 0.013)], sweep=0.8, deep=0.007, point=0.020, top=0.018)


# --- falling from a parting ---
def side_parting(s):
    """Around 1950: a clear parting, brushed down and back."""
    return parting(Simple(s, 5), -0.016, shift=0.034, brow=0.0, ears=False, sizes=(1.2, 1.0, 1.0, 1.0), thick=0.015, deep=0.004, point=0.004, swing=0.0, wide=0.94)


def parted(s):
    return parting(Simple(s, 5), -0.135, shift=0.003, brow=0.3, thick=0.016, wide=0.98)


def jaw(s):
    """Parted at the side, over the ear and behind it down to the jaw: face, temple and ear stay free."""
    return parting(Simple(s, 5), -0.086, shift=0.030, brow=0.10, thick=0.021, deep=0.006, swing=0.004, tuck=1.0, front=0.5, wide=0.92, slim=0.55)


def shaggy(s):
    return parting(Simple(s, 5), -0.120, shift=0.012, brow=0.6, thick=0.020, deep=0.010, point=0.030, swing=0.008, waves=12.0)


def bob(s):
    return parting(Simple(s, 5), -0.088, shift=0.026, brow=0.15, front=0.35, thick=0.019, deep=0.004, point=0.004, swing=0.002, wide=1.02)


def shoulder(s):
    return parting(Simple(s, 5), -0.150, shift=0.022, brow=0.25, front=0.3)


def loose(s):
    return parting(Simple(s, 5), -0.290, shift=0.006, brow=0.25, front=0.3, thick=0.019, swing=0.005, wide=0.98, point=0.022, behind=True)


def long_waves(s):
    return parting(Simple(s, 5), -0.250, shift=0.018, brow=0.5, thick=0.018, swing=0.010, waves=14.0, ripple=0.006, point=0.022, behind=True)


def water_waves(s):
    """Around 1930: waves close to the head, to the jaw."""
    return parting(Simple(s, 5), -0.070, shift=0.030, brow=0.5, thick=0.011, deep=0.002, swing=0.007, waves=16.0, ripple=0.008, point=0.004, wide=0.96)


# --- combed back ---
NAPE, SIDES, HIGH_UP, TOP = (0.0, -0.034, 0.122), (0.052, -0.040, 0.074), (0.0, 0.024, 0.126), (0.0, 0.118, 0.078)


def knot(s):
    hair = gathered(Simple(s, 8), NAPE, part=True)
    ball(hair, NAPE, (0.034, 0.031, 0.026), off=0.024)
    return hair


def high_bun(s):
    hair = gathered(Simple(s, 8), TOP)
    ball(hair, TOP, (0.036, 0.036, 0.030), off=0.026)
    return hair


# Beside the forehead, along the temple and the cheek: aside, over the eyes, back.
LOOSE = ((0.030, 0.072, -0.079), (0.050, 0.058, -0.074), (0.064, 0.030, -0.066), (0.071, -0.004, -0.054), (0.070, -0.036, -0.050), (0.063, -0.060, -0.056))


def tail(s, long=-0.200, at=HIGH_UP):
    hair = gathered(Simple(s, 8), at)
    _, y, z = at
    ball(hair, at, (0.019, 0.019, 0.017), (1.0, 1.0), off=0.014)
    bundle(hair, [(0.0, y, z + 0.002), (0.0, y + 0.008, z + 0.022), (0.0, y - 0.022, z + 0.036), (0.004, y - 0.085, z + 0.032), (0.0, 0.6 * long, z + 0.020), (0.0, long, z + 0.012)], 0.046, 0.034, start=0.80)
    # A soft strand at each temple frames the face.
    for side in (1.0, -1.0):
        bundle(hair, [(side * x, y, z) for x, y, z in LOOSE], 0.013, 0.007, strands=1, start=0.55, point=1.6, out=(side, 0.0, -0.6), count=15)
    return hair


def queue(s):
    """Men: tied at the nape, a short tail."""
    hair = gathered(Simple(s, 8), NAPE)
    ball(hair, NAPE, (0.016, 0.014, 0.014), (1.0, 1.0), off=0.012)
    bundle(hair, [(0.0, -0.036, 0.120), (0.0, -0.060, 0.134), (0.0, -0.095, 0.134), (0.0, -0.140, 0.126)], 0.028, 0.022, strands=2)
    return hair


def one_plait(s):
    hair = gathered(Simple(s, 8), NAPE, part=True)
    ball(hair, NAPE, (0.027, 0.024, 0.016), (1.0, 1.0), deep=0.05, off=0.008)
    braid(hair, [(0.0, -0.032, 0.122), (0.0, -0.070, 0.132), (0.0, -0.130, 0.128), (0.0, -0.200, 0.116), (0.0, -0.290, 0.108)], 0.021)
    return hair


def two_plaits(s):
    hair = gathered(Simple(s, 8), SIDES, part=True)
    for side in (1.0, -1.0):
        ball(hair, (side * SIDES[0], *SIDES[1:]), (0.025, 0.023, 0.016), (1.0, 1.0), deep=0.05, off=0.006)
        braid(hair, [(side * 0.050, -0.036, 0.080), (side * 0.074, -0.062, 0.056), (side * 0.082, -0.110, 0.028), (side * 0.084, -0.180, 0.002), (side * 0.078, -0.250, -0.020)], out=(side, 0.0, 0.2))
    return hair


def over_ears(s):
    """Plaits laid in a round over each ear."""
    hair = gathered(Simple(s, 8), SIDES, part=True)
    for side in (1.0, -1.0):
        ball(hair, (side * SIDES[0], *SIDES[1:]), (0.022, 0.020, 0.010), (1.0, 1.0))
        way = [(side * (0.088 + 0.003 * k / 12), -0.012 + 0.023 * math.cos(math.tau * k / 12), 0.018 - 0.023 * math.sin(math.tau * k / 12)) for k in range(13)]
        braid(hair, way, 0.0135, 1.0, (side, 0.0, 0.0), False)
        ball(hair, (side * 0.084, -0.012, 0.018), (0.019, 0.019, 0.014), (1.0, 1.0), off=0.012)
    return hair


def crown(s):
    hair = gathered(Simple(s, 8), NAPE, part=True)
    on = []
    for k in range(17):
        a = math.tau * k / 16
        (x, y, z), _ = on_hair(hair, (0.082 * math.sin(a), 0.070 + 0.023 * math.cos(a), 0.022 - 0.086 * math.cos(a)), 0.018)
        on.append((x, y - s.eye, z))
    braid(hair, on, 0.0165, 1.0, lambda p: (p[0], 0.7 * (p[1] - s.eye), p[2] - 0.022), False)
    ball(hair, NAPE, (0.026, 0.022, 0.018), off=0.016)
    return hair


# Name: on whose head it is made, and how.
MEN = {"swept": swept, "bowl": bowl, "page": page, "parted": parted, "queue": queue, "ring": ring, "side_parting": side_parting, "buzz": buzz, "fade": fade, "undercut": undercut,
    "quiff": quiff, "curls": curls, "afro": afro, "messy": messy, "jaw": jaw, "shaggy": shaggy, "rim": rim}
WOMEN = {"shoulder": shoulder, "loose": loose, "knot": knot, "crown": crown, "one_plait": one_plait, "two_plaits": two_plaits, "over_ears": over_ears, "water_waves": water_waves, "bob": bob, "pixie": pixie,
    "tail": tail, "high_bun": high_bun, "long_waves": long_waves}
STYLES = {**{name: ("player", make) for name, make in MEN.items()}, **{name: ("woman_1", make) for name, make in WOMEN.items()}}
