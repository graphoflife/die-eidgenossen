"""Measures all finished faces and compares them with real proportions.
Run in the project folder after tools/retouch_faces.py:  python3 tools/people/measure.py
Also draws the landmarks of some faces, front and side, to .godot/faces/measured.png."""

import sys

sys.path[0] = "tools"  # this folder has its own numbers.py

import collections
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

from people.numbers import Store

FOLDER = Path(".godot/faces")
STEP = 0.00025
JOINT = (0.0315, 1.682, -0.071)
LOOKS = [(0.0, 0.0), (0.45, 0.0), (-0.45, 0.0), (0.0, 0.28), (0.0, -0.33), (0.4, -0.3), (-0.4, 0.25)]
DRAWN = ["woman_1", "player"]
# Lowest and highest good value. Shares in percent, lengths in millimetres.
# open = height of the open eye, out = how far the nose stands out, base = its lower end between eyes and mouth.
# Pallett 2010: women 46 (SD 2.2) and 36 (SD 1.7); men were not tested there.
WOMEN = {"apart": (43.5, 48), "mouth": (35, 38.5), "iris": (11.3, 12.2), "open": (8.5, 11), "nose": (30, 37), "out": (14, 18), "neck": (62, 80), "base": (62, 72)}
MEN = {"apart": (42.5, 46), "mouth": (35, 38.5), "iris": (11.3, 12.2), "open": (8.5, 11), "nose": (33, 40), "out": (15, 20), "neck": (75, 98), "base": (62, 72)}
# Painted heads: the eye lies in a hollow and never stands out like that of a frog.
TURNS = (30, 45, 60, 90)
SOFT = {"aside": (0.75, 1.10), "out": (-20.0, 0.0), "gap": (3.0, 12.0), "root": (9.0, 30.0), "corner": (3.0, 25.0), "shut": (0.0, 0.3), "least": (2.0, 12.0)}
CHILDREN = {"iris": (11, 12.2), "open": (9, 12)}


def landmarks(one, table, store):
    """Points in metres: x to the right, y up, -z ahead."""
    points, colors = store.rows(one["points"]), store.rows(one["colors"], 4)
    inside = store.read(table["skin"]["mouth"])
    skin = [i for i in range(len(points)) if inside[i] == 0]
    order = store.read(table["skin"]["order"])
    key = [tuple(round(c * 20000) for c in p) for p in points]
    edges = collections.Counter()
    for i in range(0, len(order), 3):
        t = [key[order[i + k]] for k in range(3)]
        for a, b in ((0, 1), (1, 2), (2, 0)):
            if t[a] != t[b]:
                edges[tuple(sorted((t[a], t[b])))] += 1
    rim = {k for e, c in edges.items() if c == 1 for k in e}
    uvs = store.rows(table["eyes"]["uvs"], 2)
    size = one.get("iris", 1.0)
    ball = store.rows(one["eyes"]["points"])
    right = [i for i in range(len(ball)) if ball[i][0] > 0]
    pupil = ball[min(right, key=lambda i: math.hypot(*uvs[i]))]
    around = [math.dist(ball[i][:2], pupil[:2]) / math.hypot(*uvs[i]) for i in right if 0.3 < math.hypot(*uvs[i]) < 1.0]
    lid = [tuple(c / 20000 for c in k) for k in rim]
    lid = [p for p in lid if p[0] > 0 and math.dist(p[:2], pupil[:2]) < 0.026 and p[2] < -0.04]
    lips = [points[i] for i in skin if colors[i][2] > 0.45 and points[i][2] < -0.04]
    mouth = (max(p[1] for p in lips) + min(p[1] for p in lips)) / 2
    middle = [points[i] for i in skin if abs(points[i][0]) < 0.004 and points[i][2] < -0.03]
    front = [p for p in middle if mouth - 0.055 < p[1] < mouth - 0.02]
    ahead = min(p[2] for p in front)
    chin = min(p[1] for p in front if p[2] < ahead + 0.013)
    hair = [points[i][1] for i in skin if abs(points[i][0]) < 0.012 and points[i][2] < -0.02 and colors[i][0] > 0.35 and points[i][1] > pupil[1] + 0.03]
    tip = min((p for p in middle if mouth + 0.012 < p[1] < pupil[1] - 0.015), key=lambda p: p[2])
    # Where the upper lip meets the nose: the deepest place of the outline between tip and lips.
    outline = []
    for i in range(3, int((tip[1] - mouth) * 1000) - 6):
        here = [p for p in middle if abs(p[1] - (tip[1] - i * 0.001)) < 0.0016]
        if here:
            outline.append(min(here, key=lambda p: p[2]))
    under = max(outline, key=lambda p: p[2])
    # The wings end where the surface runs into the cheek, little ahead of the lip.
    wings = wing_edge([points[i] for i in skin if under[1] + 0.001 < points[i][1] < tip[1] + 0.004 and 0.0 < points[i][0] < 0.030 and points[i][2] < -0.05])
    root = min((p for p in middle if abs(p[1] - pupil[1]) < 0.004), key=lambda p: p[2])[2]
    neck = [points[i] for i in skin if abs(points[i][1] - (chin - 0.030)) < 0.008 and points[i][2] < 0.03]
    return dict(pupil=pupil, iris=2 * 0.87 * size * sum(around) / len(around), lid=lid, lips=lips, mouth=mouth, chin=chin,
                hair=min(hair) if hair else pupil[1] + 0.07, tip=tip, under=under, root=root,
                lipwide=max(p[0] for p, c in zip(points, colors) if c[2] > 0.45 and p[2] < -0.04) - min(p[0] for p, c in zip(points, colors) if c[2] > 0.45 and p[2] < -0.04),
                wide=2 * max(abs(points[i][0]) for i in skin if -0.035 < points[i][1] - pupil[1] < 0.0 and points[i][2] < 0.0),
                jaw=2 * max(abs(points[i][0]) for i in skin if abs(points[i][1] - mouth) < 0.006 and points[i][2] < 0.0),
                wings=2 * wings, neck=2 * max(abs(p[0]) for p in neck))


