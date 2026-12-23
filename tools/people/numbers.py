"""Small helpers of the tools that make people."""
import math
from array import array


class Store:
    """Lists of numbers in one file, described by a small table."""

    def __init__(self):
        self.data = bytearray()

    def add(self, rows, kind="f"):
        flat = array(kind, (n for row in rows for n in row) if rows and hasattr(rows[0], "__len__") else rows)
        start = len(self.data)
        self.data += flat.tobytes()
        while len(self.data) % 4:
            self.data += b"\0"
        return [start, len(flat), kind]

    def read(self, entry):
        start, count, kind = entry
        result = array(kind)
        result.frombytes(self.data[start:start + count * 4])
        return result

    def rows(self, entry, wide=3):
        flat = self.read(entry)
        return [tuple(flat[i:i + wide]) for i in range(0, len(flat), wide)]


def normals_of(points, triangles, keys=None):
    """Soft normals; corners with the same key share theirs."""
    keys = keys or range(len(points))
    sums = {}
    for a, b, c in triangles:
        pa, pb, pc = points[a], points[b], points[c]
        ux, uy, uz = pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]
        vx, vy, vz = pc[0] - pa[0], pc[1] - pa[1], pc[2] - pa[2]
        n = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        for i in (a, b, c):
            s = sums.setdefault(keys[i], [0.0, 0.0, 0.0])
            s[0] += n[0]
            s[1] += n[1]
            s[2] += n[2]
    result = []
    for i in range(len(points)):
        s = sums.get(keys[i], (0.0, 1.0, 0.0))
        size = math.sqrt(s[0] ** 2 + s[1] ** 2 + s[2] ** 2) or 1.0
        result.append((s[0] / size, s[1] / size, s[2] / size))
    return result
