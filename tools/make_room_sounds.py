"""Sounds of a full room, calculated: clay touching clay, clay sliding on wood,
a table that says "oh", a table that laughs, a jug being filled. Plain Python; run it from the project folder.
Every voice is its own throat (a row of overtones) in a mouth of two or three formants."""
import math
import random
import struct
import wave

RATE = 32000
OUT = "assets/audio/"
MEN = [98, 112, 124, 135, 147]
WOMEN = [196, 214, 232]
VOWELS = {"o": [(430, 1.0, 90), (780, 0.65, 110), (2500, 0.06, 200)], "a": [(720, 1.0, 120), (1180, 0.55, 130), (2550, 0.10, 220)]}
random.seed(1478)


def save(name, data, loudest=0.7):
    top = max(abs(v) for v in data) or 1.0
    with wave.open(OUT + name + ".wav", "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(v / top * loudest * 32767)) for v in data))


def soft(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def mouth(vowel, hz, open_wide):
    return sum(a / (1 + ((hz - f * open_wide) / w) ** 2) for f, a, w in VOWELS[vowel])


def voice(out, start, seconds, pitch, bend, vowel, loud, size, air=0.12):
    """One breath of one person. bend(t 0-1): pitch factor."""
    first, count = int(start * RATE), int(seconds * RATE)
    tones = [(k, mouth(vowel, k * pitch, size) / k ** 0.55, random.random() * math.tau) for k in range(1, int(3600 / pitch))]
    phase, wander, breath = 0.0, 0.0, 0.0
    for i in range(count):
        t = i / count
        wander += (random.uniform(-1, 1) - wander) * 0.002
        phase += math.tau * pitch * bend(t) * (1 + 0.25 * wander) / RATE
        shape = soft(t / 0.16) * soft((1 - t) / 0.45)
        breath += (random.uniform(-1, 1) - breath) * 0.35
        s = sum(a * math.sin(k * phase + p) for k, a, p in tones) + air * breath * 4
        if first + i < len(out):
            out[first + i] += s * shape * loud


def room(data, seconds=0.35, share=0.22):
    """A few early echoes from wooden walls."""
    out = data + [0.0] * int(seconds * RATE)
    for late, much in [(0.011, 0.5), (0.019, 0.42), (0.031, 0.33), (0.047, 0.24), (0.071, 0.15)]:
        d, low = int(late * RATE), 0.0
        for i, v in enumerate(data):
            low += (v - low) * 0.35
            out[i + d] += low * much * share * 2
    return out


def crowd_oh(n):
    out = [0.0] * int(1.25 * RATE)
    for k, pitch in enumerate(MEN + WOMEN[:2]):
        top = random.uniform(1.18, 1.38)
        voice(out, random.uniform(0.0, 0.14), random.uniform(0.6, 0.95), pitch * random.uniform(0.94, 1.06),
              lambda t, top=top: 0.95 + (top - 0.95) * soft(t / 0.3) - 0.42 * soft((t - 0.3) / 0.7), "o", random.uniform(0.6, 1.0), 1.0 if pitch < 180 else 1.16)
    save("crowd_oh_%d" % n, room(out))


def crowd_laugh(n):
    out = [0.0] * int(2.1 * RATE)
    for pitch in MEN + WOMEN:
        at, step, high = random.uniform(0.0, 0.3), random.uniform(0.155, 0.215), pitch * random.uniform(1.25, 1.55)
        for k in range(random.randint(5, 8)):
            voice(out, at, step * 0.72, high * (1.0 - 0.045 * k), lambda t: 1.08 - 0.20 * t, "a", (1.0 - 0.09 * k) * random.uniform(0.6, 1.0), 1.0 if pitch < 180 else 1.16, 0.3)
            at += step * random.uniform(0.92, 1.1)
    save("crowd_laugh_%d" % n, room(out))


def clay_clink(n):
    """Fired clay is dull: few tones, gone at once."""
    base = random.uniform(1150, 1500)
    tones = [(base * r * random.uniform(0.98, 1.02), a, d) for r, a, d in [(1, 1, 38), (1.83, 0.7, 55), (2.71, 0.45, 80), (4.1, 0.25, 130)]]
    out = []
    for i in range(int(0.22 * RATE)):
        t = i / RATE
        out.append(sum(a * math.sin(math.tau * f * t) * math.exp(-d * t) for f, a, d in tones) + 0.8 * random.uniform(-1, 1) * math.exp(-900 * t))
    save("clay_clink_%d" % n, out)


def clay_slide():
    """A rough foot on a planed board, made to run in a circle."""
    count, over = int(2.0 * RATE), int(0.25 * RATE)
    raw, low, high, grain = [], 0.0, 0.0, 0.0
    for i in range(count + over):
        x = random.uniform(-1, 1)
        low += (x - low) * 0.32
        high += (low - high) * 0.07
        if i % 190 == 0:
            goal = random.uniform(0.45, 1.0)
        grain += (goal - grain) * 0.02
        raw.append((low - high) * grain)
    for i in range(over):
        raw[i] = raw[i] * math.sqrt(i / over) + raw[count + i] * math.sqrt(1 - i / over)
    save("clay_slide", raw[:count], 0.5)


def pour(n):
    """The hollow gets smaller, so the tone climbs."""
    out, a, b = [], 0.0, 0.0
    count = int(0.62 * RATE)
    for i in range(count):
        t = i / count
        f = 420 + 620 * t + 60 * math.sin(math.tau * 11 * t)
        r = 0.985
        s = random.uniform(-1, 1) + 2 * r * math.cos(math.tau * f / RATE) * a - r * r * b
        a, b = s, a
        out.append(s * soft(t / 0.08) * soft((1 - t) / 0.15) * (0.75 + 0.25 * math.sin(math.tau * 17 * t)))
    save("pour_%d" % n, out, 0.5)


for i in (1, 2):
    crowd_oh(i)
    crowd_laugh(i)
    pour(i)
for i in (1, 2, 3, 4):
    clay_clink(i)
clay_slide()