def deepest(points, order, near, step, size):
    """Picture of the depth seen from the front: what is nearest at every place round `near`, or None."""
    seen = [[None] * size for _ in range(size)]
    left, low = near[0] - size * step / 2, near[1] - size * step / 2
    for i in range(0, len(order), 3):
        a, b, c = (points[order[i + k]] for k in range(3))
        x0, x1 = ((f(a[0], b[0], c[0]) - left) / step for f in (min, max))
        y0, y1 = ((f(a[1], b[1], c[1]) - low) / step for f in (min, max))
        if x1 < 0 or y1 < 0 or x0 > size or y0 > size or min(a[2], b[2], c[2]) > -0.02:
            continue
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-14:
            continue
        for row in range(max(math.ceil(y0), 0), min(math.floor(y1) + 1, size)):
            y = low + row * step
            for col in range(max(math.ceil(x0), 0), min(math.floor(x1) + 1, size)):
                x = left + col * step
                v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
                w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
                if v >= 0 and w >= 0 and v + w <= 1:
                    z = a[2] + (b[2] - a[2]) * v + (c[2] - a[2]) * w
                    if seen[row][col] is None or z < seen[row][col]:
                        seen[row][col] = z
    return seen


def turned(p, turn):
    """A point of the ball after a look to the left and up, radians, round the joint of the eye."""
    x, y, z = p[0] - math.copysign(JOINT[0], p[0]), p[1] - JOINT[1], p[2] - JOINT[2]
    y, z = y * math.cos(turn[1]) - z * math.sin(turn[1]), y * math.sin(turn[1]) + z * math.cos(turn[1])
    x, z = x * math.cos(turn[0]) + z * math.sin(turn[0]), z * math.cos(turn[0]) - x * math.sin(turn[0])
    return x + math.copysign(JOINT[0], p[0]), y + JOINT[1], z + JOINT[2]


def worst(one, table, store, pupil):
    """Looks in all directions and blinks: most places without skin or ball, widest open eye when shut."""
    holes = shut = 0
    for turn in LOOKS:
        follow = -turn[1] * (0.9 if turn[1] < 0 else 0.35)  # as in figure_motion.gd
        for blink in (max(follow, 0.0), 0.5, 1.0):
            eye = seen_eye(one, table, store, pupil, blink, turn)
            holes = max(holes, eye[4])
            if blink == 1.0:
                shut = max(shut, eye[0] + eye[1])
    return {"holes": holes, "shut": 1000 * shut}


