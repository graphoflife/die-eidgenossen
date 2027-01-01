"""Cuts the sounds of the player's body out of real recordings (docs/ASSETS.md, "Recordings of
movement") into assets/audio/recorded/feet/. Nothing is calculated: a sound is one piece, or several
laid over each other: a hit, something with more body, a tail. The originals are not in the project.
Needs ffmpeg. Run with python3 -I."""
import array
import math
import sys
import time
import wave
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from measure_steps import RATE, levels, loudness, read  # noqa: E402
from sounds.dsp import high, low  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RAW = [ROOT / ".godot" / "recordings_2025_12_25", ROOT / ".godot" / "recordings_2025_12_25_b", ROOT / ".godot" / "recordings_2025_12_25_c"]
OUTPUT = ROOT / "assets" / "audio" / "recorded" / "feet"
PROCESSES = 3
ONLY = []                # only names beginning with one of these, [] = all
LOUD = -24.0             # loudest tenth of a second, like the steps, dB
LOOP_LOUD = -30.0        # a loop is even, so it needs less
SLIDE_LOUD = -21.0       # but a slide is heard over the wind
TOP = 0.89
RUMBLE = 45              # below this there is only the tape, Hz
BEGINS = 9.0             # the cut begins where the sound is this much below its height, dB
BEFORE = 0.025           # and so much earlier, seconds
FADE_IN = 0.012
FADE_OUT = 0.55          # share of the length
LOOP_BLEND = 1.5

STROKES, POOL, SEVERAL, SPLASH = "R29-23", "R23-24", "R23-15", "R23-25"
TUB, JUMPS, MAN, THREE = "R27-11", "R23-45", "R23-06", "R23-09"
DIRT_FALLS, WOOD_FALLS, SOMEBODY, MUFFLED = "Body_falls_on_dirt", "Two_body_falls", "R09-81", "R15-19"
SLAPS, CLIMBING, ON_DIRT = "R15-21", "Mountain_climbing", "R23-18"
CLOTHES, SHAKEN, LEATHER = "R18-13", "R26-10", "R12-62"
DRAGGED, GRAVEL_SLIDE, FLOOR = "R10-52", "R10-10", "R18-34"
PANTS_SLOW, PANTS = "Panting_Slow", "Panting_Medium"
# Voices call out the takes: nothing from R27-11 before 2.6 s and 16.3-17.9 s, R23-25 before 0.7 s and after 11.4 s.


def one(file, start, end, seconds, pitch=1.0):
    """The loudest place between start and end, and what follows it."""
    return dict(file=file, start=start, end=end, seconds=seconds, pitch=pitch)


def at(file, tops, seconds, pitch=1.0, rise=None, swell=0.10):
    """The same for places of which the loudest moment is known, seconds. swell: at most so much
    of what comes before the loudest moment."""
    return [dict(one(file, t - 0.08 - (swell if swell > 0.1 else 0.0), t + 0.08, seconds, pitch), rise=rise, swell=swell) for t in tops]


def layer(pieces, db, top, delay=0.0):
    """Laid over the first layer: so much louder or softer than it, so much later (seconds)."""
    return dict(pieces=pieces, db=db, top=top, delay=delay)


# Low, full water under the hits: jumps into deep water, only their dark part.
BODIES = [one(JUMPS, 1.2, 1.7, 0.9), one(JUMPS, 4.8, 5.3, 0.9), one(JUMPS, 7.1, 7.8, 0.9), one(TUB, 17.95, 18.6, 0.9)]


def many(file, places, seconds, pitch=1.0):
    return [one(file, a, b, seconds, pitch) for a, b in places]


def water(pieces, body_db, top):
    return [layer(pieces, 0, top)] + ([layer(BODIES, body_db, 420)] if body_db is not None else [])


