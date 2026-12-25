"""Animals and people. Two kinds of voices: whistlers (one pure tone that jumps
and slides very fast) and throats (a row of air pulses through a tube whose
resonances move)."""
import math

from .dsp import *


def whistle(rng, seconds, pitch, loud=((0, 0), (0.15, 1), (0.7, 0.8), (1, 0)), second=0.03, third=0.008, shake=0.0, shake_hz=30.0, buzz=0.0, buzz_hz=100.0):
    """pitch: Hz at even steps, joined by smooth slides. loud: (part of the time, strength)."""
    n = int(seconds * RATE)
    logs = [math.log(p) for p in pitch] if len(pitch) > 1 else [math.log(pitch[0])] * 2
    k = len(logs) - 1
    phase = rng.uniform(0, TAU)
    drift, out = 0.0, array.array("d")
    w1, w2 = shake_hz * TAU / RATE, buzz_hz * TAU / RATE
    j = 0
    for i in range(n):
        part = i / n
        at = part * k
        a = int(at)
        t = at - a
        t = t * t * (3 - 2 * t)
        if i % 64 == 0:
            drift = drift * 0.9 + rng.gauss(0, 0.0009)
        hz = math.exp(logs[a] + (logs[a + 1] - logs[a]) * t + drift + (shake * math.sin(w1 * i) if shake else 0.0))
        phase += TAU * hz / RATE
        while j < len(loud) - 2 and part > loud[j + 1][0]:
            j += 1
        (t0, g0), (t1, g1) = loud[j], loud[j + 1]
        g = g0 + (g1 - g0) * min((part - t0) / (t1 - t0), 1.0)
        g = g * g * (3 - 2 * g)
        if buzz:
            g *= 1 - buzz * (0.5 + 0.5 * math.sin(w2 * i))
        v = math.sin(phase)
        if hz < 10500:
            v += second * g * math.sin(2 * phase)
        if hz < 7000:
            v += third * g * math.sin(3 * phase)
        out.append(v * g)
    return out


def throat(rng, seconds, pitch, tracks, loud=((0, 0), (0.1, 1), (0.75, 0.85), (1, 0)), jitter=0.02, rough=0.0, breath=0.05, tilt=2500, shake=0.0, shake_hz=8.0):
    """rough: every second pulse weaker and later, which makes a voice hoarse."""
    n = int(seconds * RATE)
    x = array.array("d", bytes(8 * n))
    logs = [math.log(p) for p in pitch] if len(pitch) > 1 else [math.log(pitch[0])] * 2
    at, turn = 2.0, 0
    while at < n - 3:
        hz = math.exp(curve_at(logs, at / n) + shake * math.sin(TAU * shake_hz * at / RATE))
        i = int(at)
        t = at - i
        g = rng.uniform(1 - 5 * jitter, 1.0) * (1 - rough * (turn % 2) * rng.uniform(0.4, 1.0))
        x[i] += g * (1 - t)
        x[i + 1] += g * t
        at += RATE / hz * (1 + rng.gauss(0, jitter) + (rough * 0.18 if turn % 2 else 0.0))
        turn += 1
    mean = math.exp(sum(logs) / len(logs))
    pulse = level(low(low(x, tilt, 0.6), tilt * 1.6, 0.6), -20)
    if breath:  # air rushes along with the pulses
        pulse = mix(gain(pulse, 1 - breath), gain(level(noise(seconds, rng), -20), breath * 0.8))
    y = formants(high(pulse, mean * 0.6, 0.6), tracks)
    return times(y, envelope(n, [(t * seconds, g) for t, g in loud]))


def say(notes, top=0.6, tail=0.05):
    """notes: (start in seconds, sound, strength)."""
    x = silence(max(at + len(p) / RATE for at, p, _ in notes) + tail)
    for at, piece, g in notes:
        add(x, int(at * RATE), piece, g)
    return peak(fade_ends(x, 0.001, 0.02), top)


def pick(rng, a, b):
    return rng.uniform(a, b)


SNAP = ((0, 0), (0.10, 1), (0.6, 0.75), (1, 0))
SWELL = ((0, 0), (0.45, 1), (0.8, 0.7), (1, 0))


# --- Songbirds -----------------------------------------------------------------

