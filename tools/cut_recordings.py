"""Turns raw recordings into game sounds: cuts single steps or calls out of a
long recording, or makes an endless loop. Put the raw files into RAW, look at
JOBS, run. Results go to assets/audio/recorded/, where they win over the
calculated files with the same name. Needs ffmpeg.

Afterwards list every file in docs/ASSETS.md and open the project once."""
import array
import functools
import math
import subprocess
import wave
from multiprocessing import Pool
from pathlib import Path

RAW = Path.home() / "Downloads" / "after_the_loot_sounds"
OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "recorded"
RATE = 44100
# Only sounds with one of these words in the name; empty = all.
ONLY = []

# Raw file (a * stands for anything), name in the game, what to make of it:
#   "single": name_1, name_2 ... one file for each separate sound
#   "loop":   one endless sound of so many seconds
#   "cuts":   name_1, name_2 ... from fixed places: (start, seconds)
#   "joined": one endless sound put together from clean stretches: (start, seconds)
# number = most versions, length of the loop, or the list of places. db = average level (loops) or
# peak (single), close to the calculated files. low_cut removes rumble, Hz. A seventh value
# removes everything above it (birds over wind) and stores the file smaller.
JOBS = [
    ("*0495*", "step_mud", "single", 8, -5, 50),
    ("*0606*", "step_stone", "single", 12, -5, 60),
    ("*250601155046*", "brook", "loop", 26, -25, 80),
    ("*Trellissick*", "life_robin", "cuts", [(4.10, 3.15), (9.30, 5.35), (15.10, 1.95), (17.75, 2.75), (22.90, 4.15), (27.55, 1.80), (32.25, 3.65), (36.10, 4.20), (41.70, 2.90), (48.40, 3.05)], -3, 1700),
    ("*Blackbirdsong*", "life_blackbird", "cuts", [(6.18, 5.34), (14.38, 2.89), (20.33, 1.94), (26.03, 2.34), (31.68, 5.79), (37.73, 2.14), (43.98, 3.24), (63.23, 4.24), (70.83, 2.14), (79.18, 1.44), (82.48, 4.14), (89.68, 2.84)], -2, 1100),
    ("*tauragnaswaves*", "lake", "loop", 30, -31, 100, 9000),
    ("*moraskoright*", "wind_needles", "loop", 26, -21, 120, 4500),
    ("*aspenleaves*", "wind_leaves", "joined", [(166.3, 12.8), (182.9, 9.2), (255.8, 11.4)], -24, 250),
    ("*Rowing*", "oar", "cuts", [(19.85, 1.50), (31.45, 1.50), (38.75, 1.50), (45.75, 1.40), (47.45, 1.70), (50.25, 1.70), (53.95, 1.20)], -3, 300, 9000),
    # Clear single claps; the first file is one long roll close by.
    ("*nri-Thunder*", "thunder_near", "cuts", [(2.5, 26.0)], -1, 25, 7000),
    ("*ThunderHanley*", "thunder_near", "cuts", [(229.7, 18.0), (178.5, 19.0), (298.2, 18.0)], -1, 25, 7000),
    ("*ThunderHanley*", "thunder", "cuts", [(49.9, 17.0), (207.2, 18.0), (272.9, 18.0), (318.9, 17.0)], -3, 25, 7000),
]
# Walkers. Makes step_x, run_x (the firm steps, shorter) and land_x (two feet at
# once), as loud as the calculated files of the same name.
# Raw file, ground, stretches (start, seconds), low_cut, seconds of one step.
WALKS = [
    ("trelissick1*", "leaves", [(0.5, 33.0)], 130, 0.50),
    ("walkingonchesilcove*", "gravel", [(22.0, 46.0)], 350, 0.46),
    ("WalkingOnSnow*", "snow", [(1.0, 42.0)], 200, 0.48),
    ("Paspont*", "bridge", [(0.2, 90.0)], 50, 0.44),
    ("Paspont*", "wood", [(95.0, 90.0)], 90, 0.36),
]
STEPS, RUNS, LANDINGS = 12, 10, 4
BEFORE_HIT = 0.05       # seconds from the start of the file to the hit of the foot
QUIET_DB = 22           # a gap is this much quieter than the loud places
LEAST_GAP = 0.12        # seconds; calls of birds with short pauses need more
CALL_GAP = 0.6
SHORTEST, LONGEST = 0.08, 9.0
LONG_CUT = 10.0         # longer cuts (thunder) fade out slowly
JOIN_BLEND = 1.5        # seconds in which two stretches melt together
LOOP_BLEND = 2.0        # seconds in which end and beginning melt together
STEP = 0.01