# name: layers. The first one says how many takes there are.
SOUNDS = {
    # The arm goes in, pulls, and the water runs off. Different strokes of the same person.
    "stroke": water(many(STROKES, [(33.6, 35.0), (39.7, 40.8), (46.3, 47.6), (48.0, 48.7), (49.2, 50.3), (53.4, 54.6), (63.8, 65.0), (68.2, 69.1), (69.2, 70.0), (42.4, 43.3)], 0.80), -7, 7000),
    # Walking through deep water: slow, soft, dark.
    "wade": water(many(STROKES, [(2.0, 2.9), (5.2, 6.2), (7.1, 7.8), (8.8, 9.7), (10.95, 11.8), (18.3, 19.3), (20.4, 21.4), (23.1, 23.9)], 0.75, 0.88), -9, 4200),
    # A foot in shallow water.
    "water_walk": water(many(SPLASH, [(4.44, 4.7), (4.74, 5.1), (5.2, 5.6), (8.42, 8.64), (8.7, 9.1), (9.63, 9.98)], 0.40) + many(STROKES, [(3.8, 4.2), (13.0, 13.5), (17.2, 17.8), (43.45, 44.0)], 0.42), -12, 7000),
    "water_run": water(many(SEVERAL, [(0.52, 0.93), (0.95, 1.25), (1.8, 2.7), (3.65, 4.2), (4.9, 5.3), (7.2, 8.5), (8.6, 9.5)], 0.50) + many(SPLASH, [(1.4, 2.5), (3.0, 4.0), (7.0, 8.2)], 0.50), -6, 7500),
    "water_sneak": water(many(STROKES, [(10.55, 10.9), (12.5, 12.95), (16.3, 17.0), (27.4, 28.1), (28.25, 28.55), (29.1, 29.8), (35.9, 36.15), (38.85, 39.5)], 0.40), None, 4500),
    # Both feet, or the whole body, into the water.
    "water_land": water(many(THREE, [(0.45, 1.2)], 0.9) + many(MAN, [(0.3, 0.9)], 0.9) + many(SEVERAL, [(8.6, 9.5), (1.8, 2.7), (3.65, 4.4)], 0.9) + many(SPLASH, [(6.0, 6.8)], 0.9), -2, 8000),
    "plunge": water(many(TUB, [(2.7, 5.0), (18.0, 18.8), (21.2, 22.4), (31.5, 32.8), (36.5, 37.6)], 1.9), 0, 8000),
    # The head comes out: a short surge, then water runs off for a while.
    "come_up": water(many(TUB, [(8.6, 9.2), (22.6, 23.4), (33.0, 33.6), (38.2, 39.0)], 1.8), None, 8000),
    # A jump: cloth snaps, leather gives. The feet push off with their own step.
    "jump": [layer(at(SHAKEN, [4.97, 6.07, 7.82, 13.59, 19.10, 29.75, 30.23, 30.66], 0.30), 0, 4200), layer(at(LEATHER, [23.99, 26.44, 27.08, 14.48, 3.16], 0.25), -7, 5000, 0.02)],
    # The weight of the body when both feet land. The feet themselves are steps.
    "weight": [layer(at(MUFFLED, [2.60, 6.19], 0.32) + at(DIRT_FALLS, [1.76, 8.23, 9.05, 10.45], 0.32), 0, 420), layer(at(CLOTHES, [7.78, 19.58, 28.28, 35.23, 30.45], 0.35), -6, 4500, 0.02)],
    # Shoulder and hip roll over the ground: on earth and grass, on something hard.
    "tumble": [layer(at(DIRT_FALLS, [1.76, 3.25, 6.44, 8.23, 9.05, 10.45], 0.42), 0, 3000), layer(at(CLOTHES, [7.78, 19.58, 28.28, 30.45, 35.23], 0.45), -5, 5000, 0.01), layer(at(ON_DIRT, [1.82, 3.17, 6.26, 8.78, 11.99], 0.40), -8, 5000, 0.05)],
    "tumble_hard": [layer(at(WOOD_FALLS, [1.10, 1.51, 3.87], 0.40) + at(SOMEBODY, [0.67, 3.98], 0.40), 0, 3600), layer(at(CLOTHES, [7.78, 19.58, 28.28, 30.45, 35.23], 0.45), -5, 5000, 0.01)],
    # Two hands on an edge, one after the other, and grit under them.
    "hand": [layer(at(SLAPS, [0.27, 2.62, 3.72, 5.94, 7.08, 9.35], 0.24), 0, 4500), layer(at(SLAPS, [7.08, 0.27, 9.35, 2.62, 10.64], 0.24, 0.94), -4, 3500, 0.055), layer(at(ON_DIRT, [1.82, 8.78, 3.17, 6.26, 11.99], 0.22), -11, 6000, 0.02)],
    # The body slides up over the edge.
    "haul": [layer(at(CLOTHES, [7.78, 17.24, 19.58, 28.28, 30.45, 35.23], 0.62), 0, 5000), layer(at(CLIMBING, [5.13, 13.41, 17.62, 24.97, 39.44], 0.60), -5, 5500, 0.03)],
    "rustle": [layer(at(CLOTHES, [23.14, 19.58, 30.45, 7.78, 35.23], 0.40), 0, 5000), layer(at(LEATHER, [10.70, 12.29, 24.68, 7.90], 0.35), -6, 5000)],
    # A man pants: the brighter ones go in, the others out. A little slower than recorded.
    "breath_in": [layer(at(PANTS, [3.16, 4.53, 5.23, 5.54, 7.20, 9.90], 0.36, 0.88, 0.07), 0, 6500)],
    "breath_out": [layer(at(PANTS_SLOW, [3.71, 4.31, 6.30, 7.02, 7.69, 8.24, 10.25, 12.11], 0.48, 0.86, 0.06), 0, 5000)],
    # The first breath above the water, deep and quick.
    "gasp": [layer(at(PANTS, [3.16, 4.53, 5.23, 9.90], 0.55, 0.74, 0.09), 0, 6500)],
}
# name: file, start, seconds, highest frequency
LOOPS = {
    "swim_bed_1": (POOL, 5.5, 16.0, 5000),
    "float_1": (STROKES, 0.4, 16.0, 3600),
    "slide_soft_1": (DRAGGED, 23.0, 12.0, 2800),
    "slide_rough_1": (GRAVEL_SLIDE, 27.4, 6.4, 6000),
    "slide_smooth_1": (FLOOR, 10.4, 6.4, 3800),
}


