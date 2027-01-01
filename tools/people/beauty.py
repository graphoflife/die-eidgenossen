"""The last step of the form: handsome proportions. Lengths of nose, lip and chin, one calm line of the profile, cheekbones and jaw,
the slant of the eyes. All heights are metres over the pupil (below it negative), on the head as it was before this step."""
import math

# heights: where nose base, mouth and chin go, by so much. line: the profile, (height, further back), negative = ahead.
# broad: (height, depth, how high, how deep, further out) for cheekbones, jaw and chin at both sides.
# tilt: outer corner of the eye up, degrees. in: eyes closer together. lids: below 0 opens wider. size: added to the size of the eyes.
# brow: height over the pupil, thickness, rise to the peak, fall at its end; brow_x: where it begins and ends beside the pupil.
# lips: height of the upper and the lower one; mouth: broader by this share; corner: its corners up; bridge: half width of the profile line
# on the nose; wings: of the nose, wider by this share; hairline: so much lower, negative = higher.
# lash: thickness and length of the wing behind the outer corner; fold: height of the crease over the lashes and its strength.
# light: how much of the egg is left in the light, 0 = every bone shows.
MAN = {"heights": {"base": -0.0035, "mouth": 0.0000, "chin": -0.0036},
       "line": [(0.030, 0.0), (0.018, -0.0018), (0.004, -0.0004), (-0.010, -0.0040), (-0.020, -0.0022), (-0.029, 0.0002), (-0.037, 0.0012), (-0.0447, -0.0008), (-0.060, 0.0004), (-0.076, 0.0), (-0.084, 0.0008), (-0.096, -0.0030), (-0.106, -0.0030), (-0.116, 0.0)],
       "broad": [(-0.020, -0.058, 0.013, 0.026, 0.0028), (-0.052, -0.050, 0.013, 0.024, -0.0030), (-0.080, -0.012, 0.016, 0.032, 0.0056), (-0.102, -0.066, 0.011, 0.024, 0.0054)],
       "tilt": 3.2, "in": 0.0010, "lids": -0.03, "size": 0.06, "brow": (0.0154, 0.0070, 0.0016, 0.0030), "brow_x": (-0.0178, 0.0238), "lips": (0.0044, 0.0068), "mouth": -0.03,
       "hairline": -0.004, "lash": (0.0022, 0.0008), "fold": (0.0036, 0.8), "corner": 0.0012, "bridge": 0.0068, "wings": -0.10, "light": 0.42}
WOMAN = {"heights": {"base": -0.0085, "mouth": -0.0020, "chin": -0.0065},
         "line": [(0.020, 0.0), (0.004, 0.0004), (-0.0075, -0.0018), (-0.0140, -0.0006), (-0.0205, 0.0014), (-0.0290, 0.0000), (-0.046, -0.0004), (-0.058, -0.0010), (-0.068, -0.0012), (-0.078, -0.0038), (-0.087, -0.0040), (-0.098, 0.0)],
         "broad": [(-0.016, -0.060, 0.012, 0.024, 0.0016), (-0.034, -0.056, 0.012, 0.022, 0.0016), (-0.062, -0.030, 0.016, 0.034, 0.0026), (-0.082, -0.064, 0.012, 0.026, 0.0016)],
         "tilt": 4.2, "in": 0.0006, "lids": -0.05, "size": 0.06, "brow": (0.0176, 0.0038, 0.0026, 0.0044), "brow_x": (-0.0160, 0.0225), "lips": (0.0054, 0.0084), "mouth": -0.04,
         "hairline": 0.012, "lash": (0.0024, 0.0030), "fold": (0.0036, 0.7), "corner": 0.0014, "bridge": 0.0060, "wings": -0.06, "light": 0.52}
