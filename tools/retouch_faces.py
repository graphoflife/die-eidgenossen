"""Second step after make_faces.py: small changes to finished faces, and hair
styles put together from others. Needs no files of MakeHuman, only
.godot/faces/faces.*; writes .godot/faces/people.* for make_people.gd.
Start: python3 tools/retouch_faces.py"""
import json
import math
import random
from pathlib import Path

from people.cast import RETOUCH
from people.numbers import Store, normals_of

FOLDER = Path(__file__).resolve().parent.parent / ".godot" / "faces"
EYE = (0.0315, 1.682, -0.071)
# The player's hair: parted, with this share of the front locks of the curls
# over forehead and temples.
WAVY_SHARE = 0.55
WAVY_FROM_BACK = -0.030
WAVY_FROM_SIDE = 0.016


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def warp(p, how, mouth):
    """Moves one point of a head: larger eyes, wider mouth, slimmer jaw and neck."""
    x, y, z = p
    up = y - EYE[1]
    side = math.copysign(1.0, x)
    near = smooth(0.034, 0.016, math.dist((abs(x), y, z), EYE)) * how.get("eyes", 0.0)
    x += (abs(x) - EYE[0]) * side * near
    y += up * near
    z += (z - EYE[2]) * near
    far = math.hypot(x, y - mouth[1])
    x *= 1.0 + how.get("mouth", 0.0) * smooth(0.050, 0.018, far) * smooth(0.0, -0.04, z)
    below = smooth(-0.015, -0.085, up)
    x *= 1.0 + how.get("jaw", 0.0) * below * smooth(-0.150, -0.110, up) * smooth(0.045, 0.0, z)
    x *= 1.0 + how.get("neck", 0.0) * smooth(-0.095, -0.135, up) * smooth(-0.235, -0.185, up)
    return x, y, z


def retouch(name, one, table, store):
    how = RETOUCH.get(name) or RETOUCH["woman" if "woman" in name or name == "girl" else "man"]
    colors = store.rows(one["colors"], 4)
    base = store.rows(one["points"])
    lips = [p for p, c in zip(base, colors) if c[2] > 0.4]
    mouth = tuple(sum(p[k] for p in lips) / len(lips) for k in range(3))
    order = store.rows(table["skin"]["order"])
    number = {}
    keys = [number.setdefault(tuple(round(c, 5) for c in p), i) for i, p in enumerate(base)]
    # Part of an expression stays in the resting face.
    stays = {shape: how[shape] for shape in ("smile", "raise", "frown") if shape in how}
    parts = ("points", "teeth", "lashes", "arch")
    offset = {}
    for part in parts:
        still = store.rows(one[part])
        offset[part] = [(0.0, 0.0, 0.0)] * len(still)
        for shape, share in stays.items():
            there = store.rows(one["shapes"][shape][part])
            offset[part] = [tuple(o[k] + (q[k] - p[k]) * share for k in range(3)) for o, p, q in zip(offset[part], still, there)]
    for where in [one] + list(one["shapes"].values()):
        for part in parts:
            points = [warp(tuple(p[k] + o[k] for k in range(3)), how, mouth) for p, o in zip(store.rows(where[part]), offset[part])]
            where[part] = store.add(points)
            if part == "points":
                where["normals"] = store.add(normals_of(points, order, keys))
    one["eyes"]["points"] = store.add([warp(p, how, mouth) for p in store.rows(one["eyes"]["points"])])
    one["skull"] = store.add([warp(p, how, mouth) for p in store.rows(one["skull"])])


def wavy(table, store, skull):
    """Parted hair with loose locks of the curls in front."""
    rng = random.Random(4)
    long, short = table["hair"]["parted"], table["hair"]["curls"]
    where, shares, off = (store.rows(short[k]) for k in ("where", "shares", "off"))
    points = [tuple(sum(skull[i][k] * s for i, s in zip(ids, share)) + o[k] for k in range(3)) for ids, share, o in zip(where, shares, off)]
    order = store.rows(short["order"])
    # A lock is a chain of triangles that share points.
    lock = list(range(len(points)))
    for a, b, c in order:
        first = min(lock[a], lock[b], lock[c])
        lock[a] = lock[b] = lock[c] = first
    root = {}
    for i, first in enumerate(lock):
        root.setdefault(first, i)
    taken = {first for first, i in root.items() if points[i][2] < WAVY_FROM_BACK and abs(points[i][0]) > WAVY_FROM_SIDE and rng.random() < WAVY_SHARE}
    used = [i for i, first in enumerate(lock) if first in taken]
    number = {i: k + long["off"][1] // 3 for k, i in enumerate(used)}
    result = {}
    for key, wide in (("uvs", 2), ("normals", 3), ("tones", 3), ("where", 3), ("shares", 3), ("off", 3)):
        rows = store.rows(short[key], wide)
        result[key] = store.add(store.rows(long[key], wide) + [rows[i] for i in used], long[key][2])
    result["order"] = store.add(store.rows(long["order"]) + [tuple(number[i] for i in t) for t in order if t[0] in number], "i")
    print(f"wavy: {len(taken)} loose locks, {result['order'][1] // 3} triangles")
    return result


def main():
    table = json.loads((FOLDER / "faces.json").read_text())
    store = Store()
    store.data = bytearray((FOLDER / "faces.bin").read_bytes())
    table["hair"]["wavy"] = wavy(table, store, store.rows(table["faces"]["player"]["skull"]))
    for name, one in table["faces"].items():
        retouch(name, one, table, store)
    (FOLDER / "people.json").write_text(json.dumps(table))
    (FOLDER / "people.bin").write_bytes(store.data)


main()
