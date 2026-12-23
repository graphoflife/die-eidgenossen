"""Fire, bells, doors and the work of the people: struck, split and burning things."""
import math

from .dsp import *
from .water import groan


def fire(rng):
    """Burning logs: a soft flapping of flames, hissing sap, and cracks whose
    sizes differ a thousandfold, alone or in showers."""
    s = 24.0
    n = int(s * RATE)
    flap = times(low(noise(s, rng), 130, 0.8, True), wander(n, int(s * 7), rng, 0.1, 1.0, 1.4))
    breathe = times(band(noise(s, rng), 420, 0.5, True), wander(n, int(s * 3), rng, 0.2, 1.0))
    hiss = times(band(noise(s, rng), 5200, 0.7, True), wander(n, 14, rng, 0.0, 1.0, 5.0))
    x = mix(level(flap, -33), level(breathe, -39), level(hiss, -52))
    tiny = [tick(rng, rng.uniform(0.0005, 0.0025), rng.uniform(1800, 8500), 0.8) for _ in range(150)]
    scatter(x, tiny, 26, rng, 0.012, 1.25, wander(n, 40, rng, 0.05, 1.0, 2.0), g=0.55)
    at = 0.6
    while at < s:
        for k in range(rng.choice((1, 1, 1, 2, 3, 7))):
            hz = rng.uniform(600, 2400)
            crack = mix(tick(rng, rng.uniform(0.002, 0.007), hz * 1.8, 0.6), ring_down([(hz, 0.45, 0.004), (hz * 0.42, 0.4, 0.008)], 0.05, rng, 0.0001))
            add(x, int((at + k * rng.uniform(0.01, 0.06)) * RATE), peak(crack, 1.0), strength(rng, 0.10, 1.6) * 0.6, True)
        at += rng.expovariate(1.5)
    return level(x, -33)


# --- Bells. (part of the strike tone, strength, seconds of decay). Each part is
# two slightly different tones that beat against each other. ---

def bell(strike, seconds, slow, bright):
    parts = ((0.5, 0.55, 1.0, 0.0011), (1.0, 0.70, 0.62, 0.0008), (1.19, 0.75, 0.55, 0.0013), (1.506, 0.28, 0.36, 0.0010), (2.0, 1.0, 0.33, 0.0006), (2.51, 0.30, 0.20, 0.0012),
             (2.66, 0.26, 0.18, 0.0010), (3.01, 0.46, 0.15, 0.0006), (4.17, 0.34, 0.095, 0.0007), (5.43, 0.24, 0.062, 0.0008), (6.8, 0.17, 0.042, 0.001), (8.2, 0.11, 0.03, 0.001))

    def make(rng):
        hard = rng.uniform(0.75, 1.0)
        modes = []
        for ratio, loud, long, apart in parts:
            loud *= (bright * hard) ** max(math.log2(ratio), 0)
            modes += [(strike * ratio * (1 - apart), loud, slow * long), (strike * ratio * (1 + apart), loud * 0.6, slow * long * 0.93)]
        x = ring_down(modes, seconds, rng, 0.0012)
        # The clapper itself: iron on bronze.
        add(x, 0, tick(rng, 0.012, strike * 5, 0.5), 0.5 * bright * hard)
        x = room(x, 1.6, 2600, 0.10)
        return fade_ends(peak(x, 0.8 * hard), 0.0005, seconds * 0.3)
    return make


