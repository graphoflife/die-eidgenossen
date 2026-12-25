#!/usr/bin/env python3
"""Cuts the ground of the Ranft, every 2 m, out of swisstopo's swissALTI3D.

data/land/fine/ranft.webp: red + 256 * green = height above `base` in steps of `unit`;
data/land/fine/ranft.json: where it lies. Coordinates LV03, metres east and north
(the source is in LV95 = LV03 + 2000000 / + 1000000 to within about two metres).
These are the heights of today, with today's roads and terraces.

CANNOT RUN AGAIN AS IT IS: the six tiles (7.3 MB) were deleted after the cut, as the
user wished. Addresses: docs/RANFT_1478.md. Needs Pillow; run with python3 -I.
"""
import json
import os

from PIL import Image

SOURCE = os.path.expanduser("~/.cache/die_eidgenossen_ranft/")
TILE = "swissalti3d_2022_%d-%d_2_2056_5728.tif"
WEST, NORTH, SIDE = 662900, 191900, 600   # 1.2 km: the place and 88 m around it
STEP, UNIT, BASE = 2, 0.05, 500
OUTPUT = "data/land/fine/"

if __name__ == "__main__":
    ground = Image.new("F", (SIDE, SIDE), -1.0)
    for east in (662, 663, 664):
        for north in (190, 191):
            tile = Image.open(SOURCE + TILE % (2000 + east, 1000 + north))
            ground.paste(tile, ((east * 1000 - WEST) // STEP, (NORTH - north * 1000 - 1000) // STEP))
    low, high = ground.getextrema()
    assert low > BASE and high - BASE < 65535 * UNIT, (low, high)
    heights = list(ground.get_flattened_data())
    steps = [round((h - BASE) / UNIT) for h in heights]
    data = bytes(b for s in steps for b in (s & 255, s >> 8, 0))
    os.makedirs(OUTPUT, exist_ok=True)
    Image.frombytes("RGB", (SIDE, SIDE), data).save(OUTPUT + "ranft.webp", "WEBP", lossless=True, quality=100, method=6, exact=True)
    assert Image.open(OUTPUT + "ranft.webp").convert("RGB").tobytes() == data
    with open(OUTPUT + "ranft.webp.import", "w") as out:
        out.write('[remap]\n\nimporter="image"\ntype="Image"\n\n[params]\n')
    with open(OUTPUT + "ranft.json", "w") as out:
        json.dump({"name": "Ranft", "picture": "ranft.webp", "corner": [WEST + 1, NORTH - 1], "step": STEP, "base": BASE, "unit": UNIT,
                   "source": "swissALTI3D 2 m, 2022, ©swisstopo"}, out, ensure_ascii=False)
    print("%.1f to %.1f m, %d kB" % (low, high, os.path.getsize(OUTPUT + "ranft.webp") // 1024))
    # Against the heights 25 m apart that the game has now.
    middle = Image.open("data/land/middle.png").load()
    off, gorge = [], []
    for x in range(662925, 664080, 25):
        for y in range(190725, 191880, 25):
            red, green, _ = middle[(x - 608800) // 25, (256200 - y) // 25]
            fine = heights[(NORTH - y) // STEP * SIDE + (x - WEST) // STEP]
            off.append(fine - (red + 256 * green) * 0.25)
    off.sort()
    print("fine minus coarse: middle %.1f m, from %.1f to %.1f, 90 %% between %.1f and %.1f" % (off[len(off) // 2], off[0], off[-1], off[len(off) // 20], off[-len(off) // 20]))
    for north in (191500, 191280, 191050):
        row = (NORTH - north) // STEP
        line = heights[row * SIDE + 280:row * SIDE + 460]
        lowest = line.index(min(line))
        print("section at N %d: brook at E %d, %.0f m;" % (north, WEST + (280 + lowest) * 2, min(line)), "heights every 20 m:", [round(h) for h in line[::10]])
    # A relief to look at.
    shade = Image.new("L", (SIDE, SIDE))
    shade.putdata([max(0, min(255, int(150 + 45 * (heights[min(i + SIDE + 1, len(heights) - 1)] - h)))) for i, h in enumerate(heights)])
    shade.save(os.path.expanduser("~/.cache/die_eidgenossen_ranft/relief.png"))