def blackbird(rng):
    """Four to seven rich flute tones tied together, then a soft high twitter."""
    notes, at = [], 0.02
    home = rng.choice((1750, 1900, 2050))
    steps = (0.89, 1.0, 1.12, 1.19, 1.33, 1.5)
    hz = home * rng.choice(steps)
    for _ in range(rng.randint(4, 7)):
        aim = home * rng.choice(steps)
        long = rng.choice((pick(rng, 0.07, 0.12), pick(rng, 0.15, 0.24), pick(rng, 0.26, 0.42)))
        shape = rng.choice(([hz, aim, aim * 0.98], [hz * 0.94, hz, hz, aim], [hz, hz * 1.05, hz * 0.97, hz], [hz * 1.12, hz, aim]))
        trill = rng.random() < 0.2 and long > 0.2
        notes.append((at, whistle(rng, long, shape, ((0, 0), (0.18, 0.9), (0.6, 1), (0.88, 0.7), (1, 0)), 0.09, 0.03, 0.05 if trill else 0.0, pick(rng, 18, 26)), pick(rng, 0.65, 1)))
        at += long * pick(rng, 0.90, 1.02) + rng.choice((0.0, 0.0, 0.04, 0.09))
        hz = aim
    at += pick(rng, 0.03, 0.10)
    for _ in range(rng.randint(4, 11)):
        f, long = pick(rng, 3600, 7600), pick(rng, 0.018, 0.055)
        notes.append((at, whistle(rng, long, [f, f * pick(rng, 0.6, 1.45), f * pick(rng, 0.7, 1.2)], SNAP, 0.06), pick(rng, 0.06, 0.22)))
        at += long + pick(rng, 0.004, 0.035)
    return say(notes)


def robin(rng):
    """Thin silver phrases: very high threads, then quick runs falling like water."""
    notes, at = [], 0.02
    high_part = rng.random() < 0.6
    for _ in range(rng.randint(3, 5)):
        if high_part:
            for _ in range(rng.randint(1, 3)):
                f, long = pick(rng, 5600, 7900), pick(rng, 0.09, 0.26)
                notes.append((at, whistle(rng, long, [f, f * pick(rng, 0.92, 1.08), f * pick(rng, 0.9, 1.05)], SWELL, 0.02), pick(rng, 0.35, 0.7)))
                at += long + pick(rng, 0.01, 0.05)
        else:
            f, count, speed = pick(rng, 3000, 5600), rng.randint(4, 14), pick(rng, 0.032, 0.075)
            fall, shape = pick(rng, 0.93, 1.02), rng.choice(((1.25, 0.8), (0.8, 1.2, 0.9), (1.1, 0.75, 1.1)))
            for i in range(count):
                notes.append((at, whistle(rng, speed * 0.82, [f * s for s in shape], SNAP, 0.04), pick(rng, 0.55, 1) * min(0.5 + i * 0.2, 1)))
                at += speed * pick(rng, 0.94, 1.06)
                f *= fall
        high_part = not high_part
        at += pick(rng, 0.01, 0.09)
    return say(notes, 0.5)


def finch(rng):
    """Chaffinch: three rattling rows, each lower and faster, and a flourish."""
    notes, at = [], 0.02
    f, gap = pick(rng, 4700, 5300), pick(rng, 0.105, 0.125)
    for count in (rng.randint(4, 6), rng.randint(4, 6), rng.randint(3, 5)):
        shape = rng.choice(((1.28, 0.74), (0.85, 1.25, 0.72), (1.35, 0.9, 1.05, 0.7)))
        for _ in range(count):
            notes.append((at, whistle(rng, gap * 0.62, [f * s for s in shape], SNAP, 0.06), 0.35 + 0.4 * at))
            at += gap * pick(rng, 0.97, 1.03)
            f *= 0.992
        f *= 0.83
        gap *= 0.86
    for shape, long, g in (((3000, 2300, 2800), 0.07, 0.9), ((2500, 4800, 4300), 0.09, 1.0), ((5200, 3100, 2300), 0.10, 1.0), ((2600, 3900), 0.05, 0.5)):
        notes.append((at, whistle(rng, long, [s * pick(rng, 0.95, 1.05) for s in shape], SNAP, 0.08), g))
        at += long + 0.012
    return say(notes)


def tit(rng):
    """Great tit: a squeaking pump, two notes again and again."""
    a, b = pick(rng, 4900, 5900), pick(rng, 3300, 4100)
    long_a, long_b, gap = pick(rng, 0.07, 0.10), pick(rng, 0.10, 0.15), pick(rng, 0.02, 0.05)
    notes, at = [], 0.02
    for i in range(rng.randint(4, 8)):
        g = min(0.6 + i * 0.2, 1.0)
        notes.append((at, whistle(rng, long_a, [a * 1.04, a, a * 0.97], SNAP, 0.05), 0.8 * g))
        at += long_a + gap
        notes.append((at, whistle(rng, long_b, [b * 1.08, b, b, b * 0.97], SNAP, 0.07), g))
        at += long_b + gap * pick(rng, 1.3, 1.6)
    return say(notes, 0.55)


def titcall(rng):
    """Small tits in bare trees: fine needles of sound and a short churr."""
    notes, at = [], 0.02
    for _ in range(rng.randint(2, 4)):
        f = pick(rng, 7000, 8300)
        notes.append((at, whistle(rng, pick(rng, 0.05, 0.09), [f, f * 0.96, f * 0.9], SNAP, 0.0), pick(rng, 0.4, 0.8)))
        at += pick(rng, 0.10, 0.17)
    if rng.random() < 0.6:
        f = pick(rng, 4100, 4700)
        for _ in range(rng.randint(5, 11)):
            notes.append((at, whistle(rng, 0.030, [f * 1.1, f * 0.88], SNAP, 0.15, buzz=0.4, buzz_hz=210), 0.8))
            at += 0.043
    return say(notes, 0.45)


