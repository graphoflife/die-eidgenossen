"""Makes the single notes of the instruments in assets/audio/music/: fetches the
raw recordings (CC0, about 30 MB) if they are missing, tunes them exactly to the
note, evens them out and gives each a loop, so a breath can be as long as you
like. The Trümpi has no recording and is calculated. Plain Python and ffmpeg,
about a minute. See docs/ASSETS.md."""
import array
import math
from multiprocessing import Pool
from pathlib import Path
import random
import struct
import subprocess
import time
import urllib.parse
import wave

from sounds import dsp

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / ".godot" / "music_raw"
OUTPUT = ROOT / "assets" / "audio" / "music"
ONLY = []                # only notes whose name begins with one of these, [] = all
PROCESSES = 3
RATE = dsp.RATE
PEAK_DB = -20.0          # average level of a held note
LOOP_FROM = 1.0          # seconds after the attack
LOOP_SECONDS = 2.2
SEAM = 0.09              # seconds in which the end of the loop melts into its beginning

SITE = "https://raw.githubusercontent.com/sgossner/"
VSCO = SITE + "VSCO-2-CE/440300901dfe9275fd84e0b7763af1f8443ae62e/"
VCSL = SITE + "VCSL/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/"
FLUTE = VSCO + "Woodwinds/Flute/susNV/LDFlute_susNV_%s_1.wav"
HOWL = "https://upload.wikimedia.org/wikipedia/commons/c/c2/Jem_howls.ogg"
HOWL_SPEEDS = [0.70, 0.79]
HORN = VSCO + "Brass/F Horn/sus/MOHorn_sus_%s_1.wav"

# The fife stands in D, Dorian: D5 E5 F5 G5 A5 B5 C6 D6 E6.
FIFE_HZ = [587.33, 659.26, 698.46, 783.99, 880.0, 987.77, 1046.5, 1174.66, 1318.51]
FIFE_FROM = [("C4_v3", 523.2), ("E4_v3", 659.0), ("E4_v3", 659.0), ("A4_v3", 879.9), ("A4_v3", 879.9), ("C5_v2", 1046.2), ("C5_v2", 1046.2), ("E5_v2", 1319.9), ("E5_v2", 1319.9)]
# An alphorn of about 3.7 m in F sharp has only its natural notes, these times the lowest.
HORN_GROUND = 46.25
HORN_PARTS = [3, 4, 5, 6, 8, 9, 10, 11, 12]
HORN_FROM = [("D2_v3", 146.7), ("F2_v3", 173.9), ("A2_v3", 219.3), ("C3_v3", 261.6), ("C3_v3", 261.6), ("D4_v1", 589.3), ("D4_v1", 589.3), ("D4_v1", 589.3), ("D4_v1", 589.3)]
# Levels of the overtones 1, 2, 3 ... in dB, read from the recordings at 262 and 589 Hz.
# Notes between them would otherwise sound like a small or a huge horn.
HORN_COLOR_NOTES = [("C3_v3", 261.6), ("D4_v1", 589.3)]
# The Handörgeli in C: G4 A4 B4 C5 D5 E5 F5 G5 A5. Its reeds are those of a mouth
# organ, two per note a hair apart, and softly the octave above.
REED = VCSL + "Aerophones/Free Aerophones/Harmonica-Hohner-%s.wav"
REED_C = "Special20-C/Sustains/Normal/Hohner-Special20_Normal_%s"
REED_F = "Special20-F/Sustains/Normal/Hohner-Special20-F_Normal_%s"
OERGELI_HZ = [392.0, 440.0, 493.88, 523.25, 587.33, 659.26, 698.46, 783.99, 880.0]
OERGELI_FROM = [(REED_F % "A3", 440.0)] * 3 + [(REED_C % "C4", 524.2)] * 2 + [(REED_C % "E4", 660.6)] * 2 + [(REED_C % "G4", 785.6)] * 2
OERGELI_ABOVE = [(REED_C % "G4", 785.6)] * 3 + [(REED_C % "C5", 1046.2)] * 2 + [(REED_C % "E5", 1321.8)] * 2 + [(REED_C % "G5", 1570.7)] * 2
OERGELI_BEAT_CENTS = 7.0
# What the left hand holds: an empty fifth that suits every note above.
DRONE = [(REED_C % "C3", 262.0, 130.81, 0.7), (REED_C % "C3", 262.0, 196.0, 0.6), (REED_C % "C3", 262.0, 261.63, 0.6)]
# The tongue of the Trümpi, and which of its overtones the mouth picks out.
TONGUE_HZ = 98.0
TONGUE_PARTS = [4, 5, 6, 7, 8, 9, 10, 12, 16]