def original(key):
    return next(p for folder in RAW for p in sorted(folder.iterdir()) if key in p.name)


def faster(x, pitch):
    if pitch == 1.0:
        return x
    n = int(len(x) / pitch) - 1
    return array.array("d", [x[int(i * pitch)] * (1 - (i * pitch) % 1) + x[int(i * pitch) + 1] * ((i * pitch) % 1) for i in range(n)])


def cut(whole, piece):
    """From where the hit begins until it has faded."""
    a, b = int(piece["start"] * RATE), int(piece["end"] * RATE)
    loud = levels(whole[a:b], 0.01)
    peak = max(range(len(loud)), key=loud.__getitem__)
    begin = peak
    while begin > 0 and loud[begin - 1] > loud[peak] * 10 ** (-BEGINS / 20):
        begin -= 1
    # A slow swell would come after the movement: not more than a tenth of a second of it.
    begin = max(begin, peak - round(piece.get("swell", 0.10) * 100))
    start = max(a + int((begin * 0.01 - BEFORE) * RATE), 0)
    x = faster(whole[start:start + int(piece["seconds"] * piece["pitch"] * RATE)], piece["pitch"])
    n, rise, fall = len(x), int((piece.get("rise") or FADE_IN) * RATE), int(len(x) * FADE_OUT)
    return array.array("d", [v * min(1.0, i / rise) * (math.cos(max(0.0, (i - n + fall) / fall) * math.pi / 2) ** 2) for i, v in enumerate(x)])


def by(x, decibel):
    g = 10 ** (decibel / 20)
    return array.array("d", [v * g for v in x])


def save(name, x, loud, folder=OUTPUT):
    x = by(x, loud - loudness(x))
    if max(max(x), -min(x)) > TOP:
        x = array.array("d", [math.tanh(v / TOP) * TOP for v in x])
    with wave.open(str(folder / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(array.array("h", [int(v * 32767) for v in x]).tobytes())


def make(name, layers, loud=LOUD, folder=OUTPUT):
    raw = {file: high(read(original(file)), RUMBLE, 0.7) for file in {p["file"] for one_ in layers for p in one_["pieces"]}}
    takes = len(layers[0]["pieces"])
    for i in range(takes):
        x = array.array("d")
        for k, part in enumerate(layers):
            piece = part["pieces"][i % len(part["pieces"])]
            y = low(low(cut(raw[piece["file"]], piece), part["top"], 0.6), part["top"], 0.6)
            if k == 0:
                x, main = y, loudness(y)
                continue
            y = by(y, main + part["db"] - loudness(y))
            late = int(part["delay"] * RATE)
            x.extend([0.0] * (late + len(y) - len(x)) if part["delay"] else [])
            for j in range(min(len(y), len(x) - late)):
                x[late + j] += y[j]
        save(f"{name}_{i + 1}", x, loud, folder)
    return f"{name}: {takes}"


def make_loop(name):
    file, start, seconds, top = LOOPS[name]
    n, blend = int(seconds * RATE), int(LOOP_BLEND * RATE)
    x = high(read(original(file)), RUMBLE, 0.7)[int(start * RATE):int(start * RATE) + n + blend]
    x = low(low(x, top, 0.6), top, 0.6)
    # Even it out, so that nobody hears the same loud place come round again.
    part = RATE // 4
    loud = [max(v, 1e-4) for v in levels(x, 0.25)]
    middle = sorted(loud)[len(loud) // 2]
    want = [(middle / v) ** 0.7 for v in loud] + [1.0, 1.0]
    want = [sum(want[max(i - 1, 0):i + 2]) / len(want[max(i - 1, 0):i + 2]) for i in range(len(want))]
    x = array.array("d", [v * (want[i // part] * (1 - i % part / part) + want[i // part + 1] * (i % part / part)) for i, v in enumerate(x)])
    loop = x[blend:n + blend]
    for i in range(blend):
        t = i / blend * math.pi / 2
        loop[n - blend + i] = loop[n - blend + i] * math.cos(t) + x[i] * math.sin(t)
    save(name, loop, SLIDE_LOUD if name.startswith("slide") else LOOP_LOUD)
    return f"{name}: {seconds} s"


def work(name):
    return make(name, SOUNDS[name]) if name in SOUNDS else make_loop(name)


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    begun = time.time()
    with Pool(PROCESSES) as pool:
        for line in pool.imap(work, [n for n in [*SOUNDS, *LOOPS] if not ONLY or n.startswith(tuple(ONLY))]):
            print(line, flush=True)
    print(f"{time.time() - begun:.0f} s")
