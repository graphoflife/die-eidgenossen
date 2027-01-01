"""The sounds of blows, tools and bows in one style, chosen by the player: airy and light. Not true to life but clear:
a full, bright rush of air that rises and falls with the blade; a hit of crisp edge, short firm middle and small deep
thump; a fine tail. Everything is made of the recordings in docs/ASSETS.md: cut tight, glided in pitch, moved
through filters, pressed. Writes assets/audio/recorded/arms/ and tools/. Needs ffmpeg. Run with python3 -I."""
import array
import math
import sys
import time
import wave
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_moves import PROCESSES, RATE, ROOT, original  # noqa: E402
from measure_steps import loudness, read  # noqa: E402
from sounds.dsp import formants, gain, high, low, mix, silence  # noqa: E402

OUTPUT = ROOT / "assets" / "audio" / "recorded"
ONLY = []                # only names beginning with one of these, [] = all
PEAK = 0.24              # where the loudest moment of a rush of air is, seconds; the same as SwingAir.PEAK in the game
TOP = 0.89
ROOM = 3.0               # all so much softer than in the tables: room for strong blows under the ceiling of the game, dB

WHOOSHES, MORE_WHOOSHES, LARGE, ARROWS = "R26-27", "R26-29", "R26-31", "Five_arrows"
WHIPS = "Whip_whoosh"
THUMPS, PADDED, PUNCHES, SLAPS, FALL = "R24-08", "R15-20", "R15-03", "R15-21", "R15-19"
SNAPS, SPLINTERS, WOOD, HOLLOW, AXES = "R27-08", "R27-16", "R19-45", "R28-55", "chopping_a_tree"
SWORDS, RINGS, GALLERY, SMITH = "R26-32", "R27-03", "Shooting_gallery", "Blacksmith"
ON_STONE, ROCKS, CHIPS, DEBRIS, CHISEL = "R26-21", "Heavy_stone", "CU_Small_Stones", "Falling_rock", "Chiseling"
PLUCKED, CREAKS, LEATHER = "R25-12", "R04-51", "R12-62"
HARD_WOOD, SOMEBODY_SHOT, CROSSBOW, DIRT, RATTLES, CLANKS = "shot_into_hard_wood", "Shooting_person", "Cross_bow", "Body_falls_on_dirt", "R27-41", "R27-37"

SLAP = [7.10, 9.37, 2.64, 3.74, 8.24]
SNAP = [3.29, 5.36, 13.18, 6.60, 9.83, 0.37]
THUMP = [8.52, 19.87, 26.60, 16.02, 21.62, 12.99, 10.00]
PAD = [3.16, 9.60, 13.38, 6.95]
SWORD = [3.45, 22.49, 28.04, 19.88, 6.29]
STONE = [2.23, 7.60, 10.62, 17.12, 20.19, 23.24]
TOCK = [6.80, 8.15, 22.27, 5.80, 11.76, 21.20]
_read = {}


# --- Building blocks ------------------------------------------------------------------

def part(db, key, places, seconds, speed=1.0, to=None, bend=0.05, hi=0, lo=0, drive=0.0, decay=None, delay=0.0, curve=None, notes=None, width=2.0, before=0.0):
    """One layer of a sound: cut where the hit begins, glided from speed to `to` within bend seconds, filtered, pressed
    (drive), falling by 60 dB in decay seconds or along curve. notes: the recording only lets these ring."""
    return dict(db=db, key=key, places=places, seconds=seconds, speed=speed, to=to, bend=bend, hi=hi, lo=lo, drive=drive, decay=decay, delay=delay, curve=curve, notes=notes, width=width, before=before)


def along(points, t):
    """Value of a curve [(seconds, value), ...] at t."""
    if t <= points[0][0]:
        return points[0][1]
    for (a, u), (b, v) in zip(points, points[1:]):
        if t < b:
            return u + (v - u) * (t - a) / (b - a)
    return points[-1][1]


def raw(key):
    if key not in _read:
        _read[key] = high(read(original(key)), 45, 0.7)
    return _read[key]