def sparrow(rng):
    """Dry chirps, each a steep hook up and down, no two alike."""
    notes, at = [], 0.02
    for _ in range(rng.randint(2, 7)):
        f, long = pick(rng, 2900, 4100), pick(rng, 0.05, 0.13)
        shape = rng.choice(((0.75, 1.35, 0.85), (1.3, 0.8, 1.1), (0.8, 1.2, 1.15, 0.7), (1.0, 1.45, 0.9, 1.1)))
        notes.append((at, whistle(rng, long, [f * s for s in shape], SNAP, 0.28, 0.12, buzz=pick(rng, 0, 0.35), buzz_hz=pick(rng, 140, 260)), pick(rng, 0.45, 1)))
        at += long + pick(rng, 0.09, 0.32)
    return say(notes, 0.5)


def swallow(rng):
    """Hurried chatter that ends in a dry rattle."""
    notes, at = [], 0.02
    for _ in range(rng.randint(8, 20)):
        f, long = pick(rng, 2600, 5800), pick(rng, 0.022, 0.065)
        notes.append((at, whistle(rng, long, [f, f * pick(rng, 0.7, 1.4), f * pick(rng, 0.75, 1.25)], SNAP, 0.2, 0.08), pick(rng, 0.3, 1)))
        at += long + pick(rng, 0.008, 0.045)
    if rng.random() < 0.6:
        f = pick(rng, 2300, 2700)
        for _ in range(rng.randint(9, 16)):
            notes.append((at, whistle(rng, 0.014, [f * 1.3, f * 0.8], SNAP, 0.4, 0.25), 0.65))
            at += 0.026
        notes.append((at + 0.01, whistle(rng, 0.11, [3400, 5200, 5900], SNAP, 0.1), 0.45))
    return say(notes, 0.45)


def wagtail(rng):
    f, notes, at = pick(rng, 3600, 4300), [], 0.02
    for _ in range(rng.choice((2, 2, 3))):
        notes.append((at, whistle(rng, pick(rng, 0.05, 0.08), [f * 0.95, f * 1.45, f * 1.15], SNAP, 0.22, 0.08), pick(rng, 0.7, 1)))
        at += pick(rng, 0.11, 0.15)
    return say(notes, 0.5)


def cuckoo(rng):
    """Two soft hollow notes about a third apart."""
    a = pick(rng, 640, 690)
    b, pace, notes = a * pick(rng, 0.79, 0.84), pick(rng, 1.15, 1.35), []
    for i in range(rng.randint(5, 11)):
        g = min(0.55 + 0.25 * i, 1.0)
        notes.append((0.02 + i * pace, whistle(rng, 0.14, [a * 0.97, a * 1.02, a], SWELL, 0.05, 0.02), g))
        notes.append((0.02 + i * pace + pick(rng, 0.30, 0.33), whistle(rng, 0.23, [b * 0.97, b, b * 0.985], SWELL, 0.06, 0.02), g * 0.92))
    return say(notes, 0.55)


def pigeon(rng):
    """Dove cooing: deep, round, with a throb in the throat."""
    f, notes, at = pick(rng, 290, 360), [], 0.03
    for _ in range(rng.randint(2, 3)):
        for long, up, g in ((0.20, 1.0, 0.6), (0.62, 1.22, 1.0), (0.30, 1.05, 0.7)):
            notes.append((at, whistle(rng, long, [f * 0.92, f * up, f * up * 0.97, f * 0.93], SWELL, 0.16, 0.05, 0.035, pick(rng, 14, 19), 0.35, pick(rng, 23, 31)), g))
            at += long + 0.03
        at += pick(rng, 0.15, 0.3)
    return low(say(notes, 0.55), 2200)


def owl(rng):
    """Tawny owl: a long hoot, silence, a short one and a trembling long one."""
    f, notes = pick(rng, 760, 850), []
    notes.append((0.03, whistle(rng, 0.95, [f * 0.93, f * 1.03, f, f * 0.84], SWELL, 0.07, 0.03), 0.9))
    at = pick(rng, 3.0, 3.8)
    notes.append((at, whistle(rng, 0.10, [f * 0.88, f * 0.92], SWELL, 0.05), 0.35))
    notes.append((at + pick(rng, 0.55, 0.8), whistle(rng, 1.7, [f * 0.9, f * 0.95, f * 1.03, f, f * 0.84], ((0, 0), (0.25, 0.5), (0.6, 1), (0.85, 0.7), (1, 0)), 0.07, 0.03, 0.012, 13, 0.5, 13), 1.0))
    return say(notes, 0.55)


# --- Harsh voices: (resonance over time, width, strength) -------------------------

