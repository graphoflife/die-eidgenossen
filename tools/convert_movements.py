"""Takes walking and running out of the Universal Animation Library (Quaternius, CC0 1.0,
see docs/ASSETS.md) and writes them as a small table for our own skeleton: data/movements.json.
Only turns of joints are taken over, nothing of the library's figure.
Run: python3 -I tools/convert_movements.py  (plain Python; the file is only read, nothing in it runs)
"""
import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Not in the repository: put the library's file here before running this.
SOURCE = ROOT / ".godot/library/animations.glb"
RESULT = ROOT / "data/movements.json"
# Our name, name in the library, share of the stride at which the left heel lands and
# share of the stride a foot stays down (read off heel and toe heights).
MOVEMENTS = [("walk", "Walk_Loop", 0.0, 0.57), ("run", "Jog_Fwd_Loop", 0.0156, 0.164)]
# Its shoulders are bent forward even when it stands: that is not part of the walk.
STANDING = "Idle_Loop"
STEPS = 40
# How often each value is mixed with its neighbours: takes the corners out of the 30 pictures a second.
SOFTER = 4
# Our legs: hip to ankle, height of the ankle. The library's come from its rest pose.
OUR_LEG = 0.820
OUR_ANKLE = 0.090
# How far a collarbone follows its arm, see FigureMotion._move_arms().
COLLAR = 0.16