def fetch(url):
    path = RAW / urllib.parse.unquote(url.rsplit("/", 1)[1]).replace("#", "s")
    if not path.exists():
        RAW.mkdir(parents=True, exist_ok=True)
        subprocess.run(["curl", "-sfL", "--max-time", "60", "-o", str(path), urllib.parse.quote(url, safe=":/")], check=True)
        time.sleep(0.5)
    return path


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = array.array("f")
    x.frombytes(raw)
    return array.array("d", x)


# --- Measuring ------------------------------------------------------------------

def tone(x, hz, start, n):
    """Strength and phase of one frequency in a soft window."""
    a = b = total = 0.0
    step = math.tau * hz / RATE
    for i in range(n):
        w = 0.5 - 0.5 * math.cos(math.tau * i / n)
        v = x[start + i] * w
        a += v * math.cos(step * i)
        b -= v * math.sin(step * i)
        total += w
    return 2 * math.hypot(a, b) / total, math.atan2(b, a)


def true_pitch(x, about, start, n=32768):
    """From the turning of the phase between two places: exact to a tenth of a cent."""
    hz = about
    for gap in (400, 3000, 12000):
        p = tone(x, hz, start, n)[1]
        q = tone(x, hz, start + gap, n)[1]
        turned = (q - p - math.tau * hz * gap / RATE + math.pi) % math.tau - math.pi
        hz += turned * RATE / (math.tau * gap)
    return hz


def color(x, hz, start, count=24):
    first = tone(x, hz, start, 8192)[0]
    return [20 * math.log10(tone(x, hz * k, start, 8192)[0] / first + 1e-6) if hz * k < 12000 else -90.0 for k in range(1, count + 1)]


# --- Changing -------------------------------------------------------------------

def resample(x, factor):
    """factor 2 = an octave higher. Six points of a windowed sinc are enough here."""
    count = int((len(x) - 12) / factor)
    out = array.array("d", bytes(8 * count))
    table = []
    for part in range(256):
        t = part / 256
        w = [(math.sin(math.pi * (t - k)) / (math.pi * (t - k)) if abs(t - k) > 1e-9 else 1.0) * (0.5 + 0.5 * math.cos(math.pi * (t - k) / 5)) for k in range(-4, 6)]
        s = sum(w)
        table.append([v / s for v in w])
    for i in range(count):
        at = i * factor + 5
        j = int(at)
        w = table[int((at - j) * 256)]
        out[i] = sum([a * b for a, b in zip(w, x[j - 4:j + 6])])
    return out


def recolor(x, hz, db):
    """Raises each overtone by db[k], with narrow bells that hardly touch their neighbours."""
    for k, change in enumerate(db):
        f = hz * (k + 1)
        if f > 9000 or abs(change) < 0.5:
            continue
        g = 10 ** (max(min(change, 14.0), -24.0) / 40)
        c, a = dsp._angle(f, (k + 1) * 1.6)
        x = dsp.biquad(x, 1 + a * g, -2 * c, 1 - a * g, 1 + a / g, -2 * c, 1 - a / g)
    return x


def attack_at(x):
    block = RATE // 200
    levels = [dsp.rms(x[i:i + block]) for i in range(0, min(len(x), RATE * 3) - block, block)]
    top = max(levels)
    return max(next(i for i, v in enumerate(levels) if v > 0.045 * top) - 1, 0) * block


