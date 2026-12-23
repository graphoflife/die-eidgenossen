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
    "boy": face(1.0, 9, 0.5, 0.5, "woman_fair", 0, REST | {"mouth/mouth-angles-up": 0.4}),
    "girl": face(0.0, 9, 0.5, 0.5, "woman", 9, REST | {"mouth/mouth-angles-up": 0.4}),
}

# Changes of finished faces in tools/retouch_faces.py. eyes, mouth, jaw, neck:
# larger or smaller by this share; smile, raise: how much of it stays at rest.
RETOUCH = {
    "man": {"eyes": 0.07, "mouth": 0.05, "jaw": -0.03, "neck": -0.09, "smile": 0.10, "raise": 0.10},
    "woman": {"eyes": 0.05, "neck": -0.04, "raise": 0.06},
    "player": {"eyes": 0.14, "mouth": 0.10, "jaw": -0.125, "neck": -0.19, "smile": 0.28, "raise": 0.20},
}
