"""Where Switzerland is: data/land/switzerland.png, white inside the national border, black abroad, grey on it.
The border comes out of swissTLMRegio (c) swisstopo. The flight from place to place draws everything abroad white.
Run from the project folder: python3 tools/cover/make_country.py
Needs Pillow."""
import zipfile

from PIL import Image

import make_cover

LAYER = "swissTLMRegio_LANDESGEBIET_LV95"
COUNTRY = "Schweiz"
OUTPUT = "data/land/switzerland.png"
SHRINK = 8            # cells of 25 m per value: 200 m, as FarLand.COUNTRY_SIZE says


def names(data):
    """The whole line of each entry; one asks only whether a name stands in it."""
    count, head, line = int.from_bytes(data[4:8], "little"), int.from_bytes(data[8:10], "little"), int.from_bytes(data[10:12], "little")
    return [data[head + i * line:head + (i + 1) * line].decode("latin-1") for i in range(count)]


def main():
    with zipfile.ZipFile(make_cover.SOURCE) as zipped:
        path = next(n for n in zipped.namelist() if n.endswith(LAYER + ".shp"))
        who, all_shapes = names(zipped.read(path[:-3] + "dbf")), list(make_cover.shapes(zipped.read(path)))
    if len(who) != len(all_shapes):
        raise ValueError("lists of different length")
    picture = Image.new("L", (make_cover.WIDE, make_cover.HIGH))
    for name, rings in zip(who, all_shapes):
        if COUNTRY in name and rings:
            make_cover.draw(picture, rings, 255)
    print("%.0f km2 (41 291 with all lakes)" % (picture.histogram()[255] * make_cover.STEP ** 2 / 1e6))
    picture.resize((make_cover.WIDE // SHRINK, make_cover.HIGH // SHRINK), Image.BOX).save(OUTPUT, optimize=True)


if __name__ == "__main__":
    main()