def calls(rng, count, seconds, pause, pitch, shape, mouth, top=0.55, loud=SNAP, fade=1.0, thin=0.0, **how):
    """A row of similar calls, each a little different. thin: small bodies give
    little sound below this pitch."""
    notes, at, g = [], 0.02, 1.0
    for _ in range(count):
        f, long = pick(rng, *pitch), pick(rng, *seconds)
        voice = throat(rng, long, [f * s for s in shape], mouth, loud, **how)
        notes.append((at, high(high(voice, thin), thin) if thin else voice, g * pick(rng, 0.8, 1)))
        at += long + pick(rng, *pause)
        g *= fade
    return say(notes, top)


def crow(rng):
    """Carrion crow: a rolling "kraa", a few times."""
    f = pick(rng, 265, 320)
    return calls(rng, rng.randint(2, 4), (0.24, 0.34), (0.22, 0.32), (f * 0.98, f * 1.02), (0.86, 1.12, 1.08, 0.85),
                 (((1050, 1420, 1500, 1250), 420, 1.0), ((1900, 2350, 2300, 2000), 700, 0.55), ((3300, 3700, 3500), 1100, 0.22), ((520, 640, 560), 260, 0.30)),
                 0.6, ((0, 0), (0.08, 0.8), (0.4, 1), (0.8, 0.7), (1, 0)), jitter=0.035, rough=pick(rng, 0.45, 0.7), breath=0.22, tilt=3400, thin=950)


def raven(rng):
    """Deep and wooden: "prrok, prrok"."""
    f = pick(rng, 135, 170)
    return calls(rng, rng.randint(2, 3), (0.20, 0.28), (0.18, 0.28), (f * 0.98, f * 1.02), (0.95, 1.15, 0.9),
                 (((820, 1080, 900), 260, 1.0), ((1500, 1700, 1500), 420, 0.4), ((420, 480, 430), 170, 0.45), ((2700, 2800), 900, 0.12)), 0.6, jitter=0.03, rough=0.5, breath=0.12, tilt=2600, thin=450)


def jackdaw(rng):
    """A short bright "tchak", many answers."""
    return calls(rng, rng.randint(2, 6), (0.09, 0.14), (0.08, 0.38), (620, 760), (0.95, 1.25, 0.7),
                 (((1500, 1900, 1350), 500, 1.0), ((2900, 3300, 2700), 800, 0.5), ((750, 800, 700), 300, 0.4)), rough=0.25, breath=0.15, tilt=4200, thin=1100)


def chough(rng):
    """Alpine chough: a clear "tsirrr" and a falling whistle."""
    notes, at = [], 0.02
    for _ in range(rng.randint(1, 3)):
        f = pick(rng, 2500, 3100)
        if rng.random() < 0.6:
            speed = pick(rng, 55, 75)
            notes.append((at, whistle(rng, pick(rng, 0.28, 0.42), [f * 1.2, f * 1.1, f * 0.95, f * 0.8], SNAP, 0.22, 0.10, 0.10, speed, 0.5, speed), 0.9))
        else:
            notes.append((at, whistle(rng, pick(rng, 0.16, 0.26), [f * 1.25, f * 1.4, f * 0.85], SNAP, 0.2, 0.08), 1.0))
        at += pick(rng, 0.45, 0.7)
    return say(notes, 0.5)


def kite(rng):
    """Red kite: a mewing whistle that sinks, then shakes up and down."""
    f = pick(rng, 2500, 2900)
    notes = [(0.02, whistle(rng, pick(rng, 0.7, 0.9), [f * 0.85, f * 1.08, f, f * 0.86, f * 0.8], SWELL, 0.10, 0.03), 0.9)]
    at = 0.97
    for i in range(rng.randint(3, 6)):
        notes.append((at, whistle(rng, 0.20, [f * 0.82, f * 1.04, f * 0.84], SWELL, 0.10, 0.03), 0.9 - 0.1 * i))
        at += pick(rng, 0.19, 0.23)
    return say(notes, 0.5)


def gull(rng):
    """Black-headed gull on the winter lake: harsh, falling."""
    return calls(rng, rng.randint(1, 4), (0.22, 0.42), (0.1, 0.25), (820, 980), (0.95, 1.25, 1.05, 0.8),
                 (((1700, 2100, 1700), 500, 1.0), ((3000, 3500, 3000), 800, 0.55), ((900, 1000, 850), 300, 0.5)), 0.5, rough=0.35, breath=0.12, tilt=4500, thin=1200)


def duck(rng):
    """Mallard: a row of quacks that get softer."""
    f = pick(rng, 225, 275)
    return calls(rng, rng.randint(3, 8), (0.10, 0.17), (0.05, 0.09), (f * 0.97, f * 1.02), (0.92, 1.12, 1.0, 0.8),
                 (((900, 1350, 1200, 900), 330, 1.0), ((1900, 2450, 2200, 1800), 520, 0.65), ((3300, 3600), 900, 0.25), ((480, 560, 450), 200, 0.28)),
                 fade=0.86, jitter=0.012, rough=0.18, breath=0.10, tilt=3800, thin=850)