def times(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def back(q):
    return (-q[0], -q[1], -q[2], q[3])


def turned(q, v):
    return times(times(q, (*v, 0.0)), back(q))[:3]


def unit(v):
    size = math.sqrt(sum(x * x for x in v))
    return tuple(x / size for x in v)


def plus(a, b):
    return tuple(x + y for x, y in zip(a, b))


def minus(a, b):
    return tuple(x - y for x, y in zip(a, b))


def about(axis, angle):
    s = math.sin(angle / 2)
    return (axis[0] * s, axis[1] * s, axis[2] * s, math.cos(angle / 2))


UP, BACK, RIGHT = (0, 1, 0), (0, 0, 1), (1, 0, 0)


def angles(q):
    """yaw, roll, pitch of UP * BACK * RIGHT."""
    x = turned(q, RIGHT)
    return (math.atan2(-x[2], x[0]), math.asin(max(-1.0, min(1.0, x[1]))),
            math.atan2(-turned(q, BACK)[1], turned(q, UP)[1]))


def from_angles(yaw, roll, pitch):
    return times(times(about(UP, yaw), about(BACK, roll)), about(RIGHT, pitch))


def quaternion(m):
    t = m[0][0] + m[1][1] + m[2][2]
    if t > 0:
        k = math.sqrt(t + 1) * 2
        return unit(((m[2][1] - m[1][2]) / k, (m[0][2] - m[2][0]) / k, (m[1][0] - m[0][1]) / k, k / 4))
    i = max(range(3), key=lambda n: m[n][n])
    j, l = (i + 1) % 3, (i + 2) % 3
    k = math.sqrt(1 + m[i][i] - m[j][j] - m[l][l]) * 2
    q = [0.0] * 4
    q[i], q[j], q[l], q[3] = k / 4, (m[j][i] + m[i][j]) / k, (m[l][i] + m[i][l]) / k, (m[l][j] - m[j][l]) / k
    return unit(q)


class Library:
    def __init__(self, path):
        raw = path.read_bytes()
        size = struct.unpack("<I", raw[12:16])[0]
        self.text = json.loads(raw[20:20 + size])
        self.numbers = raw[28 + size:]
        nodes = self.text["nodes"]
        self.parent = {child: i for i, node in enumerate(nodes) for child in node.get("children", [])}
        self.id = {node.get("name"): i for i, node in enumerate(nodes)}
        self.still = [(tuple(n.get("translation", (0, 0, 0))), tuple(n.get("rotation", (0, 0, 0, 1)))) for n in nodes]
        # Rest pose: the inverse of the inverse bind matrices.
        self.rest = {}
        skin = self.text["skins"][0]
        for node, a in zip(skin["joints"], self.read(skin["inverseBindMatrices"])):
            turn = [[a[r * 4 + c] for c in range(3)] for r in range(3)]
            place = tuple(-sum(turn[r][c] * a[12 + c] for c in range(3)) for r in range(3))
            self.rest[node] = (place, quaternion(turn))

    def read(self, i):
        entry = self.text["accessors"][i]
        view = self.text["bufferViews"][entry["bufferView"]]
        wide = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[entry["type"]]
        assert entry["componentType"] == 5126
        flat = struct.unpack_from("<%df" % (wide * entry["count"]), self.numbers, view.get("byteOffset", 0) + entry.get("byteOffset", 0))
        return [flat[k:k + wide] for k in range(0, len(flat), wide)]

    def tracks(self, name):
        found = next(a for a in self.text["animations"] if a["name"] == name)
        result = {}
        for channel in found["channels"]:
            sampler = found["samplers"][channel["sampler"]]
            result[(channel["target"]["node"], channel["target"]["path"])] = ([t[0] for t in self.read(sampler["input"])], self.read(sampler["output"]))
        return result

    def pose(self, tracks, time):
        """func(joint) -> place and turn against the rest pose, looking along -z like our figures."""
        done = {}

        def own(node):
            values = list(self.still[node])
            for k, path in enumerate(("translation", "rotation")):
                if (node, path) not in tracks:
                    continue
                at, keys = tracks[(node, path)]
                i = 0
                while i < len(at) - 2 and at[i + 1] <= time:
                    i += 1
                share = min(max((time - at[i]) / (at[i + 1] - at[i]), 0), 1) if len(at) > 1 else 0
                a, b = keys[i], keys[min(i + 1, len(keys) - 1)]
                if k == 1 and sum(x * y for x, y in zip(a, b)) < 0:
                    b = tuple(-x for x in b)
                mixed = tuple(x + (y - x) * share for x, y in zip(a, b))
                values[k] = unit(mixed) if k == 1 else mixed
            return values

        def whole(node):
            if node not in done:
                place, turn = own(node)
                if node in self.parent:
                    above, way = whole(self.parent[node])
                    place, turn = plus(above, turned(way, place)), times(way, turn)
                done[node] = (place, turn)
            return done[node]

        def joint(name):
            node = self.id["DEF-" + name]
            place, turn = whole(node)
            turn = times(turn, back(self.rest[node][1]))
            round_ = (0, 1, 0, 0)
            return (-place[0], place[1], -place[2]), times(times(round_, turn), back(round_))
        return joint


def arm(joint, chest, side, hand):
    """swing, away, inward and bend of an arm, as FigureMotion builds it."""
    shoulder, elbow, wrist = (joint(n + "." + hand)[0] for n in ("upper_arm", "forearm", "hand"))
    upper = turned(back(chest), unit(minus(elbow, shoulder)))
    lower = turned(back(chest), unit(minus(wrist, elbow)))
    swing = 0.0
    for _ in range(12):  # the collarbone turns with the swing, the swing is counted from it
        collar = back(about(UP, side * swing * COLLAR))
        u, w = turned(collar, upper), turned(collar, lower)
        swing = math.asin(max(-1.0, min(1.0, -u[2])))
    away = math.atan2(u[0], -u[1]) * side
    w = turned(back(times(about(BACK, side * away), about(RIGHT, swing))), w)
    return [swing, away, math.atan2(-w[0], -w[2]) * side, math.acos(max(-1.0, min(1.0, -w[1])))]


def leg(joint, hand):
    hip, knee, ankle = (joint(n + "." + hand)[0] for n in ("thigh", "shin", "foot"))
    upper, lower = minus(knee, hip), minus(ankle, knee)
    thigh, shin = math.atan2(-upper[2], -upper[1]), math.atan2(-lower[2], -lower[1])
    tilt = angles(joint("foot." + hand)[1])[2]
    return [thigh, thigh - shin, tilt - shin]


def softened(rows):
    for _ in range(SOFTER):
        rows = [[(a + 2 * b + c) / 4 for a, b, c in zip(rows[i - 1], rows[i], rows[(i + 1) % len(rows)])] for i in range(len(rows))]
    return [[round(v, 4) for v in row] for row in rows]


def convert(library, name, lands, bent):
    tracks = library.tracks(name)
    long = max(t[0][-1] for t in tracks.values())
    leg_long = library.rest[library.id["DEF-thigh.L"]][0][1] - library.rest[library.id["DEF-foot.L"]][0][1]
    ankle = library.rest[library.id["DEF-foot.L"]][0][1]
    rows = []
    for i in range(STEPS):
        joint = library.pose(tracks, (i / STEPS + lands) % 1.0 * long)
        chest = angles(joint("spine.003")[1])
        straight = from_angles(chest[0], chest[1], chest[2] - bent)
        hips = [(a + b) / 2 for a, b in zip(joint("thigh.L")[0], joint("thigh.R")[0])]
        rows.append({
            "side": hips[0] * OUR_LEG / leg_long, "high": (hips[1] - ankle) * OUR_LEG / leg_long + OUR_ANKLE,
            "hips": angles(joint("hips")[1]), "chest": [chest[0], chest[1], chest[2] - bent],
            "leg": [leg(joint, "L"), leg(joint, "R")], "arm": [arm(joint, straight, -1, "L"), arm(joint, straight, 1, "R")]})
    # Both sides alike: the second half of the stride is the first one mirrored.
    body, limbs = [], []
    for i in range(STEPS):
        a, b = rows[i], rows[(i + STEPS // 2) % STEPS]
        half = [(a["side"] - b["side"]) / 2, (a["high"] + b["high"]) / 2]
        for part in ("hips", "chest"):
            half += [(a[part][0] - b[part][0]) / 2, (a[part][1] - b[part][1]) / 2, (a[part][2] + b[part][2]) / 2]
        body.append(half)
        limbs.append([(x + y) / 2 for x, y in zip(a["leg"][0] + a["arm"][0], b["leg"][1] + b["arm"][1])])
    return {"body": softened(body), "limbs": softened(limbs)}


def main():
    library = Library(SOURCE)
    standing = library.pose(library.tracks(STANDING), 0.0)
    bent = angles(standing("spine.003")[1])[2]
    result = {"about": "Made by tools/convert_movements.py from the Universal Animation Library by Quaternius, CC0 1.0. "
              "body: side, height of the hip joints, hips yaw roll pitch, chest yaw roll pitch. "
              "limbs, left side: hip, knee, ankle, arm swing, away, inward, elbow. Radians and metres."}
    for ours, theirs, lands, stands in MOVEMENTS:
        result[ours] = {"stance": stands, **convert(library, theirs, lands, bent)}
    lines = json.dumps(result).replace("], [", "],\n[").replace('"walk"', '\n"walk"').replace('"run"', '\n"run"')
    RESULT.write_text(lines + "\n")
    for ours, *_ in MOVEMENTS:
        print(ours)
        for part in ("body", "limbs"):
            columns = list(zip(*result[ours][part]))
            print(" ", part, " ".join("%.2f..%.2f" % (min(c), max(c)) for c in columns))
    print("standing: chest bent forward by %.0f degrees, taken off" % -math.degrees(bent))


main()
