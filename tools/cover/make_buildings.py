"""Every building of today where it really stands: out of the outlines of swissTLM3D 2026-02 ((c) swisstopo)
into data/land/buildings.land. The outlines are only a part of the great zip file; that part is unpacked here.

    python3 -I tools/cover/make_buildings.py

Layout, little endian: "BLD1", number of tiles, then per tile level, column, row, houses, offset, bytes packed (zstd).
What is in a tile says main() of buildings.c. Read by scripts/land/real_houses.gd."""
from compression import zstd
import os
import struct
import subprocess
import zlib

HOME = os.path.expanduser("~/Documents/CodingProjects/swisstopo_data/tlm3d_buildings")
PART = HOME + "/footprints.part"
BEGINS = 29690060        # where this part begins in the zip file
MEMBERS = {              # name -> where its header lies in the zip file, bytes unpacked, checksum
    "ost.dbf": (29690149, 1076530374, 0x0e6a0d5d), "ost.shp": (86628812, 1036413720, 0x89f16d2d),
    "west.dbf": (463516809, 1237687161, 0x8b8bd9f4), "west.shp": (529002109, 1199251220, 0xa0cd7c91)}
PROGRAM = ".godot/geo/buildings"
RAW = HOME + "/houses.raw"
OUT = "data/land/buildings.land"
HOUSE = 13               # bytes of one house
SQUEEZE = 19


def unpack(name):
    path = "%s/%s" % (HOME, name)
    begins, size, right = MEMBERS[name]
    if os.path.exists(path) and os.path.getsize(path) == size:
        return path
    check, wrote, stream = 0, 0, zlib.decompressobj(-15)
    with open(PART, "rb") as file, open(path + ".new", "wb") as out:
        file.seek(begins - BEGINS)
        head = file.read(30)
        assert head[:4] == b"PK\x03\x04", name
        file.seek(sum(struct.unpack("<HH", head[26:30])), 1)
        while not stream.eof:
            data = stream.decompress(file.read(1 << 22))
            check, wrote = zlib.crc32(data, check), wrote + len(data)
            out.write(data)
    assert wrote == size and check == right, "%s is damaged" % name
    os.replace(path + ".new", path)
    return path


def main():
    paths = {name: unpack(name) for name in MEMBERS}
    subprocess.run(["gcc", "-O2", "-Wall", "-o", PROGRAM, "tools/cover/buildings.c", "-lm"], check=True)
    subprocess.run([PROGRAM, RAW, paths["ost.shp"], paths["ost.dbf"], paths["west.shp"], paths["west.dbf"]], check=True)
    data = open(RAW, "rb").read()
    tiles, at = [], 0
    while at < len(data):
        level, column, row, count = struct.unpack_from("<4i", data, at)
        tiles.append((level, column, row, count, zstd.compress(data[at + 16:at + 16 + count * HOUSE], SQUEEZE)))
        at += 16 + count * HOUSE
    offset, head = 8 + 24 * len(tiles), [struct.pack("<4sI", b"BLD1", len(tiles))]
    for level, column, row, count, packed in tiles:
        head.append(struct.pack("<4i2I", level, column, row, count, offset, len(packed)))
        offset += len(packed)
    with open(OUT + ".part", "wb") as file:
        file.write(b"".join(head + [tile[4] for tile in tiles]))
    os.replace(OUT + ".part", OUT)
    print("%d tiles, %.1f MB" % (len(tiles), offset / 1e6))


if __name__ == "__main__":
    main()
