"""Generates all game sounds as WAV files with plain Python. Run it again after
changing a value in tools/sounds/; everything takes about two minutes. No
downloads, no extra packages. Real recordings go to assets/audio/recorded/ and
win over these files, see docs/SOUND_SOURCES.md."""
import array
import math
import random
import time
import wave
from multiprocessing import Pool
from pathlib import Path

from sounds import catalogue, dsp

OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
PROCESSES = 4
ONLY = []               # only sounds whose name starts with one of these, [] = all
LOUDEST = 0.95


def write(name):
    began = time.time()
    entry = catalogue.SOUNDS[name]
    x = entry.make(random.Random(name))
    top = max(max(x), -min(x))
    # A single drop may stand out of a loop, but never crackle.
    if top > LOUDEST:
        x = [math.tanh(v / LOUDEST) * LOUDEST for v in x] if entry.loop else [v * LOUDEST / top for v in x]
    rate = dsp.RATE
    if entry.dull:  # nothing bright in it: half the samples are enough
        x = dsp.low(dsp.low(x, 9000, 0.54, entry.loop), 9000, 1.3, entry.loop)[::2]
        rate //= 2
    data = array.array("h", [int(v * 32767) for v in x])
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(data.tobytes())
    return f"{name:22} {len(x) / rate:5.1f} s  peak {max(max(x), -min(x)):.2f}  average {20 * math.log10(dsp.rms(x) + 1e-9):6.1f} dB  seam {abs(x[0] - x[-1]):.3f}  took {time.time() - began:4.1f} s"


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    names = [n for n in catalogue.SOUNDS if not ONLY or n.startswith(tuple(ONLY))]
    names.sort(key=lambda n: not catalogue.SOUNDS[n].loop)  # the long ones first
    start = time.time()
    with Pool(PROCESSES) as pool:
        for line in pool.imap_unordered(write, names):
            print(line, flush=True)
    print(f"{len(names)} sounds in {time.time() - start:.0f} s")
