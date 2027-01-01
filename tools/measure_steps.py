"""Ears made of numbers: measures the step sounds, one line for each ground. NEW: those of
tools/make_steps.py in assets/audio/feet/, else the older ones beside them. Run it before and after changing a sound. Needs ffmpeg, writes nothing.

late:   from the start of the file until the sound has come up to a tenth of its height, ms
rise:   from there to the loudest place, ms
long:   until it has fallen 30 dB below its loudest place, ms
loud:   loudest tenth of a second as the ear weighs it (ITU K curve), dB; +- = spread of the versions
peak:   highest point, dB
ground: quietest place between the edges against the loudest, dB: near 0 = hiss of the recording
hits:   blows one hears one by one
then the share of the energy in each band, per cent: rumble, body, wood, contact, air, hiss
alike:  how equal the two most similar versions are, 0-100"""
import array
import math
import subprocess
from multiprocessing import Pool
from pathlib import Path

from sounds.dsp import biquad, high, low

NEW = True
AUDIO = Path(__file__).resolve().parent.parent / "assets" / "audio"
GROUNDS = ["grass", "tall_grass", "dirt", "gravel", "stone", "cobbles", "wood", "bridge", "leaves", "snow", "sand", "mud", "water", "lab"]
GAITS = ["walk", "run", "sneak"] if NEW else ["step", "run", "land", "lift"]
ALSO = [f"feet/{one}" for one in ("cloth", "wade", "stroke", "plunge", "come_up", "jump", "weight", "tumble", "tumble_hard", "hand", "haul", "rustle", "breath_in", "breath_out", "gasp")] if NEW else ["gear", "breath_in", "breath_out", "splash"]
ENDINGS = (".wav", ".ogg", ".mp3")
RATE = 44100
BANDS = (60, 200, 800, 3000, 8000)
WINDOW = 0.005


def files(name):
    """The versions the game takes: recordings win over calculated ones."""
    for folder in (AUDIO / "recorded", AUDIO):
        found = []
        while hit := [folder / f"{name}_{len(found) + 1}{e}" for e in ENDINGS if (folder / f"{name}_{len(found) + 1}{e}").exists()]:
            found.append(hit[0])
        if found:
            return found
    return []


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    data = array.array("f")
    data.frombytes(raw)
    return array.array("d", data)


def weighed(x):
    """The ear hears highs a little better and lows worse (ITU-R BS.1770, worked out for 44.1 kHz)."""
    x = biquad(x, 1.5308412300503478, -2.6509799951547297, 1.169079079921587, 1.0, -1.6636551132560204, 0.7125954280732254)
    return biquad(x, 1.0, -2.0, 1.0, 1.0, -1.9891696736297957, 0.9891990357870394)


def levels(x, seconds):
    n = max(int(seconds * RATE), 1)
    return [math.sqrt(sum(v * v for v in x[i:i + n]) / n) + 1e-9 for i in range(0, max(len(x) - n + 1, 1), n)]


def db(v):
    return 20 * math.log10(max(v, 1e-9))


def loudness(x):
    fine = [v * v for v in levels(weighed(x), 0.01)]
    return -0.691 + 10 * math.log10(max(sum(fine[i:i + 10]) for i in range(max(len(fine) - 9, 1))) / 10 + 1e-12)


def shares(x):
    rest, parts, whole = x, [], sum(v * v for v in x) or 1.0
    for hz in BANDS:
        below = low(low(rest, hz, 0.54), hz, 1.3)
        parts.append(sum(v * v for v in below) / whole)
        rest = high(high(rest, hz, 0.54), hz, 1.3)
    return [100 * p for p in parts + [sum(v * v for v in rest) / whole]]


def shape(x):
    """How loud it is in three bands every 20 ms: what makes two steps sound the same."""
    found = []
    for piece in (low(x, 250), high(low(x, 2000), 250), high(x, 2000)):
        found += [math.sqrt(v) for v in (levels(piece, 0.02) + [0.0] * 20)[:20]]
    middle = sum(found) / len(found)
    return [v - middle for v in found]


def measure(path):
    x = read(path)
    env = levels(x, WINDOW)
    top = max(env)
    at = env.index(top)
    start = next(i for i, v in enumerate(env) if v > top * 0.1)
    end = max(i for i, v in enumerate(env) if v > top * 10 ** (-30 / 20))
    inner = env[8:-14] or env
    hits, floor = 0, 0.0
    for i, v in enumerate(env):
        if v > top * 0.25 and v > floor * 2.2:
            hits, floor = hits + 1, v
        floor = v if v > floor else floor * 0.80 + v * 0.20
    return dict(late=start * WINDOW * 1000, rise=(at - start) * WINDOW * 1000, long=(end - start) * WINDOW * 1000, loud=loudness(x),
                peak=db(max(max(x), -min(x))), ground=db(min(inner) / top), hits=hits, shares=shares(x), shape=shape(x))


def same(a, b):
    return 100 * sum(p * q for p, q in zip(a, b)) / (math.sqrt(sum(p * p for p in a) * sum(q * q for q in b)) or 1.0)


def line(name):
    found = files(name)
    if not found:
        return f"{name:21} -"
    all_ = [measure(p) for p in found]
    mean = lambda key: sum(m[key] for m in all_) / len(all_)
    loud = [m["loud"] for m in all_]
    alike = max([same(a["shape"], b["shape"]) for i, a in enumerate(all_) for b in all_[:i]], default=0)
    bands = " ".join(f"{sum(m['shares'][i] for m in all_) / len(all_):3.0f}" for i in range(len(BANDS) + 1))
    kind = "rec" if "recorded" in found[0].parts else "own"
    return (f"{name:21} {kind} {len(found):2}  {mean('late'):4.0f} {mean('rise'):4.0f} {mean('long'):4.0f}  {mean('loud'):6.1f} +-{(max(loud) - min(loud)) / 2:3.1f}"
            f"  {mean('peak'):5.1f}  {mean('ground'):5.0f}  {mean('hits'):3.1f}  {bands}  {alike:3.0f}")


if __name__ == "__main__":
    print(f"{'':21} kind n  late rise long    loud        peak ground hits  <60 200 800  3k  8k  >8k alike")
    with Pool(4) as pool:
        for text in pool.imap(line, [f"feet/{ground}_{gait}" if NEW else f"{gait}_{ground}" for gait in GAITS for ground in GROUNDS] + ALSO):
            print(text, flush=True)
