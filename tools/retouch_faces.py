"""Third step after grow_hair.py: small changes to finished faces, and one more
expression, "sad", put together from the others. Needs no files of MakeHuman,
only .godot/faces/grown.*; writes .godot/faces/people.* for make_people.gd.
Start: python3 tools/retouch_faces.py"""
import copy
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from people.cast import AIM, BORROWED, CAST, RETOUCH, SKINS, SOFT_SKIN
from people import painted
from people.measure import landmarks, seen_eye
from people.numbers import Store, normals_of

FOLDER = Path(__file__).resolve().parent.parent / ".godot" / "faces"
PICTURES = FOLDER.parent.parent / "assets" / "people"
EYE = (0.0315, 1.682, -0.071)
# How far the mouth turns down and the lids sink in the sad face.
WOMAN_NARROW = 0.24
CHILD_IRIS = 11.6
# Wider than this from the middle a head may become narrower, metres.
BESIDE_EYE = 0.034
# The lids move with the skin round them: fully up to the first distance from the pupil, not at all from the second (metres).
LID_REACH = (0.015, 0.031)
# Middle of the open eye, metres outside the pupil.
LID_MIDDLE = 0.0003
# Skin closer behind the front of the ball than this is lid, not the lining of the socket (metres).
SUNK = 0.0028
LID_THICK = 0.0005
CHILD_LIDS = (5.0, 5.5)
# Radius of the eyeball of men and children (women: 16 mm as made). A real one has 12 mm; with less than this gaps open beside the lids.
BALL = 0.0160
WOMAN_NECK = 0.21
# Height of the chin under the eyes, how the edge of the jaw climbs to the ear, how dark it is below.
CHIN = -0.107
JAW_CLIMB = 0.42
JAW_SHADE = 0.45
FOLD_TURNS = 40
SAD_MOUTH = 0.62
SAD_LIDS = 0.16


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
    x *= 1.0 + how.get("nose", 0.0) * smooth(0.024, 0.010, abs(x)) * smooth(-0.056, -0.044, up) * smooth(0.002, -0.020, up) * smooth(-0.075, -0.088, z)
    below = smooth(-0.015, -0.085, up)
    x *= 1.0 + how.get("jaw", 0.0) * below * smooth(-0.150, -0.110, up) * smooth(0.045, 0.0, z)
    x *= 1.0 + how.get("neck", 0.0) * smooth(-0.095, -0.135, up) * smooth(-0.235, -0.185, up)
    fine = how.get("fine", 0.0)
    if fine:
        x, y, z = womanly(x, y, z, mouth, how)
    young = how.get("child", 0.0)
    if young:
        x, y, z = childlike(x, y, z, mouth, young)
    return x, y, z


def under_jaw(up, z):
    """How far a point lies below the edge of the jaw, which climbs from the chin to the ear; metres."""
    return CHIN + (z + 0.090) * JAW_CLIMB - up


