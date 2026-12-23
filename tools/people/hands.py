"""The right hand of the human base, laid the way a figure's hand hangs at
rest: fingers down and close together, thumb in front, palm to the body."""
import json
import math

# Where the wrist of a figure is, metres (FigureRig.JOINTS[HAND_R]).
WRIST = (0.222, 0.898, 0.004)
# From the wrist to the knuckle of the middle finger, metres (to the joint of FINGERS_R).
TO_KNUCKLE = 0.088
# The forearm goes on this far above the wrist, inside the sleeve.
SLEEVE = 0.045
# Share by which the fingers come together, and the thumb to the hand.
CLOSER = 0.75
THUMB_CLOSER = 0.45


def _minus(a, b):
    return tuple(p - q for p, q in zip(a, b))


def _dot(a, b):
    return sum(p * q for p, q in zip(a, b))


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a):
    size = math.sqrt(_dot(a, a))
    return tuple(p / size for p in a)


def _turned(p, around, axis, angle):
    q = _minus(p, around)
    c, s = math.cos(angle), math.sin(angle)
    x, d = _cross(axis, q), _dot(axis, q)
    return tuple(around[k] + q[k] * c + x[k] * s + axis[k] * d * (1.0 - c) for k in range(3))


def right_hand(human, body):
    """Corners (point, texture place), faces of corner numbers, points and holds:
    shares of hand, fingers, fingertips and thumb."""
    rig = json.loads((human.source / "rigs" / "default.mhskel").read_text())
    weights = json.loads((human.source / "rigs" / "default_weights.mhw").read_text())["weights"]

    def joint(name):
        members = rig["joints"][name]
        return tuple(sum(body[i][k] for i in members) / len(members) for k in range(3))

    share = {}
    for bone, rows in weights.items():
        if bone.endswith(".R") and bone.startswith(("finger", "metacarpal", "wrist", "lowerarm02")):
            for i, w in rows:
                share.setdefault(i, {})[bone[:-2]] = w
    wrist = joint("wrist.R____head")
    knuckle = joint("finger3-1.R____head")
    down = _unit(_minus(knuckle, wrist))
    across = _minus(joint("finger2-1.R____head"), joint("finger5-1.R____head"))
    ahead = _unit(tuple(across[k] - down[k] * _dot(across, down) for k in range(3)))
    back = _cross(tuple(-d for d in down), tuple(-a for a in ahead))
    size = TO_KNUCKLE / _dot(_minus(knuckle, wrist), down)
    # Every finger turns about its knuckle until it runs along the hand.
    turns = {}
    for finger in range(1, 6):
        root, tip = joint(f"finger{finger}-1.R____head"), joint(f"finger{finger}-3.R____tail")
        way = _unit(_minus(tip, root))
        aside = math.atan2(_dot(way, ahead), _dot(way, down))
        want = {1: 0.42, 2: 0.03, 3: 0.0, 4: -0.03, 5: -0.06}[finger]
        turns[finger] = (root, (aside - want) * (THUMB_CLOSER if finger == 1 else CLOSER))
    axis = _cross(down, ahead)
    placed, holds = {}, {}
    for i, parts in share.items():
        p = tuple(body[i])
        moved = [0.0, 0.0, 0.0]
        whole = sum(parts.values())
        hold = [0.0, 0.0, 0.0, 0.0]
        for bone, w in parts.items():
            q = p
            slot = 0
            if bone.startswith("finger"):
                finger, bit = int(bone[6]), int(bone[8])
                q = _turned(p, turns[finger][0], axis, -turns[finger][1])
                slot = 3 if finger == 1 else (1 if bit == 1 else 2)
            hold[slot] += w / whole
            for k in range(3):
                moved[k] += q[k] * w / whole
        q = _minus(moved, wrist)
        high = -_dot(q, down) * size
        if high < SLEEVE:
            placed[i] = (WRIST[0] + _dot(q, back) * size, WRIST[1] + high, WRIST[2] - _dot(q, ahead) * size)
            holds[i] = hold
    faces = [face for group, face in human.faces if group == "body" and all(c[0] in placed for c in face)]
    return faces, placed, holds
