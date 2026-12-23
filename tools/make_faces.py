"""Makes the heads of all people from the free human base of MakeHuman (CC0).

First step of three: this one mixes the faces of tools/people/cast.py, fits hair,
brows and lashes to them and cuts the pictures of skin and hair. The second
step, tools/retouch_faces.py, makes small changes; the third one,
tools/make_people.gd, packs everything into assets/people/.

Needs Pillow and the downloaded files in SOURCE, see docs/ASSETS.md. Run it
with plain Python, without arguments: python3 tools/make_faces.py"""
import json
import math
from pathlib import Path

from PIL import Image, ImageFilter

from people.cast import CAST, SKINS
from people.hands import right_hand
from people.locks import BEARDS, PARTED, STYLES, Scalp, density, grow, grow_beard, grow_parted, picture, shaved
from people.makehuman import Clothing, Human
from people.numbers import Store, normals_of
from people.pictures import hand_place, make_hair_picture, make_hand_picture, make_skin_picture, skin_place

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / ".godot" / "makehuman"
CORE = SOURCE / "mh"
PACKS = SOURCE / "src"
SYSTEM = PACKS / "makehuman_system_assets"
OUTPUT = ROOT / ".godot" / "faces"
PICTURES = ROOT / "assets" / "people"

MAKE_PICTURES = True
# Where the eyes of every figure are, metres: aside, height, forward (FigureRig.JOINTS).
EYE = (0.0315, 1.682, 0.071)
# Skin reaches down to here, metres below the eyes, and so far aside.
LOWEST = 0.262
WIDEST = 0.105
UNITS = "expression/units/caucasian/"
EXPRESSIONS = {
    "blink": {"eye-left-closure": 1.0, "eye-right-closure": 1.0},
    "open": {"mouth-open": 0.38, "mouth-part-later": 0.20},
    "smile": {"mouth-corner-puller": 0.55, "mouth-retraction": 0.12, "eye-left-slit": 0.22, "eye-right-slit": 0.22},
    "frown": {"eyebrows-left-down": 0.6, "eyebrows-right-down": 0.6, "eye-left-slit": 0.25, "eye-right-slit": 0.25, "mouth-compression": 0.2},
    "raise": {"eyebrows-left-up": 0.6, "eyebrows-right-up": 0.6, "eye-left-opened-up": 0.3, "eye-right-opened-up": 0.3},
}
# Upper edge of the beard: how far aside, height over the eyes, metres.
BEARD_LINE = [(0.0, -0.055), (0.012, -0.054), (0.024, -0.058), (0.033, -0.069), (0.042, -0.066), (0.055, -0.050), (0.064, -0.026), (0.070, 0.004), (0.078, 0.020)]
# Points that tell how wide, high and deep a head is.
HEAD_MEASURE = ((5399, 11998), (791, 881), (962, 5320))


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def along(line, x):
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        if x <= x1:
            return y0 + (y1 - y0) * max(x - x0, 0.0) / (x1 - x0)
    return line[-1][1]


def softened(body, faces, place, times):
    """The base has a dent between cheek and jaw; it is smoothed away."""
    near = {}
    for face in faces:
        ids = [v for v, _ in face]
        for i, v in enumerate(ids):
            near.setdefault(v, set()).update((ids[i - 1], ids[(i + 1) % len(ids)]))
    strong = {}
    for v in near:
        x, y, z = place(body[v])
        y -= EYE[1]
        s = smooth(0.030, 0.045, abs(x)) * smooth(-0.150, -0.120, y) * smooth(-0.012, -0.036, y) * smooth(0.030, 0.012, z)
        if s > 0.0:
            strong[v] = s * 0.5
    body = list(body)
    for _ in range(times):
        moved = {}
        for v, s in strong.items():
            around = near[v]
            middle = [sum(body[i][k] for i in around) / len(around) for k in range(3)]
            moved[v] = [body[v][k] + (middle[k] - body[v][k]) * s for k in range(3)]
        for v, p in moved.items():
            body[v] = p
    return body


