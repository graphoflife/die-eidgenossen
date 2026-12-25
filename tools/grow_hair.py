"""Second step of making people: grows hair and beards on the average head of
all men, so that every other head can wear them, and paints the locks into
assets/people/hair.webp. Needs no files of MakeHuman, only .godot/faces/faces.*;
writes .godot/faces/grown.*. Start: python3 tools/grow_hair.py"""
import json
import math
import random
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

from people.locks import BEARDS, LOWER, PARTED, PICTURE, STYLES, Scalp, density, grow, grow_beard, grow_parted, picture, shaved
from people.numbers import Store, normals_of

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / ".godot" / "faces"
HAIR = ROOT / "assets" / "people" / "hair.webp"
EYE = 1.682
# The player's hair: parted, with this share of the front locks of the curls over forehead and temples.
WAVY_SHARE = 0.55
WAVY_FROM_BACK = -0.030
WAVY_FROM_SIDE = 0.012


def average(table, store):
    men = [one for name, one in table["faces"].items() if name.startswith("man") or name == "player"]
    rows = [store.rows(one["points"]) for one in men]
    return [tuple(sum(p[k] for p in same) / len(same) for k in range(3)) for same in zip(*rows)]


def measure(points):
    """Width, height and depth of a head where the hair is."""
    ring = [p for p in points if 0.02 < p[1] - EYE < 0.08]
    return max(abs(p[0]) for p in ring), max(p[1] for p in points) - EYE, max(p[2] for p in ring) - min(p[2] for p in ring)


def with_loose_front(long, short):
    """Parted hair with loose locks of the curls in front."""
    rng = random.Random(4)
    out = {k: list(long[k]) for k in ("points", "normals", "uvs", "tones", "order")}
    moved = {}
    for base, count, root in short["locks"]:
        if root[2] < WAVY_FROM_BACK and abs(root[0]) > WAVY_FROM_SIDE and rng.random() < WAVY_SHARE:
            for i in range(base, base + count):
                moved[i] = len(out["points"])
                for key in ("points", "normals", "uvs", "tones"):
                    out[key].append(short[key][i])
    out["order"] += [tuple(moved[i] for i in t) for t in short["order"] if t[0] in moved]
    return out


def make(job):
    kind, name, scalp, thick_at = job
    if kind == "beard":
        one = grow_beard(scalp, name, 3, thick_at)
    else:
        one = grow_parted(scalp, name, 7) if name in PARTED else grow(scalp, name, 7)
    return kind, name, one, [scalp.surface(p)[:2] for p in one["points"]]


def save(store, scalp, one, spots):
    under = [tuple(sum(scalp.points[i][k] * s for i, s in zip(ids, shares)) for k in range(3)) for ids, shares in spots]
    return {"uvs": store.add(one["uvs"]), "order": store.add(one["order"], "i"), "normals": store.add(one["normals"]), "tones": store.add(one["tones"]),
        "where": store.add([ids for ids, _ in spots], "i"), "shares": store.add([shares for _, shares in spots]),
        "off": store.add([tuple(p[k] - q[k] for k in range(3)) for p, q in zip(one["points"], under)])}


def paint():
    """New locks in the first layer; lashes and brows below stay as they are."""
    kept = FOLDER / "lashes_and_brows.png"
    if not kept.exists():
        old = Image.open(HAIR).convert("RGBA")
        old.crop((0, old.width, old.width, old.width * 3)).save(kept)
    rest = Image.open(kept)
    whole = Image.new("RGBA", (PICTURE, PICTURE * 3))
    whole.paste(picture().convert("RGBA"), (0, 0))
    whole.paste(rest.resize((PICTURE, PICTURE * 2), Image.Resampling.BICUBIC), (0, PICTURE))
    whole.save(HAIR, quality=90, method=4, exact=True)


def main():
    table = json.loads((FOLDER / "faces.json").read_text())
    store = Store()
    store.data = bytearray((FOLDER / "faces.bin").read_bytes())
    corners = average(table, store)
    order = store.rows(table["skin"]["order"])
    number, first = {}, []
    same = []
    for i, p in enumerate(corners):
        key = tuple(round(c, 5) for c in p)
        if key not in number:
            number[key] = len(first)
            first.append(i)
        same.append(number[key])
    points = [corners[i] for i in first]
    ears = store.read(table["skin"]["ears"])
    ear = {same[i] for i, e in enumerate(ears) if e > 0.0}
    mouth = {same[i] for i, m in enumerate(store.read(table["skin"]["mouth"])) if m}
    bare = [tuple(same[i] for i in t) for t in order]
    bare = [t for t in bare if len(set(t)) == 3 and not ear.intersection(t) and not mouth.intersection(t)]
    scalp = Scalp(points, normals_of(points, bare), bare, EYE)
    colors = store.rows(table["faces"]["player"]["colors"], 4)
    thick_at = [0.0] * len(points)
    for i, c in zip(same, colors):
        thick_at[i] = c[1]

    jobs = [("hair", name, scalp, None) for name in (*STYLES, *PARTED)] + [("beard", name, scalp, thick_at) for name in BEARDS]
    table["hair"], table["beards"] = {}, {}
    grown = {}
    with ProcessPoolExecutor(4) as pool:
        for kind, name, one, spots in pool.map(make, jobs):
            grown[name if kind == "hair" else ""] = one
            table["hair" if kind == "hair" else "beards"][name] = save(store, scalp, one, spots)
            print(f"{kind} {name}: {len(one['points'])} points, {len(one['order'])} triangles")
    both = with_loose_front(grown["parted"], grown["curls"])
    table["hair"]["wavy"] = save(store, scalp, both, [scalp.surface(p)[:2] for p in both["points"]])
    for name in BEARDS:  # a beard hangs on the corners of the face, to move with the mouth
        entry = table["beards"][name]
        entry["where"] = store.add([[first[i] for i in ids] for ids in store.rows(entry["where"])], "i")

    usual = measure(points)
    for name, one in table["faces"].items():
        low = LOWER if "woman" in name or name == "girl" else 0.0
        own = store.rows(one["points"])
        one["skull"] = store.add([own[i] for i in first])
        one["hair_scale"] = [a / b for a, b in zip(measure(own), usual)]
        # The skin below the hair gets its colour along the same uneven line.
        one["colors"] = store.add([(density(p, EYE, low) * (0.7 + 0.3 * shaved(p)), *c[1:]) for p, c in zip(corners, store.rows(one["colors"], 4))])
    (FOLDER / "grown.json").write_text(json.dumps(table))
    (FOLDER / "grown.bin").write_bytes(store.data)
    paint()


if __name__ == "__main__":
    main()
