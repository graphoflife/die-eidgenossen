"""Draws what the checker found (.godot/check/*.json) onto the plan of Lucerne 1478."""
import glob
import json
from PIL import Image, ImageDraw

FOLDERS = [".godot/check/before", ".godot/check"]
PICTURE = ".godot/check/map.png"
SCALE = 2.0
LEFT, TOP, WIDE, HIGH = -460, -260, 620, 610
COLOURS = {"gap": (230, 40, 40), "step": (240, 130, 20), "offset": (240, 190, 0), "invisible": (190, 40, 220),
           "one walks": (40, 120, 240), "house": (0, 170, 170), "stuck": (0, 0, 0), "bumps": (90, 90, 90)}


def spot(x, z):
    return ((x - LEFT) * SCALE, (z - TOP) * SCALE)


def draw(folder):
    picture = Image.new("RGB", (int(WIDE * SCALE), int(HIGH * SCALE)), (236, 232, 218))
    pen = ImageDraw.Draw(picture)
    plan = json.load(open("data/lucerne_1478.json"))
    for bank in ("right_bank", "left_bank"):
        pen.line([spot(*p) for p in plan[bank]], fill=(90, 140, 190), width=4)
    for street in plan["streets"]:
        pen.line([spot(*p) for p in street[2]], fill=(205, 195, 170), width=int(street[1] * 4))
    for line in plan["bridges"].values():
        pen.line([spot(*p) for p in line], fill=(140, 100, 60), width=5)
    total = 0
    for file in glob.glob(folder + "/lucerne_1478_*.json"):
        for kind, places in json.load(open(file)).items():
            colour = next((c for k, c in COLOURS.items() if kind.startswith(k)), (120, 0, 0))
            for x, z, _y, _much in places:
                total += 1
                a, b = spot(x, z)
                pen.ellipse([a - 4, b - 4, a + 4, b + 4], fill=colour)
    pen.text((10, 10), "%s: %d places" % (folder, total), fill=(0, 0, 0))
    for i, (name, colour) in enumerate(COLOURS.items()):
        pen.ellipse([10, 32 + i * 16, 20, 42 + i * 16], fill=colour)
        pen.text((26, 30 + i * 16), name, fill=(0, 0, 0))
    return picture


sheets = [draw(folder) for folder in FOLDERS]
whole = Image.new("RGB", (sum(s.width for s in sheets) + 10, sheets[0].height), (255, 255, 255))
whole.paste(sheets[0], (0, 0))
whole.paste(sheets[1], (sheets[0].width + 10, 0))
whole.save(PICTURE)
print(PICTURE)