def coot(rng):
    """One sharp, hollow "kowk"."""
    return calls(rng, 1, (0.07, 0.11), (0, 0), (520, 640), (0.9, 1.2, 0.85),
                 (((1300, 1750, 1300), 380, 1.0), ((2700, 3100, 2700), 700, 0.4), ((600, 700, 600), 260, 0.4)), 0.5, jitter=0.015, rough=0.2, breath=0.1, tilt=4000, thin=900)


def heron(rng):
    """A single hoarse bark, more noise than tone."""
    return calls(rng, 1, (0.30, 0.45), (0, 0), (170, 230), (0.95, 1.2, 0.8),
                 (((700, 1050, 800), 380, 1.0), ((1600, 2100, 1700), 600, 0.6), ((3000, 3200), 1000, 0.2)), 0.6, jitter=0.08, rough=0.7, breath=0.42, tilt=3000, thin=600)


def hen(rng):
    """Contented clucking, sometimes a drawn-out call."""
    notes, at = [], 0.02
    drawn = rng.randint(2, 9)
    mouth = ((820, 1050, 780), 260, 1.0), ((1800, 2200, 1900), 450, 0.42), ((3000, 3200), 800, 0.15), ((400, 450, 380), 160, 0.5)
    for i in range(rng.randint(4, 8)):
        f, long, g, shape = pick(rng, 330, 430), pick(rng, 0.045, 0.085), pick(rng, 0.35, 0.8), (1.05, 1.12, 0.75)
        if i == drawn:
            long, g, shape = pick(rng, 0.28, 0.45), 1.0, (0.95, 1.2, 1.7, 1.5)
        notes.append((at, throat(rng, long, [f * s for s in shape], mouth, SNAP, 0.012, 0.12, 0.10, 3000), g))
        at += long + rng.choice((pick(rng, 0.10, 0.22), pick(rng, 0.3, 0.6)))
    return high(say(notes, 0.5), 500)


def cock(rng):
    """Four syllables, the last one long and falling."""
    f, notes, at = pick(rng, 480, 560), [], 0.02
    mouth = ((1000, 1500, 1350, 1100), 420, 1.0), ((2100, 2700, 2500, 2100), 650, 0.6), ((3700, 3900), 1000, 0.25), ((600, 850, 700), 260, 0.5)
    for long, shape, g in ((0.17, (0.75, 0.95, 0.9), 0.6), (0.19, (1.0, 1.35, 1.25), 0.85), (0.24, (1.2, 1.65, 1.6), 1.0), (pick(rng, 0.85, 1.25), (1.35, 1.7, 1.62, 1.5, 1.15, 0.8), 1.0)):
        notes.append((at, throat(rng, long, [f * s for s in shape], mouth, ((0, 0), (0.08, 0.9), (0.7, 1), (1, 0)), 0.012, 0.12, 0.10, 4000), g))
        at += long + pick(rng, 0.02, 0.06)
    return high(say(notes, 0.65), 800)


# --- Four-legged animals ------------------------------------------------------------

def cow(rng):
    """The mouth opens during the call: a hummed start, a wide "ooh", a break upwards."""
    long, f = pick(rng, 1.3, 2.3), pick(rng, 92, 125)
    jump = pick(rng, 1.35, 1.9) if rng.random() < 0.5 else 1.15
    mouth = ((220, 270, 480, 560, 470, 330), 90, 1.0), ((620, 700, 950, 1050, 900, 700), 150, 0.55), ((1500, 1650, 1900, 1800), 280, 0.20), ((2600, 2800), 450, 0.10)
    return say([(0.02, throat(rng, long, [f * 0.85, f, f * 1.25, f * jump * 1.2, f * jump, f * 0.9], mouth, ((0, 0), (0.12, 0.35), (0.35, 0.9), (0.7, 1), (0.9, 0.5), (1, 0)), 0.012, 0.14, 0.07, 1500), 1.0)], 0.6)


def goat(rng):
    """A bleat: the voice trembles about eight times a second."""
    notes, at = [], 0.02
    mouth = ((520, 760, 780, 650), 170, 1.0), ((1450, 1750, 1700, 1500), 260, 0.8), ((2600, 2900), 400, 0.35), ((3600, 3800), 600, 0.15)
    for _ in range(rng.choice((1, 1, 2, 3))):
        long, f, speed = pick(rng, 0.45, 0.95), pick(rng, 260, 340), pick(rng, 7.5, 10)
        voice = throat(rng, long, [f * 0.9, f * 1.12, f * 1.05, f * 0.88], mouth, ((0, 0), (0.08, 1), (0.75, 0.8), (1, 0)), 0.014, 0.12, 0.12, 2800, 0.055, speed)
        voice = times(voice, [1 - 0.5 * min(i / (0.12 * RATE), 1) * (0.5 + 0.5 * math.sin(TAU * speed * i / RATE + 1.0)) for i in range(len(voice))])
        notes.append((at, voice, pick(rng, 0.8, 1)))
        at += long + pick(rng, 0.25, 0.6)
    return say(notes, 0.55)