def womanly(x, y, z, mouth, how):
    """Widest at the cheekbones, then in one soft line to the chin; a clear edge
    of the jaw over a slim neck; small nose, round forehead."""
    fine = how["fine"]
    up, side = y - EYE[1], math.copysign(1.0, x)
    low = y - mouth[1]
    front = smooth(0.0, -0.05, z)
    face = smooth(0.05, 0.0, z)
    below = under_jaw(up, z)
    head = smooth(0.020, -0.006, below)
    # The head of the base is too wide for its eyes: narrower from the eyes outwards.
    out = max(abs(x) - 0.030, 0.0)
    x -= side * (WOMAN_NARROW - how.get("wide", 0.0)) * fine * out * out / (out + 0.008) * smooth(-0.175, -0.120, up)
    x *= 1.0 - fine * face * head * (0.045 * smooth(-0.032, -0.060, up) + (0.075 - how.get("chin", 0.0)) * smooth(-0.055, -0.100, up))
    x *= 1.0 - 0.055 * fine * smooth(0.030, 0.080, up) * front
    # The neck begins behind an edge and is much slimmer.
    neck = smooth(-0.002, 0.018, below) * smooth(-0.235, -0.175, up)
    x *= 1.0 - WOMAN_NECK * fine * neck
    z += 0.007 * fine * smooth(0.0, 0.016, below) * smooth(-0.165, -0.135, up) * smooth(0.0, -0.03, z)
    cheek = smooth(0.026, 0.0, math.dist((abs(x), y, z), (0.044, EYE[1] - 0.026, -0.064))) * how.get("cheek", 1.0)
    x += side * 0.0026 * fine * cheek
    z -= 0.0040 * fine * cheek
    nose = smooth(0.022, 0.010, abs(x)) * smooth(-0.056, -0.044, up) * smooth(0.002, -0.020, up) * smooth(-0.075, -0.088, z)
    x *= 1.0 - (0.15 - how.get("nose_wide", 0.0)) * fine * nose
    z -= max(mouth[2] - z, 0.0) * how.get("nose_long", 0.0) * fine * nose
    y += how.get("nose_up", 0.0) * fine * nose * smooth(-0.015, -0.035, up)
    y -= max(up - 0.022, 0.0) * 0.12 * fine
    # A shorter or longer way from the nose to the chin.
    y += max(-0.040 - up, 0.0) * (0.075 - how.get("long", 0.0)) * fine * smooth(-0.190, -0.125, up) * smooth(0.06, 0.0, z)
    y += low * how.get("lips", 0.05) * fine * smooth(0.016, 0.008, abs(low)) * smooth(0.028, 0.018, abs(x)) * front
    x += side * how.get("apart", 0.0) * smooth(0.030, 0.018, math.dist((abs(x), y, z), EYE))
    ear = smooth(0.064, 0.074, abs(x)) * smooth(-0.055, -0.035, up) * smooth(0.045, 0.030, up) * smooth(-0.010, 0.010, z)
    x -= side * (abs(x) - 0.066) * 0.45 * fine * ear
    return x, y, z


def jaw_shade(one, points, how, store):
    """Less light reaches the skin under the jaw."""
    if not how.get("fine"):
        return
    colors = []
    for p, c in zip(points, store.rows(one["colors"], 4)):
        below = under_jaw(p[1] - EYE[1], p[2])
        dark = JAW_SHADE * smooth(-0.002, 0.010, below) * smooth(-0.185, -0.125, p[1] - EYE[1]) * smooth(0.05, 0.01, p[2])
        colors.append((*c[:3], c[3] * (1.0 - dark)))
    one["colors"] = store.add(colors)


def fine_brows(points, how):
    """Thinner, softly arched, and never drawn together."""
    thin, rounds = how.get("brow_thin", 0.0), how.get("brow_arch", 0.0)
    if not thin and not rounds:
        return points
    line = {}
    for x, y, _ in points:
        line.setdefault(round(abs(x) / 0.006), []).append(y)
    usual = sum(p[1] for p in points) / len(points)
    result = []
    for x, y, z in points:
        spot = abs(x) / 0.006
        a = math.floor(spot)
        near = [(line[k], w) for k, w in ((a, 1.0 - spot + a), (a + 1, spot - a)) if k in line]
        whole = sum(w for _, w in near) or 1.0
        middle = sum((min(ys) + max(ys)) * 0.5 * w for ys, w in near) / whole if near else y
        soft = usual + (middle - usual) * (1.0 - how.get("brow_calm", 0.0))
        bow = rounds * math.exp(-((abs(x) - 0.039) / 0.013) ** 2)
        result.append((x, soft + (y - middle) * (1.0 - thin) + bow, z))
    return result


