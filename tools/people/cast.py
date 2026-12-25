"""The faces of the game. Every one is a mixture of MakeHuman's shape targets,
made up for this game: no likeness of a real person or of a game character.

body: man (0-1), age in years, muscles, weight. shape: targets and shares;
"both/" stands for the left and the right one. skin: a layer of the skin
picture, brows: a pattern, lash: length of the lashes."""

SKINS = ["man", "man_dark", "man_middle", "man_old", "woman", "woman_fair", "woman_middle", "woman_old"]


def face(man, age, muscle, weight, skin, brows, shape, lash=1.0):
    return dict(body=(man, age, muscle, weight), skin=SKINS.index(skin), brows=brows, shape=shape, lash=lash)


# What makes a man's or a woman's face pleasant here; every face adds its own to it.
# Brows a little up in the middle and mouth corners up: nobody looks stern at rest.
REST = {"eyebrows/eyebrows-angle-up": 0.30, "mouth/mouth-angles-up": 0.28, "expression/units/caucasian/mouth-corner-puller": 0.13,
        "expression/units/caucasian/eyebrows-left-inner-up": 0.14, "expression/units/caucasian/eyebrows-right-inner-up": 0.14}
MAN = REST | {"both/eyes/eye-scale-incr": 0.22, "both/eyes/eye-height2-incr": 0.28, "head/head-fat-decr": 0.10, "both/cheek/cheek-bones-incr": 0.28, "chin/chin-prominent-incr": 0.22,
       "nose/nose-scale-horiz-decr": 0.15, "neck/neck-scale-horiz-incr": 0.15, "mouth/mouth-lowerlip-volume-incr": 0.12}
WOMAN = REST | {"both/eyes/eye-scale-incr": 0.52, "both/cheek/cheek-volume-incr": 0.42, "head/head-scale-horiz-decr": 0.10, "nose/nose-scale-horiz-decr": 0.30,
         "nose/nose-scale-vert-decr": 0.22, "nose/nose-scale-depth-decr": 0.20, "mouth/mouth-upperlip-volume-incr": 0.28, "mouth/mouth-lowerlip-volume-incr": 0.30,
         "head/head-oval": 0.25, "head/head-fat-incr": 0.18, "chin/chin-width-decr": 0.55, "forehead/forehead-scale-vert-decr": 0.35, "chin/chin-bones-decr": 0.50, "chin/chin-jaw-drop-decr": 0.35, "chin/chin-prominent-decr": 0.10, "neck/neck-scale-horiz-decr": 0.25,
         "head/head-angle-in": 0.10}


def mixed(base, more):
    return {name: base.get(name, 0.0) + more.get(name, 0.0) for name in base | more}