def dog(rng):
    """Barks of a farm dog: the jaw opens and closes."""
    f = pick(rng, 330, 480)
    return calls(rng, rng.randint(2, 6), (0.12, 0.19), (0.13, 0.5), (f * 0.95, f * 1.05), (0.75, 1.2, 1.1, 0.6),
                 (((480, 850, 900, 520), 230, 1.0), ((1100, 1650, 1600, 1100), 330, 0.75), ((2500, 2900, 2600), 600, 0.35), ((3900, 4100), 900, 0.12)),
                 0.65, ((0, 0), (0.07, 1), (0.45, 0.75), (1, 0)), jitter=0.05, rough=0.45, breath=0.22, tilt=3200, thin=450)


def cat(rng):
    """The resonances move from narrow to wide to round: mi-a-ow."""
    return calls(rng, 1, (0.45, 0.85), (0, 0), (480, 620), (0.85, 1.15, 1.2, 1.0, 0.75),
                 (((700, 1000, 1300, 1050, 700), 230, 1.0), ((2600, 2300, 2000, 1600, 1200), 350, 0.6), ((3600, 3700, 3500), 600, 0.25)),
                 0.45, ((0, 0), (0.15, 0.6), (0.4, 1), (0.8, 0.5), (1, 0)), jitter=0.006, rough=0.04, breath=0.06, tilt=3600, thin=600)


def marmot(rng):
    """The warning cry: a cutting, very short scream, alone or in a row."""
    notes, at, f = [], 0.01, pick(rng, 2500, 2900)
    for i in range(rng.choice((1, 1, 3, 6))):
        notes.append((at, whistle(rng, pick(rng, 0.14, 0.22), [f * 0.68, f * 1.05, f, f * 0.97, f * 0.62], ((0, 0), (0.05, 1), (0.8, 0.9), (1, 0)), 0.22, 0.10), 1.0 - 0.06 * i))
        at += pick(rng, 0.28, 0.36)
    return say(notes, 0.6)


def stag(rng):
    """The rut: a deep hoarse roar that sinks, then grunts."""
    notes, at = [], 0.03
    mouth = ((300, 380, 330, 250), 110, 1.0), ((780, 950, 800, 640), 180, 0.7), ((1400, 1500, 1250), 300, 0.35), ((2300, 2300), 500, 0.15)
    for k in range(rng.choice((1, 2, 3))):
        long, f = (pick(rng, 1.6, 2.8), pick(rng, 112, 138)) if k == 0 else (pick(rng, 0.35, 0.6), pick(rng, 95, 115))
        notes.append((at, throat(rng, long, [f, f * 1.35, f * 1.25, f, f * 0.8], mouth, ((0, 0), (0.12, 0.9), (0.6, 1), (1, 0)), 0.035, 0.40, 0.20, 1800), 1.0 - 0.2 * k))
        at += long + pick(rng, 0.2, 0.5)
    return say(notes, 0.65)


def frog(rng):
    """Common frogs: a low, purring growl."""
    long, notes = pick(rng, 0.6, 1.4), []
    speed, f, at = pick(rng, 19, 27), pick(rng, 330, 430), 0.01
    n = int(long * speed)
    for i in range(n):
        g = math.sin(math.pi * (i + 0.5) / n) ** 0.7
        notes.append((at, ring_down([(f, 1.0, 0.007), (f * 1.62, 0.6, 0.005), (f * 2.7, 0.25, 0.003), (170, 0.5, 0.010)], 0.05, rng, 0.002), g * pick(rng, 0.75, 1)))
        at += pick(rng, 0.92, 1.08) / speed
    return say(notes, 0.45)


# --- Insects and wings --------------------------------------------------------------

def cricket(rng):
    """Field cricket: short chirps of three or four wing strokes at one pitch."""
    f, pace, notes, at = pick(rng, 4300, 4900), pick(rng, 0.27, 0.36), [], 0.02
    count = rng.randint(14, 26)
    for i in range(count):
        g = min(1, 0.4 + i * 0.2) * (0.7 if i > count - 3 else 1)
        for k in range(rng.choice((3, 4, 4))):
            notes.append((at + k * 0.034, whistle(rng, 0.019, [f * 0.995, f * 1.004, f * 0.985], SWELL, 0.03, 0.0), g * (0.6 + 0.13 * k)))
        at += pace * pick(rng, 0.97, 1.04)
    return say(notes, 0.35)