def calm_folds(base, colors, order, keys, how):
    """How each point moves so that the fold from the nose to the mouth gets soft."""
    much = how.get("folds", 0.0)
    if not much:
        return [(0.0, 0.0, 0.0)] * len(base)
    weight = [much * smooth(0.022, 0.010, math.hypot(abs(p[0]) - 0.037, (p[1] - EYE[1] + 0.050) * 0.75)) * smooth(-0.03, -0.05, p[2]) * (0.0 if c[2] > 0.15 else 1.0) for p, c in zip(base, colors)]
    beside = {}
    for t in order:
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            beside.setdefault(keys[a], set()).add(keys[b])
            beside.setdefault(keys[b], set()).add(keys[a])
    lips = [p for p, c in zip(base, colors) if c[2] > 0.15][::4]
    weight = [w * smooth(0.005, 0.014, min(math.dist(p, l) for l in lips)) if w > 0.01 else 0.0 for w, p in zip(weight, base)]
    now = {k: base[k] for k in beside}
    for _ in range(FOLD_TURNS):
        fresh = {}
        for k, others in beside.items():
            if weight[k] > 0.01:
                middle = [sum(now[o][c] for o in others) / len(others) for c in range(3)]
                fresh[k] = tuple(now[k][c] + (middle[c] - now[k][c]) * 0.6 * min(weight[k], 1.0) for c in range(3))
        now.update(fresh)
    return [tuple(now.get(k, base[i])[c] - base[k][c] for c in range(3)) for i, k in enumerate(keys)]


def childlike(x, y, z, mouth, young):
    """Short flat nose, small chin, round cheeks, high forehead."""
    up, low = y - EYE[1], y - mouth[1]
    front = smooth(-0.02, -0.06, z)
    nose = smooth(0.026, 0.010, abs(x)) * smooth(-0.056, -0.042, up) * smooth(0.004, -0.012, up) * front
    z += max(mouth[2] + 0.004 - z, 0.0) * 0.42 * young * nose
    y += 0.0060 * young * nose * smooth(-0.004, -0.030, up)
    x *= 1.0 - 0.14 * young * nose
    if low < 0.0:
        y -= low * 0.22 * young * smooth(0.0, -0.030, low) * smooth(-0.130, -0.085, up) * smooth(0.06, 0.0, z)
        x *= 1.0 - 0.10 * young * smooth(-0.012, -0.035, low) * smooth(-0.130, -0.085, up) * front
    cheek = smooth(0.036, 0.0, math.dist((abs(x) * 0.9, y, z), (0.040, EYE[1] - 0.046, -0.052)))
    x += math.copysign(0.0060 * young * cheek, x)
    z -= 0.0050 * young * cheek
    y += max(up - 0.02, 0.0) * 0.07 * young
    return x, y, z


def straight(knots, v):
    """The way through some points (from, to), rounded off a little at each."""
    total = 0.0
    for off in (-0.005, -0.0025, 0.0, 0.0025, 0.005):
        x = v + off
        for (a, a2), (b, b2) in zip(knots, knots[1:]):
            if x >= b or b == knots[-1][0]:
                total += a2 + (b2 - a2) * (x - a) / (b - a) - off
                break
    return total / 5


def plan_fit(m, aim):
    """What has to change so that a face with the landmarks m gets the proportions aim.
    Changes the length too, so the height of the mouth is found step by step."""
    up = {what: m[what] - m["pupil"][1] for what in ("mouth", "chin", "hair")}
    under, mouth = m["under"][1] - m["pupil"][1], up["mouth"]
    for _ in range(20):
        mouth = -aim["mouth"] / 100 * (up["hair"] - (up["chin"] + mouth - up["mouth"]))
    knots = [(0.3, 0.3), (-0.010, -0.010), (under, mouth * aim["base"] / 100), (up["mouth"], mouth), (up["chin"] - 0.012, up["chin"] - 0.012 + mouth - up["mouth"]), (-0.235, -0.235), (-0.6, -0.6)]
    tip = m["under"][2] - m["tip"][2]
    return dict(knots=knots, half=m["wide"] / 2, wanted=100 * m["pupil"][0] / aim["apart"], under=under, root=m["root"], lip=m["under"][2],
                grow=aim["out"] / 1000 / tip, mouth=up["mouth"], slim=aim["slim"], lips=aim["lips"] / 1000 / m["lipwide"], jaw=aim.get("jaw", 0.0))


