"""Brook, river, lake, mill, boat and splashes: water sounds are bubbles that
close, each with its own pitch, over the hush of the current."""
import math

from .dsp import *


def bubbles(rng, count, smallest, largest, shape=1.6):
    """Small ones are far more frequent than large ones."""
    stock = []
    for _ in range(count):
        r = smallest * (largest / smallest) ** (rng.random() ** shape)
        # Large bubbles are louder.
        stock.append(gain(bubble(rng, r, rng.choice((0.0, 0.05, 0.12, 0.25))), (r / largest) ** 0.55))
    return stock


def flow(seconds, bands, rng):
    parts = []
    for hz, q, speed, db in bands:
        x = band(noise(seconds, rng), hz, q, True)
        parts.append(level(times(x, wander(len(x), int(seconds * speed), rng, 0.45, 1.0, step=16)), db))
    return mix(*parts)


def brook(rng):
    """Clear shallow water between stones: bright gurgling in changing places."""
    s = 26.0
    x = flow(s, ((700, 0.8, 1.7, -35), (1700, 0.7, 2.9, -34), (4200, 0.6, 4.1, -38)), rng)
    n = len(x)
    y = silence(s)
    for hz_share in ((2.0, 6.5, 26), (1.1, 3.4, 60), (0.6, 1.8, 90)):  # three little falls of their own
        stock = bubbles(rng, 160, hz_share[0], hz_share[1])
        scatter(y, stock, hz_share[2] * 2.6, rng, 0.10, 2.2, wander(n, int(s * 1.5), rng, 0.05, 1.0, 1.7))
    return level(mix(x, level(y, -26)), -25)


def river(rng):
    """A broad current: low hush, slow surges, dark gurgling."""
    s = 31.0
    x = flow(s, ((190, 0.7, 0.6, -31), (430, 0.7, 0.9, -28), (980, 0.6, 1.4, -31), (2300, 0.6, 2.2, -36), (5200, 0.7, 3.0, -43)), rng)
    y = scatter(silence(s), bubbles(rng, 220, 1.6, 11.0, 1.2), 150, rng, 0.08, 2.1, wander(len(x), 40, rng, 0.1, 1.0, 1.5))
    return level(mix(x, level(low(y, 4500, ring=True), -26.5)), -25)


def lake(rng):
    """Small waves run up the shore, each different, with quiet between."""
    s = 33.0
    x = level(band(noise(s, rng), 420, 0.6, True), -52)
    at = 0.4
    while at < s - 1.0:
        size = rng.uniform(0.25, 1.0)
        long = rng.uniform(0.9, 2.0)
        n = int(long * RATE)
        wash = mix(gain(band(noise(long, rng), rng.uniform(380, 700), 0.7), 1.0), gain(band(noise(long, rng), rng.uniform(1500, 2800), 0.6), 0.35))
        wash = times(wash, envelope(n, [(0, 0), (long * 0.22, 1), (long * 0.45, 0.4), (long, 0)]))
        add(x, int(at * RATE), wash, 0.10 * size, True)
        for _ in range(int(16 * size)):
            add(x, int((at + rng.uniform(0.08, long * 0.8)) * RATE), bubble(rng, rng.uniform(1.6, 7.5), 0.15), rng.uniform(0.004, 0.05) * size, True)
        at += rng.uniform(1.2, 3.4)
    return level(x, -30)


def mill(rng):
    """A wheel under a wooden channel: boards strike the water one after the
    other, water pours from them, the axle groans once each turn."""
    boards, beat = 16, 0.56
    turn = boards * beat
    s = turn * 3
    x = flow(s, ((300, 0.7, 0.9, -32), (850, 0.6, 1.8, -29), (2100, 0.5, 3.0, -32), (5000, 0.6, 4.0, -40)), rng)
    drops = bubbles(rng, 150, 1.4, 8.0, 1.2)
    marks = [(rng.uniform(-0.05, 0.05), rng.uniform(0.6, 1.0), rng.uniform(70, 105)) for _ in range(boards)]
    for i in range(boards * 3):
        late, hard, hz = marks[i % boards]
        at = (i + 0.5) * beat + late
        slap = mix(gain(ring_down([(hz, 1.0, 0.045), (hz * 2.2, 0.5, 0.025), (hz * 4.1, 0.2, 0.012)], 0.3, rng, 0.003), 0.16),
                   gain(times(band(noise(0.35, rng), 900, 0.5), [min(k / 400, 1) * math.exp(-k / 4200) for k in range(int(0.35 * RATE))]), 0.34))
        add(x, int(at * RATE), slap, 1.7 * hard * rng.uniform(0.8, 1.1), True)
        for _ in range(14):
            add(x, int((at + rng.uniform(0.05, 0.5)) * RATE), rng.choice(drops), rng.uniform(0.02, 0.17), True)
        if i % 8 == 3:
            add(x, int(at * RATE), groan(rng, 0.8, 34, 48, ((210, 40, 1.0), (460, 60, 0.6), (930, 120, 0.25))), 0.10, True)
    return level(x, -25)