CAST = {
    # Weathered, a nose that was broken once, lines beside the mouth.
    "player": face(1.0, 33, 0.70, 0.45, "man_middle", 0, mixed(MAN, {"head/head-rectangular": 0.20, "nose/nose-hump-incr": 0.22,
        "nose/nose-scale-vert-incr": 0.05, "mouth/mouth-scale-horiz-incr": 0.15, "chin/chin-cleft-incr": 0.35, "chin/chin-width-incr": 0.15})),
    # Slim and friendly.
    "man_1": face(1.0, 25, 0.60, 0.42, "man", 0, mixed(MAN, {"head/head-oval": 0.45, "mouth/mouth-scale-horiz-incr": 0.15})),
    # Broad, square, straight nose.
    "man_2": face(1.0, 40, 0.75, 0.62, "man_middle", 7, mixed(MAN, {"head/head-square": 0.65, "head/head-scale-horiz-incr": 0.30, "chin/chin-width-incr": 0.45, "nose/nose-greek-incr": 0.35, "nose/nose-width2-incr": 0.35, "eyebrows/eyebrows-angle-up": 0.15})),
    # Long and narrow with a hooked nose.
    "man_3": face(1.0, 31, 0.45, 0.32, "man_dark", 0, mixed(MAN, {"head/head-invertedtriangular": 0.45, "head/head-scale-horiz-decr": 0.35, "nose/nose-hump-incr": 0.65, "nose/nose-scale-vert-incr": 0.35, "nose/nose-scale-depth-incr": 0.30,
        "eyebrows/eyebrows-angle-up": 0.25})),
    # Young, soft, short nose, full lips.
    "man_4": face(1.0, 18, 0.45, 0.52, "man", 9, mixed(MAN, {"head/head-round": 0.35, "both/cheek/cheek-volume-incr": 0.40, "both/eyes/eye-scale-incr": 0.25, "mouth/mouth-upperlip-volume-incr": 0.35, "mouth/mouth-lowerlip-volume-incr": 0.2,
        "nose/nose-scale-vert-decr": 0.40, "nose/nose-point-up": 0.45, "chin/chin-bones-decr": 0.3})),
    # Stout, round, cheerful.
    "man_5": face(1.0, 46, 0.55, 0.85, "man_middle", 11, mixed(MAN, {"head/head-round": 0.65, "head/head-fat-incr": 0.60, "both/cheek/cheek-volume-incr": 0.55, "nose/nose-volume-incr": 0.45, "nose/nose-point-width-incr": 0.55, "mouth/mouth-angles-up": 0.25,
        "mouth/mouth-laugh-lines-in": 0.4, "eyebrows/eyebrows-angle-up": 0.2})),
    # Strong cheekbones, slanting eyes, cleft chin.
    "man_6": face(1.0, 32, 0.80, 0.45, "man_dark", 7, mixed(MAN, {"head/head-diamond": 0.55, "both/cheek/cheek-bones-incr": 0.35, "chin/chin-cleft-incr": 0.5, "nose/nose-curve-convex": 0.4, "both/eyes/eye-corner2-up": 0.45, "mouth/mouth-scale-horiz-incr": 0.3})),
    # Older, lean, long nose, deep lines.
    "man_7": face(1.0, 56, 0.50, 0.38, "man_middle", 2, mixed(MAN, {"head/head-rectangular": 0.55, "nose/nose-scale-vert-incr": 0.45, "nose/nose-point-down": 0.45, "nose/nose-width3-incr": 0.3, "both/eyes/eye-eyefold-down": 0.35, "mouth/mouth-laugh-lines-in": 0.3})),
    # Fresh and even, a heart of a face.
    "woman_1": face(0.0, 23, 0.35, 0.68, "woman", 9, mixed(WOMAN, {"mouth/mouth-cupidsbow-incr": 0.35, "chin/chin-triangle": 0.25})),
    # High cheekbones, cat's eyes, wide mouth.
    "woman_2": face(0.0, 28, 0.35, 0.62, "woman_fair", 0, mixed(WOMAN, {"head/head-diamond": 0.35, "both/cheek/cheek-bones-incr": 0.15, "both/eyes/eye-corner2-up": 0.55, "mouth/mouth-scale-horiz-incr": 0.35, "nose/nose-scale-vert-incr": 0.15})),
    # Round and motherly, dimples.
    "woman_3": face(0.0, 36, 0.35, 0.90, "woman_middle", 9, mixed(WOMAN, {"head/head-round": 0.75, "head/head-fat-incr": 0.45, "both/cheek/cheek-volume-incr": 0.25, "mouth/mouth-scale-horiz-incr": 0.15, "mouth/mouth-dimples-in": 0.6, "nose/nose-point-width-incr": 0.35, "mouth/mouth-angles-up": 0.15})),
    # Very young, small turned-up nose, large eyes.
    "woman_4": face(0.0, 18, 0.30, 0.66, "woman_fair", 9, mixed(WOMAN, {"head/head-round": 0.30, "nose/nose-point-up": 0.65, "nose/nose-scale-vert-decr": 0.25, "both/eyes/eye-scale-incr": 0.35, "both/eyes/eye-trans-out": 0.20, "mouth/mouth-scale-horiz-decr": 0.25, "mouth/mouth-upperlip-volume-incr": 0.25})),
    # Long and noble, a slight hump on the nose.
    "woman_5": face(0.0, 31, 0.40, 0.60, "woman", 1, mixed(WOMAN, {"head/head-rectangular": 0.25, "head/head-scale-vert-incr": 0.25, "nose/nose-hump-incr": 0.40, "nose/nose-scale-vert-incr": 0.40, "nose/nose-scale-depth-incr": 0.25, "mouth/mouth-lowerlip-volume-incr": 0.35, "both/eyes/eye-eyefold-down": 0.30})),
    # Around forty-five, broad smile, laughing lines.
    "woman_6": face(0.0, 47, 0.35, 0.78, "woman_middle", 0, mixed(WOMAN, {"head/head-square": 0.20, "mouth/mouth-scale-horiz-incr": 0.40, "mouth/mouth-laugh-lines-in": 0.45, "nose/nose-width3-incr": 0.35, "both/eyes/eye-corner2-down": 0.35, "mouth/mouth-angles-up": 0.1})),
    "old_man": face(1.0, 70, 0.45, 0.45, "man_old", 8, REST | {"both/cheek/cheek-bones-incr": 0.35, "both/eyes/eye-scale-incr": 0.25, "chin/chin-prominent-incr": 0.35, "mouth/mouth-angles-up": 0.6, "eyebrows/eyebrows-angle-up": 0.5}),
    "old_man_2": face(1.0, 66, 0.45, 0.72, "man_old", 2, REST | {"head/head-round": 0.55, "nose/nose-volume-incr": 0.55, "both/eyes/eye-scale-incr": 0.3, "mouth/mouth-angles-up": 0.7, "eyebrows/eyebrows-angle-up": 0.6}),
    "old_woman": face(0.0, 68, 0.40, 0.62, "woman_old", 9, REST | {"both/cheek/cheek-bones-incr": 0.35, "both/cheek/cheek-volume-incr": 0.35, "both/eyes/eye-scale-incr": 0.45, "chin/chin-width-decr": 0.3, "nose/nose-scale-horiz-decr": 0.2, "mouth/mouth-angles-up": 0.6}, 0.6),
    "boy": face(1.0, 9, 0.5, 0.5, "man", 0, REST | {"mouth/mouth-angles-up": 0.4}),
    "girl": face(0.0, 9, 0.5, 0.5, "woman", 9, REST | {"mouth/mouth-angles-up": 0.4}),
}