def fitted(p, plan):
    """One point of a head, moved to measured proportions."""
    x, y, z = p
    up, side = y - EYE[1], math.copysign(1.0, x)
    far = max(abs(x) - BESIDE_EYE, 0.0)
    less = 1.0 - (plan["wanted"] - BESIDE_EYE) / (plan["half"] - BESIDE_EYE)
    less *= smooth(-0.165, -0.115, up) * (1.0 - plan["jaw"] * smooth(-0.040, -0.075, up))
    x -= side * far * less * smooth(0.0, 0.030, far)
    # The nose grows out of the line from its root to the lip.
    base = plan["root"] + (plan["lip"] - plan["root"]) * min(max(up / plan["under"], 0.0), 1.0)
    nose = smooth(0.019, 0.004, abs(x)) * smooth(plan["under"] - 0.003, plan["under"] + 0.001, up) * smooth(0.004, -0.014, up)
    z += min(z - base, 0.0) * (plan["grow"] - 1.0) * nose
    wings = smooth(0.026, 0.012, abs(x)) * smooth(plan["under"] - 0.004, plan["under"] + 0.002, up) * smooth(0.0, -0.020, up) * smooth(-0.075, -0.088, z)
    x *= 1.0 - plan["slim"] * wings
    lips = smooth(0.050, 0.020, math.hypot(x, up - plan["mouth"])) * smooth(-0.04, -0.07, z)
    x *= 1.0 + (plan["lips"] - 1.0) * lips
    front = smooth(0.075, 0.005, z)
    y += (straight(plan["knots"], up) - up) * front
    return x, y, z


def fit(one, aim, table, store, parts):
    """Brings a finished face to the proportions of real people."""
    m = landmarks(one, table, store)
    one["iris"] = aim["iris"] / 1000 / m["iris"]
    plan = plan_fit(m, aim)
    for where in [one] + list(one["shapes"].values()):
        for part in parts:
            where[part] = store.add([fitted(p, plan) for p in store.rows(where[part])])
    one["eyes"]["points"] = store.add([fitted(p, plan) for p in store.rows(one["eyes"]["points"])])
    one["skull"] = store.add([fitted(p, plan) for p in store.rows(one["skull"])])


def small_balls(one, store):
    """Eyeballs no larger than BALL; the pupil stays where it is."""
    points = store.rows(one["eyes"]["points"])
    result = list(points)
    for side in (-1, 1):
        mine = [i for i, p in enumerate(points) if p[0] * side > 0]
        half = max(max(points[i][k] for i in mine) - min(points[i][k] for i in mine) for k in (0, 1)) / 2
        front = min((points[i] for i in mine), key=lambda p: p[2])
        share = min(BALL / half, 1.0)
        for i in mine:
            result[i] = tuple(front[k] + (points[i][k] - front[k]) * share for k in range(3))
    one["eyes"]["points"] = store.add(result)


def over_ball(one, store):
    """Skin beside the open eye that has sunk into the ball comes out again, open and shut."""
    ball = [p for p in store.rows(one["eyes"]["points"]) if p[0] > 0]
    front = min(ball, key=lambda p: p[2])
    half = max(max(p[k] for p in ball) - min(p[k] for p in ball) for k in (0, 1)) / 2
    above, below, wide, aside = one["opening"]

    def out(p, shut):
        x, y = abs(p[0]) - front[0], p[1] - front[1]
        away = math.hypot(x, y)
        if away > half * 0.94 or p[2] > front[2] + 0.02:
            return p
        in_eye = math.hypot((x - aside) / wide, y / (above if y > 0 else below))
        surface = front[2] + half - math.sqrt(half * half - away * away) - LID_THICK
        deep = p[2] - surface
        if deep <= 0.0 or deep > SUNK or (not shut and in_eye < 1.12):
            return p
        return p[0], p[1], surface

    for where, shut in ((one, False), (one["shapes"]["blink"], True)):
        where["points"] = store.add([out(p, shut) for p in store.rows(where["points"])])