def read(path, low_cut, high_cut=0, start=0.0, seconds=0.0):
    filters = f"highpass=f={low_cut}" + f",lowpass=f={high_cut}" * (4 if high_cut else 0)
    place = ["-ss", str(start), "-t", str(seconds)] if seconds else []
    command = ["ffmpeg", "-v", "quiet", *place, "-i", str(path), "-af", filters, "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"]
    data = array.array("h")
    data.frombytes(subprocess.run(command, capture_output=True, check=True).stdout)
    return [v / 32768 for v in data]


def loudness(x):
    size = int(STEP * RATE)
    return [math.sqrt(sum(v * v for v in x[i:i + size]) / size) + 1e-9 for i in range(0, len(x) - size, size)]


def find_singles(x, name):
    """Start and end of everything that stands out of the quiet."""
    loud = loudness(x)
    limit = sorted(loud)[int(len(loud) * 0.97)] * 10 ** (-QUIET_DB / 20)
    limit = max(limit, sorted(loud)[len(loud) // 5] * 1.8)  # above the background
    gap = CALL_GAP if name.startswith("life_") else LEAST_GAP
    found, start, last = [], None, 0
    for i, v in enumerate(loud + [0.0] * int(gap / STEP + 2)):
        if v > limit:
            start = i if start is None else start
            last = i
        elif start is not None and (i - last) * STEP > gap:
            if SHORTEST < (last - start) * STEP < LONGEST:
                found.append((max(int((start * STEP - 0.012) * RATE), 0), min(int((last * STEP + 0.09) * RATE), len(x))))
            start = None
    return found


def rounded(v):
    """Loud drops and crackles are bent, not cut off."""
    return v if abs(v) < 0.8 else math.copysign(0.8 + 0.18 * math.tanh((abs(v) - 0.8) / 0.18), v)


def save(name, x, small=False):
    path = OUTPUT / f"{name}.wav"
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE // 2 if small else RATE)
        file.writeframes(array.array("h", [int(rounded(v) * 32767) for v in (x[::2] if small else x)]).tobytes())
    print(f"  {path.name:24} {len(x) / RATE:5.2f} s")


def make_singles(name, x, most, db, small):
    pieces = [x[a:b] for a, b in find_singles(x, name)]
    # The middle ones by strength: neither a scrape nor a stumble.
    pieces.sort(key=lambda p: max(map(abs, p)))
    extra = max(len(pieces) - most, 0) // 2
    for i, piece in enumerate(pieces[extra:extra + most]):
        g = 10 ** (db / 20) / max(map(abs, piece))
        n, edge_in, edge_out = len(piece), int(0.004 * RATE), int(0.06 * RATE)
        save(f"{name}_{i + 1}", [v * g * min(1, k / edge_in, (n - k) / edge_out) for k, v in enumerate(piece)], small)


def make_cuts(name, path, places, db, low_cut, high_cut, first):
    for i, (start, seconds) in enumerate(places):
        x = read(path, low_cut, high_cut, start, seconds)
        n, edge_in, edge_out = len(x), int(0.03 * RATE), int(RATE * (0.1 if seconds < LONG_CUT else seconds * 0.3))
        g = 10 ** (db / 20) / max(map(abs, x))
        save(f"{name}_{first + i}", [v * g * min(1, k / edge_in, (n - k) / edge_out) for k, v in enumerate(x)], bool(high_cut))


def join(path, places, low_cut, high_cut):
    """Equally loud stretches, one melting into the next."""
    blend, result = int(JOIN_BLEND * RATE), []
    for start, seconds in places:
        x = read(path, low_cut, high_cut, start, seconds)
        g = 0.1 / math.sqrt(sum(v * v for v in x) / len(x))
        x = [v * g for v in x]
        for i in range(blend if result else 0):
            t = i / blend * math.pi / 2
            x[i] = x[i] * math.sin(t) + result[i - blend] * math.cos(t)
        result = (result[:-blend] if result else []) + x
    return result


def make_loop(name, x, seconds, db, small):
    n, blend = int(seconds * RATE), int(LOOP_BLEND * RATE)
    if len(x) < n + blend:
        n = len(x) - blend
    # The most even stretch: no bump, voice or aeroplane.
    best, start = math.inf, 0
    for at in range(0, len(x) - n - blend + 1, RATE * 2):
        parts = loudness(x[at:at + n + blend:8])
        uneven = max(parts) / (sum(parts) / len(parts))
        if uneven < best:
            best, start = uneven, at
    piece = x[start:start + n + blend]
    loop = piece[blend:n + blend]
    for i in range(blend):  # the end runs into what came before the beginning
        t = i / blend * math.pi / 2
        k = n - blend + i
        loop[k] = loop[k] * math.cos(t) + piece[i] * math.sin(t)
    g = 10 ** (db / 20) / math.sqrt(sum(v * v for v in loop) / n)
    save(name, [v * g for v in loop], small)


def firmness(x):
    """Level of the loudest tenth of a second."""
    size, total, sums = RATE // 10, 0.0, [0.0]
    for v in x:
        total += v * v
        sums.append(total)
    if len(x) <= size:
        return math.sqrt(total / size)
    return math.sqrt(max(sums[i + size] - sums[i] for i in range(0, len(x) - size, 441)) / size)


def find_steps(x, seconds):
    """(clearness, firmness, piece) of every step that stands alone."""
    loud = loudness(x)
    soft = [sum(loud[max(i - 3, 0):i + 4]) / 7 for i in range(len(loud))]
    found, reach = [], int(0.22 / STEP)
    for i in range(reach + 10, len(soft) - int(seconds / STEP) - 1):
        if soft[i] < max(soft[i - reach:i + reach + 1]):
            continue
        before = min(range(i - 20, i), key=lambda k: soft[k])
        after = min(range(i + 8, i + int(seconds / STEP)), key=lambda k: soft[k])
        if soft[i] < 2.0 * max(soft[before], soft[after]):
            continue
        if max(soft[i:after]) > soft[i] or max(loud[i + 7:after], default=0) > 0.7 * max(loud[i - 4:i + 7]):
            continue  # a second foot
        piece = x[int((i * STEP - BEFORE_HIT) * RATE):int(after * STEP * RATE)]
        found.append((soft[i] / max(soft[before], soft[after]), firmness(piece), piece))
    return found


@functools.lru_cache
def calculated_level(name):
    levels = [firmness(read(p, 20)) for p in sorted(OUTPUT.parent.glob(f"{name}_?.wav"))]
    return sum(levels) / len(levels)


def like_calculated(name, piece):
    g = min(calculated_level(name) / firmness(piece), 0.9 / max(map(abs, piece)))
    n, edge_in, edge_out = len(piece), int(0.025 * RATE), int(0.14 * RATE)
    return [v * g * min(1, k / edge_in, (n - k) / edge_out) for k, v in enumerate(piece)]


def make_walk(path, ground, stretches, low_cut, seconds):
    found = []
    for start, length in stretches:
        found += find_steps(read(path, low_cut, 0, start, length), seconds)
    found.sort(key=lambda s: -s[0])
    clear = sorted(found[:STEPS + RUNS], key=lambda s: s[1])
    print(f"{ground}: {len(found)} steps in {path.name}")
    walks, firm = [s[2] for s in clear[:STEPS]], [s[2] for s in clear[-RUNS:]]
    for i, piece in enumerate(walks):
        save(f"step_{ground}_{i + 1}", like_calculated(f"step_{ground}", piece))
    for i, piece in enumerate(firm):
        save(f"run_{ground}_{i + 1}", like_calculated(f"run_{ground}", piece[:int(0.34 * RATE)]))
    for i in range(min(LANDINGS, len(firm) // 2)):
        a, b, late = firm[-1 - i], firm[-1 - i - len(firm) // 2], int((0.02 + 0.012 * i) * RATE)
        loud_a, loud_b = firmness(a), firmness(b)
        both = [0.0] * max(len(a), len(b) + late)
        for k, v in enumerate(a):
            both[k] += v / loud_a
        for k, v in enumerate(b):
            both[k + late] += 0.8 * v / loud_b
        save(f"land_{ground}_{i + 1}", like_calculated(f"land_{ground}", both))


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    made = {}
    for pattern, name, kind, number, db, low_cut, *more in JOBS:
        high_cut = more[0] if more else 0
        if ONLY and not any(word in name for word in ONLY):
            continue
        files = sorted(RAW.glob(pattern)) if RAW.exists() else []
        if not files:
            print(f"- {name}: nothing like {pattern} in {RAW}")
            continue
        print(f"{name} from {files[0].name}")
        if kind == "cuts":
            make_cuts(name, files[0], number, db, low_cut, high_cut, made.get(name, 0) + 1)
            made[name] = made.get(name, 0) + len(number)
        elif kind == "joined":
            x = join(files[0], number, low_cut, high_cut)
            make_loop(name, x, len(x) / RATE - LOOP_BLEND, db, bool(high_cut))
        elif kind == "loop":
            make_loop(name, read(files[0], low_cut, high_cut), number, db, bool(high_cut))
        else:
            make_singles(name, read(files[0], low_cut, high_cut), number, db, bool(high_cut))
    walkers = []
    for pattern, ground, *rest in WALKS:
        files = sorted(RAW.glob(pattern)) if RAW.exists() else []
        if files and (not ONLY or any(word in "step_" + ground for word in ONLY)):
            walkers.append((files[0], ground, *rest))
    with Pool(3) as pool:
        pool.starmap(make_walk, walkers)
