"""Writes names, sight lines and measures on the plan of the valley.
First run tools/valley_plan.tscn, which draws the land. Needs Pillow."""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BARE = ROOT / "docs/screenshots/valley_plan_bare.png"
PLAN = ROOT / "docs/pictures/valley_plan.jpg"
FONT = ROOT / "assets/fonts/plan.ttf"
FALLBACK_FONT = "DejaVuSans-Bold.ttf"
SCALE = 2
HALF = 512
CUT = (-452, -512, 372, 300)          # west, north, east, south in metres
INK = (38, 32, 28)
PAPER = (250, 244, 228)
WAY_OUT = (196, 52, 36)

# point, text, shift of the text in pixels, is it a way out?
NAMES = [
    ("rockfall", "1 The buried road", (-250, -120), True),
    ("lake", "2 The lake", (-60, 10), False),
    ("outlet", "2 Outlet under the rock", (30, 60), True),
    ("cliff_top", "3 The cliff, 45 m", (-250, 60), True),
    ("bridge", "4 The gorge, no bridge", (-60, -130), True),
    ("saddle", "5 Snow saddle, 125 m up", (120, -60), True),
    ("abyss", "Abyss: the finest view", (-330, 40), False),
    ("well", "Well, ground for the town", (-120, 62), False),
    ("empty_house", "The empty house", (-90, 24), False),
    ("mill", "Mill", (0, -64), False),
    ("horse_meadow", "Horses", (24, -26), False),
    ("powder_store", "Powder store", (-70, 24), False),
    ("gorge_fall", "Waterfall", (22, -40), False),
]
FREE = [("Wood", -230, -110), ("Fields", -190, 85), ("Meadows", -60, 120), ("Ski run", -20, -400)]
TOWN_RADIUS = 62


def main():
    data = json.loads((ROOT / "data/valley/land.json").read_text())
    west, north, east, south = CUT
    picture = Image.open(BARE).crop((west + HALF, north + HALF, east + HALF, south + HALF))
    picture = picture.resize((picture.width * SCALE, picture.height * SCALE), Image.LANCZOS)
    draw = ImageDraw.Draw(picture)
    font = ImageFont.truetype(str(FONT) if FONT.exists() else FALLBACK_FONT, 25)
    small = ImageFont.truetype(str(FONT) if FONT.exists() else FALLBACK_FONT, 20)

    def spot(point):
        return ((point[0] - west) * SCALE, (point[1] - north) * SCALE)

    def label(at, text, chosen, color=INK):
        box = draw.textbbox(at, text, font=chosen)
        draw.rounded_rectangle((box[0] - 9, box[1] - 6, box[2] + 9, box[3] + 7), 7, fill=PAPER, outline=color, width=2)
        draw.text(at, text, font=chosen, fill=color)

    well = spot(data["points"]["well"])
    for name, _text, _shift, is_way_out in NAMES:
        if is_way_out:
            dashes(draw, well, spot(data["points"]["lake" if name == "outlet" else name]))
    radius = TOWN_RADIUS * SCALE
    draw.ellipse((well[0] - radius, well[1] - radius, well[0] + radius, well[1] + radius), outline=PAPER, width=4)
    for name, text, shift, is_way_out in NAMES:
        at = spot(data["points"][name])
        color = WAY_OUT if is_way_out else INK
        draw.line((at, (at[0] + shift[0] + 40, at[1] + shift[1] + 14)), fill=color, width=3)
        draw.ellipse((at[0] - 8, at[1] - 8, at[0] + 8, at[1] + 8), fill=color, outline=PAPER, width=2)
        label((at[0] + shift[0], at[1] + shift[1]), text, font, color)
    for text, x, z in FREE:
        label(spot((x, z)), text, small)
    left, low = 40, picture.height - 90
    draw.line((left, low, left + 100 * SCALE, low), fill=PAPER, width=6)
    label((left, low + 20), "100 m, north is up. Dashed: what one sees from the well", small)
    PLAN.parent.mkdir(exist_ok=True)
    picture.save(PLAN, quality=88)


def dashes(draw, start, end, piece=14):
    length = math.dist(start, end)
    for i in range(0, int(length / piece), 2):
        a, b = i * piece / length, min((i + 1) * piece / length, 1.0)
        draw.line([(start[0] + (end[0] - start[0]) * t, start[1] + (end[1] - start[1]) * t) for t in (a, b)], fill=WAY_OUT, width=4)


main()
