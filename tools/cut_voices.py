"""Second cutting table: animal voices, bells, tools, doors, rain and rivers.
tools/recordings.json says where each raw file comes from. Run
tools/fetch_recordings.py first if RAW is empty, then this. Needs ffmpeg.

A cut is only a rough window. The start and end of the sound inside it are found
here, hiss is lowered a little, and the result gets the loudness of the calculated
sound with the same name."""
import json
import math
from multiprocessing import Pool
from pathlib import Path
import subprocess
import array

import cut_recordings as cutter

RAW = Path.home() / "Downloads" / "after_the_loot_sounds" / "voices"
SOURCES = Path(__file__).resolve().parent / "recordings.json"
RATE = cutter.RATE
# Only sounds with exactly these names; empty = all.
ONLY = []
AROUND = 1.0            # seconds read before and after a window, to learn the hiss
HISS_DB = 10            # how much the steady hiss is lowered
QUIETEST_DB = 26        # a voice ends where it is this much quieter than its loudest place
ABOVE_HISS = 1.9        # ... or where it is only this much louder than the hiss
PEAK = 0.8
SHIFTS = [0.0, 0.13, 0.29, 0.47, 0.60, 0.83]  # uneven, or one hears the same call in a rhythm
NEW_LEVEL_DB = -15.0    # loudest fifth of a second, for names without a calculated file

