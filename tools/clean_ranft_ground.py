#!/usr/bin/env python3
"""Takes what is of today out of the real ground of the Ranft.

Reads data/land/fine/ranft.webp (heights of 2022, see make_ranft_ground.py) and
writes data/land/fine/ranft_1478.webp, which the game uses.
1. ROADS, YARDS and SPOTS are cut out and filled from the ground around them, as
   evenly as a stretched skin.
2. Gentle ground is smoothed over SMOOTH metres: edges of streets, house platforms.
   Steep ground, rock ribs and gullies stay exactly as measured.
What exactly is modern was read by eye from a relief, so it is a guess.
Coordinates: metres east and south of the middle of the place. Needs Pillow; no arguments.
"""
import json
import math

from PIL import Image, ImageDraw

FOLDER = "data/land/fine/"
MIDDLE = (663500, 191280)
# Points of a road, then its half width including cuts and banks.
ROADS = [
    # The road to the Melchtal on the eastern side, and the lane that leaves it.
    ([(520, -270), (470, -180), (455, -130), (437, -90), (410, -45), (380, 0), (357, 45), (350, 90), (343, 130), (345, 180), (358, 230), (365, 270),
      (358, 310), (345, 350), (343, 380), (355, 415), (385, 450), (410, 475), (440, 500), (480, 530)], 15),
    ([(425, -75), (390, -60), (340, -5), (300, 40)], 5),
    ([(405, 205), (425, 265), (425, 300), (412, 350)], 9),
    # Streets of the Flueeli.
    ([(-200, -520), (-190, -430), (-178, -350), (-172, -310), (-190, -270)], 9),
    ([(-352, 50), (-356, 110), (-358, 150)], 7),
    ([(-375, 165), (-330, 190), (-300, 230), (-270, 262), (-248, 295), (-235, 350), (-190, 400), (-170, 450), (-160, 520)], 11),
    ([(-245, 300), (-180, 350), (-137, 380), (-136, 440), (-120, 480), (-95, 520)], 8),
    ([(-172, -182), (-130, -240)], 9), ([(-174, -181), (-140, -183)], 7),
]
# Corners of hotel terraces, farm yards and works.
YARDS = [
    [(-275, -520), (-195, -520), (-182, -400), (-172, -310), (-190, -270), (-212, -280), (-208, -335), (-235, -352), (-292, -345), (-275, -400)],
    [(-385, 150), (-298, 155), (-272, 235), (-280, 292), (-325, 285), (-380, 262)],
    [(-202, 108), (-150, 102), (-130, 150), (-140, 168), (-180, 172)],
    [(355, 120), (425, 130), (430, 215), (405, 250), (365, 235)],
]
# Middle and radius: chapels, houses, a pond, a parking place.
SPOTS = [(-21, -9, 14), (8, 0, 15), (60, 101, 13), (145, 342, 13), (-322, -135, 22), (-193, -212, 15), (-165, -240, 11), (-228, 235, 13), (-402, -448, 16)]
SMOOTH = 7.0
# Ground counts as gentle below the first slope and as steep above the second.
GENTLE = (0.24, 0.42)
# So near to steep ground nothing is smoothed.
KEEP = 14
ROUNDS = 900


def blurred(values, side, metres, step):
    """Three box filters in a row are nearly a bell."""
    reach = max(1, round(metres / step))
    for _ in range(3):
        for down in (False, True):
            out = [0.0] * len(values)
            for line in range(side):
                start, stride = (line, side) if down else (line * side, 1)
                row = [values[start + stride * k] for k in range(side)]
                padded = [row[0]] * reach + row + [row[-1]] * reach
                total = sum(padded[:2 * reach])
                for k in range(side):
                    total += padded[k + 2 * reach]
                    out[start + stride * k] = total / (2 * reach + 1)
                    total -= padded[k]
            values = out
    return values


if __name__ == "__main__":
    with open(FOLDER + "ranft.json") as file:
        about = json.load(file)
    picture = Image.open(FOLDER + about["picture"]).convert("RGB")
    side, step = picture.size[0], about["step"]
    raw = picture.tobytes()
    heights = [(raw[i] + 256 * raw[i + 1]) * about["unit"] for i in range(0, len(raw), 3)]

    def pixel(at):
        return (MIDDLE[0] + at[0] - about["corner"][0]) / step, (about["corner"][1] - MIDDLE[1] + at[1]) / step

    mask = Image.new("L", (side, side))
    draw = ImageDraw.Draw(mask)
    for points, half in ROADS:
        draw.line([pixel(p) for p in points], fill=255, width=round(2 * half / step), joint="curve")
    for corners in YARDS:
        draw.polygon([pixel(p) for p in corners], fill=255)
    for x, z, radius in SPOTS:
        (a, b), r = pixel((x, z)), radius / step
        draw.ellipse([a - r, b - r, a + r, b + r], fill=255)
    inside = [i for i, m in enumerate(mask.tobytes()) if m and 0 < i % side < side - 1 and side <= i < side * (side - 1)]
    before = list(heights)
    # Start from a wide blur, then let every point become the mean of its neighbours.
    wide = blurred(heights, side, 24, step)
    for i in inside:
        heights[i] = wide[i]
    halves = [[i for i in inside if (i % side + i // side) % 2 == k] for k in (0, 1)]
    for _ in range(ROUNDS):
        for half in halves:
            for i in half:
                heights[i] += 1.9 * ((heights[i - 1] + heights[i + 1] + heights[i - side] + heights[i + side]) * 0.25 - heights[i])

    broad = blurred(heights, side, 8, step)
    soft = blurred(heights, side, SMOOTH, step)
    slopes = [0.0] * len(heights)
    for i in range(side, side * (side - 1)):
        slopes[i] = math.hypot(broad[i + 1] - broad[i - 1], broad[i + side] - broad[i - side]) / (2 * step)
    # The crest of a rib is level, but belongs to the steep ground on both sides.
    for stride in (1, side):
        reach = round(KEEP / step)
        slopes = [max(slopes[max(i - reach * stride, 0):i + reach * stride + 1:stride]) for i in range(len(slopes))]
    for i in range(side, side * (side - 1)):
        slope = slopes[i]
        share = min(max((GENTLE[1] - slope) / (GENTLE[1] - GENTLE[0]), 0.0), 1.0)
        heights[i] += (soft[i] - heights[i]) * share * share * (3 - 2 * share)

    data = bytes(b for h in heights for b in (round(h / about["unit"]) & 255, round(h / about["unit"]) >> 8, 0))
    Image.frombytes("RGB", (side, side), data).save(FOLDER + "ranft_1478.webp", "WEBP", lossless=True, quality=100, method=6, exact=True)
    with open(FOLDER + "ranft_1478.webp.import", "w") as out:
        out.write('[remap]\n\nimporter="image"\ntype="Image"\n\n[params]\n')
    about.update(name="Ranft, 1478", picture="ranft_1478.webp", source=about["source"] + ", changed: roads, yards and platforms of today taken out")
    with open(FOLDER + "ranft_1478.json", "w") as out:
        json.dump(about, out, ensure_ascii=False)
    changes = sorted(abs(a - b) for a, b in zip(before, heights))
    print("%d of %d points filled; change: half below %.2f m, 1 %% above %.1f m, most %.1f m" % (len(inside), len(heights), changes[len(changes) // 2], changes[-len(changes) // 100], changes[-1]))