def onset(key, top):
    """Where the hit begins of which the loudest moment is near top, seconds."""
    x, n = raw(key), RATE // 500
    a = max(int((top - 0.06) * RATE), 0)
    loud = [max(abs(v) for v in x[i:i + n]) for i in range(a, min(int((top + 0.03) * RATE), len(x) - n), n)]
    k = loud.index(max(loud))
    most = loud[k]
    while k > 0 and loud[k - 1] > most * 0.16:
        k -= 1
    return max((a + (k - 1) * n) / RATE, 0.0)


def take(key, start, seconds, speed=1.0, to=None, bend=0.08):
    x, out, place = raw(key), silence(seconds), start * RATE
    for i in range(len(out)):
        k = int(place)
        if k + 1 >= len(x):
            break
        out[i] = x[k] + (x[k + 1] - x[k]) * (place - k)
        place += speed if to is None else to + (speed - to) * math.exp(-i / RATE / bend)
    return out


def shaped(x, points):
    return array.array("d", [v * along(points, i / RATE) for i, v in enumerate(x)])


def even(x, most=16.0, piece=0.02):
    """Takes the rise and fall out of a recording, so that it can get a new one."""
    n = int(piece * RATE)
    loud = [math.sqrt(sum(v * v for v in x[i:i + n]) / n) + 1e-6 for i in range(0, len(x), n)]
    top = max(loud)
    want = [min(top / v, most) for v in loud] + [1.0, 1.0]
    want = [sum(want[max(i - 1, 0):i + 2]) / len(want[max(i - 1, 0):i + 2]) for i in range(len(want))]
    return array.array("d", [v * (want[i // n] * (1 - i % n / n) + want[i // n + 1] * (i % n / n)) for i, v in enumerate(x)])


def pressed(x, drive):
    """Louder in the body, round at the top."""
    top = max(max(x), -min(x)) or 1.0
    return array.array("d", [math.tanh(v / top * drive) / math.tanh(drive) for v in x])


def loud(x, db):
    return gain(x, 10 ** ((db - loudness(x)) / 20))


def fading(x, decay):
    return array.array("d", [v * 10 ** (-3 * i / RATE / decay) for i, v in enumerate(x)])


def edges(x, first=0.0008, last=0.02):
    a, b, n = int(first * RATE), int(last * RATE), len(x)
    return array.array("d", [v * min(1.0, i / a, (n - 1 - i) / b) for i, v in enumerate(x)])


def ringing(x, notes, width, seconds):
    """The knock itself is taken back: something else is the knock."""
    x = formants(x + silence(max(seconds - len(x) / RATE, 0)), [([f, f], width * (1 + 0.5 * k), g) for k, (f, g) in enumerate(notes)])
    return shaped(x, [(0, 0.05), (0.03, 0.4), (0.07, 1.0), (seconds - 0.12, 1.0), (seconds, 0)])


def made(p, i):
    top = p["places"][i % len(p["places"])]
    # Every take a little higher or lower, so that a source used twice is not heard twice.
    bent = 1.0 + 0.035 * ((i * 5) % 7 - 3) / 3
    start = onset(p["key"], top) - p["before"]
    if p["notes"]:
        x = ringing(take(p["key"], start, 0.22, p["speed"]), p["notes"], p["width"], p["seconds"])
    else:
        x = take(p["key"], start, p["seconds"], p["speed"] * bent, None if p["to"] is None else p["to"] * bent, p["bend"])
    if p["hi"]:
        x = high(x, p["hi"])
    if p["lo"]:
        x = low(x, p["lo"])
        x = low(x, p["lo"]) if p["lo"] < 400 else x
    if p["drive"]:
        x = pressed(x, p["drive"])
    if p["decay"]:
        x = fading(x, p["decay"])
    if p["curve"]:
        x = shaped(x, p["curve"])
    return silence(p["delay"]) + loud(edges(x), p["db"])


# --- Air ------------------------------------------------------------------------------

# name: how high, how wide the filter is, what lies under it, seconds before and after the fastest moment, share of the large sword
AIR = {
    "swish_light": (1.30, 1700, 450, 0.17, 0.14, 0.0),
    "swish_fist": (0.85, 1500, 300, 0.15, 0.12, 0.0),
    "swish": (1.00, 1500, 350, 0.24, 0.20, 0.0),
    "swish_strong": (0.72, 1500, 350, 0.13, 0.30, 0.0),
    "swish_club": (0.58, 950, 200, 0.22, 0.18, 0.5),
    "swish_heavy": (0.66, 1200, 220, 0.24, 0.22, 0.5),
    "swish_broad": (0.46, 1000, 130, 0.24, 0.32, 1.0),
}
SWEEP = [700, 1500, 3300, 1700, 900]


def air(name, i):
    """A rush of recorded air whose filter opens up to the fastest moment and closes again."""
    higher, width, floor, before, after, large = AIR[name]
    seconds = before + after
    key, places = (WHOOSHES, [5.45, 10.02, 16.28]) if i % 2 == 0 else (MORE_WHOOSHES, [7.04, 12.52, 14.56])
    x = mix(even(take(key, places[i // 2], seconds, 0.80)), gain(even(take(ARROWS, [0.40, 3.64, 4.94, 1.45, 2.58][i % 5], seconds, 0.75)), 0.56))
    if large:
        x = mix(x, gain(even(take(LARGE, [5.88, 15.65, 11.88, 13.79, 7.82, 9.94][i], seconds, 0.62)), large * 1.4))
    middle = before / seconds
    sweep = [v * higher * (1 + 0.05 * (i % 3 - 1)) for v in SWEEP]
    path = [along([(0, sweep[0]), (middle / 2, sweep[1]), (middle, sweep[2]), ((1 + middle) / 2, sweep[3]), (1, sweep[4])], k / 16) for k in range(17)]
    x = mix(formants(x, [(path, width, 1.0)]), gain(low(x, 9000 * min(higher, 1.0) ** 0.5), 0.35))
    # Evened out once more, or a gust of the recording would be the loudest moment instead of the middle.
    x = even(high(high(x, floor), floor), 5.0, 0.012)
    curve = [(0, 0), (before * 0.35, 0.05), (before * 0.70, 0.30), (before - 0.02, 0.95), (before, 1.0), (before + 0.03, 0.82), (before + after * 0.45, 0.22), (seconds - 0.01, 0)]
    return peaked(silence(PEAK - before) + shaped(x, curve))


def peaked(x):
    """Moved so that the loudest 0.03 s lie exactly around PEAK, whatever gust the recording had."""
    n, step = int(0.03 * RATE), RATE // 500
    loud = [sum(v * v for v in x[i:i + n:4]) for i in range(0, len(x) - n, step)]
    off = int(PEAK * RATE) - loud.index(max(loud)) * step - n // 2
    return silence(off / RATE) + x if off >= 0 else edges(x[-off:], 0.01)


def gathers(i):
    """The held blow: air is drawn in, softly, until the weapon is ready."""
    x = even(take(WHOOSHES, [16.28, 5.45, 10.02, 13.86][i], 0.75, 0.42))
    return shaped(formants(x, [([600, 660, 1150, 1700, 1500], 300, 1.0)]), [(0, 0), (0.30, 0.35), (0.52, 1.0), (0.60, 0.5), (0.74, 0)])


# --- Hits -----------------------------------------------------------------------------

def middle(db=0, lo=1500, speed=1.2, decay=0.30, drive=2.0, delay=0.0):
    return part(db, THUMPS, THUMP, 0.16, speed, speed * 0.66, hi=170, lo=lo, drive=drive, decay=decay, delay=delay)


def thump(db, decay=0.28, lo=150, seconds=0.24):
    return part(db, PADDED, PAD, seconds, 1.5, 0.62, 0.035, lo=lo, drive=1.8, decay=decay)


def edge(db, hi=2200, delay=0.0):
    return part(db, SNAPS, SNAP, 0.05, hi=hi, decay=0.05, delay=delay)


def slap(db, hi=700):
    return part(db, SLAPS, SLAP, 0.09, 1.1, hi=hi, decay=0.12)


SHIMMER = [(0, 0.15), (0.05, 0.7), (0.10, 0.8), (0.3, 0.6), (0.5, 0)]
CLEAR = [(1318.5, 1.0), (1975.5, 0.8), (2637.0, 0.6), (3951.1, 0.3)]

# name: takes, loudest tenth of a second (dB), layers
HITS = {
    # A blade into a body: slap, short firm middle, the blade shimmers. And everything without a blade.
    "arms/cut": (8, -13, [middle(), slap(-3), edge(-6), thump(-3), part(-6, SWORDS, SWORD, 0.5, 1.25, hi=2500, curve=SHIMMER)]),
    "arms/blunt": (8, -13, [part(0, PUNCHES, [1.12, 1.69, 2.27, 2.87, 3.49, 3.87], 0.20, 1.25, 0.95, hi=150, lo=1600, drive=1.8, decay=0.32), slap(-4), thump(-4)]),
    "arms/club": (6, -13, [middle(0, 1100), part(-2, WOOD, TOCK, 0.16, 1.45, 1.1, hi=250, lo=3500, drive=1.6, decay=0.20), slap(-6), thump(-4)]),
    # Under a strong blow: the weight of the whole body, right behind it.
    "arms/deep": (5, -13, [thump(0, 0.45, 170, 0.36), part(-4, FALL, [2.62, 6.21], 0.40, 0.8, lo=200, decay=0.45, delay=0.03), part(-7, THUMPS, THUMP, 0.20, 0.8, 0.6, hi=120, lo=700, drive=2.0, decay=0.3)]),
    "arms/blade_wood": (8, -13, [part(0, WOOD, TOCK, 0.18, 1.35, 1.1, hi=220, lo=5000, drive=1.8, decay=0.24), edge(-5, 1800), thump(-6), part(-12, SPLINTERS, [17.41, 37.26, 0.62, 8.49], 0.18, 1.2, hi=1500, decay=0.25, delay=0.03), part(-11, SWORDS, SWORD, 0.4, 1.25, hi=2500, curve=SHIMMER)]),
    "arms/blade_stone": (8, -13, [part(0, ON_STONE, STONE, 0.22, 1.15, hi=900, lo=9000, drive=1.4, decay=0.22), middle(-3, 1000, decay=0.2), thump(-7), part(-6, SWORDS, SWORD, 0.5, 1.12, hi=1500, curve=SHIMMER), part(-13, CHIPS, [2.76, 5.01, 7.23], 0.35, 1.0, hi=2000, decay=0.5, delay=0.05)]),
    "arms/clash": (8, -13, [part(0, SWORDS, SWORD, 0.55, 1.10, hi=900, decay=0.8), middle(-4, 1000, decay=0.16), edge(-8), part(-7, SWORDS, SWORD, 0.6, notes=CLEAR, width=3.0)]),
    # Wood with iron on it: a firm knock with a short bright rim.
    "arms/shield": (6, -13, [part(0, HOLLOW, [0.53, 3.41, 9.19, 12.10], 0.20, 1.7, 1.3, hi=170, lo=2200, drive=2.0, decay=0.26), part(-2, WOOD, TOCK, 0.14, 1.2, hi=300, lo=4000, decay=0.18), part(-7, SWORDS, SWORD, 0.35, 1.0, hi=1800, decay=0.35), thump(-5)]),
    "arms/clack": (6, -13, [part(0, WOOD, TOCK, 0.16, 1.55, 1.3, hi=300, lo=5500, drive=1.6, decay=0.18), part(-5, CHISEL, [0.37, 14.91, 17.56, 18.59, 22.21], 0.10, 1.0, hi=300, decay=0.12), edge(-10), thump(-9)]),
    # A guard that is only just there: firm and short. At the last moment: a clear ring as a reward.
    "arms/guard": (6, -13, [part(0, SWORDS, SWORD, 0.30, 1.05, hi=900, decay=0.30), middle(-2, 1100, decay=0.18), thump(-8)]),
    "arms/ring": (4, -12, [part(0, SWORDS, [28.04, 19.88, 6.29, 22.49], 0.20, 1.1, hi=1200, decay=0.14), part(1, SWORDS, [3.45, 22.49], 1.3, notes=CLEAR, width=1.1), middle(-5, 900, decay=0.14)]),
    # Bow and crossbow: a soft creak; a snappy string with a rush behind it; a firm tock.
    "arms/bow_draw": (4, -21, [part(0, CREAKS, [2.86, 3.82, 4.50, 0.56], 0.60, 1.15, hi=250, lo=3500, before=0.10, curve=[(0, 0), (0.15, 0.7), (0.40, 1), (0.6, 0)]), part(-6, LEATHER, [12.85, 25.80, 29.36, 15.85], 0.50, lo=4000, before=0.10, curve=[(0, 0), (0.15, 1), (0.5, 0)])]),
    "arms/bow_shot": (6, -14, [part(0, PLUCKED, [9.68, 13.39, 32.09, 38.65, 41.91, 58.29], 0.16, 1.5, 1.2, 0.04, hi=250, lo=6000, drive=1.8, decay=0.16), part(-4, PLUCKED, [38.65, 41.91, 9.68], 0.30, notes=[(233.1, 1.0), (466.2, 0.8), (699.0, 0.4)], width=6.0), edge(-7, 1500), part(-5, ARROWS, [0.53, 1.57, 2.68, 3.77, 5.06], 0.34, 1.1, 0.8, 0.12, hi=700, before=0.06, delay=0.01, curve=[(0, 0), (0.05, 1), (0.14, 0.45), (0.34, 0)])]),
    "arms/arrow_wood": (6, -13, [part(0, WOOD, TOCK, 0.14, 1.7, 1.45, 0.03, hi=280, lo=6000, drive=1.8, decay=0.18), part(-3, HARD_WOOD, [0.25, 2.56, 6.00, 7.99, 10.05, 12.63], 0.35, 1.05, hi=300, decay=0.40), edge(-8), thump(-7, 0.20)]),
    "arms/arrow_body": (6, -14, [middle(0, 1300, 1.35, 0.22), slap(-3), thump(-6, 0.20), part(-7, SOMEBODY_SHOT, [2.50, 3.39, 4.64, 7.66], 0.25, hi=500, decay=0.25)]),
    "arms/arrow_earth": (6, -16, [part(0, DIRT, [1.76, 8.23, 9.05, 10.45], 0.16, 1.6, 1.2, lo=1800, drive=1.6, decay=0.20), slap(-9, 1500), thump(-3, 0.22)]),
    "arms/arrow_stone": (6, -14, [part(0, ON_STONE, STONE, 0.18, 1.35, hi=1500, decay=0.16), part(-6, HARD_WOOD, [2.56, 6.00, 10.05], 0.12, 1.4, hi=500, decay=0.12, delay=0.01), middle(-7, 1000, decay=0.12), part(-6, GALLERY, [3.88, 6.76, 8.45], 0.3, notes=[(2793.8, 1.0), (4186.0, 0.5)], width=5.0)]),
    "arms/crossbow_click": (5, -22, [part(0, CROSSBOW, [0.34, 2.81, 9.67, 11.30, 13.46], 0.10, 1.1, hi=300, decay=0.12)]),
    "arms/crossbow_shot": (5, -13, [part(0, HOLLOW, [0.53, 3.41, 9.19, 12.10, 14.89], 0.18, 1.9, 1.2, 0.03, hi=170, lo=2500, drive=2.2, decay=0.22), part(-2, CROSSBOW, [12.02, 0.72, 5.13, 8.84], 0.20, 1.1, hi=500, decay=0.20), edge(-6, 1500), thump(-3), part(-6, ARROWS, [1.57, 0.53, 2.68, 3.77, 5.06], 0.30, 1.2, 0.8, 0.1, hi=800, before=0.05, delay=0.01, curve=[(0, 0), (0.04, 1), (0.12, 0.4), (0.3, 0)])]),
    # Tools. The pickaxe: a bright tink, a small thump, grit. The boulder: all at once, and then it crumbles.
    "tools/pick_stone": (8, -14, [part(0, ON_STONE, STONE, 0.16, 1.25, hi=1300, drive=1.4, decay=0.16), part(-1, GALLERY, [3.88, 5.90, 6.76, 8.45, 17.05, 19.06], 0.5, notes=[(2093.0, 1.0), (3135.9, 0.7), (4698.6, 0.4)], width=3.0), middle(-4, 900, 1.1, 0.24), thump(-6), part(-11, CHIPS, [2.76, 5.01, 7.23], 0.5, 1.0, hi=1500, decay=0.7, delay=0.05)]),
    "tools/stone_breaks": (5, -14, [part(0, ROCKS, [0.33, 2.65, 4.54, 6.67, 8.64], 0.50, 1.1, 0.8, hi=200, lo=5000, drive=2.4, decay=0.6), thump(0, 0.5, 170, 0.40), edge(-6, 1500), middle(-2, 900, 0.9, 0.35), part(-7, CHIPS, [2.76, 5.01, 7.23], 0.9, 0.85, hi=700, decay=1.6, delay=0.10), part(-9, DEBRIS, [1.37, 6.55, 2.27], 1.1, 1.0, hi=300, before=0.05, delay=0.16, curve=[(0, 0), (0.1, 1), (0.5, 0.6), (1.1, 0)])]),
    "tools/axe_wood": (8, -14.5, [part(0, AXES, [4.34, 6.30, 7.63, 12.88, 13.33, 0.48, 5.60, 9.04], 0.24, 1.15, hi=250, lo=6500, drive=1.7, decay=0.30), part(-2, WOOD, TOCK, 0.18, 1.15, 0.9, hi=180, lo=2500, drive=1.8, decay=0.26), thump(-4), edge(-7, 1800), part(-12, SPLINTERS, [17.41, 37.26, 0.62, 8.49], 0.25, 1.1, hi=1200, decay=0.35, delay=0.04)]),
    "tools/anvil": (8, -15, [part(0, SMITH, [8.77, 9.65, 7.85, 10.49, 13.73, 21.17], 0.30, 1.1, hi=700, decay=0.35), part(-3, SMITH, [8.77, 9.65, 7.85, 10.49], 0.9, notes=[(1174.7, 1.0), (2349.3, 0.7), (3520.0, 0.4)], width=1.6), middle(-4, 900, decay=0.16), thump(-7)]),
    "tools/iron": (6, -15, [part(0, GALLERY, [3.88, 5.90, 6.76, 8.45, 17.05, 19.06], 0.45, 0.95, hi=500, decay=0.55), middle(-4, 1000, decay=0.18), thump(-7)]),
    # The grapnel: its irons jingle in the throw, bite with a bright knock, or only clatter.
    "tools/hook_throw": (5, -17, [part(0, WHIPS, [3.32, 5.53, 7.72, 9.86, 11.85], 0.34, 1.35, 1.0, 0.1, hi=400, before=0.08, curve=[(0, 0), (0.08, 1), (0.16, 0.4), (0.34, 0)]), part(-6, RATTLES, [1.98, 2.28, 6.24, 6.83, 9.20], 0.30, 1.15, hi=1200, decay=0.5)]),
    "tools/hook_bites": (6, -13, [part(0, CLANKS, [4.58, 16.81, 22.25, 25.28], 0.24, 1.3, hi=500, drive=1.4, decay=0.26), part(-2, ON_STONE, STONE, 0.16, 1.1, hi=900, decay=0.16), part(-5, GALLERY, [3.88, 6.76, 8.45], 0.5, notes=[(1568.0, 1.0), (2349.3, 0.6)], width=3.0), middle(-3, 1000), thump(-5)]),
    "tools/hook_misses": (5, -17, [part(0, CLANKS, [4.58, 16.81, 22.25, 25.28], 0.22, 1.4, hi=700, decay=0.22), part(-5, RATTLES, [1.98, 3.44, 6.24, 6.83, 9.20], 0.30, 1.1, hi=1000, decay=0.4, delay=0.06)]),
}
AIR_LOUD = {"swish": -17.5, "swish_strong": -14.5, "swish_light": -18.5, "swish_fist": -20.0, "swish_club": -17.5, "swish_heavy": -17.0, "swish_broad": -16.5}


def save(name, x, db):
    x = loud(x, db - ROOM)
    if max(max(x), -min(x)) > TOP:
        x = array.array("d", [math.tanh(v / TOP) * TOP for v in x])
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(array.array("h", [int(v * 32767) for v in x]).tobytes())


def work(name):
    if name in HITS:
        takes, db, layers = HITS[name]
        for i in range(takes):
            save(f"{name}_{i + 1}", mix(*[made(p, i) for p in layers]), db)
        return f"{name}: {takes}"
    short = name.split("/")[1]
    takes = 6 if short in AIR else 4
    for i in range(takes):
        save(f"{name}_{i + 1}", air(short, i) if short in AIR else gathers(i), AIR_LOUD.get(short, -23.5))
    return f"{name}: {takes}"


if __name__ == "__main__":
    begun = time.time()
    names = [*HITS, *[f"arms/{one}" for one in AIR], "arms/gathers"]
    with Pool(PROCESSES) as pool:
        for line in pool.imap(work, [n for n in names if not ONLY or n.startswith(tuple(ONLY))]):
            print(line, flush=True)
    print(f"{time.time() - begun:.0f} s")
