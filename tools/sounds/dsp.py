"""Building blocks for all sounds: noise, filters, envelopes, tiny impacts.
Plain Python. A sound is an array of floats, 1.0 = full scale."""
import array
import math

RATE = 44100
TAU = math.tau


def silence(seconds):
    return array.array("d", bytes(8 * int(seconds * RATE)))


def noise(seconds, rng):
    raw = array.array("h", rng.randbytes(2 * int(seconds * RATE)))
    k = 1 / 32768
    return array.array("d", [v * k for v in raw])


# --- Filters. ring = True: the sound is a loop, so the filter starts in the
# state it has at the end and no seam is left. ---

def biquad(x, b0, b1, b2, a0, a1, a2, ring=False):
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    s1 = s2 = 0.0
    if ring:
        for v in x[-min(len(x), RATE // 2):]:
            y = b0 * v + s1
            s1 = b1 * v - a1 * y + s2
            s2 = b2 * v - a2 * y
    out = array.array("d", x)
    i = 0
    for v in x:
        y = b0 * v + s1
        s1 = b1 * v - a1 * y + s2
        s2 = b2 * v - a2 * y
        out[i] = y
        i += 1
    return out


def _angle(hz, q):
    w = TAU * min(hz, RATE * 0.45) / RATE
    return math.cos(w), math.sin(w) / (2 * q)


def low(x, hz, q=0.707, ring=False):
    c, a = _angle(hz, q)
    return biquad(x, (1 - c) / 2, 1 - c, (1 - c) / 2, 1 + a, -2 * c, 1 - a, ring)


def high(x, hz, q=0.707, ring=False):
    c, a = _angle(hz, q)
    return biquad(x, (1 + c) / 2, -1 - c, (1 + c) / 2, 1 + a, -2 * c, 1 - a, ring)


def band(x, hz, q=1.0, ring=False):
    c, a = _angle(hz, q)
    return biquad(x, a, 0.0, -a, 1 + a, -2 * c, 1 - a, ring)


def shelf(x, hz, db, ring=False):
    """Raises or lowers everything above hz."""
    g = 10 ** (db / 40)
    c, a = _angle(hz, 0.707)
    r = 2 * math.sqrt(g) * a
    return biquad(x, g * (g + 1 + (g - 1) * c + r), -2 * g * (g - 1 + (g + 1) * c), g * (g + 1 + (g - 1) * c - r),
                  g + 1 - (g - 1) * c + r, 2 * (g - 1 - (g + 1) * c), g + 1 - (g - 1) * c - r, ring)


def formants(x, tracks, block=96):
    """Resonances of a throat side by side. tracks: (points, width in Hz, gain);
    points: resonance in Hz at even steps through the sound, so it can move."""
    n = len(x)
    out = array.array("d", bytes(8 * n))
    for points, width, gain in tracks:
        s1 = s2 = 0.0
        for start in range(0, n, block):
            hz = curve_at(points, start / n)
            c, a = _angle(hz, max(hz / width, 0.3))
            k = 1 / (1 + a)
            b, a1, a2 = a * k, -2 * c * k, (1 - a) * k
            for i in range(start, min(start + block, n)):
                v = x[i]
                y = b * v + s1
                s1 = s2 - a1 * y
                s2 = -b * v - a2 * y
                out[i] += y * gain
    return out


# --- Levels and curves ---

def rms(x):
    return math.sqrt(sum([v * v for v in x]) / max(len(x), 1))


def gain(x, g):
    return array.array("d", [v * g for v in x])


def level(x, db):
    """Sets the average level in dB below full scale."""
    return gain(x, 10 ** (db / 20) / (rms(x) or 1.0))


def peak(x, top):
    return gain(x, top / (max(max(x), -min(x)) or 1.0))


def mix(*parts):
    n = max(len(p) for p in parts)
    out = array.array("d", bytes(8 * n))
    for p in parts:
        out = array.array("d", [a + b for a, b in zip(out, p)]) + out[len(p):]
    return out


def times(x, envelope):
    return array.array("d", [a * b for a, b in zip(x, envelope)])


def curve_at(points, part):
    at = part * (len(points) - 1)
    i = min(int(at), len(points) - 2)
    if i < 0:
        return points[0]
    return points[i] + (points[i + 1] - points[i]) * (at - i)


def envelope(n, points):
    """points: (seconds, value). Straight lines between them, 0 outside."""
    out = array.array("d", bytes(8 * n))
    for (t0, a), (t1, b) in zip(points, points[1:]):
        i0, i1 = int(t0 * RATE), int(t1 * RATE)
        for i in range(max(i0, 0), min(i1, n)):
            out[i] = a + (b - a) * (i - i0) / (i1 - i0)
    return out


def wander(n, points, rng, low_value=0.0, high_value=1.0, shape=1.0, step=32):
    """Random smooth curve with `points` bends; its end meets its beginning."""
    knots = [rng.random() ** shape for _ in range(max(points, 2))]
    k = len(knots)
    rough = []
    for i in range(0, n + step, step):
        at = i / n * k
        j = int(at)
        t = at - j
        t = t * t * (3 - 2 * t)
        rough.append(low_value + (high_value - low_value) * (knots[j % k] * (1 - t) + knots[(j + 1) % k] * t))
    out = array.array("d")
    for a, b in zip(rough, rough[1:]):
        d = (b - a) / step
        out.extend([a + d * i for i in range(step)])
    return out[:n]


def add(x, at, piece, g=1.0, ring=False):
    """Lays a short sound into a long one. ring: what passes the end goes on at the start."""
    n = len(x)
    m = len(piece)
    if ring:
        at %= n
        if at + m > n:
            add(x, 0, piece[n - at:], g, True)
    elif at < 0 or at >= n:
        return
    end = min(at + m, n)
    x[at:end] = array.array("d", [a + b * g for a, b in zip(x[at:end], piece)])


def fade_ends(x, start=0.002, end=0.03):
    n, a, b = len(x), max(int(start * RATE), 1), max(int(end * RATE), 1)
    for i in range(min(a, n)):
        x[i] *= i / a
    for i in range(min(b, n)):
        x[n - 1 - i] *= i / b
    return x


def cut_silence(x, db=-62):
    """Drops the unhearable tail."""
    edge = max(max(x), -min(x)) * 10 ** (db / 20)
    n = len(x)
    while n > 1 and abs(x[n - 1]) < edge:
        n -= 1
    return fade_ends(x[:min(n + 400, len(x))], 0.0005, 0.012)


# --- Little events ---

def ring_down(modes, seconds, rng, attack=0.0004):
    """A struck body: (pitch, strength, seconds until it has faded to 1/e)."""
    n = int(seconds * RATE)
    out = array.array("d", bytes(8 * n))
    for hz, g, decay in modes:
        if hz > RATE * 0.45:
            continue
        # A decaying swing is a filter without input: two multiplications per sample.
        r = math.exp(-1 / (decay * RATE))
        w = TAU * hz / RATE
        k1, k2 = 2 * r * math.cos(w), -r * r
        p = rng.uniform(0, TAU)
        y2, y1 = g * math.sin(p), g * r * math.sin(p + w)
        for i in range(min(n, int(decay * 8 * RATE))):
            out[i] += y2
            y2, y1 = y1, k1 * y1 + k2 * y2
    a = max(int(attack * RATE), 1)
    for i in range(min(a, n)):
        out[i] *= i / a
    return out


def tick(rng, seconds, hz, q=1.0):
    """A tiny dry crack around a pitch."""
    n = max(int(seconds * RATE), 8)
    x = array.array("d", [rng.uniform(-1, 1) * (1 - i / n) ** 3 for i in range(n)] + [0.0] * (n // 2))
    return peak(band(x, hz, q), 1.0)


def bubble(rng, radius_mm, rise=0.1):
    """An air bubble closes under water: a short tone whose pitch depends on its
    size and climbs a little as it nears the surface (Minnaert, van den Doel)."""
    hz = 3000.0 / radius_mm
    fading = 0.13 / radius_mm * 1000 + 0.0072 * (radius_mm / 1000) ** -1.5
    n = int(min(6 / fading, 0.18) * RATE)
    phase, out = 0.0, array.array("d")
    climb = min(rise, 0.3) * 0.4 * fading / RATE
    for i in range(n):
        phase += TAU * hz * (1 + climb * i) / RATE
        out.append(math.sin(phase) * math.exp(-fading * i / RATE) * min(i / 30, 1.0))
    return fade_ends(out, 0.0003, 0.002)


def strength(rng, least=0.05, steep=2.0):
    """Loudness of one event among many at all distances: few near, countless far."""
    return min(least / max(rng.random(), 1e-6) ** (1 / steep), 1.0)


def scatter(x, pieces, per_second, rng, least=0.05, steep=2.0, density=None, ring=True, g=1.0, most=1.0):
    """Throws events from a stock over the sound. density: curve 0-1 over its length."""
    n = len(x)
    for _ in range(int(n / RATE * per_second)):
        at = rng.randrange(n)
        if density is not None and rng.random() > density[at]:
            continue
        add(x, at, rng.choice(pieces), min(strength(rng, least, steep), most) * g * rng.choice((-1, 1)), ring)
    return x


def room(x, seconds, damp_hz=3000, wet=0.3, tail=0.0, ring=False):
    """Simple echo field: four combs and two all-passes."""
    if tail:
        x = x + silence(tail)
    n = len(x)
    source = x[-min(n, int(RATE * seconds)):] + x if ring else x
    total = array.array("d", bytes(8 * len(source)))
    k = 1 - math.exp(-TAU * damp_hz / RATE)
    for delay in (0.0297, 0.0371, 0.0411, 0.0437):
        d = int(delay * RATE * (1 + 0.6 * min(seconds, 2.0)))
        back = 10 ** (-3 * d / RATE / seconds)
        line, at, y = [0.0] * d, 0, 0.0
        for i, v in enumerate(source):
            o = line[at]
            y += k * (o - y)
            line[at] = v + y * back
            at = at + 1 if at + 1 < d else 0
            total[i] += o * 0.25
    for d in (221, 556):
        line, at = [0.0] * d, 0
        for i, v in enumerate(total):
            o = line[at]
            w = v + 0.7 * o
            line[at] = w
            at = at + 1 if at + 1 < d else 0
            total[i] = o - 0.7 * w
    total = total[len(source) - n:]
    return array.array("d", [a + b * wet for a, b in zip(x, total)])