def even_out(x, full_from, strength=0.85):
    """A held note must not swell again and again in its loop."""
    block = RATE // 20
    levels = [dsp.rms(x[max(i - block, 0):i + block]) for i in range(0, len(x), block)]
    middle = sorted(levels[full_from // block:])[len(levels[full_from // block:]) // 2]
    out = array.array("d", x)
    for i in range(len(x)):
        at = i / block
        j = min(int(at), len(levels) - 2)
        now = levels[j] + (levels[j + 1] - levels[j]) * min(at - j, 1.0)
        share = min(max((i - full_from * 0.5) / (full_from * 0.5), 0.0), 1.0) * strength
        out[i] = x[i] * (1.0 + (min(middle / max(now, 1e-6), 3.0) - 1.0) * share)
    return out


def make_loop(x, hz, search=30):
    """Cuts x and returns (sound, first, last sample of the loop). The end melts
    into what comes before the beginning, at a place where the waves fit."""
    first = int(LOOP_FROM * RATE)
    seam = int(SEAM * RATE)
    period = RATE / hz
    best = (-2.0, 0)
    wish = round(LOOP_SECONDS * RATE / period)
    probe = range(0, seam, 3)
    parts = 10  # the pitch wanders a little, so the best place is not a whole wave
    for step in range((wish - search) * parts, (wish + search) * parts):
        length = round(step * period / parts)
        if first + length + 10 > len(x):
            continue
        a = [x[first - seam + i] for i in probe]
        b = [x[first - seam + length + i] for i in probe]
        fit = sum([p * q for p, q in zip(a, b)]) / math.sqrt(sum([p * p for p in a]) * sum([q * q for q in b]) + 1e-12)
        best = max(best, (fit, length))
    fit, length = best
    out = x[:first + length]
    for i in range(seam):
        t = i / seam
        a, b = math.cos(t * math.pi / 2) ** 2, math.sin(t * math.pi / 2) ** 2
        # Like waves add up fully, unlike ones only by their power.
        fix = 1 / math.sqrt(a * a + b * b + 2 * a * b * max(fit, 0.0))
        out[first + length - seam + i] = (a * x[first + length - seam + i] + b * x[first - seam + i]) * fix
    return out, first, first + length - 1, fit


def write(name, x, loop=None):
    write_to(OUTPUT / f"{name}.wav", x, loop)


def write_to(path, x, loop=None):
    x = dsp.gain(x, 0.98 / max(max(max(x), -min(x)), 0.98))
    data = array.array("h", [int(v * 32767) for v in x]).tobytes()
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data)
    if loop:  # Godot reads the loop from this part of the file.
        raw = bytearray(path.read_bytes())
        raw += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 1000000000 // RATE, 60, 0, 0, 0, 1, 0, 0, 0, loop[0], loop[1], 0, 0)
        raw[4:8] = struct.pack("<I", len(raw) - 8)
        path.write_bytes(raw)


# --- The instruments --------------------------------------------------------------

def tuned(url, about, goal):
    x = read(fetch(url))
    hz = true_pitch(x, about, attack_at(x) + RATE)
    x = resample(x, goal / hz)
    return x[attack_at(x):]


def fife(i):
    goal = FIFE_HZ[i]
    x = tuned(FLUTE % FIFE_FROM[i][0], FIFE_FROM[i][1], goal)
    # Narrower than a flute: thinner below, brighter above.
    x = dsp.shelf(dsp.high(x, goal * 0.7), 2400, 4.0)
    x = even_out(x, RATE // 5)
    return finish(f"fife_{i + 1}", x, goal, PEAK_DB)


def alphorn(i):
    goal = HORN_GROUND * HORN_PARTS[i]
    x = tuned(HORN % HORN_FROM[i][0], HORN_FROM[i][1], goal)
    if 300 < goal < 540:
        ends = []
        for name, hz in HORN_COLOR_NOTES:
            y = read(fetch(HORN % name))
            at = attack_at(y) + RATE
            ends.append(color(y, true_pitch(y, hz, at), at))
        t = math.log(goal / HORN_COLOR_NOTES[0][1]) / math.log(HORN_COLOR_NOTES[1][1] / HORN_COLOR_NOTES[0][1])
        now = color(x, goal, RATE)
        x = recolor(x, goal, [max(a, -60) * (1 - t) + max(b, -60) * t - max(c, -60) for a, b, c in zip(ends[0], ends[1], now)])
    # Wood swallows the metal of a brass horn.
    x = dsp.shelf(x, 2600, -7.0)
    x = even_out(x, RATE // 4)
    return finish(f"alphorn_{i + 1}", x, goal, PEAK_DB)


def held(path, about, goal):
    x = even_out(tuned(REED % path, about, goal), RATE // 5)
    return dsp.gain(x, 1 / dsp.rms(x[RATE // 2:RATE * 3]))


def oergeli(i):
    goal = OERGELI_HZ[i]
    beat = 2 ** (OERGELI_BEAT_CENTS / 2400)
    # The second reed starts from another breath, or both would be one.
    second = held(*OERGELI_FROM[i], goal * beat)[900:]
    x = dsp.mix(held(*OERGELI_FROM[i], goal / beat), dsp.gain(second, 0.45), dsp.gain(held(*OERGELI_ABOVE[i], goal * 2), 0.3))
    # A box of pearwood around the reeds.
    x = dsp.shelf(dsp.mix(x, dsp.gain(dsp.band(x, 900, 1.2), 0.5)), 4500, -5.0)
    return finish(f"oergeli_{i + 1}", x, goal, PEAK_DB, int(goal * 0.36))  # a whole number of beats


def drone(_):
    x = dsp.mix(*[dsp.gain(held(path, about, goal), share) for path, about, goal, share in DRONE])
    return finish("oergeli_drone_1", dsp.shelf(x, 1800, -8.0), DRONE[0][2], PEAK_DB - 5)


def finish(name, x, hz, db, search=30):
    x = x[:int((LOOP_FROM + LOOP_SECONDS) * RATE + 2 * search * RATE / hz)]
    x = dsp.gain(x, 10 ** (db / 20) / dsp.rms(x[RATE // 2:]))
    x = dsp.times(x, dsp.envelope(len(x), [(0, 0), (0.004, 1), (len(x) / RATE + 1, 1)]))
    x, first, last, fit = make_loop(x, hz, search)
    write(name, x, (first, last))
    return f"{name:12} {hz:7.1f} Hz  {len(x) / RATE:.2f} s  loop fits {fit:.2f}  peak {max(max(x), -min(x)):.2f}"


def truempi(i):
    """A steel tongue swings through its frame; each passing lets a puff of air
    through, twice per swing and not quite evenly. The mouth picks one overtone."""
    rng = random.Random(i)
    seconds = 3.0
    n = int(seconds * RATE)
    out = array.array("d", bytes(8 * n))
    phase = 0.0
    slower = 0.0
    # Two puffs per swing cancel some overtones: how the harp is held between
    # the teeth decides which. The player holds it so that his note is not one of them.
    part = TONGUE_PARTS[i]
    strong = lambda k, a: abs(math.cos(k * math.radians(90 - a)))
    gate = math.sin(math.radians(max(range(6, 21), key=lambda a: strong(part, a) - 0.4 * strong(part - 1, a) - 0.4 * strong(part + 1, a))))
    breath = dsp.noise(seconds, rng)
    for k in range(n):
        t = k / RATE
        swing = 0.9 * math.exp(-t * 1.15) + 0.1 * math.exp(-t * 14.0)
        # A wide swing is a touch lower.
        phase += (TONGUE_HZ * (1.0 - 0.004 * swing)) / RATE
        at = math.sin(math.tau * phase) * swing
        gap = math.exp(-((at / swing - gate) / (0.05 + 0.07 * (1.0 - swing))) ** 2)
        puff = gap * swing * (1.0 + 0.35 * breath[k])
        # The tongue itself hums a little through teeth and bones.
        out[k] = puff - slower + 0.05 * at
        slower += 0.02 * (puff - slower)
    pick = TONGUE_PARTS[i] * TONGUE_HZ
    # The mouth is on its way when the finger plucks, that is the "wow".
    way = [pick * 0.72, pick * 0.93] + [pick] * 24
    # Overtone, drone, throat and air, each set to its share of the whole.
    parts = [([(way, TONGUE_HZ * 0.4 * min(1.0, 7 / part), 1.0)], max(part / 9, 1.0)), ([([TONGUE_HZ] * 2, 40, 1.0)], 0.30),
             ([([pick] * 2, pick / 3, 1.0), ([260, 300], 160, 0.6)], 0.34), ([([2500, 2700], 700, 1.0), ([4200, 4300], 1200, 0.6)], 0.10)]
    stems = []
    for tracks, share in parts:
        stem = dsp.formants(out, tracks)
        stems.append(dsp.gain(stem, share / dsp.rms(stem[:RATE])))
    sung = dsp.mix(*stems)
    finger = dsp.times(dsp.band(dsp.noise(seconds, rng), 3100, 5), dsp.envelope(n, [(0, 0), (0.0008, 1), (0.007, 0.22), (0.03, 0)]))
    steel = dsp.mix(*[dsp.times(array.array("d", [math.sin(math.tau * hz * k / RATE) for k in range(n)]), dsp.envelope(n, [(0, 0), (0.001, g), (0.03, g * 0.3), (0.12, 0)])) for hz, g in ((TONGUE_HZ * 6.27, 0.05), (TONGUE_HZ * 17.55, 0.03))])
    sung = dsp.gain(sung, 1 / max(max(sung), -min(sung)))
    x = dsp.mix(sung, dsp.gain(finger, 0.35), steel)
    x = dsp.times(x, dsp.envelope(n, [(0, 1), (seconds - 0.3, 1), (seconds, 0)]))
    x = dsp.gain(x, 0.6 / max(max(x), -min(x)))
    write(f"truempi_{i + 1}", x)
    return f"truempi_{i + 1:<4} {pick:7.1f} Hz  {seconds:.2f} s"


def howl(i):
    """Jem, a small dog who wanted to come down the stairs; slower = a farm dog."""
    x = dsp.high(read(fetch(HOWL)), 150)
    x = resample(x, HOWL_SPEEDS[i])
    x = dsp.gain(x, 0.6 / max(max(x), -min(x)))
    n = len(x)
    write_to(OUTPUT.parent / "recorded" / f"life_howl_{i + 1}.wav", dsp.times(x, dsp.envelope(n, [(0, 0), (0.02, 1), (n / RATE - 0.4, 1), (n / RATE, 0)])))
    return f"life_howl_{i + 1}  {n / RATE:.2f} s"


def coin(i):
    """Small silver on stone: a few high notes that die away, then smaller bounces."""
    rng = random.Random(40 + i)
    n = int(0.9 * RATE)
    out = dsp.silence(0.9)
    at, strength = 0.0, 1.0
    notes = [(rng.uniform(4300, 5200) * r, g) for r, g in ((1, 1.0), (1.59, 0.7), (2.14, 0.5), (2.65, 0.3))]
    while at < 0.6 and strength > 0.05:
        first = int(at * RATE)
        for hz, g in notes:
            if hz < 16000:
                for k in range(first, min(first + 7000, n)):
                    t = (k - first) / RATE
                    out[k] += strength * g * math.exp(-t * (22 + hz * 0.004)) * min(t * 4000, 1.0) * math.sin(math.tau * hz * t)
        at += 0.17 * strength ** 0.5 + 0.015
        strength *= 0.55
    write_to(OUTPUT.parent / f"coin_{i + 1}.wav", dsp.gain(out, 0.5 / max(max(out), -min(out))))
    return f"coin_{i + 1}"


MAKERS = {"fife": (fife, 9), "alphorn": (alphorn, 9), "truempi": (truempi, 9), "oergeli": (oergeli, 9), "oergeli_drone": (drone, 1), "howl": (howl, 2), "coin": (coin, 2)}


def make(job):
    return MAKERS[job[0]][0](job[1])


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    jobs = [(name, i) for name, (_, count) in MAKERS.items() for i in range(count) if not ONLY or f"{name}_{i + 1}".startswith(tuple(ONLY))]
    for url in [FLUTE % n for n, _ in FIFE_FROM] + [HORN % n for n, _ in HORN_FROM] + [REED % n for n, *_ in OERGELI_FROM + OERGELI_ABOVE + DRONE] + [HOWL]:
        fetch(url)
    with Pool(PROCESSES) as pool:
        for line in pool.imap(make, jobs):
            print(line, flush=True)
