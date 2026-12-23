"""Reads the free human base of the MakeHuman project (CC0): the mesh, its
shape targets and hair, brows and lashes that are bound to it. Plain Python.

Units of MakeHuman are decimetres, y up, the face looks along +z."""
from pathlib import Path

NEUTRAL_AGE = 25


class Clothing:
    """Something bound to the base mesh: every point hangs on three of its corners."""

    def __init__(self, folder, obj_name, clo_name):
        self.points, self.uvs, self.faces = read_obj(folder / obj_name)
        self.bound = []
        self.scales = {}
        started = False
        for line in (folder / clo_name).open(encoding="utf-8", errors="replace"):
            words = line.split()
            if not words or words[0].startswith("#"):
                continue
            if words[0] in ("x_scale", "y_scale", "z_scale"):
                self.scales[words[0][0]] = (int(words[1]), int(words[2]), float(words[3]))
            elif words[0] == "verts":
                started = True
            elif started and words[0].lstrip("-").isdigit():
                if len(words) >= 9:
                    self.bound.append((tuple(map(int, words[:3])), tuple(map(float, words[3:6])), tuple(map(float, words[6:9]))))
                elif len(words) == 1:
                    i = int(words[0])
                    self.bound.append(((i, i, i), (1.0, 0.0, 0.0), (0.0, 0.0, 0.0)))
            elif words[0] == "delete_verts":
                break

    def size(self, body):
        """How much wider, higher and deeper this body is than the one it was made for."""
        result = []
        for axis, name in enumerate("xyz"):
            if name in self.scales:
                a, b, usual = self.scales[name]
                result.append(abs(body[a][axis] - body[b][axis]) / usual)
            else:
                result.append(1.0)
        return result

    def fit(self, body):
        size = self.size(body)
        return [tuple(sum(w[k] * body[i[k]][axis] for k in range(3)) + off[axis] * size[axis] for axis in range(3)) for i, w, off in self.bound]


def read_obj(path):
    """Points, texture places and faces as (group, [(point, texture place), ...]), counted from 0."""
    points, uvs, faces, group = [], [], [], ""
    for line in path.open(encoding="utf-8", errors="replace"):
        words = line.split()
        if not words:
            continue
        if words[0] == "v":
            points.append(tuple(map(float, words[1:4])))
        elif words[0] == "vt":
            uvs.append(tuple(map(float, words[1:3])))
        elif words[0] == "g":
            group = words[1]
        elif words[0] == "f":
            faces.append((group, [tuple(int(n) - 1 for n in corner.split("/")[:2]) for corner in words[1:]]))
    return points, uvs, faces


class Human:
    def __init__(self, source):
        self.source = Path(source)
        self.points, self.uvs, self.faces = read_obj(self.source / "3dobjs" / "base.obj")
        self.groups = {}
        for group, face in self.faces:
            self.groups.setdefault(group, set()).update(corner[0] for corner in face)
        self._targets = {}

    def target(self, name):
        if name not in self._targets:
            moves = {}
            for line in (self.source / "targets" / (name + ".target")).open():
                words = line.split()
                if len(words) == 4 and words[0][0] != "#":
                    moves[int(words[0])] = tuple(map(float, words[1:]))
            self._targets[name] = moves
        return self._targets[name]

    def build(self, male, age, muscle=0.5, weight=0.5, ideal=1.0):
        """Names and shares of the targets for sex, age, muscles, weight and proportions."""
        if age >= NEUTRAL_AGE:
            old = (min(age, 90) - NEUTRAL_AGE) / 65.0
            ages = {"young": 1.0 - old, "old": old}
        elif age >= 12:
            ages = {"child": 1.0 - (age - 12) / 13.0, "young": (age - 12) / 13.0}
        else:
            ages = {"baby": 1.0 - (age - 1) / 11.0, "child": (age - 1) / 11.0}

        def three(value, names):
            return zip(names, (max(0.0, 1.0 - 2.0 * value), 1.0 - abs(2.0 * value - 1.0), max(0.0, 2.0 * value - 1.0)))

        result = {}
        for sex, sex_share in (("male", male), ("female", 1.0 - male)):
            for year, year_share in ages.items():
                share = sex_share * year_share
                if share <= 0.0:
                    continue
                result[f"macrodetails/caucasian-{sex}-{year}"] = share
                for m_name, m_share in three(muscle, ("minmuscle", "averagemuscle", "maxmuscle")):
                    for w_name, w_share in three(weight, ("minweight", "averageweight", "maxweight")):
                        part = share * m_share * w_share
                        if part <= 0.0:
                            continue
                        result[f"macrodetails/universal-{sex}-{year}-{m_name}-{w_name}"] = part
                        form = f"macrodetails/proportions/{sex}-{year}-{m_name}-{w_name}-idealproportions"
                        if ideal > 0.0 and (self.source / "targets" / (form + ".target")).exists():
                            result[form] = part * ideal
        return result

    def shape(self, shares, start=None):
        points = [list(p) for p in (start or self.points)]
        for name, share in shares.items():
            if share == 0.0:
                continue
            for i, move in self.target(name).items():
                p = points[i]
                p[0] += move[0] * share
                p[1] += move[1] * share
                p[2] += move[2] * share
        return points

    def middle(self, group, points):
        members = self.groups[group]
        return [sum(points[i][axis] for i in members) / len(members) for axis in range(3)]