def cowbell(rng):
    """Riveted sheet iron with an iron clapper, on a neck that moves."""
    base = rng.uniform(300, 640)
    parts = [(1.0, 0.7, 0.19), (1.42, 0.55, 0.15), (1.93, 0.6, 0.11), (2.71, 0.5, 0.08), (3.36, 0.38, 0.06), (4.62, 0.30, 0.042), (6.1, 0.22, 0.028), (8.3, 0.12, 0.016)]
    parts = [(base * r * rng.uniform(0.97, 1.03), g * rng.uniform(0.6, 1.2), d) for r, g, d in parts]
    x = silence(2.6)
    at, blow = 0.01, rng.uniform(0.6, 1.0)
    for i in range(rng.randint(2, 6)):
        own = [(hz, g * rng.uniform(0.5, 1.3) * blow ** (k * 0.35), d) for k, (hz, g, d) in enumerate(parts)]
        add(x, int(at * RATE), mix(ring_down(own, 1.0, rng, 0.0004), gain(tick(rng, 0.004, base * 6, 0.6), 0.35)), blow)
        at += rng.choice((rng.uniform(0.13, 0.22), rng.uniform(0.3, 0.55)))
        blow = max(blow * rng.uniform(0.55, 1.15), 0.12)
        if at > 1.7:
            break
    return peak(cut_silence(x), 0.55)


# --- Doors and timber ---

def creak(rng):
    s = rng.uniform(0.6, 1.4)
    return gain(groan(rng, s, rng.uniform(38, 80), rng.uniform(70, 150), ((380, 45, 1.0), (760, 70, 0.8), (1420, 150, 0.45), (2700, 380, 0.15))), 0.4)


KNOCK = ((88, 1.0, 0.045), (148, 0.8, 0.034), (236, 0.55, 0.024), (405, 0.35, 0.014), (720, 0.2, 0.008), (1350, 0.1, 0.004))


def knock(rng, hard=1.0):
    modes = [(hz * rng.uniform(0.94, 1.06), g, d) for hz, g, d in KNOCK]
    return peak(mix(ring_down(modes, 0.4, rng, 0.001), gain(low(tick(rng, 0.005, 1200, 0.6), 3000), 0.8 * hard)), hard)


def latch(rng):
    """A wooden bar and an iron thumb latch."""
    x = silence(0.35)
    for at, g in ((0.0, 0.6), (rng.uniform(0.05, 0.10), 1.0)):
        hz = rng.uniform(1500, 2300)
        add(x, int(at * RATE), ring_down([(hz, 0.5, 0.010), (hz * 1.63, 0.4, 0.007), (hz * 2.4, 0.2, 0.004), (310, 0.5, 0.012)], 0.12, rng, 0.0003), g)
        add(x, int(at * RATE), tick(rng, 0.003, 2600, 0.6), g * 0.6)
    return peak(x, 0.4)


def door_open(rng):
    x = silence(1.7)
    add(x, 0, latch(rng), 0.8)
    s = rng.uniform(0.7, 1.1)
    add(x, int(0.16 * RATE), groan(rng, s, rng.uniform(34, 55), rng.uniform(75, 130), ((410, 45, 1.0), (830, 80, 0.7), (1650, 200, 0.35))), rng.uniform(0.12, 0.28))
    add(x, int((0.2 + s) * RATE), knock(rng, 0.5), 0.35)
    return peak(cut_silence(room(x, 0.3, 1800, 0.12)), 0.45)


def door_close(rng):
    x = silence(1.6)
    s = rng.uniform(0.5, 0.8)
    add(x, 0, groan(rng, s, rng.uniform(80, 120), rng.uniform(40, 60), ((390, 45, 1.0), (810, 80, 0.7), (1600, 200, 0.3))), rng.uniform(0.08, 0.2))
    add(x, int(s * RATE), knock(rng), 1.0)
    add(x, int((s + rng.uniform(0.05, 0.09)) * RATE), latch(rng), 0.6)
    return peak(cut_silence(room(x, 0.4, 1500, 0.15)), 0.6)


# --- Work ---

