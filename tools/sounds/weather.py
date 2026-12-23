"""Wind, rain and thunder. Every loop has its own length, so together they
never repeat at the same moment."""
import math

from .dsp import *


def shimmer(x, per_second, depth, rng):
    """Restless strength, as from many small things that move by themselves."""
    n = len(x)
    curve = wander(n, int(n / RATE * per_second), rng, 1.0 - depth, 1.0 + depth, step=16)
    return times(x, curve)


# --- Wind. Only the steady rustle is stored; the gusts come from the game. ---

def wind_low(rng):
    """Air over open land: soft pressure, no rumble in the ears."""
    s = 23.0
    x = low(high(noise(s, rng), 70, ring=True), 210, 0.6, True)
    y = band(noise(s, rng), 380, 0.7, True)
    return mix(level(shimmer(x, 1.3, 0.45, rng), -24), level(shimmer(y, 0.9, 0.6, rng), -31))


def wind_grass(rng):
    """Dry blades that brush along each other: airy, high, in small waves."""
    s = 27.0
    parts = []
    for hz, q, speed, db in ((1900, 0.7, 2.0, -31), (3600, 0.8, 3.1, -27), (6200, 0.9, 4.3, -29), (9000, 1.0, 5.7, -35)):
        parts.append(level(shimmer(shimmer(band(noise(s, rng), hz, q, True), speed, 0.65, rng), 17, 0.35, rng), db))
    x = mix(*parts)
    blades = [tick(rng, rng.uniform(0.001, 0.006), rng.uniform(2500, 8000), 0.8) for _ in range(120)]
    return scatter(x, blades, 260, rng, 0.02, 2.2, wander(len(x), 50, rng, 0.0, 1.0, 2.0), g=0.5)


def wind_needles(rng):
    """Spruces: each needle sings a faint note, together a deep soft sough."""
    s = 31.0
    parts = []
    for hz, q, speed, db in ((330, 0.8, 0.5, -31), (620, 0.9, 0.7, -26), (1050, 0.9, 0.9, -27), (1800, 0.8, 1.2, -32), (3400, 0.7, 1.7, -40)):
        x = band(noise(s, rng), hz, q, True)
        parts.append(level(shimmer(shimmer(x, speed, 0.55, rng), 6, 0.2, rng), db))
    return mix(*parts)


def wind_leaves(rng):
    """Broad leaves flutter and tap on each other thousands of times."""
    s = 25.0
    n = int(s * RATE)
    leaves = []
    for _ in range(200):
        hz = rng.uniform(1100, 5200)
        leaves.append(mix(tick(rng, rng.uniform(0.002, 0.009), hz, 0.9), ring_down([(hz * 0.6, 0.25, 0.0025)], 0.02, rng)))
    x = silence(s)
    waves = times(wander(n, 34, rng, 0.15, 1.0), wander(n, 160, rng, 0.35, 1.0))
    scatter(x, leaves, 2300, rng, 0.05, 2.3, waves)
    air = times(band(noise(s, rng), 2700, 0.5, True), waves)
    return level(mix(level(x, -25), level(air, -29)), -25)