def seen_eye(one, table, store, pupil, blink=0.0, turn=(0.0, 0.0)):
    """The right eye as one sees it from the front, metres: open above and below the pupil, half width,
    middle to the outside; then the number of places (STEP wide) where neither skin nor ball is."""
    skin = store.rows(one["points"])
    if blink:
        skin = [tuple(a + (b - a) * blink for a, b in zip(p, q)) for p, q in zip(skin, store.rows(one["shapes"]["blink"]["points"]))]
    size = int(0.044 / STEP)
    lid = deepest(skin, store.read(table["skin"]["order"]), pupil, STEP, size)
    ball = deepest([turned(p, turn) for p in store.rows(one["eyes"]["points"])], store.read(table["eyes"]["order"]), pupil, STEP, size)
    free = {(c, r) for r in range(size) for c in range(size) if ball[r][c] is not None and (lid[r][c] is None or ball[r][c] < lid[r][c])}
    holes = sum(ball[r][c] is None and lid[r][c] is None for r in range(size) for c in range(size))
    if not free:
        return [0.0, 0.0, 0.0, 0.0, holes]
    middle = [r for c, r in free if abs(c - size // 2) <= 2]
    wide = [c for c, r in free]
    return [(max(middle, default=size // 2) - size // 2) * STEP, (size // 2 - min(middle, default=size // 2)) * STEP,
            (max(wide) - min(wide)) / 2 * STEP, ((max(wide) + min(wide)) / 2 - size // 2) * STEP, holes]


def hollow(one, table, store):
    """Painted heads, millimetres: how far the front of the eye lies behind the straight line from brow to
    cheekbone and behind the root of the nose, how much further back its outer corner is than the inner one, and how
    much of it one still sees with closed lids. Then the smallest gap in all expressions."""
    inside = store.read(table["skin"]["mouth"])
    uvs, ball = store.rows(table["eyes"]["uvs"], 2), store.rows(one["eyes"]["points"])
    right = [i for i in range(len(ball)) if ball[i][0] > 0]
    pupil = ball[min(right, key=lambda i: math.hypot(*uvs[i]))]
    eye = pupil[2]

    def ahead(points, low, high, middle, wide):
        return min(p[2] for p, i in zip(points, inside) if not i and abs(p[0] - middle) < wide and low < p[1] - pupil[1] < high)

    gaps = []
    for where in [one] + list(one["shapes"].values()):
        points = store.rows(where["points"])
        brow, cheek = ahead(points, 0.012, 0.026, pupil[0], 0.006), ahead(points, -0.036, -0.022, pupil[0], 0.006)
        gaps.append(eye - (brow + (cheek - brow) * 0.4))
    root = ahead(store.rows(one["points"]), -0.004, 0.004, 0.0, 0.004)

    def depth(x):
        return min((ball[i] for i in right), key=lambda p: math.hypot(p[0] - pupil[0] - x, p[1] - pupil[1]))[2]

    shut, open_eye = seen_eye(one, table, store, pupil, 1.0), seen_eye(one, table, store, pupil)
    out = max(outside(store.rows(where["points"]), inside, ball, pupil) for where in [one] + list(one["shapes"].values()))
    # How long the near eye looks from three quarters, as a share of its width from the front.
    left, wide = pupil[0] + open_eye[3] - open_eye[2], 2 * open_eye[2]
    aside = max(math.cos(math.radians(a)) + math.sin(math.radians(a)) * (depth(left + wide - pupil[0]) - depth(left - pupil[0])) / wide for a in (30, 45, 60))
    return {"aside": aside, "out": 1000 * out, "gap": 1000 * gaps[0], "root": 1000 * (eye - root), "corner": 1000 * (depth(0.013) - depth(-0.013)), "shut": 1000 * (shut[0] + shut[1]), "least": 1000 * min(gaps)}


def outside(points, inside, ball, pupil):
    """How far eye and lids stand out of the outline that brow and cheek make, seen from TURNS, metres; below 0 = behind it.
    The iris wanders on a ball that stays, so a look aside changes nothing."""
    skin = [p for p, i in zip(points, inside) if not i and p[0] > 0.0 and p[2] < 0.0 and abs(p[1] - pupil[1]) < 0.040]
    near = [p for p in skin + ball if p[0] > 0.0 and math.hypot((p[0] - pupil[0]) / 0.0165, (p[1] - pupil[1]) / 0.009) < 1.0]
    most = -1.0
    for turn in TURNS:
        aside, ahead = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        def far(p): return p[0] * aside - p[2] * ahead
        brow = max((far(p), p[1]) for p in skin if 0.013 < p[1] - pupil[1] < 0.026)
        cheek = max((far(p), p[1]) for p in skin if -0.036 < p[1] - pupil[1] < -0.018)
        most = max(most, max(far(p) - cheek[0] - (brow[0] - cheek[0]) * (p[1] - cheek[1]) / (brow[1] - cheek[1]) for p in near))
    return most


def wing_edge(near):
    """Half width of the nose: where its surface stops falling back steeply."""
    ahead = []
    for i in range(6, 26):
        here = [p[2] for p in near if abs(p[0] - i * 0.001) < 0.0012]
        ahead.append(min(here) if here else None)
    steep = [(ahead[i + 2] - ahead[i], i) for i in range(len(ahead) - 2) if ahead[i] is not None and ahead[i + 2] is not None]
    most = max(steep)[0]
    return 0.001 * (6 + 1 + max(i for fall, i in steep if fall > most * 0.55))


def numbers(m):
    long, high = m["hair"] - m["chin"], [p[1] for p in m["lid"]]
    return {"apart": 200 * m["pupil"][0] / m["wide"], "mouth": 100 * (m["pupil"][1] - m["mouth"]) / long, "iris": 1000 * m["iris"],
            "open": 1000 * (max(high) - min(high)), "nose": 1000 * m["wings"], "out": 1000 * (m["under"][2] - m["tip"][2]),
            "base": 100 * (m["pupil"][1] - m["under"][1]) / (m["pupil"][1] - m["mouth"]),
            "neck": 100 * m["neck"] / m["wide"], "wide": 1000 * m["wide"], "long": 1000 * long, "jaw": 100 * m["jaw"] / m["wide"], "lips": 1000 * m["lipwide"]}


def draw(name, one, m, store, table):
    """The face as dots, seen from the front and from the side, with the landmarks as lines."""
    image = Image.new("RGB", (900, 620), "white")
    ink = ImageDraw.Draw(image)
    def at(a, y, x0): return x0 + a * 2400, 300 - (y - m["pupil"][1]) * 2400
    for p, c in zip(store.rows(one["points"]), store.rows(one["colors"], 4)):
        if p[2] < 0.0:
            ink.point(at(p[0], p[1], 230), fill=(200, 60, 60) if c[2] > 0.45 else (90, 60, 30) if c[0] > 0.35 else (120, 120, 120))
        if abs(p[0]) < 0.004:
            ink.ellipse([v + d for d in (-1, 1) for v in at(p[2], p[1], 760)], fill="black")
    for what in ("hair", "mouth", "chin"):
        for x0 in (230, 760):
            ink.line([at(-0.09, m[what], x0), at(0.09 if x0 == 230 else 0.0, m[what], x0)], fill="blue")
    for half in (m["wide"] / 2, m["wings"] / 2):
        for side in (-1, 1):
            ink.line([at(side * half, m["pupil"][1] - 0.05, 230), at(side * half, m["pupil"][1], 230)], fill="green", width=2)
    for p in (m["tip"], m["under"]):
        ink.ellipse([v + d for d in (-4, 4) for v in at(p[2], p[1], 760)], outline="red", width=2)
    for p in m["lid"]:
        ink.point(at(p[0], p[1], 230), fill="blue")
    x, y = at(m["pupil"][0], m["pupil"][1], 230)
    r = m["iris"] * 1200
    ink.ellipse([x - r, y - r, x + r, y + r], outline="blue")
    ink.text((8, 8), name, fill="black")
    return image


def main():
    table = json.loads((FOLDER / "people.json").read_text())
    store = Store()
    store.data = (FOLDER / "people.bin").read_bytes()
    pictures = []
    for name, one in table["faces"].items():
        if one.get("painted"):
            found = hollow(one, table, store)
            print("%-16s" % name + "  ".join("%s %.1f%s" % (what, v, "" if SOFT[what][0] <= v <= SOFT[what][1] else "*") for what, v in found.items()))
            continue
        m = landmarks(one, table, store)
        found = numbers(m)
        eye = seen_eye(one, table, store, m["pupil"])
        found |= {"above": 1000 * eye[0], "below": 1000 * eye[1], "aside": 1000 * eye[3]} | worst(one, table, store, m["pupil"])
        found["open"] = found["above"] + found["below"]
        wanted = CHILDREN if name in ("boy", "girl") else WOMEN if "woman" in name else MEN
        if name == "player":
            print("%-11s" % "" + " ".join("%7s" % what for what in found))
        print("%-11s" % name + " ".join("%6.1f%s" % (v, " " if what not in wanted or wanted[what][0] <= v <= wanted[what][1] else "*") for what, v in found.items()))
        if name in DRAWN:
            pictures.append(draw(name, one, m, store, table))
    print("* = outside the target")
    sheet = Image.new("RGB", (pictures[0].width, pictures[0].height * len(pictures)))
    for i, picture in enumerate(pictures):
        sheet.paste(picture, (0, i * picture.height))
    sheet.save(FOLDER / "measured.png")


if __name__ == "__main__":
    main()
