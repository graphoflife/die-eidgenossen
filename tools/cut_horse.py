"""Cuts the sounds of the horse out of real recordings (docs/ASSETS.md) into
assets/audio/recorded/horse/. Works like tools/cut_moves.py. Run with python3 -I."""
import sys
import time
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_moves import DIRT_FALLS, PROCESSES, ROOT, SEVERAL, SPLASH, at, layer, make, many  # noqa: E402

OUTPUT = ROOT / "assets" / "audio" / "recorded" / "horse"
ONLY = []                # only names beginning with one of these, [] = all
LOUD = -16.0             # loudest tenth of a second, like tools and weapons, dB

HEAVY, DIRT, STONE, ON_STONE, WOOD, GRAVEL, SNOW, TALL_GRASS = "R13-50", "R13-13", "R13-53", "R13-17", "R13-07", "R13-21", "R13-64", "R13-32"
WHINNIES, SNORTS, SNORT, BREATHING, SADDLE = "R12-55", "R12-57", "R13-04", "R13-05", "R12-59"
# Some originals repeat themselves: R12-57 after 8.0 s, R13-04 after 4.7 s, R13-05 after 3.5 s.
# Only the first round is used. Neigh and breath have too few takes, so some come back lower.

GROUND = [1.75, 3.81, 5.80, 6.74, 7.14, 7.96, 8.90, 10.04, 12.14, 12.97]



def voice(file, start, seconds, pitch=1.0):
    """A whole call from its first moment on; at() would only begin where it is loud."""
    return dict(file=file, start=start, end=start + 0.02, seconds=seconds / pitch, pitch=pitch, rise=0.05)


# name: layers, see cut_moves.py
SOUNDS = {
    # One hoof each time. Grass: a dull, deep beat and a little rustling.
    "hoof_grass": [layer(at(HEAVY, GROUND, 0.24), 0, 2600), layer(at(TALL_GRASS, [4.47, 6.63, 7.54, 8.04, 5.81], 0.22), -13, 6000, 0.01)],
    "hoof_dirt": [layer(at(DIRT, [0.29, 1.84, 4.70, 5.97, 7.06, 8.15, 9.22, 10.81, 11.35, 13.14], 0.24), 0, 5500), layer(at(HEAVY, GROUND, 0.22), -3, 900)],
    "hoof_gravel": [layer(at(GRAVEL, [4.24, 6.31, 8.97, 13.00, 22.60, 23.15, 25.33, 27.35], 0.26), 0, 6500), layer(at(HEAVY, GROUND, 0.22), -3, 900)],
    "hoof_stone": [layer(at(STONE, [0.34, 1.40, 1.87, 2.38, 2.67, 3.16, 3.50], 0.24) + at(ON_STONE, [4.06, 6.49, 9.25], 0.24), 0, 7000), layer(at(HEAVY, GROUND, 0.20), -9, 700)],
    "hoof_wood": [layer(at(WOOD, [6.95, 8.17, 9.40, 12.83, 17.27, 19.39, 20.69, 25.23, 26.94], 0.28), 0, 5500), layer(at(HEAVY, GROUND, 0.22), -6, 700)],
    "hoof_snow": [layer(at(SNOW, [4.17, 10.04, 11.75, 18.75, 22.12, 25.37, 27.06], 0.30), 0, 6000), layer(at(HEAVY, GROUND, 0.24), 0, 800)],
    "hoof_water": [layer(many(SEVERAL, [(0.52, 0.93), (0.95, 1.25), (3.65, 4.2), (4.9, 5.3), (7.2, 8.5)], 0.42, 0.9) + many(SPLASH, [(1.4, 2.5), (3.0, 4.0)], 0.42, 0.9), 0, 6500), layer(at(HEAVY, GROUND, 0.22), -7, 600)],
    # Four hooves come down after a leap.
    "lands": [layer(at(HEAVY, [3.81, 6.74, 8.90, 12.14, 10.04], 0.42, 0.72), 0, 2200), layer(at(DIRT_FALLS, [1.76, 8.23, 9.05, 10.45], 0.45, 0.75), -2, 800), layer(at(HEAVY, [7.14, 12.97, 5.80, 1.75], 0.30, 0.8), -3, 2600, 0.09)],
    # Voices: air through the nostrils, a frightened whinny, panting after a gallop.
    "snort": [layer([voice(SNORTS, 0.62, 0.62), voice(SNORTS, 4.66, 0.66), voice(SNORTS, 13.60, 1.10), voice(SNORT, 0.92, 0.95)], 0, 7000)],
    "neigh": [layer([voice(WHINNIES, 1.55, 1.15, 0.84), voice(WHINNIES, 0.55, 0.85, 0.80), voice(WHINNIES, 1.55, 1.15, 0.92), voice(WHINNIES, 3.60, 0.62, 0.80)], 0, 8000)],
    "breath": [layer([voice(BREATHING, 1.22, 1.15), voice(BREATHING, 0.35, 0.95), voice(BREATHING, 1.22, 1.15, 0.92), voice(BREATHING, 0.35, 0.95, 0.92)], 0, 5000)],
    # The rider gets on: leather takes the weight.
    "saddle": [layer(at(SADDLE, [19.42, 20.69, 31.70, 39.81, 40.67], 0.60, 1.0, 0.10, 0.2), 0, 4500)],
}


def work(name):
    return make(name, SOUNDS[name], LOUD, OUTPUT)


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    begun = time.time()
    with Pool(PROCESSES) as pool:
        for line in pool.imap(work, [n for n in SOUNDS if not ONLY or n.startswith(tuple(ONLY))]):
            print(line, flush=True)
    print(f"{time.time() - begun:.0f} s")