def both_sides(shares):
    """"both/eyes/eye-scale-incr" becomes "eyes/l-eye-scale-incr" and "eyes/r-...". """
    result = {}
    for name, share in shares.items():
        if name.startswith("both/"):
            _, folder, what = name.split("/")
            result[f"{folder}/l-{what}"] = share
            result[f"{folder}/r-{what}"] = share
        else:
            result[name] = share
    return result


class Placed:
    """Moves points of MakeHuman to where the head of a figure is."""

    def __init__(self, human, points):
        left = human.middle("helper-l-eye", points)
        self.eye = left
        self.scale = EYE[0] / left[0]

    def __call__(self, p):
        x = -p[0] * self.scale
        y = EYE[1] + (p[1] - self.eye[1]) * self.scale
        z = -EYE[2] - (p[2] - self.eye[2]) * self.scale
        # The neck of the figures stands a little further forward.
        return (x, y, z - 0.022 * smooth(1.625, 1.50, y))


def cut(faces):
    """Corners with their own texture place, and triangles. The mesh is not
    mirrored, only turned half around, so the order of corners stays."""
    index, corners, triangles = {}, [], []
    for face in faces:
        ids = []
        for corner in face:
            if corner not in index:
                index[corner] = len(corners)
                corners.append(corner)
            ids.append(index[corner])
        for k in range(1, len(ids) - 1):
            triangles.append((ids[0], ids[k], ids[k + 1]))
    return corners, triangles


def skin_colors(human, corners, plain, place):
    """Red: hair of the head, green: beard, blue: lips, alpha: light in hollows (later)."""
    woman = Image.open(next((SYSTEM / "skins" / "young_caucasian_female").glob("*.png"))).convert("RGB").filter(ImageFilter.GaussianBlur(3))
    lips = set()
    for name in ("mouth/mouth-upperlip-volume-incr", "mouth/mouth-lowerlip-volume-incr"):
        lips.update(human.target(name))
    result = []
    for v, t in corners:
        u, w = human.uvs[t]
        spot = (min(int(u * 2048), 2047), min(int((1.0 - w) * 2048), 2047))
        x, y, z = place(plain[v])
        hair = density((x, y, z), EYE[1]) * (0.7 + 0.3 * shaved((x, y, z)))  # over 0.7: a friar shaves it
        x, y = abs(x), y - EYE[1]
        r, g, b = woman.getpixel(spot)
        red = smooth(1.75, 2.35, r / max(g, 1.0)) if v in lips and x < 0.034 and -0.095 < y < -0.05 else 0.0
        line = along(BEARD_LINE, x)
        beard = smooth(line + 0.007, line - 0.021, y) * smooth(-0.150, -0.112, y) * smooth(0.022, -0.006, z)
        result.append([hair, beard * (1.0 - min(red * 1.5, 1.0)), red, 1.0])
    return result


def hollows(points, normals, triangles, ways=60, size=150):
    """How much of the sky every point sees, from pictures of the depth from many sides."""
    middle = (0.0, 1.62, 0.0)
    reach = 0.24
    light = [0.0] * len(points)
    most = [1e-6] * len(points)
    for k in range(ways):
        y = 1.0 - (k + 0.5) * 2.0 / ways * 0.92
        r = math.sqrt(max(1.0 - y * y, 0.0))
        a = k * 2.399963
        d = (math.cos(a) * r, y, math.sin(a) * r)
        side = (-d[2], 0.0, d[0])
        long = math.hypot(side[0], side[2]) or 1.0
        side = (side[0] / long, 0.0, side[2] / long)
        up = (d[1] * side[2], d[2] * side[0] - d[0] * side[2], -d[1] * side[0])
        flat = []
        for p in points:
            q = (p[0] - middle[0], p[1] - middle[1], p[2] - middle[2])
            flat.append((((q[0] * side[0] + q[2] * side[2]) / reach * 0.5 + 0.5) * size, ((q[0] * up[0] + q[1] * up[1] + q[2] * up[2]) / reach * 0.5 + 0.5) * size, q[0] * d[0] + q[1] * d[1] + q[2] * d[2]))
        depth = [-9.0] * (size * size)
        for ia, ib, ic in triangles:
            xa, ya, za = flat[ia]
            xb, yb, zb = flat[ib]
            xc, yc, zc = flat[ic]
            whole = (xb - xa) * (yc - ya) - (xc - xa) * (yb - ya)
            if abs(whole) < 1e-9:
                continue
            for py in range(max(int(min(ya, yb, yc)), 0), min(int(max(ya, yb, yc)) + 2, size)):
                for px in range(max(int(min(xa, xb, xc)), 0), min(int(max(xa, xb, xc)) + 2, size)):
                    wb = ((px - xa) * (yc - ya) - (xc - xa) * (py - ya)) / whole
                    wc = ((xb - xa) * (py - ya) - (px - xa) * (yb - ya)) / whole
                    if wb >= -0.01 and wc >= -0.01 and wb + wc <= 1.01:
                        z = za + (zb - za) * wb + (zc - za) * wc
                        if z > depth[py * size + px]:
                            depth[py * size + px] = z
        for i, n in enumerate(normals):
            facing = n[0] * d[0] + n[1] * d[1] + n[2] * d[2]
            if facing > 0.0:
                most[i] += facing
                x, y, z = flat[i]
                px, py = int(x + 0.5), int(y + 0.5)
                if not (0 <= px < size and 0 <= py < size) or z > depth[py * size + px] - 0.004:
                    light[i] += facing
    return [min(light[i] / most[i], 1.0) for i in range(len(points))]


