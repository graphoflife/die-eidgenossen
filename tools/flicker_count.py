"""Counts flicker in the frames of tools/flicker_look.tscn. Needs ffmpeg.
A pixel flickers when it jumps up and down again between three neighbouring
frames; slow, even change counts as nothing."""
import subprocess

FOLDER = ".godot/land_pics/flicker/"
FRAMES = 14
JUMP = 12  # brightness steps of 255 that one can see

# Name of a part: width, height, x, y inside the kept picture.
PARTS = {"smooth lake": (440, 110, 0, 110), "glints": (180, 220, 765, 25), "land with houses": (430, 60, 0, 0)}

for kind, part in [(k, p) for k in ("still", "turn", "walk") for p in PARTS]:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{FOLDER}{kind}_%02d.png", "-vf", "crop=%d:%d:%d:%d" % PARTS[part], "-frames:v", str(FRAMES), "-pix_fmt", "gray", "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
    size = len(raw) // FRAMES
    step = change = jumps = 0
    for i in range(1, FRAMES - 1):
        a, b, c = (raw[(i + k) * size:(i + k + 1) * size] for k in (-1, 0, 1))
        for x, y, z in zip(a, b, c):
            step += abs(y - x)
            bend = abs(x + z - 2 * y)
            change += bend
            jumps += bend > 2 * JUMP
    count = size * (FRAMES - 2)
    print(f"{kind}, {part}: neighbours differ by {step / count:.2f}, up and down {change / count:.2f} of 255, jumping pixels {100 * jumps / count:.2f} %")
