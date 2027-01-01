"""Cuts the sounds of tools, wood, stone and iron out of real recordings (docs/ASSETS.md) into
assets/audio/recorded/tools/. Works like tools/cut_moves.py. Run with python3 -I."""
import sys
import time
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_moves import DIRT_FALLS, LEATHER, PROCESSES, ROOT, SEVERAL, SLAPS, SPLASH, STROKES, THREE, at, layer, make, many  # noqa: E402

OUTPUT = ROOT / "assets" / "audio" / "recorded" / "tools"
ONLY = []                # only names beginning with one of these, [] = all
LOUD = -16.0             # loudest tenth of a second, like the weapons, dB

AXES, AXE, AXE_THUDS, SNAPS = "chopping_a_tree", "R15-09", "R15-11", "R27-08"
SPLINTERS, CREAKS, LEAVES = "R27-16", "R04-51", "R22-38"
ON_STONE, TUNNEL, ROCKS = "R26-21", "R28-57", "Heavy_stone"
SMITH, GALLERY, CLANK, CLANKS, RATTLES = "Blacksmith", "Shooting_gallery", "R16-31", "R27-37", "R27-41"
THUMPS, LARGE_WHOOSHES, SCRAPE = "R24-08", "R26-31", "R30-08"
# Not used: places where voices or tones of the tape were found, R27-16 at 10.8-11.4, 15.3-20.9
# and 24.4-25.8 s, R22-38 at 2.1-3.4 s, R27-37 at 9.9-10.6, 13.7-14.3, 16-18.4 and 21.6-25.1 s.

CUTS = [0.48, 1.76, 3.05, 5.60, 6.91, 9.04, 10.48, 11.91, 13.95, 15.47]
LOW = [4.65, 9.98, 12.97, 16.00, 17.17, 21.60]

# name: layers, see cut_moves.py
SOUNDS = {
    # Pulled free: the wood lets go with a short creak.
    "axe_out": [layer(at(CREAKS, [2.86, 3.82, 4.50, 0.56], 0.24, 1.5, 0.06) + at(SPLINTERS, [21.25, 22.50], 0.24, 1.3, 0.06), 0, 4500), layer(at(LEATHER, [10.70, 12.29, 24.68, 7.90], 0.20), -6, 4000)],
    # Thin wood: a branch goes through at once.
    "branch": [layer(at(SNAPS, [0.35, 3.27, 5.34, 6.58, 9.81, 13.16], 0.35), 0, 7500), layer(at(AXES, [4.34, 6.30, 7.63, 12.88, 13.33], 0.22, 1.2), -4, 5000)],
    # The trunk gives way: slow creaking before, then the crack.
    "tree_creak": [layer(at(CREAKS, [2.86, 3.82, 4.50, 0.56], 1.10, 0.62, 0.35, 0.4) + at(SPLINTERS, [21.25, 22.50], 1.00, 0.60, 0.30, 0.4), 0, 3500)],
    "tree_crack": [layer(at(SNAPS, [3.27, 6.58, 9.81, 13.16, 0.35], 0.90, 0.60), 0, 6500), layer(at(AXE, [16.31, 24.62, 26.20, 22.90], 0.60, 0.70), -2, 1200), layer(at(SPLINTERS, [8.40, 30.44, 33.76, 0.60], 0.80, 0.80), -8, 6000, 0.05)],
    "leaves": [layer(at(LEAVES, [6.50, 9.68, 12.88, 14.81, 15.34], 0.90, 0.85), 0, 6000)],
    # Several hundredweight of wood come down on earth, and a single log.
    "tree_lands": [layer(at(DIRT_FALLS, [1.76, 8.23, 9.05, 10.45, 3.25], 1.10, 0.55), 0, 1400), layer(at(AXE, [27.15, 16.31, 26.20, 22.90], 0.80, 0.55), 0, 1500, 0.02), layer(at(LEAVES, [6.50, 9.68, 15.34, 12.88], 1.10, 0.65), -9, 4500, 0.03), layer(at(SNAPS, [6.58, 13.16, 9.81], 0.50, 0.7), -10, 5000, 0.12)],
    "log_lands": [layer(at(AXE, [16.31, 24.62, 26.20, 22.90, 27.15], 0.55, 0.80), 0, 2600), layer(at(DIRT_FALLS, [8.23, 9.05, 10.45, 1.76], 0.45, 0.8), -3, 900), layer(at(AXES, [0.48, 5.60, 9.04], 0.25, 0.7), -9, 3500)],
    "stone_lands": [layer(at(ROCKS, [2.65, 0.33, 8.64, 4.54, 6.67], 0.45, 1.15), 0, 4500), layer(at(THUMPS, LOW, 0.25), -5, 500)],
    "bellows": [layer(at(LARGE_WHOOSHES, [5.97, 7.90, 10.00, 11.94, 13.87], 0.95, 0.45, 0.35, 0.4), 0, 1800), layer(at(LEATHER, [12.85, 25.80, 29.36, 15.85], 0.60, 0.8), -9, 3500)],
    # Fishing: the float or a lure drops in, a fish turns at the surface, the rod bends.
    "plop": [layer(many(SPLASH, [(4.44, 4.7), (4.74, 5.1), (8.42, 8.64), (8.7, 9.1)], 0.30) + many(STROKES, [(10.55, 10.9), (28.25, 28.55), (35.9, 36.15)], 0.30), 0, 4500)],
    "fish": [layer(many(SEVERAL, [(0.52, 0.93), (0.95, 1.25), (4.9, 5.3), (3.65, 4.2)], 0.70) + many(THREE, [(0.45, 1.2)], 0.70), 0, 7000)],
    "rod_bends": [layer(at(CREAKS, [2.86, 3.82, 4.50, 0.56], 0.40, 1.6, 0.10, 0.15), 0, 5000), layer(at(LEATHER, [12.85, 25.80, 29.36], 0.35, 1.3), -8, 5000)],
    # Something heavy is dragged over wood or ground; things of iron and leather are taken up.
    "scrape": [layer(at(SCRAPE, [1.41, 2.84, 4.38, 12.11, 13.27, 15.69], 0.70, 0.85, 0.12, 0.2), 0, 3500)],
    "gear": [layer(at(LEATHER, [10.70, 12.29, 24.68, 7.90, 8.38], 0.35), 0, 5000), layer(at(RATTLES, [1.98, 3.44, 6.24, 6.83, 9.20], 0.30), -7, 6000), layer(at(SLAPS, [0.27, 2.62, 3.72, 7.08], 0.20), -2, 3000)],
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