def set_lids(one, wanted, table, store, parts):
    """Brings the lids to the ball: the eyes turn round a fixed place, so the face moves, not the eye.
    wanted: millimetres of the open eye above and below the pupil."""
    pupil = landmarks(one, table, store)["pupil"]
    above, below, _, aside, _ = seen_eye(one, table, store, pupil)
    new_above, new_below = wanted[0] / 1000, wanted[1] / 1000
    rise, share = (new_above - new_below - above + below) / 2, (new_above + new_below) / (above + below)
    old = (above - below) / 2

    def moved(p):
        x, y, z = abs(p[0]), p[1], p[2]
        away = math.hypot(x - pupil[0], y - pupil[1])
        if z > -0.03 or away > LID_REACH[1]:
            return p
        near = smooth(LID_REACH[1], LID_REACH[0], away)
        y += rise * near + (y - pupil[1] - old) * (share - 1.0) * smooth(0.022, 0.010, away)
        return math.copysign(x + (LID_MIDDLE - aside) * near, p[0]), y, z

    for where in [one] + list(one["shapes"].values()):
        for part in parts:
            where[part] = store.add([moved(p) for p in store.rows(where[part])])


def sad(part, still, one, store):
    """Inner brows up, outer ones a little down, lids heavy, corners of the mouth down."""
    there = {shape: store.rows(one["shapes"][shape][part]) for shape in ("raise", "smile", "blink")}
    result = []
    for p, up, wide, shut in zip(still, there["raise"], there["smile"], there["blink"]):
        high = p[1] - EYE[1]
        brow = smooth(0.006, 0.014, high) * (1.0 if part in ("points", "arch") else 0.0)
        inner = brow * (1.9 * smooth(0.036, 0.010, abs(p[0])) - 0.45 * smooth(0.030, 0.050, abs(p[0])))
        lip = -SAD_MOUTH * smooth(-0.030, -0.048, high)
        lid = SAD_LIDS * (1.0 - brow) * smooth(-0.030, -0.018, high)
        result.append(tuple(p[k] + (up[k] - p[k]) * inner + (wide[k] - p[k]) * lip + (shut[k] - p[k]) * lid for k in range(3)))
    return result


def retouch(name, one, table, store):
    kind = "child" if name in ("boy", "girl") else "woman" if "woman" in name else "man"
    how = RETOUCH[kind] | RETOUCH.get(name, {}) if name != "player" else RETOUCH[name]
    one["skin"] = CAST[BORROWED.get(name, name)]["skin"]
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
    one["shapes"]["sad"] = {part: store.add(sad(part, store.rows(one[part]), one, store)) for part in parts}
    offset = {}
    for part in parts:
        still = store.rows(one[part])
        offset[part] = [(0.0, 0.0, 0.0)] * len(still)
        for shape, share in stays.items():
            there = store.rows(one["shapes"][shape][part])
            offset[part] = [tuple(o[k] + (q[k] - p[k]) * share for k in range(3)) for o, p, q in zip(offset[part], still, there)]
        if part == "points":
            offset[part] = [tuple(o[k] + s[k] for k in range(3)) for o, s in zip(offset[part], calm_folds(still, colors, order, keys, how))]
    shaded = False
    for where in [one] + list(one["shapes"].values()):
        for part in parts:
            points = [warp(tuple(p[k] + o[k] for k in range(3)), how, mouth) for p, o in zip(store.rows(where[part]), offset[part])]
            if part == "arch":
                points = fine_brows(points, how)
            where[part] = store.add(points)
            if part == "points":
                if not shaded:
                    shaded = True
                    jaw_shade(one, points, how, store)
    one["eyes"]["points"] = store.add([warp(p, how, mouth) for p in store.rows(one["eyes"]["points"])])
    one["skull"] = store.add([warp(p, how, mouth) for p in store.rows(one["skull"])])
    if kind != "woman":
        small_balls(one, store)
    if kind in AIM:
        aim = AIM[kind] | {key: AIM[kind][key] + more for key, more in how.get("aim", {}).items()}
        fit(one, aim, table, store, parts)
        lids = (aim["above"], aim["below"])
    else:
        one["iris"] = CHILD_IRIS / 1000 / landmarks(one, table, store)["iris"]
        lids = CHILD_LIDS
    for _ in range(2):
        set_lids(one, lids, table, store, parts)
    one["opening"] = seen_eye(one, table, store, landmarks(one, table, store)["pupil"])[:4]
    over_ball(one, store)
    for where in [one] + list(one["shapes"].values()):
        where["normals"] = store.add(normals_of(store.rows(where["points"]), order, keys))


