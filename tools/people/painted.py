"""The second style of people: simple painted heads with clear shapes, made from the finished heads.
Bones, expressions and clothes stay the same. tools/retouch_faces.py calls add() at its end."""

import copy
import math
import multiprocessing

from people import beauty, hair_styles, simple_beard
from people.locks import Scalp, add as plus, smooth, sub, unit
from people.measure import STEP, deepest, landmarks, seen_eye
from people.numbers import normals_of
from people import painted_hair
from people.painted_hair import AHEAD as EAR_AHEAD, forward, grown

EYE = (0.0315, 1.682, -0.071)
SUFFIX = "_painted"
# Shares: eyes: how much larger than real; nose, mouth: width; out: how far the nose stands out; short: how much shorter the face
# below the eyes; jaw: width below the mouth; neck: width; lids: how far they sink.
# Metres: in: how much closer together the eyes are; tip: clear tip of the nose; cheek, chin, ridge (brow bone), root (of the nose),
# angle (of the jaw below the ear): further out; deep: how far the eye lies behind the line from brow to cheekbone;
# flat: share by which the outer corner lies less deep and the inner one deeper, or the eye would run round the head;
# corner: how much the corners of the mouth rise; hairline: how much lower; brow: height over the pupil, thickness, rise to
# the outer third, fall at its end; lips: height of the upper and lower; lash. rounds: how often the skin is smoothed.
WOMAN = {"eyes": 1.22, "in": 0.0014, "nose": 0.78, "out": 1.07, "tip": 0.0056, "mouth": 0.78, "short": 0.10, "jaw": 0.96, "neck": 0.76, "angle": 0.0010, "cheek": 0.0030, "chin": 0.0045, "ridge": 0.0012, "root": 0.0010, "deep": 0.0074, "flat": 0.48, "lids": 0.04, "corner": 0.0012, "hairline": 0.013, "brow": (0.0205, 0.0042, 0.0018, 0.0055), "lash": 0.0021, "lips": (0.0058, 0.0076), "rounds": 40}
MAN = {"eyes": 1.14, "in": 0.0010, "nose": 0.92, "out": 0.98, "tip": 0.0008, "mouth": 0.80, "short": 0.04, "jaw": 1.08, "neck": 0.86, "angle": 0.0050, "cheek": 0.0022, "chin": 0.0066, "ridge": 0.0034, "root": 0.0030, "deep": 0.0096, "flat": 0.15, "lids": 0.02, "corner": 0.0010, "hairline": 0.011, "brow": (0.0178, 0.0078, 0.0002, 0.0032), "lash": 0.0012, "lips": (0.0048, 0.0068), "rounds": 40}
CHILD = {**WOMAN, "eyes": 1.18, "nose": 0.88, "out": 0.92, "tip": 0.0010, "mouth": 0.86, "short": 0.05, "jaw": 1.0, "neck": 0.90, "angle": 0.0, "chin": 0.0020, "ridge": 0.0002, "root": 0.0, "deep": 0.0060, "hairline": 0.010, "brow": (0.0195, 0.0040, 0.0014, 0.0045), "lash": 0.0015, "lips": (0.0048, 0.0064)}
OLD = {"rounds": 14, "lines": 1.0, "lids": 0.16, "corner": 0.0014, "hairline": 0.0}
PEOPLE = {
    "player": MAN,
    "man_1": {**MAN, "nose": 0.98, "jaw": 1.12, "short": 0.02, "brow": (0.0172, 0.0092, 0.0006, 0.0036)},
    "man_2": {**MAN, "eyes": 1.17, "nose": 0.86, "jaw": 1.0, "short": 0.07, "brow": (0.0186, 0.0060, 0.0012, 0.0042)},
    "man_3": {**MAN, "nose": 1.0, "out": 1.04, "tip": 0.0016, "jaw": 1.04, "brow": (0.0176, 0.0082, -0.0006, 0.0026)},
    "man_4": {**MAN, "nose": 1.04, "jaw": 1.15, "cheek": 0.0036, "short": 0.06, "brow": (0.0180, 0.0098, 0.0004, 0.0040), "lips": (0.0044, 0.0074)},
    "man_5": {**MAN, "eyes": 1.12, "nose": 0.90, "out": 1.02, "jaw": 0.98, "cheek": 0.0008, "short": 0.0, "brow": (0.0190, 0.0066, 0.0014, 0.0046)},
    "man_6": {**MAN, "eyes": 1.16, "nose": 0.96, "jaw": 1.06, "corner": 0.0018, "cheek": 0.0034, "brow": (0.0184, 0.0074, 0.0010, 0.0050)},
    "man_7": {**MAN, "eyes": 1.12, "nose": 0.94, "jaw": 1.10, "short": 0.05, "brow": (0.0170, 0.0084, -0.0002, 0.0030), "lips": (0.0040, 0.0064)},
    "apprentice": {**MAN, "eyes": 1.19, "nose": 0.86, "jaw": 1.0, "neck": 0.82, "angle": 0.0020, "chin": 0.0040, "ridge": 0.0016, "root": 0.0014, "deep": 0.0080, "brow": (0.0188, 0.0056, 0.0010, 0.0040)},
    "woman_1": WOMAN,
    "woman_2": {**WOMAN, "eyes": 1.20, "nose": 0.84, "jaw": 1.09, "short": 0.14, "cheek": 0.0052, "chin": 0.0030, "mouth": 0.84, "brow": (0.0200, 0.0050, 0.0010, 0.0048)},
    "woman_3": {**WOMAN, "eyes": 1.25, "nose": 0.74, "mouth": 0.74, "short": 0.13, "hairline": 0.009, "corner": 0.0018, "brow": (0.0208, 0.0038, 0.0026, 0.0060), "lips": (0.0050, 0.0072)},
    "woman_4": {**WOMAN, "nose": 0.84, "tip": 0.0034, "root": 0.0024, "short": 0.03, "cheek": 0.0012, "jaw": 0.92, "brow": (0.0200, 0.0046, 0.0010, 0.0036), "lips": (0.0064, 0.0082)},
    "woman_5": {**WOMAN, "eyes": 1.19, "nose": 0.88, "tip": 0.0040, "mouth": 0.90, "jaw": 1.05, "angle": 0.0024, "chin": 0.0058, "cheek": 0.0036, "brow": (0.0196, 0.0054, 0.0008, 0.0042)},
    "woman_6": {**WOMAN, "lines": 0.45, "eyes": 1.15, "nose": 0.86, "jaw": 1.03, "short": 0.05, "lids": 0.09, "brow": (0.0202, 0.0044, 0.0014, 0.0066)},
    "old_woman": {**WOMAN, "eyes": 1.14, "nose": 0.90, "neck": 0.82, "brow": (0.0196, 0.0040, 0.0010, 0.0060), "lips": (0.0040, 0.0056), **OLD},
    "old_man": {**MAN, "eyes": 1.12, "nose": 1.0, "brow": (0.0172, 0.0092, 0.0010, 0.0056), "lips": (0.0034, 0.0054), **OLD},
    "old_man_2": {**MAN, "eyes": 1.12, "nose": 1.06, "jaw": 1.02, "brow": (0.0176, 0.0080, 0.0004, 0.0070), "lips": (0.0034, 0.0056), **OLD},
    "boy": {**CHILD, "brow": (0.0192, 0.0050, 0.0008, 0.0040)},
    "girl": CHILD,
}
# The eye does not turn, only the iris wanders. It lies in a hollow of the bone: a calm surface from brow to cheekbone.
# The hollow ends so far from the pupil: to the temple, the nose, the brow and the cheek, metres.
SOCKET = (0.027, 0.0205, 0.0185, 0.0250)
# Half width and height of the open eye before it is enlarged.
OPEN = (0.0133, 0.0050)
# The outer corner comes in by so much, metres; the middle opens higher by this share.
CORNER_IN = 0.003
ROUNDER = 0.12
# How far the clear front of the eye rises over its corners, metres.
DOME = 0.0012
# The bone beside the eye stands out: how much, metres; where, from the pupil; half sizes.
RIM = (0.0100, 0.026, 0.000, 0.014, 0.022)
# The one soft fold of the upper lid: height over the edge, depth, half width, metres.
FOLD = (0.0040, 0.0008, 0.0016)
# How often the skin around the eye is spread.
SPREAD = 60
LID = 3
SEAM = 26
# The back of the head is flattened behind this depth.
BACK = (0.02, 0.90)
# The other way: the whole form of the natural head stays as it is. Only the lids, brows, lashes, lips and the smile are laid on it;
# "smooth" is the colour of the skin alone.
NATURAL = True
NATURAL_FORM = {"nose": 1.0, "out": 1.0, "tip": 0.0, "mouth": 1.0, "in": 0.0, "short": 0.0, "jaw": 1.0, "neck": 1.0, "angle": 0.0, "cheek": 0.0, "chin": 0.0,
                "ridge": 0.0, "root": 0.0, "corner": 0.0, "hairline": 0.008, "rounds": 0, "eyes": 1.0}
