"""Cuts the pictures of skin and hair for the game out of those of MakeHuman
(CC0). Skin: one layer per kind of skin, all with the same average colour, so
that the game can give every person their own. Hair: grey, the game dyes it."""
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 2048
LAYER = (960, 1376)
# From where in MakeHuman's picture to where in ours; turned = by 90 degrees.
# Head, chest and throat, inside of the mouth.
PIECES = [
    ((1308, 370, 2040, 1746), (0, 0, 732, 1376), False),
    ((428, 50, 1128, 430), (742, 4, 956, 440), True),
    ((1530, 1760, 1914, 2036), (746, 460, 952, 610), False),
]
# Skin of cheeks and forehead has this colour on average.
AVERAGE = (196, 150, 124)
# A clear place of the cheek in our own picture, to measure at.
CHEEK = [(560, 560, 610, 610), (560, 765, 610, 815), (330, 650, 390, 720)]
FOLDERS = {"man": "young_caucasian_male", "man_dark": "young_caucasian_male2", "man_middle": "middleage_caucasian_male", "man_old": "old_caucasian_male",
    "woman": "young_caucasian_female", "woman_fair": "young_caucasian_female2", "woman_middle": "middleage_caucasian_female", "woman_old": "old_caucasian_female"}
HAIR_SIZE = 1024
HAND = (736, 1640, 1140, 2028)
HAND_SIZE = 512


def skin_place(u, v):
    """Place in our picture (down = +) for a place in MakeHuman's (up = +)."""
    x, y = u * SIZE, (1.0 - v) * SIZE
    for (x0, y0, x1, y1), (a0, b0, a1, b1), turned in PIECES:
        if x0 <= x <= x1 and y0 <= y <= y1:
            s, t = (x - x0) / (x1 - x0), (y - y0) / (y1 - y0)
            if turned:
                s, t = t, 1.0 - s
            return (a0 + s * (a1 - a0)) / LAYER[0], (b0 + t * (b1 - b0)) / LAYER[1]
    raise ValueError(f"no piece for {x:.0f}, {y:.0f}")


def hand_place(u, v):
    x0, y0, x1, y1 = HAND
    return (u * SIZE - x0) / (x1 - x0), ((1.0 - v) * SIZE - y0) / (y1 - y0)


def make_hand_picture(folder, path):
    hand = Image.open(next(folder.glob("*.png"))).convert("RGB").crop(HAND).resize((HAND_SIZE, HAND_SIZE), Image.Resampling.LANCZOS)
    hand.save(path, quality=92)
    print("hand", hand.resize((1, 1), Image.Resampling.BOX).getpixel((0, 0)))


def make_skin_picture(source, path, names):
    whole = Image.new("RGB", (LAYER[0], LAYER[1] * len(names)))
    for i, name in enumerate(names):
        old = Image.open(next((source / FOLDERS[name]).glob("*.png"))).convert("RGB")
        layer = Image.new("RGB", LAYER, AVERAGE)
        for box, (a0, b0, a1, b1), turned in PIECES:
            piece = old.crop(box)
            if turned:
                piece = piece.transpose(Image.Transpose.ROTATE_90)
            layer.paste(piece.resize((a1 - a0, b1 - b0), Image.Resampling.LANCZOS), (a0, b0))
        sums = [0.0, 0.0, 0.0]
        for box in CHEEK:
            color = layer.crop(box).resize((1, 1), Image.Resampling.BOX).getpixel((0, 0))
            sums = [s + c / len(CHEEK) for s, c in zip(sums, color)]
        table = []
        for want, is_now in zip(AVERAGE, sums):
            table += [min(int(k * want / is_now + 0.5), 255) for k in range(256)]
        whole.paste(layer.point(table), (0, LAYER[1] * i))
        print("skin", name, [round(s) for s in sums])
    whole.save(path, quality=93, method=4)


def _filled(gray, alpha):
    """The grey of the hair goes on beyond its edge, so that no dark rim shows."""
    result = gray
    for wide in (24, 10, 4, 2):
        weight = alpha.filter(ImageFilter.GaussianBlur(wide))
        lit = ImageChops.multiply(gray, alpha).filter(ImageFilter.GaussianBlur(wide))
        near = Image.new("L", gray.size)
        near.putdata([min(int(a * 255 / b), 255) if b > 3 else -1 for a, b in zip(lit.getdata(), weight.getdata())])
        known = weight.point(lambda w: 255 if w > 3 else 0)
        result = Image.composite(near, result, ImageChops.multiply(known, ImageChops.invert(alpha.point(lambda a: 255 if a > 60 else 0))))
    return result


def make_hair_picture(system, path, locks):
    """One layer of locks, then lashes, then brows."""
    layers = [locks]
    half = HAIR_SIZE // 2
    quarter = HAIR_SIZE // 4
    small = Image.new("LA", (HAIR_SIZE, HAIR_SIZE), (128, 0))
    small.paste(Image.open(system / "eyelashes" / "eyelashes01" / "eyelashes01.png").convert("LA").resize((half, half)), (0, 0))
    layers.append(small)
    whole = Image.new("LA", (HAIR_SIZE, HAIR_SIZE * (len(layers) + 1)))
    for i, layer in enumerate(layers):
        whole.paste(layer, (0, i * HAIR_SIZE))
    brows = Image.new("LA", (HAIR_SIZE, HAIR_SIZE), (128, 0))
    for i in range(12):
        one = Image.open(system / "eyebrows" / f"eyebrow{i + 1:03d}" / f"eyebrow{i + 1:03d}.png").convert("RGBA").getchannel("A").resize((quarter, quarter), Image.Resampling.LANCZOS)
        brows.paste(Image.merge("LA", (Image.new("L", one.size, 128), one)), (i % 4 * quarter, i // 4 * quarter))
    whole.paste(brows, (0, len(layers) * HAIR_SIZE))
    whole.convert("RGBA").save(path, quality=92, method=4, exact=True)
    eye = Image.open(system / "eyes" / "materials" / "blue_eye.png").convert("RGB")
    print("eye", eye.size)