def eyeballs(human, points, place):
    """Two balls. Texture place: distance from the pupil, 1 = half a radius of the ball."""
    around, rings = 28, 13
    rows = []
    for right in (0, 1):
        name = "helper-r-eye" if right else "helper-l-eye"
        middle = place(human.middle(name, points))
        ball = [place(points[i]) for i in human.groups[name]]
        radius = 0.985 * max(math.dist(p, middle) for p in ball)
        for k in range(rings + 1):
            tilt = 1.85 * (k / rings) ** 1.15
            for i in range(around + 1):
                a = math.tau * i / around
                n = (math.sin(tilt) * math.cos(a), math.sin(tilt) * math.sin(a), -math.cos(tilt))
                rows.append((tuple(middle[j] + n[j] * radius for j in range(3)), n, (2.0 * math.sin(min(tilt, 1.57)) * math.cos(a), 2.0 * math.sin(min(tilt, 1.57)) * math.sin(a)), right))
    order = []
    for right in (0, 1):
        base = right * (rings + 1) * (around + 1)
        for k in range(rings):
            for i in range(around):
                a = base + k * (around + 1) + i
                b = a + around + 1
                order += [(a, a + 1, b), (a + 1, b + 1, b)]
    return rows, order


def main():
    human = Human(CORE)
    store = Store()
    table = {"faces": {}, "hair": {}, "brows": []}
    man = human.shape(human.build(1.0, 30, 0.6, 0.45))
    place = Placed(human, man)
    skin = []
    for group, face in human.faces:
        spots = [place(man[c[0]]) for c in face]
        if group == "body" and min(p[1] for p in spots) > EYE[1] - LOWEST and max(abs(p[0]) for p in spots) < WIDEST:
            u, w = human.uvs[face[0][1]]
            if u < 0.17 and w < 0.7:  # hollows behind the eyes
                continue
            skin.append(face)
    teeth = [face for group, face in human.faces if group in ("helper-upper-teeth", "helper-lower-teeth")]
    corners, triangles = cut(skin)
    gums, bites = cut(teeth)
    print(f"skin {len(corners)} points, {len(triangles)} triangles")
    colors = skin_colors(human, corners, man, place)
    uvs = [skin_place(*human.uvs[t]) for _, t in corners]
    table["skin"] = {"uvs": store.add(uvs), "order": store.add(triangles, "i"), "mouth": store.add([1 if human.uvs[t][0] > 0.74 and human.uvs[t][1] < 0.15 else 0 for _, t in corners], "i")}
    reach = [math.dist(m, (0, 0, 0)) for m in (human.target("ears/l-ear-wing-incr").get(v) or human.target("ears/r-ear-wing-incr").get(v) or (0, 0, 0) for v, _ in corners)]
    table["skin"]["ears"] = store.add([smooth(0.15, 0.40, r / max(reach)) for r in reach])
    table["teeth"] = {"order": store.add(bites, "i"), "count": len(gums)}

    lash = Clothing(SYSTEM / "eyelashes" / "eyelashes01", "eyelashes01.obj", "eyelashes01.mhclo")
    brows = [Clothing(SYSTEM / "eyebrows" / f"eyebrow{i + 1:03d}", f"eyebrow{i + 1:03d}.obj", f"eyebrow{i + 1:03d}.mhclo") for i in range(12)]
    lash_corners, lash_triangles = cut([f for _, f in lash.faces])
    table["lashes"] = {"uvs": store.add([lash.uvs[t] for _, t in lash_corners]), "order": store.add(lash_triangles, "i")}
    brow_cut = []
    for one in brows:
        c, t = cut([f for _, f in one.faces])
        brow_cut.append(c)
        table["brows"].append({"uvs": store.add([one.uvs[k] for _, k in c]), "order": store.add(t, "i")})

    used = set()
    ear_points = {v for name in ("ears/l-ear-wing-incr", "ears/r-ear-wing-incr") for v, m in human.target(name).items() if math.dist(m, (0, 0, 0)) > 0.02}
    bare = [[v for v, _ in f] for f in skin if not any(v in ear_points for v, _ in f)]
    bare = [(f[0], f[k], f[k + 1]) for f in bare for k in range(1, len(f) - 1)]
    on_head = [place(p) for p in man]
    scalp = Scalp(on_head, normals_of(on_head, bare), bare, EYE[1])
    # Long hair lies on neck and back too.
    whole = [[v for v, _ in f] for group, f in human.faces if group == "body" and not any(v in ear_points for v, _ in f)]
    whole = [(f[0], f[k], f[k + 1]) for f in whole for k in range(1, len(f) - 1)]
    whole = [t for t in whole if all(on_head[i][1] > EYE[1] - 0.45 and abs(on_head[i][0]) < 0.20 for i in t)]
    long_scalp = Scalp(on_head, normals_of(on_head, whole), [t for t in whole if on_head[t[0]][1] < EYE[1] - LOWEST] + bare, EYE[1])
    grown = {name: grow(scalp, name, 7) for name in STYLES} | {name: grow_parted(long_scalp, name, 7) for name in PARTED}
    held = {name: [(long_scalp if name in PARTED else scalp).surface(p) for p in one["points"]] for name, one in grown.items()}
    for spots in held.values():
        for ids, _, _, _ in spots:
            used.update(ids)
    used = sorted(used)
    number = {v: i for i, v in enumerate(used)}
    for name, one in grown.items():
        spots = held[name]
        under = [tuple(sum(on_head[i][k] * s for i, s in zip(ids, shares)) for k in range(3)) for ids, shares, _, _ in spots]
        table["hair"][name] = {"uvs": store.add(one["uvs"]), "order": store.add(one["order"], "i"), "normals": store.add(one["normals"]), "tones": store.add(one["tones"]),
            "where": store.add([[number[i] for i in ids] for ids, _, _, _ in spots], "i"), "shares": store.add([s[1] for s in spots]),
            "off": store.add([tuple(p[k] - q[k] for k in range(3)) for p, q in zip(one["points"], under)])}
        print(f"hair {name}: {len(one['points'])} points, {len(one['order'])} triangles")

    # Beards hang on the skin itself, so that they move with the mouth.
    corner_of, thick_at = {}, [0.0] * len(man)
    for i, (v, _) in enumerate(corners):
        corner_of.setdefault(v, i)
        thick_at[v] = colors[i][1]
    table["beards"] = {}
    for name in BEARDS:
        one = grow_beard(scalp, name, 3, thick_at)
        spots = [scalp.surface(p) for p in one["points"]]
        under = [tuple(sum(on_head[i][k] * s for i, s in zip(ids, shares)) for k in range(3)) for ids, shares, _, _ in spots]
        table["beards"][name] = {"uvs": store.add(one["uvs"]), "order": store.add(one["order"], "i"), "normals": store.add(one["normals"]), "tones": store.add(one["tones"]),
            "where": store.add([[corner_of[i] for i in s[0]] for s in spots], "i"), "shares": store.add([s[1] for s in spots]),
            "off": store.add([tuple(p[k] - q[k] for k in range(3)) for p, q in zip(one["points"], under)])}
        print(f"beard {name}: {len(one['points'])} points, {len(one['order'])} triangles")

    keys = [v for v, _ in corners]
    shade = {}
    full_scale = place.scale
    for name, who in CAST.items():
        plain = human.shape(human.build(*who["body"]))
        body = human.shape(both_sides(who["shape"]), plain)
        place = Placed(human, body)
        kind = "man" if who["body"][0] > 0.5 else "woman"
        body = softened(body, skin, place, 40 if kind == "woman" or who["body"][1] < 15 else 14)
        points = [place(body[v]) for v, _ in corners]
        normals = normals_of(points, triangles, keys)
        if kind not in shade:
            shade[kind] = hollows(points, normals, triangles)
        entry = {"skin": who["skin"], "brows": who["brows"], "scale": place.scale, "points": store.add(points), "normals": store.add(normals),
            "colors": store.add([[c[0], c[1], c[2], a] for c, a in zip(colors, shade[kind])]), "shapes": {}}
        rows, order = eyeballs(human, body, place)
        entry["eyes"] = {"points": store.add([r[0] for r in rows]), "normals": store.add([r[1] for r in rows])}
        if "eyes" not in table:
            table["eyes"] = {"uvs": store.add([r[2] for r in rows]), "right": store.add([r[3] for r in rows], "i"), "order": store.add(order, "i")}
        brow = brows[who["brows"]]

        def trims(at):
            tooth = [(p[0] * 0.80, p[1], p[2] + 0.0045) for p in (place(at[v]) for v, _ in gums)]
            hairs = [place(p) for p in lash.fit(at)]
            arch = [place(p) for p in brow.fit(at)]
            return tooth, [hairs[v] for v, _ in lash_corners], [arch[v] for v, _ in brow_cut[who["brows"]]]

        tooth, hairs, arch = trims(body)
        entry["teeth"], entry["lashes"], entry["arch"] = store.add(tooth), store.add(hairs), store.add(arch)
        for shape, parts in EXPRESSIONS.items():
            moved = human.shape({UNITS + n: s for n, s in parts.items()}, body)
            there = [place(moved[v]) for v, _ in corners]
            tooth, hairs, arch = trims(moved)
            entry["shapes"][shape] = {"points": store.add(there), "normals": store.add(normals_of(there, triangles, keys)), "teeth": store.add(tooth), "lashes": store.add(hairs), "arch": store.add(arch)}
        entry["skull"] = store.add([place(body[v]) for v in used])
        entry["hair_scale"] = [abs(body[a][k] - body[b][k]) / abs(man[a][k] - man[b][k]) * place.scale / full_scale for k, (a, b) in enumerate(HEAD_MEASURE)]
        table["faces"][name] = entry
        print("face", name)
    table["hands"] = {}
    for name, body in (("man", human.shape(human.build(1.0, 32, 0.6, 0.4))), ("woman", human.shape(human.build(0.0, 26, 0.45, 0.35)))):
        faces, placed, holds = right_hand(human, body)
        corners, triangles = cut(faces)
        points = [placed[v] for v, _ in corners]
        table["hands"][name] = {"points": store.add(points), "normals": store.add(normals_of(points, triangles, [v for v, _ in corners])), "holds": store.add([holds[v] for v, _ in corners]),
            "uvs": store.add([hand_place(*human.uvs[t]) for _, t in corners]), "order": store.add(triangles, "i")}
        print(f"hand of a {name}: {len(points)} points")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "faces.json").write_text(json.dumps(table))
    (OUTPUT / "faces.bin").write_bytes(store.data)
    if MAKE_PICTURES:
        make_skin_picture(SYSTEM / "skins", PICTURES / "skins.webp", SKINS)
        make_hand_picture(SYSTEM / "skins" / "young_caucasian_male", PICTURES / "hands.webp")
        make_hair_picture(SYSTEM, PICTURES / "hair.webp", picture())


main()