# So much of the light of an egg is left, and of the shade painted below the jaw.
NATURAL_LIGHT = 0.10
NATURAL_LIGHT_SOFT = 0.42  # women and children
NATURAL_JAW = 0.5
# Real lips are higher than the painted ones by this share.
NATURAL_LIPS = 1.12
# Women only: rounder cheeks and fuller lips, metres further out; thicker lashes; softer angle of the jaw.
WOMANLY = {"cheek": 0.0034, "full": 0.0018, "jaw": 0.97}
# The tone of the skin under hair begins no lower than this, metres, or it shows under a high fringe.
TONE_LOW = 0.002
# The hairline of women and girls is lower by so much, metres.
HAIR_LOW = 0.018
WOMANLY_LASH = 1.35
# Gaunt heads take on this share of a fuller one of the family.
NATURAL_MIX = {"woman_1": ("woman_3", 0.45), "woman_2": ("woman_4", 0.50), "woman_5": ("woman_3", 0.45), "woman_6": ("woman_4", 0.35), "old_woman": ("woman_3", 0.30), "boy": ("girl", 0.40), "man_1": ("player", 0.40), "man_3": ("player", 0.25)}
# How far the form of a head goes from the natural one towards an animated film: 0 = natural, 1 = all the way.
# One number for everybody, or an own one by name.
SOFTNESS = 0.66
SOFTNESS_OF = {}
# What 1 means: added to the numbers of the natural form.
# lift: how far the tip of the nose moves up, metres; the lids open wider where "lids" is negative.
SOFT_FORM = {
    "man": {"eyes": 0.36, "in": -0.0006, "nose": -0.20, "out": -0.18, "lift": 0.0032, "mouth": -0.10, "short": 0.10, "jaw": 0.0, "cheek": 0.0042, "chin": 0.0030, "ridge": -0.0030, "full": 0.0022, "corner": 0.0016, "lids": -0.24},
    "woman": {"eyes": 0.42, "in": -0.0006, "nose": -0.16, "out": -0.14, "lift": 0.0032, "mouth": -0.14, "short": 0.12, "jaw": -0.03, "cheek": 0.0034, "chin": 0.0040, "ridge": -0.0016, "full": 0.0018, "corner": 0.0020, "lids": -0.26},
    "child": {"eyes": 0.38, "in": -0.0006, "nose": -0.18, "out": -0.18, "lift": 0.0032, "mouth": -0.10, "short": 0.10, "jaw": 0.02, "cheek": 0.0050, "chin": 0.0026, "ridge": -0.0016, "full": 0.0016, "corner": 0.0016, "lids": -0.24}}
# The folds of the skin are smoothed so often, and so much of that is used at 1; old people keep more of them.
SOFT_ROUNDS = 12
# After that the large hollows and ridges go too: so many plain rounds, which also make the chin and the jaw rounder.
SOFT_PLAIN = 26
# On the nose only this share of them.
SOFT_PLAIN_NOSE = 0.35
# The same at the chin.
SOFT_PLAIN_CHIN = 0.30
# How far the closed lips move with their edge: share from corner to corner of the net.
LIPS_ALONG = 0.86
SOFT_SKIN = 1.0
SOFT_SKIN_OLD = 0.65
# The light on the skin at 1, and how full the cheeks are.
SOFT_LIGHT = 0.62
SOFT_CHEEKS = 1.0
# Larger eyes smile more with the lower lid: their closed line bends up more by this share.
SOFT_JOY = 1.2
# Smiling eyes stay open: the lower lid goes this share of the way up to the closed eye, the upper lid this share down.
SOFT_JOY_LIDS = (0.36, 0.05)
# The corners of a smiling mouth go so much further.
SOFT_SMILE = 0.10
# The neck has no folds: so many plain rounds from here downwards, over the eyes, metres.
SOFT_NECK = 60
SOFT_NECK_FROM = (-0.092, -0.108)
# A soft line of the jaw: the skin behind the chin goes so far up and back, metres.
SOFT_JAW = (0.0070, 0.0060)
# The shader lets brows fade out above and below, so they are drawn wider: times this and so much more, metres.
BROW_FULL = (1.35, 0.0022)
# The brows move up with the larger eyes, metres.
SOFT_BROW = 0.0052
# The cut edge of the neck reaches at least so far below the eyes, inside the collar, metres.
NECK_END = 0.190
# The cut edge of the neck begins so far below the eyes; a small open seam in the nape lies higher.
NECK_EDGE = 0.115
# Hollow cheeks: the skin is lifted towards a line from the cheekbone to the jaw (heights over the eyes, metres) by this share,
# never by more than so much; the line itself bends out a little. How often the lift is smoothed.
CHEEK_FILL = {"woman": 1.0, "man": 0.35}
CHEEK_LINE = (-0.026, -0.094)
CHEEK_BEND = 0.0032
CHEEK_MOST = 0.0085
CHEEK_ROUNDS = 12
# What the lids hide of the ball lies so much deeper, metres; from and to where, in openings of the eye.
BALL_BACK = (0.004, 1.15, 1.50)
# Heads made at the same time.
HELPERS = 4
NOSE_ROUNDS = 8
BAG_ROUNDS = 110
# The smile is small and closed: the corners of the mouth go outwards, up and back, the cheeks up and ahead, metres.
SMILE = (0.0036, 0.0038, -0.0010)
# How round the arc of the smile is below: 2 comes to a point on small mouths, more is a wider bow.
SMILE_ROUND = 2.9
# The lower lip of a smile: its middle so much higher, beside it so much lower, metres. Else it ends in a point.
SMILE_LOW = (0.0022, 0.0026)
SMILE_CHEEK = (0.0026, 0.0022)
# How red the cheeks are, 1 = as red as nose and ears.
CHEEK_RED = 0.72
# Eyes that smile with it: how far their closed line bends up between the corners, metres.
JOY = 0.0036
# On the natural heads the skin above and below goes along over this height, metres.
JOY_SOFT = 0.009
# So near the line of the closed eye the skin lies on the ball, and so thick is it there, metres.
LID_LIES = 0.010
LID_OVER = 0.0012
# How far the brows go, metres: in anger inwards and down (twice this when furious), raised, and in sorrow up inside and down outside.
FROWN = (0.0026, 0.0062)
RAISE = 0.0064
SORROW = (0.0062, 0.0030)
# How far the light treats the face as a plain egg, 1 = wholly; half sizes and middle (over the eyes, back) of the egg, metres.
EVEN_LIGHT = 0.72
EGG = (0.074, 0.112, 0.098)
EGG_MIDDLE = (-0.012, 0.0)
# How often the movements are smoothed.
MOVE_ROUNDS = 10
# Skin beside the eye stays so far in front of the ball in every expression, metres.
LID_THICK = 0.0006
# The band of teeth: how far behind the lip, height in the middle, metres; share of the mouth; how many pieces.
TEETH_BACK = 0.0035
TEETH_HIGH = 0.0048
TEETH_WIDE = 0.86
TEETH_ROWS = 12
# The tongue: share of the half mouth, length, how far behind the lower lip, how far below its edge, how much it rises to the back, metres.
TONGUE = (0.70, 0.030, 0.0075, 0.0030, 0.0075)
TONGUE_GRID = (8, 6)


def natural_hair():
    """The hair of the natural heads: ears where they are, a hairline with a bend."""
    painted_hair.AHEAD, painted_hair.ARCH = 0.0, (0.005, 0.034)
    # It runs down in front of the ear and close round it.
    painted_hair.FRONT = [(-0.034, -0.017), (-0.012, -0.021), (0.012, -0.029), (0.030, -0.042), (0.044, -0.053)] + painted_hair.FRONT[5:]
    painted_hair.EAR, painted_hair.NARROW = (-0.014, 0.012, 0.022, 0.0135), 3.0


def add(table, store):
    """Makes all painted heads, several at a time, and the hair and beards on the head of the player and of woman_1."""
    global shared
    if NATURAL:
        natural_hair()
    shared = (table, store)
    before = len(store.data)
    with multiprocessing.get_context("fork").Pool(HELPERS) as pool:
        made = dict(zip(PEOPLE, pool.map(make_one, PEOPLE, chunksize=1)))
    for name, (one, hair, beards, data) in made.items():
        moved = len(store.data) - before
        store.data += data
        table["faces"][name + SUFFIX] = shifted(one, before, moved)
        for what, parts in (("hair", hair), ("beards", beards)):
            for style, part in parts.items():
                table[what]["painted_" + style] = shifted(part, before, moved)


def make_one(name):
    table, store = shared
    before = len(store.data)
    head = Head(table, store, name, PEOPLE[name])
    one, hair, beards = head.make(), {}, {}
    for style, (on, make) in hair_styles.STYLES.items():
        if on == name:
            hair[style] = make(head.scalp()).save(store)
    if name == "player":
        beards = {kind: simple_beard.beard(head, kind).save(store, head.first) for kind in simple_beard.ALL}
    data = bytes(store.data[before:])
    del store.data[before:]  # the same helper makes the next head
    return one, hair, beards, data


def shifted(part, before, moved):
    """Entries that point behind `before` after their numbers were moved."""
    if isinstance(part, dict):
        return {k: shifted(v, before, moved) for k, v in part.items()}
    if isinstance(part, list) and len(part) == 3 and part[2] in ("f", "i"):
        return [part[0] + moved, part[1], part[2]] if part[0] >= before else part
    return part


def welded(points, inside):
    """Corners at one place become one. The same for all heads, so that all hair fits on all of them.
    Returns the first corner of every place, and the place of every corner."""
    known, first, same = {}, [], []
    for i, p in enumerate(points):
        # Twice, or two halves of one place could be rounded apart.
        keys = [tuple(math.floor(c * 100000 + shift) for c in p) + (inside[i], shift) for shift in (0.0, 0.5)]
        found = next((known[k] for k in keys if k in known), None)
        if found is None:
            found = len(first)
            first.append(i)
        for k in keys:
            known.setdefault(k, found)
        same.append(found)
    return first, same


