"""What lies where in Switzerland today: classes every 25 m, out of swissTLMRegio (swisstopo), as pictures of
TILE x TILE values (today_<column>_<row>.png) and one of everything every 100 m (today_far.png). See scripts/land/cover_map.gd.
Run from the project folder: python3 tools/cover/make_cover.py
Reads the shapefile out of the zip with every length checked; needs Pillow."""
import os
import struct
import zipfile

from PIL import Image, ImageDraw

SOURCE = os.path.expanduser("~/Documents/CodingProjects/swisstopo_data/cover_sources/tlmregio/swisstlmregio_2026_2056.shp.zip")
LAYER = "swissTLMRegio_LandCover"
OUT = "data/land/cover/today"
WEST, TOP, STEP = 2474000, 1306000, 25    # LV95, north-west corner as in true_heights.gd
WIDE, HIGH = 15360, 10240
TILE = 1024
IMPORT = '[remap]\n\nimporter="image"\ntype="Image"\n\n[params]\n'   # Godot shall keep the values as they are
# Value in the picture; what comes later lies over what came before. 0 = nothing said: meadow, field, alp.
CLASSES = [("Wald", 1), ("Fels", 2), ("Geroell", 3), ("Gletscher", 4), ("Sumpf", 5), ("Obstanlage", 6),
           ("Reben", 7), ("Siedl", 8), ("Stadtzentr", 9), ("See", 10), ("Stausee", 11)]
NAMES = ["open", "wood", "rock", "scree", "glacier", "bog", "orchard", "vines", "settled", "town", "lake", "reservoir"]


def kinds(data):
    count, head, line = struct.unpack("<IHH", data[4:12])
    at, place = 32, 1
    while data[at] != 13:
        if data[at:at + 11].split(b"\0")[0] == b"OBJVAL":
            break
        place += data[at + 16]
        at += 32
    width = data[at + 16]
    return [data[head + i * line + place:head + i * line + place + width].decode("latin-1").strip() for i in range(count)]


def shapes(data):
    """Rings of each polygon in pixels of the picture; None for an empty one."""
    at = 100
    while at + 8 <= len(data):
        size = struct.unpack(">i", data[at + 4:at + 8])[0] * 2
        body = data[at + 8:at + 8 + size]
        at += 8 + size
        if len(body) < 44 or struct.unpack("<i", body[:4])[0] not in (5, 15):
            yield None
            continue
        parts, points = struct.unpack("<2i", body[36:44])
        if parts < 1 or points < 3 or 44 + 4 * parts + 16 * points > len(body):
            raise ValueError("broken polygon")
        firsts = list(struct.unpack("<%di" % parts, body[44:44 + 4 * parts])) + [points]
        flat = struct.unpack("<%dd" % (2 * points), body[44 + 4 * parts:44 + 4 * parts + 16 * points])
        rings = []
        for a, b in zip(firsts, firsts[1:]):
            rings.append([((flat[2 * i] - WEST) / STEP - 0.5, (TOP - flat[2 * i + 1]) / STEP - 0.5) for i in range(a, b)])
        yield rings


def is_hole(ring):
    """Outer rings run clockwise on the map; here y points south."""
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:])) < 0


def draw(picture, rings, value):
    xs, ys = [p[0] for r in rings for p in r], [p[1] for r in rings for p in r]
    left, top = int(min(xs)) - 1, int(min(ys)) - 1
    mask = Image.new("1", (int(max(xs)) + 3 - left, int(max(ys)) + 3 - top))
    pen = ImageDraw.Draw(mask)
    for holes in (False, True):
        for ring in rings:
            if len(ring) > 2 and is_hole(ring) == holes:
                pen.polygon([(x - left, y - top) for x, y in ring], fill=0 if holes else 1)
    picture.paste(value, (left, top), mask)


def save(picture, name):
    path = OUT + name + ".png"
    picture.save(path, optimize=True)
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w") as file:
            file.write(IMPORT)


def main():
    with zipfile.ZipFile(SOURCE) as zipped:
        name = next(n for n in zipped.namelist() if n.endswith(LAYER + ".shp"))
        what, all_shapes = kinds(zipped.read(name[:-3] + "dbf")), list(shapes(zipped.read(name)))
    if len(what) != len(all_shapes):
        raise ValueError("lists of different length")
    picture = Image.new("L", (WIDE, HIGH))
    for kind, value in CLASSES:
        for one, rings in zip(what, all_shapes):
            if one == kind and rings:
                draw(picture, rings, value)
    for row in range(HIGH // TILE):
        for column in range(WIDE // TILE):
            save(picture.crop((column * TILE, row * TILE, (column + 1) * TILE, (row + 1) * TILE)), "_%d_%d" % (column, row))
    save(picture.resize((WIDE // 4, HIGH // 4), Image.NEAREST), "_far")
    counts = picture.histogram()
    for i, name in enumerate(NAMES):
        print("%-10s %8.0f km2" % (name, counts[i] * STEP * STEP / 1e6))


if __name__ == "__main__":
    main()
