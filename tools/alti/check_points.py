"""Heights straight out of the originals, read by another program than thin.c (Pillow), at random
points of the net, for tools/true_heights_test.tscn. Run: python3 tools/alti/check_points.py"""
import os
import glob
import json
import random

from PIL import Image

TILES = os.path.expanduser("~/Documents/CodingProjects/swisstopo_data/swissalti3d_2m/tiles")
WANTED = "*"                     # which tiles
MOST = 500                       # so many of them, picked at random
EACH = 40                        # points in every tile
OUT = ".godot/geo/check_points.json"

random.seed(7)
points = []
paths = sorted(glob.glob(TILES + "/*/" + WANTED + ".tif"))
for path in sorted(random.sample(paths, min(MOST, len(paths)))):
    e, n = map(int, path[:-4].rsplit("/", 1)[1].split("_"))
    picture = Image.open(path)
    for _ in range(EACH):
        x, y = random.randrange(500), random.randrange(500)
        height = picture.getpixel((x, y))
        if height > 0:           # beyond the border of the country nothing is measured
            points.append([(e - 2000) * 1000 + 1 + 2 * x, (n + 1 - 1000) * 1000 - 1 - 2 * y, round(height, 3)])
json.dump(points, open(OUT, "w"))
print(len(points), "points")