# Name in the game: list of (raw file, low cut Hz, high cut Hz or 0, windows (start, end) in seconds).
# "auto 8" instead of windows: the eight calls that stand out most clearly.
VOICES = {
    # The herd: full moos with the mouth open, and the calm hum of a grazing cow.
    "life_cow": [
        ("cow_choir", 90, 5000, [(118.2, 120.0), (122.1, 123.7), (124.4, 126.0), (176.0, 177.5), (253.9, 257.1)]),
        ("cow_stall", 90, 4500, [(32.9, 34.9), (35.6, 38.1), (50.6, 52.0)]),
    ],
    "life_cow_low": [("cow_choir", 90, 2500, [(202.0, 203.5), (203.8, 205.3), (238.3, 240.2), (247.0, 248.5), (250.2, 251.6), (271.9, 273.6)])],
    "cow_chew": [("cow_bucket", 150, 7000, [(24.0, 26.6), (37.6, 40.2), (40.2, 42.8), (44.8, 47.4)])],
    "cow_breath": [("cow_breath", 150, 5000, [(26.0, 27.6), (27.6, 29.2)])],
    # Bells of grazing animals: a few strokes each, not one lonely blow.
    "cowbell": [
        ("bell_allgau", 160, 8000, [(17.0, 19.6), (19.6, 22.2), (22.2, 24.8), (45.0, 47.4)]),
        ("bell_cierfs", 420, 8000, [(10.0, 12.8), (20.0, 22.8), (30.0, 32.8), (40.0, 42.8)]),
    ],
    "goatbell": [("goat_bells", 900, 8000, [(5.0, 7.5), (12.0, 14.5), (20.0, 22.5), (30.0, 32.5)])],
    "sheepbell": [("sheep_bells", 700, 8000, [(5.0, 7.5), (12.0, 14.5), (20.0, 22.5), (30.0, 32.5)])],
    "life_goat": [
        ("kid_goats", 300, 8000, [(5.8, 8.2), (17.6, 19.4), (42.0, 43.2), (47.6, 48.8), (71.6, 72.8), (75.0, 76.2), (77.6, 78.8), (80.0, 81.2)]),
        ("goatherd", 300, 8000, [(13.3, 14.7), (39.2, 40.4)]),
    ],
    "life_sheep": [("sheepb", 200, 7500, [(0.4, 1.9), (5.5, 7.3)]), ("sheep_tent", 250, 7000, [(7.4, 9.0), (18.4, 19.8), (30.4, 32.0), (62.4, 64.0)])],
    "life_lamb": [("lambs", 300, 4000, [(2.4, 4.0), (10.4, 12.0), (24.4, 26.0), (36.4, 38.0), (56.4, 58.0)])],
    "life_horse": [("horse_close", 120, 7000, [(2.7, 4.2), (14.8, 16.2), (89.6, 91.0)])],
    "horse_chew": [("horse_close", 200, 7000, [(45.0, 48.0), (48.0, 51.0), (65.0, 68.0)])],
    "life_pig": [("pigs", 120, 6000, [(7.0, 9.0), (11.0, 13.0), (15.0, 17.0), (19.0, 21.0), (23.0, 25.0)])],
    "life_dog": [("dog_fence", 200, 7000, [(11.4, 13.9), (18.2, 20.8), (22.6, 24.7), (27.2, 30.6), (53.2, 54.0), (69.0, 70.3), (86.4, 88.2)]), ("dogs", 200, 7000, [(71.2, 72.1), (73.6, 75.9)])],
    "life_cat": [("cats", 300, 8000, "auto 8")],
    "life_cock": [
        ("rooster", 350, 8000, [(4.4, 7.2), (19.1, 21.9), (47.8, 50.5), (64.4, 67.2), (78.6, 81.2)]),
        ("cock2", 350, 8000, [(2.8, 5.1)]),
    ],
    "life_hen": [("henegg", 350, 8000, [(0.0, 1.7), (1.7, 3.3), (3.3, 4.3), (4.25, 5.8), (6.0, 7.3)]), ("henscoop", 350, 8000, [(0.1, 2.5), (5.3, 6.9)]),
        ("nri-ChickensMIMA", 350, 0, [(0.37, 1.38), (1.52, 2.28), (3.27, 4.83)])],
    # Songbirds and others.
    "life_finch": [("chaffinch", 2000, 9000, [(5.6, 8.2), (12.6, 14.9), (24.4, 26.8), (34.6, 37.0), (41.0, 43.0), (50.3, 52.4), (58.0, 60.2), (67.4, 69.6), (87.6, 89.6)])],
    "life_tit": [("greattit", 2700, 6000, [(29.4, 32.0), (34.0, 37.0), (37.7, 40.2), (40.2, 43.0), (45.7, 49.0), (49.4, 52.7), (53.5, 55.4), (58.2, 61.0)])],
    "life_sparrow": [("tschilp", 1500, 0, [(0.05, 0.5), (0.65, 1.15), (1.28, 1.78), (1.9, 2.4), (2.5, 2.9), (0.05, 1.8), (3.3, 5.1)])],
    # The page says swallows, but the long screams are those of swifts.
    "life_swift": [("swallow", 3600, 0, [(24.8, 27.2), (29.2, 32.0), (33.0, 35.4), (47.0, 49.6), (61.0, 64.0), (65.5, 68.0), (86.0, 88.4), (96.0, 98.4)])],
    "life_cuckoo": [("cuckoo", 480, 950, [(7.6, 12.6), (12.4, 17.6), (17.4, 22.8)]), ("cuckoo2", 450, 850, [(3.2, 9.4), (9.4, 15.4)])],
    "life_owl": [("owlmale", 350, 4000, [(0.0, 7.0), (4.3, 7.0)]), ("tawny2", 600, 5000, [(8.4, 10.4), (17.6, 19.6), (21.0, 23.0)])],
    "life_raven": [
        ("ravenC", 350, 7000, [(3.8, 5.4), (5.5, 7.0), (7.2, 9.0)]),
        ("ravenB", 550, 5000, [(0.3, 1.4), (1.5, 2.8), (3.3, 5.2)]),
        ("raven", 500, 5000, [(2.0, 4.0), (5.0, 6.2), (15.0, 16.2)]),
    ],
    "life_jackdaw": [("jackdaw", 1300, 5000, "auto 6")],
    "life_gull": [("gull1", 500, 8000, [(0.0, 3.2), (6.1, 7.3), (7.7, 9.0), (9.6, 11.8), (12.2, 13.5)]), ("gull2", 700, 8000, [(0.05, 3.9)])],
    "life_duck": [("mallard", 350, 7000, [(2.6, 4.2), (4.2, 5.8), (6.3, 7.1)])],
    "life_stork": [("stork", 300, 7000, [(19.6, 24.0), (52.0, 58.0), (64.6, 72.0)])],
    "life_woodpecker": [("woodpecker", 500, 4000, [(7.9, 8.8), (18.5, 19.5), (27.2, 28.2), (36.4, 37.5), (45.2, 46.5)])],
    "life_grebe": [("grebe", 1900, 0, [(32.8, 34.2)])],
    # The same recording is full of song thrushes.
    "life_thrush": [("grebe", 1900, 0, [(5.6, 6.9), (11.0, 12.8), (17.0, 19.8), (30.4, 32.1), (34.4, 36.4), (36.7, 38.2), (47.6, 51.0), (57.4, 59.8)])],
    # Wild beasts, frogs and small singers.
    "life_marmot": [("marmot", 1600, 6000, "auto 8")],
    "life_stag": [("stag", 180, 3500, [(11.4, 14.2), (50.6, 53.4), (74.0, 79.2), (81.2, 85.2), (155.0, 160.0), (168.4, 171.4)])],
    "life_fox": [("fox", 700, 4000, "auto 8")],
    "life_frog": [("frogs_bern", 500, 6000, "auto 8")],
    "life_grasshopper": [("cricket_cz", 5000, 0, [(0.4, 3.5), (5.0, 7.8), (9.0, 10.8), (11.0, 13.4), (13.6, 15.9), (17.6, 20.4)])],
    # Hands and tools.
    "chop": [("chop", 80, 9000, "auto 8")],
    "mallet": [("pole", 200, 9000, [(0.05, 0.6), (0.68, 1.25), (1.27, 1.85), (1.87, 2.4), (2.45, 3.0)])],
    "anvil": [("smith", 250, 0, [(10.4, 11.7), (12.0, 13.4), (1.4, 2.4)])],
    "door_open": [("handle", 90, 9000, [(0.1, 1.5), (1.6, 2.8)]), ("squeakdoor", 200, 0, [(0.7, 1.9)])],
    "door_close": [("doorold", 60, 9000, [(3.6, 4.5)]), ("squeakdoor", 200, 0, [(5.7, 7.6)]), ("cellardoor", 60, 9000, [(4.1, 5.0)])],
    "creak": [("casket", 150, 9000, [(0.0, 1.5)]), ("door_squeak", 150, 9000, [(17.2, 17.8), (30.6, 32.0)])],
    "oar_creak": [("rope", 250, 6000, [(7.4, 8.3), (14.6, 15.5), (21.2, 22.0), (29.8, 30.8)])],
    "rope": [("rope", 250, 7000, [(7.4, 8.9), (14.6, 16.2), (21.2, 22.8), (29.8, 31.4)])],
    "bow": [("twang", 60, 8000, [(0.35, 1.3), (4.05, 5.1), (6.45, 7.5), (9.2, 10.2)])],
    "twig": [("twig", 200, 0, [(0.2, 0.7), (1.8, 2.2)])],
    "splash": [("splash", 90, 0, [(6.4, 8.0), (12.1, 13.6), (16.8, 17.9), (20.6, 21.9), (24.8, 26.2), (30.0, 31.8), (37.3, 39.0), (41.8, 43.2)])],
    "life_plop": [("splash", 90, 0, [(3.3, 4.3), (45.3, 46.0)])],
    "stones_fall": [("gravelrock", 80, 0, [(3.0, 5.0), (8.0, 10.0), (15.8, 18.2), (20.6, 22.2), (24.8, 27.6), (30.2, 32.4)])],
    "town_bell": [("bell_dark", 90, 0, [(38.2, 46.6)])],
    "chapel_bell": [("bell_dark", 90, 0, [(38.2, 46.6)])],
    "hoof_stone": [("horse_mil", 350, 6000, "auto 10")],
    "land_water": [("splash", 90, 0, [(12.1, 13.6), (20.6, 21.9), (24.8, 26.2), (41.8, 43.2)])],
}
# Speed other than 1: a smaller bell than the one recorded.
SPEED = {"chapel_bell": 1.36}
# Bells ring on for long.
LONG = {"town_bell": 48, "chapel_bell": 48, "bow": 40, "anvil": 40, "mallet": 40}
# Walkers, see cut_recordings.py.
WALKS = [
    ("steps_stones", "stone", [(24.0, 36.0)], 300, 0.40),
    ("mud2", "mud", [(4.0, 50.0)], 90, 0.50),
]
# Endless sounds: name: (raw file, low cut, high cut or 0, average level dB, clean stretches (start, seconds)).
# "a+b": two recordings together. "a*6": one recording six times at once, so that no word is understood.
LOOPS = {
    "life_bee": ("hummel", 90, 5000, -23, [(15.5, 3.1), (22.8, 4.2), (29.6, 4.0)]),
    "rain_leaves": ("rain_leaf", 400, 0, -23, [(3.0, 14.0), (22.0, 13.0)]),
    "rain_grass": ("rain_leaf", 450, 3500, -23, [(4.0, 12.0), (26.0, 9.0)]),
    "rain_far": ("rain_forest", 200, 2500, -24, [(8.0, 14.0), (14.0, 9.0)]),
    "rain_light": ("rain_slate", 2400, 9000, -29, [(2.0, 20.0), (28.0, 8.0)]),
    "river": ("alpine", 60, 9000, -23, [(2.0, 34.0)]),
    "waterfall": ("waterfall", 40, 9000, -20, [(5.0, 34.0)]),
    "fire": ("camp+grassfire", 90, 0, -31, [(1.0, 23.5)]),
    "murmur": ("smith*6", 170, 2600, -26, [(18.2, 9.0), (33.2, 12.0)]),
}