class Head:
    def __init__(self, table, store, name, how):
        if NATURAL:
            how = {**how, **NATURAL_FORM, "lines": how.get("lines", 0.0) * 0.4}
            if "woman" in name or name == "girl":
                how["hairline"] = HAIR_LOW
            if "woman" in name:
                how = {**how, **WOMANLY, "lash": how["lash"] * WOMANLY_LASH}
        self.degree = degree = SOFTNESS_OF.get(name, SOFTNESS)
        if degree > 0.0:
            much = SOFT_FORM["child" if name in ("boy", "girl") else "woman" if "woman" in name else "man"]
            high, *brow = how["brow"]
            how = {**how, **{what: how.get(what, 0.0) + by * degree for what, by in much.items()}, "rounds": SOFT_ROUNDS, "brow": (high + SOFT_BROW * degree, *brow), "lines": how["lines"] * (1.0 - 0.4 * degree)}
        self.fine = beauty.wanted(name)
        if self.fine:
            # Numbers of the finer form that the steps before it already need.
            how = {**how, "in": how["in"] + self.fine["in"], "eyes": how["eyes"] + self.fine["size"], "lids": self.fine["lids"], "hairline": self.fine["hairline"], "brow": self.fine["brow"], "lips": self.fine["lips"], "lash": self.fine["lash"][0], "lines": self.fine.get("old", how.get("lines", 0.0))}
        self.table, self.store, self.how, self.name = table, store, how, name
        self.soft = "woman" in name or name in ("boy", "girl")
        self.one = copy.deepcopy(table["faces"][name])
        if NATURAL and name in NATURAL_MIX:
            self.mix(table["faces"][NATURAL_MIX[name][0]], NATURAL_MIX[name][1])
        self.order = store.rows(table["skin"]["order"])
        self.inside = store.read(table["skin"]["mouth"])
        self.ears = store.read(table["skin"]["ears"])
        self.points = store.rows(self.one["points"])
        self.colors = store.rows(self.one["colors"], 4)
        self.first, self.same = welded(store.rows(table["faces"]["player"]["points"]), self.inside)
        mark = landmarks(self.one, table, store)
        self.pupil, self.mouth, self.under, self.root = mark["pupil"], mark["mouth"], mark["under"], mark["root"]

    def mix(self, other, share):
        """Same corners in every head: a share of another one is again a natural head."""
        pairs = [(self.one, other), (self.one["eyes"], other["eyes"])] + [(v, other["shapes"][k]) for k, v in self.one["shapes"].items()]
        for mine, its in pairs:
            mine["points"] = self.store.add([tuple(a + (b - a) * share for a, b in zip(p, q)) for p, q in zip(self.store.rows(mine["points"]), self.store.rows(its["points"]))])

    def fill_cheeks(self):
        """Only outwards and only between cheekbone, mouth and jaw: the bones stay as they are."""
        store, one = self.store, self.one
        rest = store.rows(one["points"])
        share = CHEEK_FILL["woman" if self.how["lash"] > 0.0014 else "man"]
        share += (SOFT_CHEEKS - share) * self.degree
        skin = [(abs(rest[i][0]), rest[i][1] - self.pupil[1], rest[i][2]) for i in self.first if not self.inside[i] and self.ears[i] < 0.02]

        def outline(up, z):
            """How far the face reaches to the side here."""
            found = [(x, math.exp(-((y - up) / 0.004) ** 2 - ((d - z) / 0.007) ** 2)) for x, y, d in skin if abs(y - up) < 0.009 and abs(d - z) < 0.015 and x > 0.02]
            whole = sum(w for _, w in found)
            return sum(x * w for x, w in found) / whole if whole > 0.05 else None

        top, low = CHEEK_LINE
        lift = []
        for i in self.first:
            x, up, z = abs(rest[i][0]), rest[i][1] - self.pupil[1], rest[i][2]
            here = smooth(0.026, 0.036, x) * smooth(top, top - 0.010, up) * smooth(low, low + 0.012, up) * smooth(0.016, 0.000, z) * smooth(-0.082, -0.062, z)
            far = 0.0
            if here > 0.0 and not self.inside[i] and self.ears[i] < 0.02:
                a, b, now = outline(top, z), outline(low, z), outline(up, z)
                if a and b and now:
                    t = (top - up) / (top - low)
                    far = min(max(a + (b - a) * t + CHEEK_BEND * 4.0 * t * (1.0 - t) - now, 0.0), CHEEK_MOST) * here * share
            lift.append(far)
        for _ in range(CHEEK_ROUNDS):
            lift = [0.5 * v + 0.5 * sum(lift[b] for b in self.beside[k]) / max(len(self.beside[k]), 1) for k, v in enumerate(lift)]
        for where in [one] + list(one["shapes"].values()):
            where["points"] = store.add([(p[0] + math.copysign(lift[k], p[0]), p[1], p[2]) for p, k in zip(store.rows(where["points"]), self.same)])

    def longer_neck(self):
        """The cut edge goes down into the collar, or one looks into the neck."""
        rest, sides = self.store.rows(self.one["points"]), {}
        for t in self.order:
            a, b, c = (self.same[i] for i in t)
            for pair in ((a, b), (b, c), (c, a)):
                sides[tuple(sorted(pair))] = sides.get(tuple(sorted(pair)), 0) + 1
        edge = {k for pair, n in sides.items() if n == 1 for k in pair if rest[self.first[k]][1] < self.pupil[1] - NECK_EDGE}
        down = [min(self.pupil[1] - NECK_END - rest[self.first[k]][1], 0.0) if k in edge else 0.0 for k in self.same]
        for where in [self.one] + list(self.one["shapes"].values()):
            where["points"] = self.store.add([(p[0], p[1] + d, p[2]) for p, d in zip(self.store.rows(where["points"]), down)])

    def ball_front(self):
        """The front of the right ball as a fine cloud of points."""
        points = self.store.rows(self.one["eyes"]["points"])
        cloud = []
        for t in self.store.rows(self.table["eyes"]["order"]):
            a, b, c = (points[i] for i in t)
            if min(a[0], b[0], c[0]) <= 0.0 or max(a[2], b[2], c[2]) > self.tip[2] + self.half:
                continue
            for i in range(5):
                for j in range(5 - i):
                    u, v = i / 4, j / 4
                    cloud.append(tuple(a[n] * (1 - u - v) + b[n] * u + c[n] * v for n in range(3)))
        return cloud

    def closed_smile(self):
        """The shape "joy": closed lids whose line is a small arch."""
        store, one = self.store, self.one
        shut = store.rows(one["shapes"]["blink"]["points"])
        middle, wide = self.lid_line(shut)
        rim = [shut[i] for k, i in enumerate(self.first) if self.row[k] == LID and shut[i][0] > 0.0]
        ball = self.ball_front()
        line = curve([(p[0] - middle, p[1]) for p in rim], 4)
        how_wide = 1.0 + 0.5 * self.degree
        arched = []
        for k, p in zip(self.same, shut):
            aside = abs(p[0]) - middle
            far = min(abs(aside) / wide, 1.0)
            if p[2] > -0.04 or far >= 1.0:
                arched.append(p)
                continue
            off = p[1] - line(aside)
            rise = JOY * (1.0 + SOFT_JOY * self.degree) * (1.0 - far ** 2) * math.exp(-(max(abs(off) - 0.002, 0.0) / (JOY_SOFT * how_wide)) ** 2)
            # The edges of both lids meet and overlap a little.
            rise += (-0.0005 if off > 0.0 else 0.0005) * smooth(1.0, 0.8, far) if self.row[k] <= LID else 0.0
            y, z = p[1] + rise, p[2]
            if self.row[k] >= LID and abs(off) < LID_LIES * how_wide:
                # The skin lies on the ball at its new height.
                near = min(ball, key=lambda q: (q[0] - abs(p[0])) ** 2 + (q[1] - y) ** 2)
                z = min(z, near[2] - LID_OVER * smooth(LID_LIES * how_wide, LID_LIES * 0.6, abs(off)) * smooth(1.0, 0.85, far))
            arched.append((p[0], y, z))
        if self.degree > 0.0:
            arched = self.open_smile(arched, ball)
        one["shapes"]["joy"]["points"] = store.add(arched)

    def open_smile(self, arched, ball):
        """Eyes that smile and stay open: the lower lid comes up, the upper one hardly moves."""
        rest = self.store.rows(self.one["points"])
        middle, wide = self.lid_line(rest)
        result = []
        for k, p, q in zip(self.same, rest, arched):
            up = p[1] > self.lid_corner(abs(p[0]), middle, wide)
            share = SOFT_JOY_LIDS[1 if up else 0]
            a = tuple(x + (y - x) * share for x, y in zip(p, q))
            if self.row[k] >= LID and p[2] < -0.04 and abs(abs(p[0]) - middle) < wide and math.dist(p, q) > 0.0004:
                near = min(ball, key=lambda b: (b[0] - abs(a[0])) ** 2 + (b[1] - a[1]) ** 2)
                a = (a[0], a[1], min(a[2], near[2] - LID_OVER * smooth(0.010, 0.004, math.hypot(near[0] - abs(a[0]), near[1] - a[1])) * 0.6 if math.hypot(near[0] - abs(a[0]), near[1] - a[1]) < 0.003 else a[2]))
            result.append(a)
        return result

    def hide_ball(self):
        """What lies behind the lids goes back, or it would shine through them."""
        moved = []
        for p in self.store.rows(self.one["eyes"]["points"]):
            dx, dy = self.place(p)
            moved.append((p[0], p[1], p[2] + BALL_BACK[0] * smooth(BALL_BACK[1], BALL_BACK[2], math.hypot(dx / OPEN[0], dy / OPEN[1]) / self.how["eyes"])))
        self.one["eyes"]["points"] = self.store.add(moved)

    def make(self):
        one, store, how = self.one, self.store, self.how
        self.measure_socket()
        calm = self.smoothed()
        for where in [one] + list(one["shapes"].values()):
            where["points"] = store.add([plus(self.warp(p), c) for p, c in zip(store.rows(where["points"]), calm)])
        one["eyes"]["points"] = store.add([self.eye(p, 1.0) for p in store.rows(one["eyes"]["points"])])
        self.finer = None
        if self.fine:
            self.make_finer()
        self.soft_moves()
        if NATURAL and self.degree > 0.0:
            self.close_lips()
        self.small_smile()
        self.soften_lids()
        if NATURAL:
            self.longer_neck()
            self.fill_cheeks()
            self.hide_ball()
            self.closed_smile()
        else:
            self.socket()
        self.even_points = store.rows(one["points"])
        self.mouth_at, self.nose_low = self.mark((0.0, self.mouth, -0.10))[1], self.mark(self.under)[1] - self.pupil[1]
        for where in [one] + list(one["shapes"].values()):
            where["normals"] = store.add(self.even(normals_of(store.rows(where["points"]), self.order, self.same)))
        # The shader knows an eye of real size.
        pupil = self.eye(self.pupil, 1.0)
        if not NATURAL:
            one["opening"] = [v / how["eyes"] for v in seen_eye(one, self.table, store, pupil)[:4]]
        self.points = store.rows(one["points"])
        self.lip_place = self.lips()
        one["uvs"] = store.add(self.lip_place)
        # Hair is laid from corner to corner: its colour on the skin must come from the same head.
        combed = self.combed() if NATURAL else self.points
        one["colors"] = store.add([((0.9 * grown(b, EYE[1], min(how["hairline"], TONE_LOW)) + 0.1 * smooth(0.080, 0.088, b[1] - EYE[1])) * (1.0 - min(e * 5.0, 1.0)), c[1] * smooth(-0.015, -0.070, p[1] - self.pupil[1]), self.warmth(p, e), c[3] * self.shade(p)) for p, b, e, c in zip(self.points, combed, self.ears, self.colors)])
        one["painted"] = 1
        one["hair_scale"] = [1.0, 1.0, 1.0]
        self.draw_lines(pupil)
        self.teeth()
        self.skull = [self.points[i] for i in self.first]
        one["skull"] = store.add(self.skull)
        return one

    def make_finer(self):
        """Handsome proportions, see beauty.py; every expression goes along."""
        store, one = self.store, self.one
        rest = store.rows(one["points"])
        middle = [p for p, i in zip(rest, self.inside) if not i and abs(p[0]) < 0.002 and p[2] < -0.060]
        chin = min(p[1] for p in middle) - self.pupil[1]
        finer = beauty.Beauty(self.fine, self.tip, self.warp(self.under)[1] - self.pupil[1], self.warp((0.0, self.mouth, -0.10))[1] - self.pupil[1], chin)
        for where in [one] + list(one["shapes"].values()):
            where["points"] = store.add([finer.moved(r, p) for r, p in zip(rest, store.rows(where["points"]))])
        self.finer = finer

    def mark(self, p):
        """Where a place of the natural head lies on the finished one."""
        p = self.warp(p)
        return plus(p, self.finer.push(p)) if self.finer else p

    def smoothed(self):
        """How every corner moves so that folds and pores of the form go and the large shapes stay."""
        count = len(self.first)
        beside, sides = [set() for _ in range(count)], {}
        for t in self.order:
            a, b, c = (self.same[i] for i in t)
            for u, v in ((a, b), (b, c), (c, a)):
                if u != v:
                    beside[u].add(v)
                    beside[v].add(u)
                    sides[(min(u, v), max(u, v))] = sides.get((min(u, v), max(u, v)), 0) + 1
        edge = {i for pair, n in sides.items() if n == 1 for i in pair}
        # The skin ends in the pocket behind the lids; row LID counted from there is the edge that closes.
        pocket = {k for k in edge if self.points[self.first[k]][2] < -0.04 and math.hypot(*self.place(self.warp(self.points[self.first[k]]))) < 0.030}
        self.row = [0 if k in pocket else None for k in range(count)]
        while pocket and max(self.row[k] for k in pocket) < 40:
            pocket = {b for k in pocket for b in beside[k] if self.row[b] is None}
            for k in pocket:
                self.row[k] = 1 + min(self.row[b] for b in beside[k] if self.row[b] is not None)
        self.row = [99 if r is None else r for r in self.row]
        start = [self.warp(self.points[i]) for i in self.first]
        mouth = self.warp((0.0, self.mouth, -0.10))[1]
        under = self.warp(self.under)[1] - self.pupil[1]
        much, nose, bags = [], [], []
        for k, p in enumerate(start):
            i, up = self.first[k], p[1] - self.pupil[1]
            free = smooth(0.0158, 0.0215 if up < 0.0 else 0.0290, math.hypot(abs(p[0]) - self.pupil[0], up))
            free *= 0.15 + 0.85 * smooth(0.016, 0.034, math.hypot(p[0] * 0.8, p[1] - mouth)) if p[2] < -0.03 else 1.0
            free *= 0.0 if k in edge or self.inside[i] else 1.0 - 0.85 * min(self.ears[i] * 3.0, 1.0)
            # The tip of the nose would melt away.
            tip = smooth(0.020, 0.008, abs(p[0])) * smooth(under - 0.006, under + 0.002, up) * smooth(under + 0.034, under + 0.022, up) * smooth(-0.07, -0.09, p[2])
            free *= 1.0 - 0.8 * tip
            much.append(free)
            nose.append(free * smooth(0.024, 0.012, abs(p[0])) * smooth(under - 0.008, under + 0.002, up) * smooth(0.0, -0.012, up) * smooth(-0.06, -0.08, p[2]))
            away = math.hypot(abs(p[0]) - self.pupil[0], up)
            # No bags below the eye and no creases beside the root of the nose; above it a hint of the fold stays.
            wide = self.how["eyes"]
            rim = math.hypot((abs(p[0]) - self.pupil[0]) / (0.0150 * wide), up / (0.0078 * wide))
            low = smooth(0.002, -0.003, up)
            calm = smooth(1.08, 1.45, rim) * low + 0.45 * smooth(1.35, 1.9, rim) * (1.0 - low)
            calm *= smooth(0.056, 0.036, away) * (0.30 + 0.70 * smooth(0.002, 0.009, abs(p[0])))
            bags.append(0.0 if k in edge or self.inside[i] or p[2] > -0.02 else calm)
        now, rounds = list(start), self.how["rounds"]
        for turn in range(rounds * 2 + (0 if NATURAL else NOSE_ROUNDS + BAG_ROUNDS)):
            share = 0.5 if turn % 2 == 0 or turn >= rounds * 2 else -0.52
            weight = much if turn < rounds * 2 else nose if turn < rounds * 2 + (0 if NATURAL else NOSE_ROUNDS) else bags
            now = [p if not weight[k] or not beside[k] else tuple(p[j] + share * weight[k] * (sum(now[b][j] for b in beside[k]) / len(beside[k]) - p[j]) for j in range(3)) for k, p in enumerate(now)]
        self.beside, self.free = beside, much
        if NATURAL and self.degree > 0.0:
            # Not where hair grows, less at the chin and along the jaw, all of it round the eye.
            plain = [max(w, b) * smooth(0.020, -0.015, p[2]) * smooth(0.055, 0.032, p[1] - self.pupil[1]) for w, b, p in zip(much, bags, start)]
            plain = [w * (1.0 - (1.0 - SOFT_PLAIN_CHIN) * smooth(0.040, 0.026, abs(p[0])) * smooth(-0.078, -0.090, p[1] - self.pupil[1]) * smooth(-0.045, -0.065, p[2])) for w, p in zip(plain, start)]
            plain = [w * (1.0 - (1.0 - SOFT_PLAIN_NOSE) * smooth(0.015, 0.009, abs(p[0])) * smooth(under - 0.008, under + 0.002, p[1] - self.pupil[1]) * smooth(under + 0.030, under + 0.016, p[1] - self.pupil[1])) for w, p in zip(plain, start)]
            now = [tuple(a + (b - a) * smooth(0.020, -0.015, p[2]) * smooth(0.055, 0.032, p[1] - self.pupil[1]) for a, b in zip(p, q)) for p, q in zip(start, now)]
            for _ in range(SOFT_PLAIN):
                now = [p if not plain[k] or not beside[k] else tuple(p[j] + 0.5 * plain[k] * (sum(now[b][j] for b in beside[k]) / len(beside[k]) - p[j]) for j in range(3)) for k, p in enumerate(now)]
            neck = [0.0 if k in edge or self.inside[self.first[k]] else smooth(SOFT_NECK_FROM[0], SOFT_NECK_FROM[1], p[1] - self.pupil[1]) * (1.0 - 0.75 * smooth(-0.050, -0.066, p[2]) * smooth(-0.120, -0.112, p[1] - self.pupil[1])) for k, p in enumerate(start)]
            for _ in range(SOFT_NECK):
                now = [p if not neck[k] or not beside[k] else tuple(p[j] + 0.5 * neck[k] * (sum(now[b][j] for b in beside[k]) / len(beside[k]) - p[j]) for j in range(3)) for k, p in enumerate(now)]
            tucked = [smooth(-0.090, -0.106, p[1] - self.pupil[1]) * smooth(-0.150, -0.128, p[1] - self.pupil[1]) * smooth(-0.078, -0.062, p[2]) * smooth(0.030, -0.005, p[2]) for p in now]
            now = [(p[0], p[1] + SOFT_JAW[0] * t, p[2] + SOFT_JAW[1] * t) if not self.inside[self.first[k]] else p for k, (p, t) in enumerate(zip(now, tucked))]
        used = 1.0 if not NATURAL else self.degree * (SOFT_SKIN_OLD if "old" in self.name else SOFT_SKIN)
        return [tuple(c * used for c in sub(now[k], start[k])) for k in self.same]

    def close_lips(self):
        """The edges of both lips meet in one calm line; the skin around goes along."""
        rest = self.store.rows(self.one["points"])
        lining = {tuple(round(c, 5) for c in p) for p, i in zip(rest, self.inside) if i}
        rim = [k for k, i in enumerate(self.first) if rest[i][2] < -0.04 and tuple(round(c, 5) for c in rest[i]) in lining and any(not self.inside[j] for j in self.at(rest, i))]
        far = max(abs(rest[self.first[k]][0]) for k in rim)
        middle = [rest[self.first[k]][1] for k in rim if abs(rest[self.first[k]][0]) < 0.0015]
        corner = [rest[self.first[k]][1] for k in rim if abs(rest[self.first[k]][0]) > 0.95 * far]
        middle, corner = (min(middle) + max(middle)) / 2, sum(corner) / len(corner)
        rise = [0.0] * len(self.first)
        for k in rim:
            x, y, _ = rest[self.first[k]]
            rise[k] = (middle + (corner - middle) * (x / far) ** 2 - y) * min(self.degree * 3.0, 1.0)
        held = set(rim)
        for _ in range(24):
            rise = [v if k in held or not self.beside[k] else LIPS_ALONG * sum(rise[b] for b in self.beside[k]) / len(self.beside[k]) for k, v in enumerate(rise)]
        for where in [self.one] + list(self.one["shapes"].values()):
            where["points"] = self.store.add([(p[0], p[1] + rise[k], p[2]) for p, k in zip(self.store.rows(where["points"]), self.same)])

    def at(self, points, i):
        """All corners at the place of corner i."""
        if not hasattr(self, "places"):
            self.places = {}
            for j, p in enumerate(points):
                self.places.setdefault(tuple(round(c, 5) for c in p), []).append(j)
        return self.places[tuple(round(c, 5) for c in points[i])]

    def soft_moves(self):
        """Expressions without the creases of real skin: what moves is smoothed, lids and lips stay exact."""
        store, one = self.store, self.one
        rest = store.rows(one["points"])
        for name, where in one["shapes"].items():
            there = store.rows(where["points"])
            move = [sub(there[i], rest[i]) for i in self.first]
            for _ in range(MOVE_ROUNDS):
                move = [m if not self.free[k] or not self.beside[k] else tuple(m[j] + 0.5 * self.free[k] * (sum(move[b][j] for b in self.beside[k]) / len(self.beside[k]) - m[j]) for j in range(3)) for k, m in enumerate(move)]
            where["points"] = store.add([plus(p, move[k]) for p, k in zip(rest, self.same)])

    def small_smile(self):
        """Mouth: corners a little up, closed. Eyes: the shape "joy", laid by socket() or closed_smile()."""
        store, one = self.store, self.one
        middle = self.mark((0.0, self.mouth, -0.10))[1]
        self.half_mouth = max(abs(p[0]) for p, c in zip(store.rows(one["points"]), self.colors) if c[2] > 0.45 and p[2] < -0.04)

        def smiling(p):
            if p[2] > -0.02:
                return p
            x, side = abs(p[0]), math.copysign(1.0, p[0])
            corner = math.exp(-((x - self.half_mouth) / 0.0115) ** 2 - ((p[1] - middle) / 0.0125) ** 2)
            if self.degree > 0.0:
                # One calm bow from corner to corner, no kink in the middle.
                far = x / self.half_mouth
                bow = far ** SMILE_ROUND if far < 1.0 else math.exp(-((x - self.half_mouth) / 0.0130) ** 2)
                corner += self.degree / 0.66 * ((1.0 + SOFT_SMILE) * bow * math.exp(-((p[1] - middle) / 0.0150) ** 2) - corner)
            far = x / self.half_mouth
            low = smooth(middle, middle - 0.003, p[1]) * math.exp(-((p[1] - middle + 0.006) / 0.008) ** 2)
            round_low = low * (SMILE_LOW[0] * math.exp(-(far / 0.30) ** 2) - SMILE_LOW[1] * math.exp(-((far - 0.58) / 0.24) ** 2))
            cheek = math.exp(-((x - 0.040) / 0.015) ** 2 - ((p[1] - self.pupil[1] + 0.032) / 0.014) ** 2)
            return p[0] + side * SMILE[0] * corner, p[1] + SMILE[1] * corner + round_low + SMILE_CHEEK[0] * cheek, p[2] - SMILE[2] * corner - SMILE_CHEEK[1] * cheek

        one["shapes"]["smile"]["points"] = store.add([smiling(p) for p in store.rows(one["points"])])

        def brows(p, side):
            """Share of the brows at this place: inner and outer half."""
            x, up = p[0] * side, p[1] - self.pupil[1]
            much = math.exp(-((up - 0.0205) / 0.012) ** 2) * smooth(-0.03, -0.06, p[2]) * smooth(0.064, 0.046, x) if x > 0.0 else 0.0
            inner = smooth(0.036, 0.014, x)
            return much * inner, much * (1.0 - inner)

        def moved(p, how):
            y = x = 0.0
            for side in (1.0, -1.0):
                inner, outer = brows(p, side)
                sort = how if how != "doubt" else ("raise" if side > 0.0 else "frown")
                if sort == "raise":
                    y += RAISE * (inner + outer)
                elif sort == "frown":
                    y += 0.12 * FROWN[1] * outer - FROWN[1] * inner
                    x -= side * FROWN[0] * inner
                else:
                    y += SORROW[0] * inner - SORROW[1] * outer
            return p[0] + x * min(abs(p[0]) / 0.004, 1.0), p[1] + y, p[2]

        for name in ("raise", "frown", "sad", "doubt"):
            one["shapes"][name] = dict(one["shapes"]["raise" if name == "doubt" else name], points=store.add([moved(p, name) for p in store.rows(one["points"])]))
        one["shapes"]["joy"] = dict(one["shapes"]["blink"], points=one["points"])

    def even(self, normals):
        """Normals that make the light calm: those of an egg, but true at nose, jaw and ear."""
        result = []
        light = NATURAL_LIGHT_SOFT if self.soft else NATURAL_LIGHT
        light += (SOFT_LIGHT - light) * self.degree
        if self.fine:
            light = self.fine["light"]
        for n, p, ear, inside in zip(normals, self.even_points, self.ears, self.inside):
            up, x = p[1] - self.pupil[1], abs(p[0])
            much = (EVEN_LIGHT if not NATURAL else light) * smooth(-0.128, -0.092, up) * smooth(0.060, 0.000, p[2]) * (1.0 - min(ear * 3.0, 1.0)) * (0.0 if inside else 1.0)
            nose = smooth(0.021, 0.011, x) * smooth(self.nose_low - 0.007, self.nose_low, up) * smooth(0.006, -0.012, up)
            lips = math.exp(-((x / 0.026) ** 4) - ((p[1] - self.mouth_at) / 0.010) ** 4)
            much *= (1.0 - 0.95 * nose) * (1.0 - 0.45 * lips)
            egg = unit((p[0] / EGG[0] ** 2, (up - EGG_MIDDLE[0]) / EGG[1] ** 2, (p[2] - EGG_MIDDLE[1]) / EGG[2] ** 2))
            result.append(unit(tuple(a + (b - a) * much for a, b in zip(n, egg))))
        return result

    def measure_socket(self):
        """The enlarged ball that the lids follow at first."""
        store, one = self.store, self.one
        ball = [self.eye(p, 1.0) for p in store.rows(one["eyes"]["points"]) if p[0] > 0]
        self.tip = tip = min(ball, key=lambda p: p[2])
        self.half = max(max(p[k] for p in ball) - min(p[k] for p in ball) for k in (0, 1)) / 2
    def place(self, p):
        return abs(p[0]) - self.tip[0], p[1] - self.tip[1]

    def ball(self, dx, dy):
        return self.tip[2] + self.half - math.sqrt(self.half ** 2 - min(dx * dx + dy * dy, (0.93 * self.half) ** 2))

    def find_bone(self):
        """The lines of brow and cheekbone across the face, from the smoothed skin."""
        points = [p for p, i in zip(self.store.rows(self.one["points"]), self.inside) if not i and p[2] < -0.03]

        def across(low, high, first, last, degree):
            found = []
            for k in range(int(first * 500), int(last * 500) + 1):
                here = [p[2] for p in points if abs(abs(p[0]) - k * 0.002) < 0.0025 and low < p[1] - self.tip[1] < high]
                if here:
                    found.append((k * 0.002 - 0.030, min(here)))
            fit = curve(found, degree)
            low, high = found[0][0], found[-1][0]
            slope = (fit(low + 0.002) - fit(low)) / 0.002, (fit(high) - fit(high - 0.002)) / 0.002
            return lambda x: fit(low) + slope[0] * (x - low) if x < low else fit(high) + slope[1] * (x - high) if x > high else fit(x)

        self.over, self.beneath = across(0.0165, 0.0235, 0.006, 0.054, 4), across(-0.030, -0.023, 0.020, 0.054, 3)

    def rim(self, dx, dy):
        return RIM[0] * math.exp(-((dx - RIM[1]) / RIM[3]) ** 2 - ((dy - RIM[2]) / RIM[4]) ** 2)

    def bone(self, dx, dy):
        """The face as it would be without a hollow for the eye."""
        x = dx + self.tip[0] - 0.030
        t = min(max((dy + 0.0265) / 0.0465, -0.2), 1.2)
        return self.beneath(x) + (self.over(x) - self.beneath(x)) * t - self.rim(dx, dy)

    def opening(self, dx, dy):
        """1 = edge of the open eye, 2 = end of the hollow."""
        wide = self.how["eyes"]
        a, b = OPEN[0] * wide - (CORNER_IN if dx > 0.0 else 0.0), OPEN[1] * wide * (1.0 + ROUNDER)
        inner = math.hypot(dx / a, dy / b)
        if inner <= 1.0:
            return inner
        outer = math.hypot(dx / (SOCKET[0] if dx > 0 else SOCKET[1]), dy / (SOCKET[2] if dy > 0 else SOCKET[3]))
        return 1.0 + (inner - 1.0) / max(inner - outer, 1e-6) if outer < 1.0 else 2.0

    def depth(self, dx):
        return self.how["deep"] * (1.0 - self.how["flat"] * (smooth(0.002, 0.014, dx) - smooth(-0.002, -0.015, dx)))

    def bowl(self, dx, dy):
        """The surface of the eye."""
        return self.bone(dx, dy) + self.depth(dx) - DOME * max(1.0 - self.opening(dx, dy) ** 2, 0.0)

    def skin(self, dx, dy):
        """Lids, hollow and bone as one calm surface."""
        e = self.opening(dx, dy)
        if e <= 1.0:
            return self.bowl(dx, dy) - LID_THICK
        z = self.bone(dx, dy) + (self.depth(dx) - LID_THICK) * smooth(2.0, 1.0, e)
        edge = OPEN[1] * self.how["eyes"] * math.sqrt(max(1.0 - (dx / (0.0175 * self.how["eyes"])) ** 2, 0.0))
        return z + FOLD[1] * math.exp(-((dy - edge - FOLD[0]) / FOLD[2]) ** 2) * smooth(1.0, 0.6, abs(dx) / (0.0165 * self.how["eyes"]))

    def socket(self):
        """Lays the eye and all skin around it onto these surfaces, in every expression."""
        store, one, wide = self.store, self.one, self.how["eyes"]
        self.find_bone()

        def reach(p):
            dx, dy = self.place(p)
            return math.hypot(dx / (SOCKET[0] if dx > 0 else SOCKET[1]), dy / (SOCKET[2] if dy > 0 else SOCKET[3]))

        # The sheet of skin between the edge of the lids and the bone is spread evenly: real lids lie in folds.
        rest = store.rows(one["points"])
        loose = [k for k, i in enumerate(self.first) if self.row[k] > LID and not self.inside[i] and rest[i][2] < -0.02 and reach(rest[i]) < 1.35]

        seam = [k for k, i in enumerate(self.first) if LID + 3 < self.row[k] < 99 and not self.inside[i] and rest[i][2] < -0.02 and reach(rest[i]) < 1.9 and -0.021 < self.place(rest[i])[0] < 0.008 and -0.026 < self.place(rest[i])[1] < 0.008]
        # Only from row to row: along a row they would draw together.
        across = {k: [b for b in self.beside[k] if self.row[b] != self.row[k]] for k in loose}

        edge = [k for k, r in enumerate(self.row) if r <= LID and abs(rest[self.first[k]][0]) > 0.0]
        middle, wide = self.lid_line(rest)

        def spread(points, joy=False):
            flat = [points[i][:2] for i in self.first]
            for k in edge if joy else ():
                x, y = flat[k]
                far = min(abs(abs(x) - middle) / wide, 1.0)
                between = self.lid_corner(abs(x), middle, wide)
                line, over = between + JOY * (1.0 - far ** 2), y > between
                flat[k] = (x, y + (line + (-0.0004 if over else 0.0003) - y) * smooth(1.04, 0.97, far))
            for _ in range(SPREAD):
                for k in loose:
                    near = across[k]
                    flat[k] = tuple(sum(flat[b][j] for b in near) / len(near) for j in (0, 1))
            return [(*flat[k], p[2]) for k, p in zip(self.same, points)]

        def laid(p, back):
            if p[2] > -0.02:
                return p
            dx, dy = self.place(p)
            far = reach(p)
            # The side of the nose stays as it is.
            much = smooth(1.45, 1.0, far) * (1.0 - smooth(-0.002, -0.015, dx) * smooth(0.002, -0.014, dy))
            if back:
                return p[0], p[1], max(p[2], self.skin(dx, dy) + back * smooth(1.45, 1.2, far)) if far < 1.45 else p[2]
            return p[0], p[1], (p[2] - self.rim(dx, dy)) * (1.0 - much) + self.skin(dx, dy) * much

        behind = [0.006 if i or self.row[k] == 0 else 0.0015 * (LID - self.row[k]) if self.row[k] < LID else 0.0 for k, i in zip(self.same, self.inside)]
        for name, where in [("", one)] + list(one["shapes"].items()):
            points = [laid(p, b) for p, b in zip(spread(store.rows(where["points"]), name == "joy"), behind)]
            # The seam to the old skin, above all beside the nose, gets soft.
            deep = [points[i][2] for i in self.first]
            for _ in range(SEAM):
                for k in seam:
                    deep[k] = 0.4 * deep[k] + 0.6 * sum(deep[b] for b in self.beside[k]) / len(self.beside[k])
            where["points"] = store.add([(p[0], p[1], deep[k]) for p, k in zip(points, self.same)])
        flat = []
        for p in store.rows(one["eyes"]["points"]):
            dx, dy = self.place(p)
            # What lies behind the lids goes back, or it would shine through them.
            back = 0.014 if p[2] > self.tip[2] + self.half else 0.004 * smooth(1.35 * wide, 1.80 * wide, math.hypot(dx / OPEN[0], dy / OPEN[1]))
            flat.append((p[0], p[1], self.bowl(dx, dy) + back))
        one["eyes"]["points"] = store.add(flat)

    def lid_line(self, points):
        """Middle and half width of the open eye."""
        ring = [points[self.first[k]] for k, r in enumerate(self.row) if r == LID]
        xs = [p[0] for p in ring if p[0] > 0.0]
        self.corners = [min((p for p in ring if p[0] > 0.0), key=lambda p: p[0]), max(ring, key=lambda p: p[0])]
        return (min(xs) + max(xs)) / 2, (max(xs) - min(xs)) / 2

    def lid_corner(self, x, middle, wide):
        """Height of the line from corner to corner."""
        t = min(max((x - middle + wide) / (2 * wide), 0.0), 1.0)
        return self.corners[0][1] + (self.corners[1][1] - self.corners[0][1]) * t

    def soften_lids(self):
        """The resting face has the lids a little lower: calm, not surprised."""
        store, one = self.store, self.one
        rest, shut = store.rows(one["points"]), store.rows(one["shapes"]["blink"]["points"])
        down = [tuple(c * self.how["lids"] for c in sub(q, p)) for p, q in zip(rest, shut)]
        for name, where in [("", one)] + list(one["shapes"].items()):
            if name not in ("blink", "joy"):
                where["points"] = store.add([plus(p, d) for p, d in zip(store.rows(where["points"]), down)])

    def eye(self, p, much, lids=False):
        """Larger round the pupil, in all directions, so that lid and ball stay together."""
        side = math.copysign(1.0, p[0])
        grow = (self.how["eyes"] - 1.0) * much
        aside = abs(p[0]) - self.pupil[0]
        # The outer corner comes in, or the eye runs too far round the head; in the middle it opens a little higher.
        aside_more = aside * grow - self.how["in"] * much - (CORNER_IN * min(max(aside / 0.0133, 0.0), 1.0) * much if lids and not NATURAL else 0.0)
        if lids and not NATURAL:
            grow += ROUNDER * math.exp(-(aside / 0.009) ** 2) * much
        return (p[0] + aside_more * side, p[1] + (p[1] - self.pupil[1]) * grow, p[2] + (p[2] - self.pupil[2]) * grow)

    def warp(self, p):
        how, up = self.how, p[1] - self.pupil[1]
        if p[2] < -0.03:
            p = self.eye(p, smooth(0.031 + 0.012 * max(how["eyes"] - 1.0, 0.0), 0.016, math.hypot(abs(p[0]) - self.pupil[0], up)), True)
        x, y, z = p
        under = self.under[1] - self.pupil[1]
        front = smooth(-0.03, -0.06, z)
        nose = smooth(0.026, 0.012, abs(x)) * smooth(under - 0.010, under + 0.001, up) * smooth(0.006, -0.018, up) * front
        x *= 1.0 - (1.0 - how["nose"]) * nose
        # The tip of the nose turns up a little, the lip below follows it a little.
        y += how.get("lift", 0.0) * smooth(0.024, 0.010, abs(x)) * smooth(under - 0.014, under + 0.002, up) * smooth(-0.004, under + 0.010, up) * front
        base = self.root + (self.under[2] - self.root) * min(max(up / under, 0.0), 1.0)
        z += max(base - z, 0.0) * (1.0 - how["out"]) * nose
        mouth = smooth(0.046, 0.018, math.hypot(x, y - self.mouth)) * front
        x *= 1.0 - (1.0 - how["mouth"]) * mouth
        y += how["corner"] * smooth(0.004, 0.022, abs(x)) * mouth
        y -= up * how["short"] * smooth(-0.004, -0.030, up) * smooth(-0.190, -0.125, up) * smooth(0.075, 0.0, z)
        x *= 1.0 - (1.0 - how["jaw"]) * smooth(-0.035, -0.080, up) * smooth(-0.150, -0.110, up) * smooth(0.055, 0.02, z)
        z -= how["chin"] * math.exp(-(x / 0.020) ** 2 - ((up + 0.100) / 0.016) ** 2) * front
        if z > BACK[0]:
            flat = 0.0 if NATURAL else 1.0 - BACK[1]
            z = BACK[0] + (z - BACK[0]) * (1.0 - flat * smooth(-0.075, -0.02, up))
        # Brow bone and root of the nose.
        z -= how["ridge"] * math.exp(-((abs(x) - 0.030) / 0.026) ** 2 - ((up - 0.0205) / 0.0085) ** 2) * front
        z -= how["root"] * math.exp(-(x / 0.009) ** 2 - ((up - 0.004) / 0.012) ** 2) * front
        z -= how["tip"] * math.exp(-(x / 0.0065) ** 2 - ((up - under - 0.0125) / 0.0055) ** 2) * front
        round_cheek = math.exp(-((abs(x) - 0.044) ** 2 + (up + 0.036) ** 2) / 0.029 ** 2) * front
        x += math.copysign(how["cheek"] * 0.6 * round_cheek, x)
        z -= how["cheek"] * round_cheek
        off = y - self.mouth
        lips = how.get("full", 0.0) * math.exp(-(x / 0.019) ** 2 - (off / 0.0085) ** 2) * front
        y += 0.8 * lips * off / 0.005
        z -= lips
        # The angle of the jaw below the ear; below it the neck, slimmer and leaning ahead.
        x += math.copysign(how["angle"] * math.exp(-((up + 0.076) / 0.017) ** 2 - (z / 0.026) ** 2), x)
        neck = smooth(-0.088, -0.112, up) * smooth(-0.185, -0.150, up) * smooth(-0.078, -0.052, z)
        x *= 1.0 - (1.0 - how["neck"]) * neck
        if not NATURAL:
            z -= 0.010 * neck * smooth(0.0, 0.05, z)
        return x, y, z - (0.0 if NATURAL else EAR_AHEAD) * forward(z) * smooth(-0.135, -0.095, up)

    def combed(self):
        """The corners of the head on which the hair of this one was made."""
        if self.name in ("player", "woman_1"):
            return self.points
        name = "woman_1" if "woman" in self.name or self.name == "girl" else "player"
        return Head(self.table, self.store, name, PEOPLE[name]).points

    def warmth(self, p, ear):
        """Soft colour on cheeks, nose and ears."""
        up, x = p[1] - self.pupil[1], abs(p[0])
        cheek = CHEEK_RED * math.exp(-((x - 0.042) ** 2 + (up + 0.034) ** 2) / 0.021 ** 2) if p[2] < 0.0 else 0.0
        tip = 0.90 * math.exp(-(x ** 2 + (up - self.nose_low - 0.013) ** 2) / 0.012 ** 2) if p[2] < -0.07 else 0.0
        return min(cheek + tip + min(ear * 2.0, 1.0) * 0.85, 1.0)

    def shade(self, p):
        """Soft shadow below the jaw and below the nose, 1 = none."""
        up = p[1] - self.pupil[1]
        jaw = smooth(-0.080, -0.122, up) * smooth(-0.175, -0.120, up) * smooth(-0.085, -0.055, p[2]) * smooth(0.050, -0.030, p[2])
        nose = math.exp(-(p[0] / 0.011) ** 2 - ((up - self.nose_low - 0.001) / 0.0045) ** 2) if p[2] < -0.06 else 0.0
        # Beside the bridge a hint of shade, or the nose is lost in soft light.
        low = self.nose_low
        side = math.exp(-((abs(p[0]) - 0.0115) / 0.0045) ** 2) * smooth(-0.004, -0.016, up) * smooth(low, low + 0.010, up) if p[2] < -0.06 else 0.0
        return 1.0 - 0.50 * (NATURAL_JAW if NATURAL else 1.0) * jaw - 0.45 * nose - 0.24 * side - self.how.get("lines", 0.0) * self.lines(p, up)

    def lines(self, p, up):
        """Old faces: folds from the nose to the mouth, bags below the eyes, hollow cheeks."""
        if p[2] > -0.03:
            return 0.0
        x = abs(p[0])
        a, b = (0.0185, self.nose_low + self.pupil[1] + 0.006), (0.0330, self.middle - 0.004)
        way = (b[0] - a[0], b[1] - a[1])
        t = min(max(((x - a[0]) * way[0] + (p[1] - a[1]) * way[1]) / (way[0] ** 2 + way[1] ** 2), 0.0), 1.0)
        fold = math.exp(-(math.hypot(x - a[0] - way[0] * t, p[1] - a[1] - way[1] * t) / 0.0032) ** 2) * (1.0 - 0.5 * t)
        aside = (x - self.pupil[0]) / 0.017
        bag = math.exp(-((up + 0.0155 - 0.004 * aside ** 2) / 0.0028) ** 2) * smooth(1.2, 0.7, abs(aside))
        hollow = math.exp(-((x - 0.049) / 0.012) ** 2 - ((up + 0.050) / 0.020) ** 2)
        if self.fine and "old" in self.fine:
            # Wide and faint: a small dark one looks like a stain.
            hollow = math.exp(-((x - 0.051) / 0.020) ** 2 - ((up + 0.050) / 0.032) ** 2)
            # A few big soft folds: two across the forehead, two beside the eye. No fine wrinkles.
            wave = 0.0016 * math.cos(x / 0.012)
            forehead = sum(much * math.exp(-((up - high - wave) / 0.0034) ** 2) for high, much in ((0.0385, 0.8), (0.0520, 0.6))) * smooth(0.044, 0.026, x)
            out = x - self.pupil[0] - 0.017
            eye = sum(math.exp(-((up - at - slope * out) / 0.0024) ** 2) for at, slope in ((0.001, 0.35), (-0.005, -0.35))) * smooth(0.0, 0.004, out) * smooth(0.017, 0.007, out)
            # The fold is formed already (FOLDS); painted strongly too, its end beside the mouth looked like a stain.
            fold *= smooth(1.0, 0.55, t)
            return min(0.42 * fold + 0.62 * bag + 0.22 * hollow + 0.80 * forehead + 0.70 * eye, 1.0)
        return 0.58 * fold + 0.42 * bag + 0.32 * hollow

    def lips(self):
        """Place of every corner on the lips: across, 1 = corner of the mouth; up from the line between them, 1 = height of the upper, -1 of the lower lip."""
        # Skin and inside of the mouth meet on the line between the lips.
        inside = {tuple(round(c, 5) for c in p) for p, i in zip(self.points, self.inside) if i}
        slit = [(p[0], p[1]) for p, i in zip(self.points, self.inside) if not i and p[2] < -0.04 and tuple(round(c, 5) for c in p) in inside]
        half = max(abs(x) for x, _ in slit)
        # The line between the lips as a parabola: least squares over x * x.
        n, sx, sy = len(slit), sum(x * x for x, _ in slit), sum(y for _, y in slit)
        sxx, sxy = sum(x ** 4 for x, _ in slit), sum(x * x * y for x, y in slit)
        bend = (n * sxy - sx * sy) / (n * sxx - sx * sx)
        middle = (sy - bend * sx) / n
        self.middle = middle
        upper, lower = self.how["lips"]
        if NATURAL:
            upper, lower = upper * NATURAL_LIPS, lower * NATURAL_LIPS
        result = []
        for x, y, z in self.points:
            high = y - middle - bend * min(x * x, half * half)
            # Behind the face it only counts on, so that spots of dirt find a place there too.
            behind = 5.0 * smooth(-0.050, 0.0, z)
            result.append((x / half + math.copysign(behind, x), high / (upper if high > 0.0 else lower)))
        return result

    def draw_lines(self, pupil):
        """Upper lash line and brows as closed shapes that move with the skin below."""
        store, skin = self.store, self.points
        size = int(0.052 / STEP)
        near = [t for t in self.order if all(self.row[self.same[i]] >= LID and skin[i][2] < -0.03 and 0.0 < skin[i][0] < 0.075 and abs(skin[i][1] - pupil[1]) < 0.045 for i in t)]
        lid = deepest(skin, [i for t in self.order for i in t], pupil, STEP, size)
        ball = deepest(store.rows(self.one["eyes"]["points"]), store.read(self.table["eyes"]["order"]), pupil, STEP, size)
        top = {}
        for c in range(size):
            rows = [r for r in range(size) if ball[r][c] is not None and (lid[r][c] is None or ball[r][c] < lid[r][c])]
            if rows:
                top[(c - size // 2) * STEP] = (max(rows) + 1 - size // 2) * STEP
        xs = sorted(top)
        inner, outer = xs[1], xs[-2]
        edge = curve([(x, top[x]) for x in xs[2:-2]], 4)
        spots, uvs = [], []
        count = 18
        for i in range(count + 1):
            t = i / count
            x = inner + (outer - inner) * t
            high = edge(x)
            thick = self.how["lash"] * smooth(-0.15, 0.55, t) * smooth(1.05, 0.82, t)
            for k, v in enumerate((0.05, 0.6, 1.2) if NATURAL else (-0.45, 0.4, 1.0)):
                spots.append((x, high + thick * v))
                uvs.append((k / 2, t))
        if self.fine:
            spots, uvs, count = self.fine_lashes(edge, inner, outer)
        lash = (spots, uvs, count, 0.0016)
        high, thick, rise, fall = self.how["brow"]
        spots, uvs = [], []
        for i in range(count + 1):
            t = i / count
            x = -0.0175 + 0.0375 * t
            y = high + rise * (math.sin(min(t / 0.66, 1.0) * math.pi / 2) if t < 0.66 else 1.0) - fall * smooth(0.60, 1.05, t)
            half = 0.5 * (thick * BROW_FULL[0] + BROW_FULL[1]) * (0.70 + 0.30 * smooth(0.0, 0.25, t)) * (1.0 - 0.72 * smooth(0.45, 1.0, t)) * smooth(-0.10, 0.05, t)
            for k, v in enumerate((-1.0, 0.0, 1.0)):
                spots.append((x, y + half * v))
                uvs.append((k / 2, t))
        if self.fine:
            low = {}
            for c in range(size):
                rows = [r for r in range(size) if ball[r][c] is not None and (lid[r][c] is None or ball[r][c] < lid[r][c])]
                if rows:
                    low[(c - size // 2) * STEP] = (min(rows) - size // 2) * STEP
            # What the shader knows of the lids: how far they open above and below on their slanted axis, half the width, the middle.
            slope = math.tan(math.radians(self.fine["tilt"]))
            open_up, open_low = max(top[x] - slope * x for x in xs), max(slope * x - low[x] for x in xs if x in low)
            self.one["opening"] = [v * self.one["iris"] for v in (open_up, open_low, 0.5 * (outer - inner), 0.5 * (outer + inner))]
            spots, uvs = self.fine_brows(edge, curve([(x, low[x]) for x in xs[2:-2]], 4), inner, outer)
            count = len(spots) // 3 - 1
        brow = (spots, uvs, count, 0.0014 + 0.0008 * self.degree)
        middle, wide = self.lid_line(skin)
        upper = [i for k, i in enumerate(self.first) if self.row[k] == LID and skin[i][0] > 0.0 and skin[i][1] >= self.lid_corner(skin[i][0], middle, wide) - 0.0002]
        for what, (spots, uvs, count, off) in (("lashes", lash), ("arch", brow)):
            # The line of the lower lid holds on to the skin just below it: over the open eye there is none.
            held = [front(skin, near, pupil[0] + x, pupil[1] + y - (0.0020 if u >= 4.0 else 0.0)) for (x, y), (u, _) in zip(spots, uvs)]
            # The strips of brow, fold and lower lid follow each other: no bridge from one to the next.
            joined = [k for k in range(count) if uvs[k * 3 + 3][1] >= uvs[k * 3][1]]
            order = [i for k in joined for r in range(2) for i in (k * 3 + r, k * 3 + r + 1, k * 3 + r + 3, k * 3 + r + 1, k * 3 + r + 4, k * 3 + r + 3)]
            whole = len(spots)
            self.one[what + "_form"] = {"uvs": store.add(uvs + uvs), "order": store.add(order + [i + whole for i in order], "i")}
            rest = [blend(skin, h) for h in held]
            # The lash line follows the calm bend of the eye: the skin of the lid has steps.
            slip = [sub((pupil[0] + x, pupil[1] + y, r[2] if what == "arch" or NATURAL else self.skin(x, y)), r) for (x, y), r in zip(spots, rest)]
            for where in [self.one] + list(self.one["shapes"].values()):
                there = store.rows(where["points"])
                if what == "lashes":
                    # On the lid, however far it is closed.
                    edge = curve([(there[i][0] - pupil[0], there[i][1]) for i in upper], 4)
                    was = curve([(skin[i][0] - pupil[0], skin[i][1]) for i in upper], 4)
                    ends = (min(skin[i][0] for i in upper) - pupil[0], max(skin[i][0] for i in upper) - pupil[0])
                    at = lambda x: min(max(x, ends[0]), ends[1])
                    laid = [(x, y + edge(at(x)) - was(at(x))) for x, y in spots]
                    if NATURAL:
                        deep = curve([(there[i][0] - pupil[0], there[i][2]) for i in upper], 4)
                    right = [(pupil[0] + x, pupil[1] + y, (deep(at(x)) if NATURAL else self.skin(x, y)) - off * (1.0 if k % 3 == 1 else 0.7)) for k, (x, y) in enumerate(laid)]
                    where[what] = store.add(right + [(-x, y, z) for x, y, z in right])
                    continue
                right = [plus(plus(blend(there, h), s), (0.0, 0.0, -off * (1.0 if k % 3 == 1 else 0.7))) for k, (h, s) in enumerate(zip(held, slip))]
                where[what] = store.add(right + [(-x, y, z) for x, y, z in right])

    def fine_lashes(self, edge, inner, outer):
        """The dark line on the upper lid: thin at the nose, thicker outwards, with a small wing behind the corner."""
        spots, uvs, count = [], [], 22
        thick, wing = self.fine["lash"]
        slope = 0.75 if self.soft else 0.30
        for i in range(count + 1):
            t = i / count
            x = inner + (outer + wing - inner) * t
            past = max(x - outer, 0.0)
            high = edge(min(x, outer)) + past * slope
            full = (0.30 + 0.70 * smooth(0.05, 0.75, t)) * (smooth(1.0, 0.80, t) if wing > 0.001 else smooth(1.04, 0.90, t))
            for k, v in enumerate((-0.15, 0.5, 1.15)):
                spots.append((x, high + thick * full * v))
                uvs.append((k / 2, t))
        return spots, uvs, count

    def fine_brows(self, edge, low, inner, outer):
        """Brow, the fold over the eye and the line of the lower lid, as three strips. u + 2 = fold, u + 4 = lower lid."""
        spots, uvs, count = [], [], 20
        high, thick, rise, fall = self.fine["brow"]
        first, last = self.fine["brow_x"]
        for i in range(count + 1):
            t = i / count
            # A calm arch: up to its peak at two thirds, then down.
            y = high + rise * math.sin(min(t / 0.64, 1.0) * math.pi / 2) - fall * smooth(0.58, 1.10, t) - 0.0010 * smooth(0.25, 0.0, t)
            half = 0.5 * (thick * BROW_FULL[0] + BROW_FULL[1]) * (0.72 + 0.28 * smooth(0.0, 0.35, t)) * (1.0 - 0.70 * smooth(0.45, 1.0, t) ** 1.3)
            for k, v in enumerate((-1.0, 0.0, 1.0)):
                spots.append((first + (last - first) * t, y + half * v))
                uvs.append((k / 2, t))
        gap, much = self.fine["fold"]
        for i in range(count + 1):
            t = i / count
            x = inner + 0.001 + (outer + 0.0025 - inner) * t
            y = edge(min(x, outer)) - max(x - outer, 0.0) * 0.3 + gap * (0.55 + 0.45 * math.sin(t * math.pi)) + 0.0006 * t
            for k, v in enumerate((-1.0, 0.0, 1.0)):
                spots.append((x, y + 0.0012 * v))
                uvs.append((2.0 + k / 2, t * much))
        for i in range(count + 1):
            t = i / count
            x = inner + 0.35 * (outer - inner) + 0.65 * (outer - inner) * t
            for k, v in enumerate((-1.0, 0.0, 1.0)):
                spots.append((x, low(min(x, outer)) - 0.0004 + 0.0008 * v))
                uvs.append((4.0 + k / 2, t))
        return spots, uvs

    def teeth(self):
        """The upper teeth as one bright band that hangs from the upper lip."""
        store, one = self.store, self.one
        rest, wide_open = store.rows(one["points"]), store.rows(one["shapes"]["open"]["points"])
        lining = {tuple(round(c, 5) for c in p) for p, i in zip(rest, self.inside) if i}
        lip = [i for i, p in enumerate(rest) if not self.inside[i] and p[2] < -0.04 and tuple(round(c, 5) for c in p) in lining]
        half = max(abs(rest[i][0]) for i in lip)
        # The upper lip stays when the jaw goes down.
        lip = [i for i in lip if wide_open[i][1] - rest[i][1] > -0.0035]
        held = [min(lip, key=lambda i: abs(rest[i][0] - half * TEETH_WIDE * (2.0 * c / TEETH_ROWS - 1.0))) for c in range(TEETH_ROWS + 1)]
        order = [i for c in range(TEETH_ROWS) for r in range(2) for i in (c * 3 + r, c * 3 + r + 3, c * 3 + r + 1, c * 3 + r + 1, c * 3 + r + 3, c * 3 + r + 4)]
        # The lower lip carries the tongue; it lies hidden while the mouth is closed.
        wide, deep = TONGUE_GRID
        base = (TEETH_ROWS + 1) * 3
        low = min((i for i in range(len(rest)) if not self.inside[i] and rest[i][2] < -0.04 and tuple(round(c, 5) for c in rest[i]) in lining and wide_open[i][1] - rest[i][1] < -0.0035), key=lambda i: abs(rest[i][0]))
        for r in range(deep):
            for c in range(wide):
                a = base + r * (wide + 1) + c
                order += [a, a + 1, a + wide + 1, a + 1, a + wide + 2, a + wide + 1]
        one["teeth_form"] = {"order": store.add(order, "i"), "tongue": base}
        for where in [one] + list(one["shapes"].values()):
            there, band = store.rows(where["points"]), []
            spots = [there[i] for i in held]
            for _ in range(3):
                spots = [spots[0]] + [tuple((a + 2 * b + c) / 4 for a, b, c in zip(spots[k - 1], spots[k], spots[k + 1])) for k in range(1, TEETH_ROWS)] + [spots[-1]]
            for c, p in enumerate(spots):
                high = TEETH_HIGH * (1.0 - 0.55 * (2.0 * c / TEETH_ROWS - 1.0) ** 2)
                band += [(p[0], p[1] + 0.0015 - (high + 0.0015) * r / 2, p[2] + TEETH_BACK) for r in range(3)]
            lip_low = there[low]
            for r in range(deep + 1):
                v = r / deep
                for c in range(wide + 1):
                    u = 2.0 * c / wide - 1.0
                    round_ahead = math.sqrt(max(1.0 - (1.0 - min(v / 0.35, 1.0)) ** 2, 0.0))
                    band.append((half * TONGUE[0] * u * (0.55 + 0.45 * round_ahead), lip_low[1] - TONGUE[3] - 0.006 * (1.0 - round_ahead) + TONGUE[4] * v ** 1.5 - 0.0030 * u * u - 0.0012 * math.exp(-(u / 0.16) ** 2) * smooth(0.0, 0.4, v), lip_low[2] + TONGUE[2] + TONGUE[1] * v + 0.004 * u * u))
            where["teeth"] = store.add(band)

    def scalp(self):
        ear = {self.same[i] for i, e in enumerate(self.ears) if e > 0.0}
        triangles = [tuple(self.same[i] for i in t) for t in self.order if not any(self.inside[i] for i in t)]
        triangles = [t for t in triangles if len(set(t)) == 3 and not ear.intersection(t)]
        scalp = Scalp(self.skull, normals_of(self.skull, triangles), triangles, EYE[1])
        scalp.low = self.how["hairline"]
        return scalp


def curve(places, degree):
    """The polynomial that lies closest to some places (x, y)."""
    wide = max(abs(x) for x, _ in places)
    rows = [[sum((x / wide) ** (i + j) for x, _ in places) for j in range(degree + 1)] + [sum(y * (x / wide) ** i for x, y in places)] for i in range(degree + 1)]
    for i in range(degree + 1):
        best = max(range(i, degree + 1), key=lambda r: abs(rows[r][i]))
        rows[i], rows[best] = rows[best], rows[i]
        for r in range(degree + 1):
            if r != i:
                f = rows[r][i] / rows[i][i]
                rows[r] = [a - f * b for a, b in zip(rows[r], rows[i])]
    shares = [rows[i][-1] / rows[i][i] for i in range(degree + 1)]
    return lambda x: sum(s * (x / wide) ** i for i, s in enumerate(shares))


def front(points, triangles, x, y):
    """Triangle one sees at this place from the front and the shares of its corners."""
    best = None
    for t in triangles:
        a, b, c = (points[i] for i in t)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-12:
            continue
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
        out = max(-v, -w, v + w - 1.0, 0.0)
        z = a[2] + (b[2] - a[2]) * v + (c[2] - a[2]) * w
        if out < 1e-6 and (best is None or best[0] > 0 or z < best[1]) or out > 0 and (best is None or out < best[0]):
            v, w = min(max(v, 0.0), 1.0), min(max(w, 0.0), 1.0)
            best = (0 if out < 1e-6 else out, z, t, (max(1.0 - v - w, 0.0), v, w))
    return best[2], best[3]


def blend(points, held):
    ids, shares = held
    return tuple(sum(points[i][k] * s for i, s in zip(ids, shares)) for k in range(3))