def groan(rng, seconds, start, end, body):
    """Wood that sticks and slips: a row of tiny jerks through its resonances."""
    x = silence(seconds + 0.15)
    t = 0.0
    while t < seconds:
        part = t / seconds
        x[int(t * RATE)] += math.sin(math.pi * part) ** 0.6 * rng.uniform(0.5, 1.0)
        pace = start + (end - start) * part + 8 * math.sin(part * 9)
        t += rng.uniform(0.88, 1.13) / max(pace, 12)
    return peak(mix(*[gain(band(x, hz * rng.uniform(0.95, 1.05), hz / wide), g) for hz, wide, g in body]), 1.0)


def splash(rng, seconds, size, bright=1.0):
    """Entry, thrown-up water, bubbles, the last drops falling back."""
    x = silence(seconds)
    n = len(x)
    body = mix(gain(band(noise(seconds, rng), 420 / size ** 0.3, 0.7), 0.8), gain(band(noise(seconds, rng), 1500, 0.5), 0.55 * bright), gain(band(noise(seconds, rng), 4200, 0.6), 0.3 * bright))
    rough = wander(n, int(seconds * 70), rng, 0.2, 1.0, step=8)
    add(x, 0, times(times(body, rough), envelope(n, [(0, 0), (0.018, 1), (0.09 * size, 0.55), (0.28 * size, 0.12), (seconds, 0)])), 0.7)
    for _ in range(int(26 * size)):
        at = min(rng.expovariate(1 / (0.11 * size)), seconds - 0.06)
        add(x, int((0.02 + at) * RATE), bubble(rng, rng.uniform(1.2, 8.0 * size), 0.2), rng.uniform(0.03, 0.30) * math.exp(-at * 2))
    for _ in range(int(9 * size)):
        add(x, int(rng.uniform(0.2, 0.9) * seconds * RATE), bubble(rng, rng.uniform(0.7, 2.2), 0.1), rng.uniform(0.02, 0.09))
    return fade_ends(x, 0.001, 0.05)


def plop(rng):
    """A fish rises or a frog jumps: one round gulp, a few after-bubbles."""
    x = silence(0.55)
    add(x, 0, times(band(noise(0.12, rng), rng.uniform(700, 1300), 0.7), envelope(int(0.12 * RATE), [(0, 0), (0.006, 1), (0.12, 0)])), 0.5)
    at = rng.uniform(0.012, 0.03)
    for k in range(rng.randint(2, 5)):
        add(x, int(at * RATE), bubble(rng, rng.uniform(4.0, 9.5) / (1 + 0.4 * k), 0.30), rng.uniform(0.5, 1.0) / (1 + 0.5 * k))
        at += rng.uniform(0.02, 0.09)
    for _ in range(rng.randint(2, 6)):
        add(x, int(rng.uniform(0.12, 0.45) * RATE), bubble(rng, rng.uniform(0.7, 1.8)), rng.uniform(0.02, 0.10))
    return peak(cut_silence(x), 0.55)


def oar(rng):
    """The blade dips in, pulls, swirls and lifts out dripping."""
    x = silence(1.9)
    add(x, 0, splash(rng, 0.6, 0.55, 0.6), 0.45)
    pull = times(mix(band(noise(0.9, rng), 330, 0.8), gain(band(noise(0.9, rng), 1100, 0.7), 0.4)), envelope(int(0.9 * RATE), [(0, 0), (0.3, 1), (0.6, 0.6), (0.9, 0)]))
    add(x, int(0.12 * RATE), pull, 0.42)
    for _ in range(18):
        add(x, int(rng.uniform(0.15, 1.0) * RATE), bubble(rng, rng.uniform(2.5, 10), 0.2), rng.uniform(0.03, 0.22))
    for _ in range(14):
        at = 1.0 + rng.expovariate(3.6)
        add(x, int(at * RATE), bubble(rng, rng.uniform(0.7, 2.0)), rng.uniform(0.04, 0.15))
    return peak(fade_ends(x, 0.001, 0.1), 0.55)


def oar_creak(rng):
    """The oar turns in its wooden pin."""
    x = groan(rng, rng.uniform(0.35, 0.6), 60, 105, ((310, 60, 1.0), (720, 90, 0.7), (1450, 200, 0.3)))
    add(x, int(rng.uniform(0.02, 0.08) * RATE), ring_down([(170, 1, 0.02), (390, 0.6, 0.012)], 0.12, rng), 0.7)
    return peak(x, 0.45)