def raw(label):
    return (sorted(RAW.glob(label + ".*")) + sorted(cutter.RAW.glob(label + ".*")))[0]


def clean(label, low, high, start, end):
    """The window with some room around it, without rumble and with less hiss."""
    begin = max(start - AROUND, 0.0)
    x = cutter.read(raw(label), low, high, begin, end + AROUND - begin)
    levels = sorted(cutter.loudness(x))
    hiss = 20 * math.log10(max(levels[len(levels) // 10], 1e-5))
    command = ["ffmpeg", "-v", "quiet", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
        "-af", f"highpass=f={low},afftdn=nr={HISS_DB}:nf={max(min(hiss + 6, -20), -80):.0f}", "-f", "s16le", "-"]
    data = array.array("h", [int(v * 32767) for v in x])
    result = array.array("h")
    result.frombytes(subprocess.run(command, input=data.tobytes(), capture_output=True, check=True).stdout)
    y = [v / 32768 for v in result]
    a = int((start - begin) * RATE)
    return y[a:a + int((end - start) * RATE)]


def clearest(label, low, high, most):
    """Windows around the separate calls that rise highest above everything around them."""
    x = cutter.read(raw(label), low, high)
    loud = cutter.loudness(x)
    limit = max(sorted(loud)[len(loud) // 2] * 3, sorted(loud)[int(len(loud) * 0.98)] * 0.2)
    calls, start, last = [], None, 0
    for i, v in enumerate(loud + [0.0] * 40):
        if v > limit:
            start = i if start is None else start
            last = i
        elif start is not None and i - last > 25:
            if 4 <= last - start < 300:
                near = loud[max(start - 30, 0):max(start - 4, 1)] + loud[last + 12:last + 38]
                calls.append((max(loud[start:last + 1]) / (sorted(near)[len(near) * 3 // 4] + 1e-6), start, last))
            start = None
    best = sorted(sorted(calls, reverse=True)[:most], key=lambda c: c[1])
    return [(max(a * cutter.STEP - 0.12, 0.0), b * cutter.STEP + 0.25) for _, a, b in best]


def trim(x, quietest):
    """Only the sound itself, with a short breath before and a natural end."""
    loud = cutter.loudness(x)
    soft = [sum(loud[max(i - 2, 0):i + 3]) / len(loud[max(i - 2, 0):i + 3]) for i in range(len(loud))]
    limit = max(max(soft) * 10 ** (-quietest / 20), sorted(soft)[len(soft) // 12] * ABOVE_HISS if quietest <= QUIETEST_DB else 0.0)
    limit = min(limit, max(soft) * 0.4)
    high = [i for i, v in enumerate(soft) if v > limit]
    size = int(cutter.STEP * RATE)
    return x[max(high[0] - 3, 0) * size:(high[-1] + 10) * size]


def strength(x):
    """Level of the loudest fifth of a second."""
    size = RATE // 5
    if len(x) <= size:
        return math.sqrt(sum(v * v for v in x) / size)
    step = RATE // 50
    sums = [sum(v * v for v in x[i:i + step]) for i in range(0, len(x) - step, step)]
    return math.sqrt(max(sum(sums[i:i + 10]) for i in range(max(len(sums) - 9, 1))) / size)


def wished(name):
    old = sorted(cutter.OUTPUT.parent.glob(f"{name}_?.wav"))
    if not old:
        return 10 ** (NEW_LEVEL_DB / 20)
    return sum(strength(cutter.read(p, 20)) for p in old) / len(old)


def make_voice(name):
    level, number = wished(name), 0
    for old in sorted(cutter.OUTPUT.glob(f"{name}_*.wav")):
        if old.stem[len(name) + 1:].isdigit():
            old.unlink()
    for label, low, high, windows in VOICES[name]:
        if isinstance(windows, str):
            windows = clearest(label, low, high, int(windows.split()[1]))
        for start, end in windows:
            x = trim(clean(label, low, high, start, end), LONG.get(name, QUIETEST_DB))
            speed = SPEED.get(name, 1.0)
            x = [x[int(i * speed)] for i in range(int(len(x) / speed))]
            g = min(level / strength(x), PEAK / max(map(abs, x)))
            n, edge_in, edge_out = len(x), int(0.012 * RATE), int((1.5 if name in SPEED or name == "town_bell" else min(0.09, 0.25 * len(x) / RATE)) * RATE)
            number += 1
            cutter.save(f"{name}_{number}", [v * g * min(1, k / edge_in, (n - k) / edge_out) for k, v in enumerate(x)], 0 < high <= 9000)


def make_walk(label, *rest):
    cutter.make_walk(raw(label), *rest)


def make_loop(name):
    label, low, high, db, places = LOOPS[name]
    if "*" in label:
        label, times = label.split("*")
        one = cutter.join(raw(label), places, low, high)
        x = [sum(one[(i + int(len(one) * SHIFTS[k])) % len(one)] for k in range(int(times))) for i in range(len(one))]
    else:
        parts = [cutter.join(raw(part), places, low, high) for part in label.split("+")]
        x = [sum(values) for values in zip(*parts)]
    cutter.make_loop(name, x, len(x) / RATE - cutter.LOOP_BLEND, db, 0 < high <= 9000)


if __name__ == "__main__":
    wanted = lambda table: [name for name in table if not ONLY or name in ONLY]
    sources = json.loads(SOURCES.read_text())
    for name in wanted(VOICES):
        for row in VOICES[name]:
            assert row[0] in sources, f"{row[0]} has no source"
    with Pool(6) as pool:
        pool.map(make_voice, wanted(VOICES), 1)
        pool.map(make_loop, wanted(LOOPS), 1)
        pool.starmap(make_walk, [row for row in WALKS if not ONLY or "step_" + row[1] in ONLY])