def chop(rng):
    """The axe bites, the log splits, the halves fall."""
    x = silence(1.5)
    split = mix(knock(rng), gain(times(band(noise(0.12, rng), 1700, 0.5), [math.exp(-i / 500) for i in range(int(0.12 * RATE))]), 1.1))
    add(x, 0, split, 1.0)
    for _ in range(rng.randint(5, 12)):
        add(x, int(rng.uniform(0.004, 0.06) * RATE), tick(rng, 0.003, rng.uniform(1200, 4200)), rng.uniform(0.1, 0.5))
    if rng.random() < 0.7:
        at = rng.uniform(0.30, 0.45)
        for _ in range(rng.randint(2, 4)):
            hz = rng.uniform(300, 620)
            add(x, int(at * RATE), ring_down([(hz, 0.7, 0.018), (hz * 2.6, 0.4, 0.009), (hz * 4.8, 0.15, 0.004)], 0.2, rng, 0.0006), rng.uniform(0.12, 0.35))
            at += rng.uniform(0.05, 0.16)
    return peak(cut_silence(room(x, 0.7, 1600, 0.12)), 0.75)


def anvil(rng):
    """The smith: heavy blows on glowing iron, light taps on the anvil between."""
    x = silence(5.2)
    hz, at = rng.uniform(1350, 1700), 0.02
    beat = rng.uniform(0.50, 0.62)
    for i in range(rng.randint(5, 8)):
        heavy = i % 3 != 2
        ring = 0.05 if heavy else 0.28  # the hot iron damps the blow
        modes = [(hz, 0.5, ring), (hz * 1.94, 0.45, ring * 0.8), (hz * 2.83, 0.35, ring * 0.6), (hz * 4.05, 0.22, ring * 0.4), (190, 0.9 if heavy else 0.2, 0.02)]
        add(x, int(at * RATE), mix(ring_down(modes, 1.2, rng, 0.0003), gain(tick(rng, 0.004, 3000, 0.5), 0.6)), rng.uniform(0.75, 1.0) if heavy else 0.4)
        at += beat * (1.0 if heavy else 0.62) * rng.uniform(0.95, 1.06)
    return peak(cut_silence(room(x, 0.9, 2200, 0.18)), 0.6)


def mallet(rng):
    """A carpenter drives a wooden peg: the pitch climbs as it goes in."""
    x = silence(4.2)
    hz, at = rng.uniform(330, 460), 0.02
    for i in range(rng.randint(4, 8)):
        body = ring_down([(hz, 0.8, 0.018), (hz * 2.4, 0.4, 0.009), (hz * 4.4, 0.15, 0.005), (120, 0.6, 0.03)], 0.25, rng, 0.0006)
        add(x, int(at * RATE), mix(body, gain(low(tick(rng, 0.003, 1600, 0.6), 4000), 0.5)), rng.uniform(0.7, 1.0))
        hz *= 1.035
        at += rng.uniform(0.36, 0.50)
    return peak(cut_silence(room(x, 0.8, 1800, 0.16)), 0.6)


def cart(rng):
    """Two iron-bound wheels roll over cobbles; axle and boards complain."""
    s = 9.0
    n = int(s * RATE)
    pass_by = envelope(n, [(0, 0), (s * 0.45, 1), (s * 0.6, 0.9), (s, 0)])
    x = times(level(low(noise(s, rng), 160), -28), pass_by)
    at = 0.1
    bumps = []
    for _ in range(40):
        hz = rng.uniform(95, 190)
        bumps.append(peak(mix(ring_down([(hz, 1.0, 0.03), (hz * 2.1, 0.6, 0.018), (hz * 3.7, 0.35, 0.010)], 0.2, rng, 0.0015), gain(tick(rng, 0.003, rng.uniform(1300, 3200), 0.7), 0.5)), 1.0))
    while at < s - 0.3:
        add(x, int(at * RATE), rng.choice(bumps), strength(rng, 0.15, 2.0) * 0.5 * pass_by[int(at * RATE)])
        at += rng.expovariate(17)
    at = 0.8
    while at < s - 1:
        add(x, int(at * RATE), groan(rng, 0.38, 210, 260, ((820, 90, 1.0), (1640, 160, 0.6), (2900, 350, 0.25))), 0.07 * pass_by[int(at * RATE)])
        at += 1.42 + rng.uniform(-0.05, 0.05)
    return peak(room(x, 0.7, 1500, 0.2), 0.6)
