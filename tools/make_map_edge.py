"""Where the height model really exists: a small picture for the map in the
menu, so that land nobody has measured fades into ink instead of standing there
as smooth brown blocks. Reads data/land/wide.png, where make_land.py marks
invented land with blue 128. Needs Pillow.

    python3 tools/make_map_edge.py
"""
from PIL import Image, ImageFilter

INPUT = "data/land/wide.png"
OUTPUT = "data/land/measured.png"
INVENTED = 128
SHRINK = 20              # values of 100 m per pixel
SOFT = 1.6               # pixels

mark = Image.open(INPUT).getchannel(2).point(lambda value: 0 if value == INVENTED else 255)
small = mark.resize((mark.width // SHRINK, mark.height // SHRINK), Image.BOX)
# Shrink first, so that the fade lies inside the measured land.
small = small.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(SOFT))
small.save(OUTPUT)
print(OUTPUT, small.size)