# What makes one person differ from the next: numbers above that are replaced, and on top
# wide: the face below the eyes broader by this share; long: nose, mouth and chin lower by so much; more: further pushes like broad;
# tip: the tip of the nose further ahead, metres; old: how strong the few big folds of an old face are drawn, 0 to 1 (their form: FOLDS).
# Old faces, metres: the fold from nose to mouth is so deep and the cheek beside it so full; the bag below the eye; then hollow cheeks and
# a softer line of the jaw, as in broad.
FOLDS = (0.0020, 0.0024, 0.0018)
HOLLOW = [(-0.052, -0.046, 0.019, 0.032, -0.0026), (-0.018, -0.056, 0.010, 0.022, 0.0012), (-0.090, -0.054, 0.010, 0.020, 0.0020)]
# For a face that is lean already: more would look like a stain on the cheek.
HOLLOW_FLAT = [(-0.052, -0.046, 0.022, 0.034, -0.0010)]
OWN = {
    # A broad, calm face with strong straight brows.
    "man_1": {"wide": 0.08, "tilt": 2.0, "brow": (0.0144, 0.0084, 0.0006, 0.0022), "lips": (0.0040, 0.0070), "wings": -0.02, "more": [(-0.092, -0.040, 0.014, 0.030, 0.0026)]},
    # Young and slim, large eyes.
    "man_2": {"heights": {"base": -0.0070, "mouth": -0.0006, "chin": -0.0036}, "wide": -0.07, "size": 0.12, "tilt": 4.2, "brow": (0.0170, 0.0054, 0.0024, 0.0034), "lips": (0.0050, 0.0076), "wings": -0.24, "tip": -0.0004},
    # Long and fine.
    "man_3": {"wide": -0.03, "long": 0.0045, "tip": 0.0016, "brow": (0.0150, 0.0070, 0.0010, 0.0036), "lips": (0.0042, 0.0062), "wings": -0.16},
    "man_4": {"heights": {"base": -0.0064, "mouth": 0.0, "chin": -0.0036}, "wide": 0.05, "long": 0.0030, "tilt": 2.4, "brow": (0.0146, 0.0092, 0.0014, 0.0034), "lips": (0.0040, 0.0070), "size": 0.04, "wings": -0.16},
    "man_5": {"wide": -0.08, "long": 0.0030, "tilt": 4.0, "brow": (0.0164, 0.0058, 0.0020, 0.0040), "tip": 0.0008},
    # Warm: round brows, large eyes, full lips.
    "man_6": {"wide": 0.02, "size": 0.11, "brow": (0.0158, 0.0082, 0.0028, 0.0042), "lips": (0.0060, 0.0090), "wings": 0.02, "corner": 0.0020, "lash": (0.0028, 0.0010)},
    "man_7": {"heights": {"base": 0.0004, "mouth": 0.0, "chin": -0.0036}, "tip": -0.0010, "wide": 0.05, "tilt": 2.4, "brow": (0.0148, 0.0080, 0.0010, 0.0028), "lips": (0.0040, 0.0062)},
    "apprentice": {"heights": {"base": -0.0070, "mouth": -0.0006, "chin": -0.0030}, "wide": -0.05, "size": 0.14, "brow": (0.0172, 0.0050, 0.0020, 0.0032), "wings": -0.22, "tip": -0.0006, "broad": [(-0.020, -0.058, 0.013, 0.026, 0.0016), (-0.080, -0.012, 0.016, 0.032, 0.0026), (-0.102, -0.066, 0.011, 0.024, 0.0026)]},
    "old_man": {"old": 0.85, "more": HOLLOW_FLAT, "light": 0.26, "lids": 0.17, "tilt": 1.0, "size": 0.03, "brow": (0.0152, 0.0088, 0.0012, 0.0046), "lips": (0.0036, 0.0054), "lash": (0.0014, 0.0), "fold": (0.0030, 1.0)},
    "old_man_2": {"old": 1.0, "more": HOLLOW, "light": 0.26, "lids": 0.17, "wide": -0.05, "long": 0.0020, "tilt": 0.0, "size": 0.03, "tip": 0.0010, "brow": (0.0156, 0.0078, 0.0016, 0.0050), "lips": (0.0036, 0.0056), "lash": (0.0014, 0.0), "fold": (0.0030, 1.0)},
    # Narrow, with high arched brows.
    "woman_1": {"wide": -0.08, "brow": (0.0186, 0.0034, 0.0036, 0.0046), "tilt": 5.0, "lips": (0.0058, 0.0080), "wings": -0.12},
    # Large eyes and full lips.
    "woman_3": {"wide": 0.03, "size": 0.14, "brow": (0.0186, 0.0046, 0.0028, 0.0040), "lips": (0.0072, 0.0106), "wings": 0.06, "tilt": 4.8, "long": -0.0010},
    # Long and elegant.
    "woman_4": {"heights": {"base": -0.0112, "mouth": -0.0020, "chin": -0.0065}, "wide": -0.05, "long": 0.0055, "tip": 0.0014, "brow": (0.0170, 0.0038, 0.0032, 0.0052), "lips": (0.0050, 0.0074), "wings": -0.18, "more": [(-0.016, -0.060, 0.012, 0.024, 0.0018)]},
    # Broad cheeks, fuller straight brows, a hint more smile.
    "woman_5": {"wide": 0.10, "tilt": 3.0, "brow": (0.0164, 0.0054, 0.0014, 0.0032), "lips": (0.0050, 0.0090), "mouth": 0.03, "corner": 0.0022, "tip": -0.0010},
    "woman_6": {"wide": 0.02, "long": 0.0020, "tilt": 2.4, "size": 0.02, "brow": (0.0168, 0.0042, 0.0028, 0.0050), "lips": (0.0048, 0.0074), "lash": (0.0020, 0.0016)},
    "old_woman": {"old": 0.80, "more": HOLLOW, "light": 0.26, "lids": 0.17, "tilt": 1.4, "size": 0.02, "brow": (0.0168, 0.0040, 0.0026, 0.0056), "lips": (0.0042, 0.0060), "lash": (0.0016, 0.0006), "fold": (0.0030, 0.9)}}