# How much of the painted eye shadow and of the creases beside the mouth goes, and how rosy the cheeks are.
SOFT_SKIN = {
    "man": dict(lids=0.60, creases=0.2, blush=0.0),
    "man_dark": dict(lids=0.45, creases=0.0, blush=0.0),
    "man_middle": dict(lids=0.40, creases=0.0, blush=0.0),
    "woman": dict(lids=0.75, creases=0.4, blush=0.40),
    "woman_fair": dict(lids=0.85, creases=0.4, blush=0.45),
    "woman_middle": dict(lids=0.6, creases=0.65, blush=0.35),
    "woman_old": dict(lids=0.8, creases=0.45, blush=0.25),
}

# Changes of finished faces in tools/retouch_faces.py. eyes, mouth, jaw, neck:
# larger or smaller by this share; smile, raise: how much of it stays at rest.
# Faces made out of a finished one, only by RETOUCH.
BORROWED = {"apprentice": "man_4"}

# Proportions every grown face is brought to; "aim" in RETOUCH adds to them. In percent: apart = between
# the pupils, of the width of the face; mouth = from eyes to mouth, of the length from hairline to chin;
# base = lower end of the nose between eyes and mouth. In millimetres: iris; out = how far the nose
# stands out; lips = width of the red. slim: how much narrower the nose gets. jaw: share of its width a jaw keeps. Sources: docs/todo/figure.md, check: tools/people/measure.py.
AIM = {
    "woman": {"apart": 45.5, "mouth": 36.8, "base": 65.0, "iris": 11.8, "out": 13.5, "jaw": 0.0, "lips": 37.5, "slim": 0.14, "above": 4.4, "below": 5.4},
    "man": {"apart": 43.8, "mouth": 39.2, "base": 73.0, "iris": 11.8, "out": 17.5, "jaw": 0.45, "lips": 43.0, "slim": 0.06, "above": 4.1, "below": 5.4},
}

RETOUCH = {
    # About nineteen: open eyes, light jaw, a slim neck, nearly smiling.
    "apprentice": {"eyes": 0.09, "mouth": 0.10, "jaw": -0.09, "neck": -0.17, "smile": 0.16, "raise": 0.14, "nose": -0.10},
    "man": {"eyes": 0.09, "mouth": 0.05, "jaw": -0.03, "neck": -0.22, "smile": 0.10, "raise": 0.10},
    # Women: wide, chin = share of width; long = way from nose to chin; apart = eyes, metres; lids = how soft they look.
    "woman": {"fine": 1.0, "eyes": 0.02, "mouth": -0.05, "folds": 0.8, "smile": 0.05, "raise": 0.08, "brow_thin": 0.05, "brow_arch": 0.0014, "brow_calm": 0.35, "lips": -0.22},
    "woman_1": {"chin": -0.03, "lips": -0.16},
    "woman_2": {"aim": {"apart": 0.6, "lips": 3.0}, "wide": -0.05, "long": 0.04, "mouth": 0.02, "apart": 0.0010, "cheek": 1.7, "nose_long": -0.04},
    "woman_3": {"aim": {"apart": -2.0}, "wide": 0.12, "chin": 0.07, "long": -0.05, "cheek": 1.5, "nose_wide": 0.12, "lips": -0.20, "eyes": 0.01, "apart": 0.0008},
    "woman_4": {"aim": {"out": -1.5, "lips": -2.0}, "wide": 0.05, "chin": -0.02, "long": -0.10, "eyes": 0.02, "mouth": -0.08, "nose_wide": -0.05, "nose_up": 0.0015, "apart": 0.0009, "lips": -0.10},
    "woman_5": {"aim": {"out": 1.5, "apart": 0.8}, "wide": -0.06, "chin": -0.045, "long": 0.05, "nose_long": 0.04, "eyes": 0.01, "apart": -0.0010, "mouth": 0.03, "brow_calm": 0.75, "brow_thin": 0.20, "cheek": 0.6},
    "woman_6": {"aim": {"lips": 3.0}, "wide": 0.06, "chin": 0.06, "long": 0.03, "folds": 0.35, "eyes": 0.01, "nose_wide": 0.08, "nose_long": 0.05, "mouth": 0.05, "lips": -0.26, "smile": 0.10, "brow_arch": 0.0006},
    "old_woman": {"aim": {"above": -0.7}, "fine": 0.75, "eyes": 0.01, "smile": 0.08, "folds": 0.35, "chin": 0.03, "lips": -0.15},
    "child": {"child": 0.75, "eyes": 0.05, "mouth": -0.17, "jaw": -0.03, "neck": -0.24, "smile": 0.08, "raise": 0.10},
    "player": {"aim": {"lips": -2.0, "above": 0.3}, "eyes": 0.09, "mouth": 0.10, "jaw": -0.125, "neck": -0.33, "smile": 0.14, "raise": 0.20},
}
