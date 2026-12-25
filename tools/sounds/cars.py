"""A small old car: four cylinders, tyres, a horn, tin."""
import math

from .dsp import *


def car_engine(rng):
    """Four cylinders at a middle speed, 78 beats a second; the game plays it slower and faster."""
    s = 2.0
    beats = 156
    x = silence(s)
    # Each cylinder sounds a little different, always in the same order.
    four = [ring_down([(78, 0.9, 0.012), (156 + 9 * k, 0.8, 0.010), (312 - 14 * k, 0.45, 0.006), (690 + 60 * k, 0.16, 0.003), (1500, 0.06, 0.0015)], 0.06, rng, 0.0008) for k in range(4)]
    for i in range(beats):
        add(x, int(i * len(x) / beats), four[(0, 2, 3, 1)[i % 4]], rng.uniform(0.88, 1.0), True)
    rattle = times(band(noise(s, rng), 2400, 1.2, True), wander(len(x), 40, rng, 0.4, 1.0))
    air = band(noise(s, rng), 380, 0.7, True)
    return level(mix(level(x, -18), level(air, -33), level(rattle, -41)), -20)


def car_skid(rng):
    """Tyres across the road: a rough howl that never holds one note."""
    s = 4.0
    howl = mix(level(band(noise(s, rng), 830, 14.0, True), -24), level(band(noise(s, rng), 1120, 18.0, True), -28), level(band(noise(s, rng), 1690, 14.0, True), -34))
    howl = times(howl, wander(len(howl), 60, rng, 0.45, 1.0))
    return level(mix(howl, level(band(noise(s, rng), 560, 0.6, True), -31)), -23)


def car_roll(rng):
    """Tyres and wind while it rolls."""
    s = 5.0
    x = mix(level(band(noise(s, rng), 210, 0.6, True), -25), level(band(noise(s, rng), 900, 0.5, True), -31))
    return level(times(x, wander(len(x), 30, rng, 0.75, 1.0)), -27)


def car_bump(rng):
    """Tin against something hard."""
    modes = [(rng.uniform(80, 120), 1.0, 0.05), (rng.uniform(230, 330), 0.7, 0.07), (rng.uniform(600, 900), 0.35, 0.05), (rng.uniform(1500, 2600), 0.2, 0.03)]
    x = ring_down(modes, 0.5, rng, 0.0006)
    add(x, 0, tick(rng, 0.03, 1200, 0.6), 0.7)
    return fade_ends(peak(x, 0.7))


def car_door(rng):
    x = silence(0.35)
    add(x, 0, ring_down([(95, 1.0, 0.035), (260, 0.5, 0.02), (1700, 0.2, 0.006)], 0.25, rng), 1.0)
    add(x, int(0.03 * RATE), tick(rng, 0.006, 2600, 1.4), 0.4)
    return fade_ends(peak(x, 0.55))


def car_start(rng):
    """The starter turns four times, then it catches."""
    x = silence(1.0)
    for i in range(5):
        add(x, int(i * 0.095 * RATE), ring_down([(140, 0.8, 0.03), (420, 0.5, 0.02), (1150, 0.25, 0.012)], 0.12, rng, 0.004), 0.55)
    for i in range(26):
        add(x, int((0.47 + i * 0.019) * RATE), ring_down([(82, 1.0, 0.014), (170, 0.7, 0.01), (640, 0.15, 0.004)], 0.07, rng, 0.0008), 1.0 - i * 0.03)
    return fade_ends(peak(x, 0.6), 0.002, 0.12)


def car_pop(rng):
    """The exhaust coughs."""
    x = ring_down([(70, 1.0, 0.03), (150, 0.8, 0.02), (480, 0.4, 0.008)], 0.3, rng, 0.0005)
    add(x, 0, times(noise(0.08, rng), envelope(int(0.08 * RATE), [(0, 1), (0.3, 0.3), (1, 0)])), 0.25)
    return fade_ends(peak(x, 0.65))


def car_horn(rng):
    """Two short beeps on two tin horns a third apart."""
    x = silence(0.55)
    for at in (0.0, 0.24):
        n = int(0.17 * RATE)
        beep = [0.0] * n
        for pitch in (392.0, 494.0):
            for k, g in ((1, 1.0), (2, 0.7), (3, 0.55), (4, 0.3), (5, 0.22), (7, 0.1)):
                w = 2 * math.pi * pitch * k / RATE
                for i in range(n):
                    beep[i] += g * math.sin(w * i)
        add(x, int(at * RATE), fade_ends(beep, 0.006, 0.02), 1.0)
    return fade_ends(peak(band(x, 900, 0.5), 0.55))