def wanted(name):
    """The numbers for a head, or None for children: they stay as they are."""
    if name in ("boy", "girl"):
        return None
    return {**(WOMAN if "woman" in name else MAN), "wide": 0.0, "long": 0.0, "tip": 0.0, "more": [], **OWN.get(name, {})}


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def bow(places, x):
    """A soft curve through some places (x falling); outside it stays at the ends."""
    if x >= places[0][0]:
        return places[0][1]
    for k, ((a, va), (b, vb)) in enumerate(zip(places, places[1:])):
        if x >= b:
            t = (x - a) / (b - a)
            # Slopes as in a Catmull-Rom curve, or it would run in waves from step to step.
            before, after = places[max(k - 1, 0)], places[min(k + 2, len(places) - 1)]
            ma, mb = (vb - before[1]) / (b - before[0]) * (b - a), (after[1] - va) / (after[0] - a) * (b - a)
            return (2 * t ** 3 - 3 * t ** 2 + 1) * va + (t ** 3 - 2 * t ** 2 + t) * ma + (3 * t ** 2 - 2 * t ** 3) * vb + (t ** 3 - t ** 2) * mb
    return places[-1][1]


class Beauty:
    def __init__(self, how, pupil, base, mouth, chin):
        """base, mouth, chin: their heights over the pupil now."""
        self.how, self.pupil, self.base, self.mouth, self.chin = how, pupil, base, mouth, chin
        # What makes the face longer reaches the nose by a third, the chin wholly.
        move = {what: by - how["long"] * share for (what, by), share in zip(how["heights"].items(), (0.35, 0.6, 1.0))}
        self.nose = [(0.008, 0.0), (0.5 * base, 0.42 * move["base"]), (base + 0.008, 0.97 * move["base"]), (base, move["base"]), (mouth + 0.007, 0.0)]
        self.low = [(base, 0.0), (mouth + 0.008, move["mouth"]), (mouth - 0.010, move["mouth"]), (chin + 0.012, move["chin"]), (chin - 0.006, move["chin"]), (chin - 0.040, 0.0)]

    def push(self, p):
        """How far this place of the resting face moves."""
        x, up, z = abs(p[0]), p[1] - self.pupil[1], p[2]
        front = smooth(-0.030, -0.062, z)
        if up > 0.05 or up < self.chin - 0.045:
            return 0.0, 0.0, 0.0
        # Lengths: the nose alone, then mouth, chin and jaw with it.
        nose = math.exp(-(x / 0.021) ** 4) * front
        dy = bow(self.nose, up) * nose
        dy += bow(self.low, up) * (smooth(0.060, 0.030, x) * front if up > self.mouth - 0.010 else smooth(0.040, -0.040, z))
        # The profile. Narrow on the bridge, broad at the chin.
        wide = self.how["bridge"] + (0.0105 - self.how["bridge"]) * smooth(-0.004, self.base + 0.010, up) + 0.0085 * smooth(self.base, self.mouth, up)
        dz = bow(self.how["line"], up) * math.exp(-(x / wide) ** 2) * front
        dz -= self.how["tip"] * math.exp(-((up - self.base - 0.009) / 0.009) ** 2 - (x / 0.012) ** 2) * front
        dx = self.how["wide"] * x * smooth(0.010, -0.040, up) * smooth(self.chin - 0.030, self.chin, up) * smooth(0.010, -0.030, z)
        for high, deep, tall, long, out in self.how["broad"] + self.how["more"]:
            much = math.exp(-((up - high) / tall) ** 2 - ((z - deep) / long) ** 2) * smooth(0.006, 0.030, x)
            dx += out * much
            dz -= 0.6 * out * much * front * (1.0 if out > 0.0 else 0.5)
        if "old" in self.how:
            dz += self.folds(x, up) * front
        mouth = math.exp(-((up - self.mouth) / 0.012) ** 2) * smooth(0.040, 0.020, x) * front
        dx += self.how["mouth"] * x * mouth
        dx += self.how["wings"] * x * math.exp(-((up - self.base - 0.004) / 0.011) ** 2) * smooth(0.028, 0.018, x) * front
        dy += self.how["corner"] * smooth(0.010, 0.026, x) * mouth
        return math.copysign(dx, p[0]), dy, dz

    def folds(self, x, up):
        """How far back the skin goes at the big folds of an old face; negative = ahead."""
        deep, full, bag = FOLDS
        a, b = (0.0185, self.base + 0.006), (0.0330, self.mouth - 0.008)
        way = (b[0] - a[0], b[1] - a[1])
        long = math.hypot(*way)
        t = ((x - a[0]) * way[0] + (up - a[1]) * way[1]) / long ** 2
        off = ((x - a[0]) * -way[1] + (up - a[1]) * way[0]) / long  # positive = towards the cheek
        along = smooth(-0.25, 0.1, t) * smooth(1.15, 0.45, t)
        back = along * (deep * math.exp(-(off / 0.0036) ** 2) - full * math.exp(-((off - 0.0095) / 0.0065) ** 2))
        return back - bag * math.exp(-((x - self.pupil[0]) / 0.014) ** 2 - ((up + 0.0165) / 0.0045) ** 2)

    def slant(self, p):
        """How far the lids turn here, radians."""
        off = math.hypot(abs(p[0]) - self.pupil[0], (p[1] - self.pupil[1]) * 1.25)
        return math.radians(self.how["tilt"]) * smooth(0.031, 0.017, off) * smooth(-0.030, -0.050, p[2])

    def moved(self, rest, there):
        """Where a corner of any expression goes; rest: the same corner of the calm face."""
        turn = self.slant(rest)
        x, y, z = there
        if turn:
            side = math.copysign(1.0, rest[0])
            dx, dy = x * side - self.pupil[0], y - self.pupil[1]
            x, y = side * (self.pupil[0] + dx * math.cos(turn) - dy * math.sin(turn)), self.pupil[1] + dy * math.cos(turn) + dx * math.sin(turn)
        return tuple(a + b for a, b in zip((x, y, z), self.push(rest)))
