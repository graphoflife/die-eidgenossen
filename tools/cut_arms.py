"""Cuts the sounds of bow, crossbow and weapons out of real recordings (docs/ASSETS.md) into
assets/audio/recorded/arms/. Works like tools/cut_moves.py. Run with python3 -I."""
import sys
import time
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_moves import CLOTHES, DIRT_FALLS, LEATHER, ON_DIRT, PROCESSES, ROOT, SLAPS, at, layer, make  # noqa: E402

OUTPUT = ROOT / "assets" / "audio" / "recorded" / "arms"
ONLY = []                # only names beginning with one of these, [] = all
LOUD = -16.0             # loudest tenth of a second: as loud as the older sounds of tools, dB

SHOTS, PLUCKED, CREAKS, BY, HARD_WOOD, POST = "Shooting_arrows", "R25-12", "R04-51", "Five_arrows", "shot_into_hard_wood", "thud_into_wooden_po"
SOMEBODY_SHOT, CROSSBOW, ON_STONE = "Shooting_person", "Cross_bow", "R26-21"
SHEATHS, SHEATH, WHOOSHES, LARGE_WHOOSHES = "R26-25", "R27-06", "R26-27", "R26-31"
SWORDS, LARGE_SWORDS, SWORD_ON_WOOD, ARMOUR = "R26-32", "R26-33", "R19-45", "WEAPArmr"
THUMPS, PADDED = "R24-08", "R15-20"
# Voices call out the takes: nothing from R26-32 at 7.8-11.8 and 31.4-34 s, R26-33 at 7.6-11.6, 30.4-31.5 and 33.7-40.4 s.

# name: layers, see cut_moves.py
SOUNDS = {
    # Out of the sheath and back, the guard knocks on its mouth. Poles and tools: leather and cloth.
    "blade_draw": [layer(at(SHEATHS, [4.32, 16.36, 20.63, 28.65], 0.70, 1.0, 0.05, 0.25) + at(SHEATH, [1.14, 4.47, 9.09, 20.43], 0.70, 1.0, 0.05, 0.25), 0, 7500), layer(at(LEATHER, [2.42, 3.16, 23.99], 0.30), -9, 4000)],
    "blade_away": [layer(at(SHEATH, [12.94, 17.08, 20.43, 4.47], 0.50, 0.88, 0.08, 0.2), 0, 5000), layer(at(LEATHER, [14.48, 27.41, 17.54, 31.26], 0.22), -1, 3000, 0.36)],
    "grab": [layer(at(LEATHER, [10.70, 12.29, 24.68, 7.90, 8.38], 0.38), 0, 5000), layer(at(SLAPS, [0.27, 2.62, 3.72, 7.08, 9.35], 0.22), 2, 3500), layer(at(CLOTHES, [23.14, 19.58, 30.45], 0.35), -6, 4500)],
    # The whole body comes down.
    "falls": [layer(at(DIRT_FALLS, [1.76, 3.25, 6.44, 8.23, 9.05, 10.45], 0.60), 0, 2600), layer(at(CLOTHES, [7.78, 19.58, 28.28, 35.23], 0.50), -7, 4500, 0.02)],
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