def soften_skins(table, store):
    """Takes the painted shadows round the eyes and hard creases out of the
    pictures of women's skin and gives the cheeks a little blood."""
    kept = FOLDER / "skins.png"
    if not kept.exists():
        Image.open(PICTURES / "skins.webp").convert("RGB").save(kept)
    whole = Image.open(kept)
    high = whole.height // len(SKINS)
    uvs, order = store.rows(table["skin"]["uvs"], 2), store.rows(table["skin"]["order"])
    face = store.rows(table["faces"]["woman_1"]["points"])
    size = (whole.width // 2, high // 2)

    def mask(weight, blur):
        """Where on the picture a place of the face is."""
        result = Image.new("L", size)
        ink = ImageDraw.Draw(result)
        for t in order:
            much = max(weight((abs(face[i][0]), face[i][1] - EYE[1], face[i][2])) for i in t)
            if much > 0.01:
                ink.polygon([(uvs[i][0] * size[0], uvs[i][1] * size[1]) for i in t], fill=int(255 * much))
        return result.filter(ImageFilter.GaussianBlur(blur)).resize((whole.width, high))

    def ball(at, inner, outer):
        return lambda p: smooth(outer, inner, math.dist((p[0], p[1]), at)) if p[2] < 0.0 else 0.0

    lids = mask(ball((0.0315, 0.0), 0.022, 0.036), 5)
    creases = mask(ball((0.030, -0.046), 0.016, 0.030), 7)
    blush = mask(ball((0.043, -0.032), 0.004, 0.026), 14)
    for name, how in SOFT_SKIN.items():
        box = (0, high * SKINS.index(name), whole.width, high * (SKINS.index(name) + 1))
        layer = whole.crop(box)
        # Only what is large and dark goes; pores and lashes stay.
        broad = layer.filter(ImageFilter.GaussianBlur(9))
        plain = layer.filter(ImageFilter.GaussianBlur(45))
        lifted = ImageChops.add(layer, ImageChops.subtract(plain, broad))
        for where, share in ((lids, how["lids"]), (creases, how["creases"])):
            layer = Image.composite(lifted, layer, where.point(lambda v, s=share: int(v * s)))
        rosy = Image.merge("RGB", [c.point(lambda v, f=f: min(int(v * f), 255)) for c, f in zip(layer.split(), (1.03, 0.86, 0.87))])
        layer = Image.composite(rosy, layer, blush.point(lambda v, s=how["blush"]: int(v * s)))
        whole.paste(layer, box)
    whole.save(PICTURES / "skins.webp", quality=93, method=4)


def main():
    table = json.loads((FOLDER / "grown.json").read_text())
    store = Store()
    store.data = bytearray((FOLDER / "grown.bin").read_bytes())
    for name, like in BORROWED.items():
        table["faces"][name] = copy.deepcopy(table["faces"][like])
    for name, one in table["faces"].items():
        retouch(name, one, table, store)
    soften_skins(table, store)
    painted.add(table, store)
    (FOLDER / "people.json").write_text(json.dumps(table))
    (FOLDER / "people.bin").write_bytes(store.data)


main()