def wind_gap(rng):
    """Storm around eaves and ridges: tones that swell and slide, never steady."""
    s = 29.0
    n = int(s * RATE)
    total = level(low(high(noise(s, rng), 80, ring=True), 260, ring=True), -34)
    for base, spread, db in ((240, 0.28, -28), (415, 0.33, -30), (690, 0.38, -36)):
        source = noise(s, rng)
        slide = wander(n, 13, rng, 1 - spread, 1 + spread)
        loud = wander(n, 11, rng, 0.0, 1.0, 1.6)
        y = silence(s)
        s1 = s2 = 0.0
        for start in range(-RATE // 48 * 48, n, 48):
            c, a = math.cos(TAU * base * slide[start] / RATE), TAU * base * slide[start] / RATE / 26
            b, a1, a2 = a / (1 + a), -2 * c / (1 + a), (1 - a) / (1 + a)
            for i in range(start, min(start + 48, n)):
                v = source[i]
                o = b * v + s1
                s1 = s2 - a1 * o
                s2 = -b * v - a2 * o
                y[i] = o
        total = mix(total, level(times(y, loud), db))
    return total


# --- Rain. Near drops are heard one by one, far ones melt into a wash: the
# loudness of the single drops follows how many fall at each distance. ---

def drop_grass(rng):
    big = rng.random()
    return low(tick(rng, 0.002 + 0.006 * big, rng.uniform(1900, 3800) - 1300 * big, 0.7), 6000)


def drop_leaf(rng):
    hz = rng.uniform(750, 2900)
    body = ring_down([(hz, 0.7, rng.uniform(0.0015, 0.005)), (hz * 1.72, 0.35, 0.0015)], 0.03, rng)
    return peak(mix(body, gain(tick(rng, 0.0016, rng.uniform(3000, 6500), 0.8), 0.7)), 1.0)


def drop_stone(rng):
    spray = high(noise(rng.uniform(0.008, 0.03), rng), 4200)
    spray = times(spray, [math.exp(-5.0 * i / len(spray)) for i in range(len(spray))])
    return peak(mix(gain(tick(rng, 0.0012, rng.uniform(2600, 7000), 0.7), 0.9), gain(spray, rng.uniform(0.04, 0.22))), 1.0)


def drop_water(rng):
    x = gain(tick(rng, 0.0015, rng.uniform(3000, 7000), 0.7), 0.35)
    if rng.random() < 0.55:
        late = silence(rng.uniform(0.002, 0.012))
        x = mix(x, late + gain(bubble(rng, 0.4 * 6.5 ** rng.random(), 0.12), rng.uniform(0.2, 0.8)))
    return peak(x, 1.0)


def drop_shingle(rng):
    """Thin split boards over an attic: a dull knock with a woody pitch."""
    hz = rng.uniform(210, 720)
    body = ring_down([(hz, 0.8, rng.uniform(0.005, 0.014)), (hz * 2.3, 0.35, 0.004), (hz * 3.9, 0.12, 0.002)], 0.07, rng)
    return peak(mix(body, gain(low(tick(rng, 0.002, 1700, 0.7), 2500), 0.35)), 1.0)


def rain_on(drop, seconds, per_second, wash, wash_db, db, steep=2.0, most=1.0):
    """A bed of single drops over the faint sum of all the others."""
    def make(rng):
        stock = [drop(rng) for _ in range(260)]
        x = scatter(silence(seconds), stock, per_second, rng, 0.035, steep, most=most)
        far = wash(noise(seconds, rng))
        return level(mix(level(x, db), level(shimmer(far, 0.6, 0.22, rng), wash_db)), db)
    return make


def soft(x, bottom, top, tilt=-6.0):
    return shelf(low(high(x, bottom, 0.6, True), top, 0.5, True), 2200, tilt, True)


rain_far = rain_on(drop_grass, 31.0, 300, lambda x: soft(x, 320, 3300, -5), -25.5, -25, 2.6, 0.22)
rain_grass = rain_on(drop_grass, 23.0, 950, lambda x: soft(x, 500, 5200), -33, -25)
rain_leaves = rain_on(drop_leaf, 24.0, 900, lambda x: soft(x, 650, 5000), -32, -25)
rain_stone = rain_on(drop_stone, 22.0, 900, lambda x: soft(x, 900, 9000, -2), -31, -25)
rain_water = rain_on(drop_water, 21.0, 800, lambda x: soft(x, 1200, 8000, -1), -33, -25)
rain_roof = rain_on(drop_shingle, 26.0, 520, lambda x: soft(x, 160, 900), -32, -25)


def rain_light(rng):
    """The first drops: each one can be heard on grass, leaf or stone."""
    stock = [rng.choice((drop_grass, drop_grass, drop_leaf, drop_leaf, drop_stone))(rng) for _ in range(300)]
    x = silence(29.0)
    scatter(x, stock, 85, rng, 0.06, 1.7, wander(len(x), 19, rng, 0.35, 1.0))
    return level(x, -31)


def drip(rng):
    """One heavy drop from eaves or a branch, onto wet ground or into a puddle."""
    x = silence(0.35)
    if rng.random() < 0.6:
        add(x, 0, tick(rng, 0.003, rng.uniform(1500, 3500), 0.7), 0.35)
        at = rng.uniform(0.006, 0.02)
        for _ in range(rng.randint(1, 3)):
            add(x, int(at * RATE), bubble(rng, rng.uniform(1.3, 4.2), 0.18), rng.uniform(0.35, 1.0))
            at += rng.uniform(0.008, 0.035)
    else:
        add(x, 0, low(tick(rng, rng.uniform(0.005, 0.010), rng.uniform(500, 1300), 0.8), 3500), 1.0)
        for _ in range(rng.randint(2, 6)):
            add(x, int(rng.uniform(0.006, 0.05) * RATE), tick(rng, 0.0015, rng.uniform(2500, 6000)), rng.uniform(0.03, 0.16))
    return peak(cut_silence(x), 0.6)


# --- Thunder: the crooked channel is several kilometres long. Every piece of
# it sends its own bang, and each arrives after its own way (Few 1969). ---

def thunder_from(near, far_db, seconds):
    def make(rng):
        x = silence(seconds)
        points, at = [], [near, 0.0, 0.0]
        lean = rng.uniform(-0.5, 0.5)
        for i in range(520):  # up to the cloud, then flat inside it
            rise = 1.0 if at[2] < 2600 else 0.12
            step = [rng.gauss(lean * (1.2 - rise), 0.65), rng.gauss(0.3 * (1 - rise), 0.65), rng.gauss(0.75 * rise, 0.45)]
            long = math.hypot(*step) or 1.0
            step = [v / long for v in step]
            points.append((at[:], step))
            at = [at[k] + step[k] * 9.0 for k in range(3)]
        for branch in range(3):
            start, _ = points[rng.randrange(60, 300)]
            at = start[:]
            turn = [rng.gauss(0, 1), rng.gauss(0, 1), -0.4]
            for i in range(70):
                step = [turn[k] * 0.6 + rng.gauss(0, 0.6) for k in range(3)]
                long = math.hypot(*step) or 1.0
                step = [v / long for v in step]
                points.append((at[:], step))
                at = [at[k] + step[k] * 9.0 for k in range(3)]
        first = min(math.hypot(*p) for p, _ in points)
        pulses = {}
        for p, step in points:
            d = math.hypot(*p)
            aside = abs(sum(p[k] * step[k] for k in range(3)) / d)
            # Broadside pieces are loud, those that point at the listener weak.
            loud = (1 - aside) ** 1.4 * (first / d) * rng.uniform(0.4, 1.0)
            wide = int(RATE * (0.0045 + 0.0000035 * d))
            wide -= wide % 24
            if wide not in pulses:  # the N-shaped shock, already rounded by the air
                n = [1 - 2 * i / wide for i in range(wide)]
                pulses[wide] = low(array.array("d", [0.0] * 40 + n + [0.0] * 200), min(4.0e6 / d, 7000))
            add(x, int((d - first) / 340 * RATE) + 200, pulses[wide], loud)
        # The valley walls answer, each time duller and softer.
        for _ in range(5):
            late = rng.uniform(0.9, 6.0)
            echo = low(x[:int((seconds - late) * RATE)], rng.uniform(160, 420))
            x = mix(x, silence(late) + gain(echo, rng.uniform(0.25, 0.6) * math.exp(-late * 0.16)))
        x = high(room(x, 3.2, 420, 0.5), 28)
        roll = level(low(noise(seconds, rng), 75), -20)
        slow = envelope(len(x), [(0, 0), (0.4, 1), (seconds * 0.35, 0.6), (seconds, 0)])
        x = mix(level(x, -20), gain(times(times(roll, slow), wander(len(x), 26, rng, 0.0, 1.2, 1.5)), 0.7))
        n = len(x)
        for i in range(int(3 * RATE)):
            x[n - 1 - i] *= i / (3 * RATE)
        return peak([math.tanh(v * 1.3) for v in peak(x, 1.0)], far_db)
    return make


thunder_near = thunder_from(330.0, 0.9, 14.0)
thunder = thunder_from(1900.0, 0.75, 17.0)
