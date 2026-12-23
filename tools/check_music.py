"""Measures the notes in assets/audio/music/ with ears made of numbers: is each in
tune, does the loop hold its level, does it click at the seam, does it speak at
once? Run it after tools/make_music.py. Plain Python and ffmpeg."""
import math
import struct

import make_music as music
from sounds import dsp

MOST_CENTS = 3.0
# Two reeds a hair apart: the pitch lies between them, and they beat.
REEDS_CENTS = 5.0
REEDS_SWELL_DB = 6.5
MOST_SWELL_DB = 3.0      # loudest against quietest eighth of a second in the loop
SLOWEST = 0.13           # seconds until a note has reached half of its level
SOUNDING = [("fife", music.FIFE_HZ), ("alphorn", [music.HORN_GROUND * n for n in music.HORN_PARTS]), ("oergeli", music.OERGELI_HZ), ("oergeli_drone", [130.81])]


def loop_of(path):
    raw = path.read_bytes()
    at = raw.index(b"smpl") + 8 + 36
    return struct.unpack("<II", raw[at + 8:at + 16])


def speaks_after(x, usual):
    block = 220
    return next(i for i in range(0, len(x), block) if dsp.rms(x[i:i + block]) > 0.5 * usual) / dsp.RATE


def check(name, hz):
    path = music.OUTPUT / f"{name}.wav"
    x = music.read(path)
    first, last = loop_of(path)
    ring = x[first:last + 1]
    ring = ring + ring + ring + ring
    cents = 1200 * math.log2(music.true_pitch(ring, hz, 100, 65536) / hz)
    block = dsp.RATE // 8
    levels = [dsp.rms(ring[i:i + block]) for i in range(0, len(ring) - block, block)]
    swell = 20 * math.log10(max(levels) / min(levels))
    # A click is a jump much larger than the waves themselves make.
    usual = max(abs(a - b) for a, b in zip(ring[1:20000], ring))
    n = last + 1 - first
    click = max(abs(ring[n + i] - ring[n + i - 1]) for i in range(-3, 4)) / usual
    late = speaks_after(x, dsp.rms(ring))
    reeds = name.startswith("oergeli")
    good = abs(cents) < (REEDS_CENTS if reeds else MOST_CENTS) and swell < (REEDS_SWELL_DB if reeds else MOST_SWELL_DB) and click < 1.3 and late < SLOWEST
    print(f"{'ok  ' if good else 'BAD '} {name:12} {cents:+5.1f} cents  swell {swell:4.1f} dB  seam {click:4.2f}  speaks after {late * 1000:4.0f} ms  level {20 * math.log10(dsp.rms(ring)):.1f} dB")
    return good


def check_tongue(i, part):
    """The chosen overtone must stand out from its neighbours."""
    x = music.read(music.OUTPUT / f"truempi_{i + 1}.wav")
    near = {k: 20 * math.log10(music.tone(x, music.TONGUE_HZ * k, 9000, 16384)[0] + 1e-9) for k in range(1, 22)}
    others = max(v for k, v in near.items() if k != part)
    good = near[part] - others > 3.0
    print(f"{'ok  ' if good else 'BAD '} truempi_{i + 1}    overtone {part:2} stands out by {near[part] - others:+.1f} dB, drone {near[1] - near[part]:+.1f} dB, end {20 * math.log10(dsp.rms(x[-4410:-2000]) / dsp.rms(x[4410:8820])):.0f} dB")
    return good


if __name__ == "__main__":
    results = [check(f"{name}_{i + 1}", hz) for name, notes in SOUNDING for i, hz in enumerate(notes)]
    results += [check_tongue(i, part) for i, part in enumerate(music.TONGUE_PARTS)]
    print(f"music check: {results.count(False)} of {len(results)} bad")
