"""Makes the thinned heights of the game out of the originals: one file per block of 8 x 8 km
with tiles every 2, 4, 8 and 16 m, and far_4.land, far_5.land with tiles every 32 and 64 m.
The far tiles go on abroad, over the whole Alps, out of what tools/cover/make_alps.py left.
Goes on where it was; a block is made again when more of its originals have arrived.

    nice -n 19 ionice -c 3 python3 tools/alti/thin_blocks.py

Layout of a file, little endian: "ALT1", number of tiles, metres per step (float), then per tile
level, column, row (whole country), offset, bytes packed (zstd), bytes unpacked. See scripts/land/true_heights.gd."""
from compression import zstd
import fcntl
import json
import os
import struct
from concurrent.futures import ThreadPoolExecutor
from queue import Queue

import land_files as lf

TOLERANCE = 0.75         # metres on flat land: no left out point is further off
STEEPEST = 6.0           # the tolerance grows with the steepness: twice at 45 degrees, four times at 60, at most this
STEP = 0.5 * TOLERANCE   # of the stored corrections. Coarser saves a sixth, but leaves pimples on flat land
FAR_TOLERANCE = {4: 3.0, 5: 6.0}   # about one pixel where they are seen
SQUEEZE = 19
WEST, TOP = 2474, 1306   # km: north-west corner of the grid of blocks; the same in true_heights.gd
ALPS = (330, 1338, -238, 434)   # km LV03: west, east, south, north; as in tools/cover/alps_heights.c
WORKERS = 4
OUT = "data/land/alti"
TILES = os.path.expanduser("~/Documents/CodingProjects/swisstopo_data/swissalti3d_2m/tiles")
ONLY = []                # blocks (km east, km north) to make; empty = all with originals
STATE = lf.GEO + "/blocks.json"


def pack(path, tiles, step):
    """tiles: [(level, column, row, bytes)]"""
    at = 12 + 24 * len(tiles)
    head, body = [struct.pack("<4sIf", b"ALT1", len(tiles), step)], []
    for level, c, r, data in tiles:
        packed = zstd.compress(data, SQUEEZE)
        head.append(struct.pack("<3i3I", level, c, r, at, len(packed), len(data)))
        body.append(packed)
        at += len(packed)
    with open(path + ".part", "wb") as file:
        file.write(b"".join(head + body))
    os.replace(path + ".part", path)
    return at


def tiles_of(path, root, column, row):
    """The records of thin.c with places in the whole country; the coarse steps of the root go into one."""
    found, coarse = [], b""
    for level, c, r, _, _, _, data in lf.records(path):
        if level >= root:
            coarse += data
            if level == root:
                found.append((root, column, row, coarse))
        else:
            times = 1 << (root - level)
            found.append((level, column * times + c, row * times + r, data))
    return found


def main():
    lf.build()
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(lf.GEO + "/l3", exist_ok=True)
    open(OUT + "/.gdignore", "w").close()    # the editor has nothing to import here
    # Two runs at once would write into each other's working files.
    alone = open(lf.GEO + "/thin_blocks.lock", "w")
    fcntl.flock(alone, fcntl.LOCK_EX | fcntl.LOCK_NB)
    there = {}
    for folder in os.listdir(TILES):
        for name in os.listdir(os.path.join(TILES, folder)):
            if name.endswith(".tif"):
                e, n = map(int, name[:-4].split("_"))
                key = (e - WEST) // 8, (TOP - 1 - n) // 8
                there[key] = there.get(key, 0) + 1
    try:
        done = json.load(open(STATE))
    except FileNotFoundError:
        done = {}
    recipe = [TOLERANCE, STEP, STEEPEST]
    workers = Queue()
    for i in range(WORKERS):
        workers.put((lf.start(), "%s/block_%d.rec" % (lf.GEO, i)))

    def made(east, north, tolerance, step, steepest, method, root, c, r):
        worker, out = workers.get()
        try:
            found = lf.thin(worker, east, north, tolerance, step, steepest, method, out)
            return tiles_of(out, root, c, r) if found >= 0 else []
        finally:
            workers.put((worker, out))

    def block(place):
        c, r = place
        name = "%d_%d" % (c, r)
        return name, pack("%s/%s.land" % (OUT, name), made(WEST + 8 * c, TOP - 8 * (r + 1), TOLERANCE, STEP, STEEPEST, 0, 3, c, r), STEP)

    wanted = [(c, r) for c, r in sorted(there) if not (ONLY and (WEST + 8 * c, TOP - 8 * (r + 1)) not in ONLY)
              and done.get("%d_%d" % (c, r)) != [there[c, r]] + recipe]
    total = 0
    with ThreadPoolExecutor(WORKERS) as pool:
        for name, size in pool.map(block, wanted):
            total += size
            done[name] = [there[tuple(map(int, name.split("_")))]] + recipe
            json.dump(done, open(STATE, "w"))
        if wanted:
            done.pop("far", None)
        for level, tolerance in FAR_TOLERANCE.items() if done.get("far") != list(FAR_TOLERANCE.values()) else ():
            side = 1 << level
            west, top = WEST - 2000, TOP - 1000
            places = [(c, r) for r in range((top - ALPS[3]) // side, -((ALPS[2] - top) // side)) for c in range((ALPS[0] - west) // side, -((west - ALPS[1]) // side))]
            tiles = pool.map(lambda at: made(WEST + side * at[0], TOP - side * (at[1] + 1), tolerance, 2 * tolerance, level, 2, level, *at), places)
            size = pack("%s/far_%d.land" % (OUT, level), sum(tiles, []), 2 * tolerance)
            print("every %d m: %d places, %.1f MB" % (2 << level, len(places), size / 1e6), flush=True)
            total += size
    done["far"] = list(FAR_TOLERANCE.values())
    json.dump(done, open(STATE, "w"))
    print("%d blocks, %.1f MB" % (len(wanted), total / 1e6))


if __name__ == "__main__":
    main()