def grasshopper(rng):
    """Dry legs on wing edges: a whirr that swells for two seconds and stops."""
    s = pick(rng, 1.4, 2.8)
    n = int(s * RATE)
    x = mix(band(noise(s, rng), 7800, 1.3), gain(band(noise(s, rng), 12500, 1.6), 0.8))
    speed, pulse, phase = pick(rng, 16, 24), array.array("d"), 0.0
    for i in range(n):
        phase += speed * (1 + 0.08 * math.sin(i / RATE * 3)) / RATE
        tooth = 0.65 + 0.35 * math.sin(TAU * 260 * i / RATE)
        pulse.append((abs(math.sin(math.pi * min(phase % 1.0 / 0.7, 1.0))) ** 0.8) * tooth)
    return peak(times(times(x, pulse), envelope(n, [(0, 0.05), (s * 0.7, 1), (s * 0.94, 0.9), (s, 0)])), 0.3)


def bee(rng):
    """Bumblebee: about 160 wing beats a second; turns change the pitch."""
    s = 9.0
    n = int(s * RATE)
    slow, quick = wander(n, 11, rng, -1, 1), wander(n, 70, rng, -1, 1)
    speed = [158 * (1 + 0.05 * a + 0.015 * b) for a, b in zip(slow, quick)]
    turns = sum(speed) / RATE  # a whole number of beats, so the ends meet
    fit = round(turns) / turns
    phase, x = 0.0, array.array("d")
    for v, b in zip(speed, quick):
        phase += TAU * v * fit / RATE
        x.append((0.5 * math.sin(phase) + math.sin(2 * phase + 0.6) + 0.55 * math.sin(3 * phase + 1.1) + 0.42 * math.sin(4 * phase) + 0.22 * math.sin(5 * phase + 2) + 0.13 * math.sin(7 * phase)) * (1 + 0.15 * b))
    return level(mix(x, gain(band(noise(s, rng), 900, 0.6, True), 0.35)), -22)


def flutter(rng):
    """Wings: every beat is a push of air with a leathery edge, fast at first."""
    x, at, gap = silence(1.1), pick(rng, 0.0, 0.03), pick(rng, 0.055, 0.080)
    first, g = at, 1.0
    while at < 0.95:
        s = pick(rng, 0.030, 0.046)
        n = int(s * RATE)
        puff = mix(band(noise(s, rng), pick(rng, 420, 700), 0.6), gain(band(noise(s, rng), pick(rng, 1900, 3000), 0.7), 0.45))
        add(x, int(at * RATE), times(puff, [math.sin(math.pi * (i / n) ** 0.6) ** 2 for i in range(n)]), g * pick(rng, 0.75, 1))
        if rng.random() < 0.5:
            add(x, int((at + s * 0.4) * RATE), tick(rng, 0.004, 1700, 0.6), 0.10 * g)
        at += gap * pick(rng, 0.92, 1.08)
        gap *= 1.03
        g = math.exp(-(at - first) * 3.0)
    return peak(fade_ends(x, 0.002, 0.1), 0.5)


# --- People -----------------------------------------------------------------------

# First three resonances of seven vowels.
VOWELS = ((730, 1150, 2450), (430, 2000, 2600), (290, 2250, 3000), (460, 830, 2400), (320, 750, 2250), (620, 1700, 2450), (500, 1450, 2450))


def phrase(x, at, rng, pitch, tract):
    """One breath of speech added to x from second `at` on: melody and rhythm, no words.
    Returns where it ends."""
    seconds = len(x) / RATE
    count = rng.randint(3, 11)
    mood = pick(rng, 0.9, 1.2)
    for i in range(count):
        long = pick(rng, 0.10, 0.20) * (1.6 if i == count - 1 else 1.0)
        if at + long > seconds - 0.05:
            break
        a, b = rng.choice(VOWELS), rng.choice(VOWELS)
        f = pitch * mood * (1.12 - 0.25 * i / count) * pick(rng, 0.94, 1.12)
        tracks = tuple(((a[k] * tract, a[k] * tract, b[k] * tract), 90 + 40 * k, (1.0, 0.45, 0.2)[k]) for k in range(3))
        add(x, int(at * RATE), throat(rng, long, [f, f * pick(rng, 0.95, 1.1), f * 0.95], tracks, ((0, 0), (0.18, 1), (0.7, 0.8), (1, 0)), 0.012, 0.05, 0.08, 1700), pick(rng, 0.5, 1))
        if rng.random() < 0.45:
            hush = band(noise(0.06, rng), pick(rng, 2300, 5200), 0.8)
            add(x, int((at - 0.03) * RATE), times(hush, envelope(len(hush), [(0, 0), (0.03, 1), (0.06, 0)])), 0.05)
        at += long + rng.choice((0.0, 0.01, 0.04, 0.07))
    return at


def talk(rng, seconds, pitch, tract):
    """Somebody speaks far away: the melody and rhythm of speech, no words."""
    x = silence(seconds)
    at = pick(rng, 0.0, 2.0)
    while at < seconds - 1.0:
        at = phrase(x, at, rng, pitch, tract) + pick(rng, 0.3, 2.6)
    return x


def speech(rng, woman):
    """Somebody says a sentence close by, soft and rounded: a tone of voice, no words."""
    x, at = silence(3.4), 0.05
    pitch, tract = (205, 1.15) if woman else (118, 1.0)
    while at < 1.3:
        at = phrase(x, at, rng, pitch, tract) + pick(rng, 0.12, 0.25)
    return peak(fade_ends(low(cut_silence(x), 2600, 0.6), 0.004, 0.06), 0.5)


def murmur(rng):
    """A street full of people some way off, thrown back by the walls."""
    s = 31.0
    total = silence(s)
    for i in range(9):
        woman = i % 2 == 0
        one = talk(rng, s, pick(rng, 185, 250) if woman else pick(rng, 95, 145), pick(rng, 1.10, 1.2) if woman else pick(rng, 0.95, 1.05))
        shift = rng.randrange(len(one))
        total = mix(total, gain(one[shift:] + one[:shift], pick(rng, 0.35, 1.0)))
    total = low(total, 2300, 0.6, True)
    return level(room(total, 1.1, 1700, 0.8, ring=True), -28)


def breath(rng, going_in):
    """Air through mouth and throat: in is higher and shorter, out is a soft sigh."""
    s = pick(rng, 0.50, 0.65) if going_in else pick(rng, 0.65, 0.90)
    n = int(s * RATE)
    tracks = ((((620, 900, 1000), 420, 0.5), ((1500, 1900, 2100), 600, 0.8), ((3300, 3900), 1300, 0.45)) if going_in else
              (((560, 480, 420), 260, 1.0), ((1350, 1200, 1050), 420, 0.55), ((2700, 2500), 1000, 0.22)))
    shape = ((0, 0), (s * 0.55, 1), (s * 0.85, 0.7), (s, 0)) if going_in else ((0, 0), (s * 0.16, 1), (s * 0.45, 0.55), (s, 0))
    x = times(times(formants(noise(s, rng), tracks), envelope(n, shape)), wander(n, 14, rng, 0.75, 1.0))
    return peak(low(x, 5200), 0.36)


def cough(rng):
    """Two or three bursts of air, each with a short hoarse voice behind it."""
    x = silence(1.5)
    at, base = 0.02, pick(rng, 125, 210)
    for i in range(rng.randrange(2, 4)):
        s, loud = pick(rng, 0.17, 0.27), pick(rng, 0.65, 1.0)
        n = int(s * RATE)
        tracks = (((720, 600, 480), 200, 1.0), ((1500, 1300, 1100), 300, 0.7), ((2900, 2500), 700, 0.35))
        air = times(formants(noise(s, rng), tracks), envelope(n, ((0, 0), (s * 0.05, 1), (s * 0.35, 0.45), (s, 0))))
        voiced = throat(rng, s, (base * 1.25, base, base * 0.8), tracks, ((0, 0), (0.12, 1), (0.5, 0.5), (1, 0)), 0.06, 0.5, 0.3)
        add(x, int(at * RATE), mix(peak(air, 0.7), peak(voiced, 0.5)), loud)
        at += s + pick(rng, 0.06, 0.16)
    return peak(low(x, 5200), 0.6)


def lips(rng):
    """A man whistling to himself: a short calm tune in major with natural, slightly
    uneven notes. Made up for this game from the steps of the alphorn."""
    f, beat, notes, at = pick(rng, 1040, 1120), pick(rng, 0.27, 0.31), [], 0.03
    phrases = (
        ((1.0, 1), (1.25, 1), (1.5, 2), (1.25, 1), (1.5, 1), (2.0, 3)),
        ((1.5, 1), (2.0, 1), (1.5, 1), (1.25, 2), (1.0, 1), (1.25, 1), (1.5, 3)),
        ((2.0, 2), (1.5, 1), (1.75, 1), (1.5, 1), (1.25, 1), (1.0, 3)),
        ((1.0, 1), (1.0, 1), (1.5, 2), (1.333, 1), (1.25, 1), (1.125, 1), (1.0, 3)))
    last = None
    for step, length in phrases[rng.randrange(len(phrases))]:
        pitch = f * step * pick(rng, 0.994, 1.006)
        start = pitch * 0.985 if last is None else last + (pitch - last) * 0.6
        long = beat * length * (0.94 if length < 3 else 1.1)
        notes.append((at, whistle(rng, long, [start, pitch, pitch, pitch * 0.995], SWELL, 0.035, 0.006, 0.006 if length > 1 else 0.0, 5.4), pick(rng, 0.75, 1.0)))
        at += beat * length
        last = pitch
    return say(notes, 0.6)


def call(rng):
    """Two fingers in the mouth: a short sharp call that carries across a valley."""
    f = pick(rng, 1750, 1950)
    return say([(0.02, whistle(rng, 0.16, [f * 0.80, f, f], SWELL, 0.06, 0.02), 0.8), (0.24, whistle(rng, 0.46, [f * 0.92, f * 1.32, f * 1.30, f * 0.95], SWELL, 0.06, 0.02), 1.0)], 0.75)
