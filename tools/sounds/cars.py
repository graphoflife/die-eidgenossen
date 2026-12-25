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


def murmeli_hum(rng):
    """An electric motor at a middle speed: two soft notes a little apart and thin air above; no beat, no growl."""
    s = 2.0
    n = int(s * RATE)
    notes = ((220.0, 1.0), (440.0, 0.35), (661.0, 0.42), (1323.0, 0.10), (1984.5, 0.05))
    x = [sum(g * math.sin(2 * math.pi * hz * i / RATE) for hz, g in notes) for i in range(n)]
    breath = [0.85 + 0.15 * math.sin(2 * math.pi * 3 * i / n) for i in range(n)]
    return level(mix(level(times(x, breath), -22), level(band(noise(s, rng), 1300, 0.7, True), -36)), -24)


def murmeli_start(rng):
    """No engine starts: two friendly notes, going up."""
    x = silence(0.7)
    for at, hz in ((0.0, 523.25), (0.13, 783.99)):
        add(x, int(at * RATE), ring_down([(hz, 1.0, 0.11), (hz * 2, 0.35, 0.06), (hz * 3.01, 0.10, 0.03)], 0.5, rng, 0.004), 0.8)
    return fade_ends(peak(x, 0.4), 0.003, 0.1)


def murmeli_surge(rng):
    """The leap ahead: the hum shoots up, with a rush of air."""
    n = int(0.75 * RATE)
    shape = envelope(n, [(0, 0), (0.12, 1), (0.5, 0.6), (1, 0)])
    turn = 0.0
    x = [0.0] * n
    for i in range(n):
        turn += 2 * math.pi * (260 + 620 * min(1.0, i / (0.45 * n))) / RATE
        x[i] = (math.sin(turn) + 0.4 * math.sin(3 * turn)) * shape[i]
    air = times(band(noise(0.75, rng), 900, 0.6), shape)
    return fade_ends(peak(mix(level(x, -22), level(air[:n], -20)), 0.6), 0.004, 0.08)


def boat_engine(rng):
    """A big slow six-cylinder under a wooden lid: deep, burbling through the water at the stern, 54 strokes a second."""
    s = 2.0
    beats = 108
    x = silence(s)
    six = [ring_down([(54, 1.0, 0.020), (108 + 4 * k, 0.8, 0.013), (187 - 7 * k, 0.4, 0.009), (380 + 21 * k, 0.12, 0.004)], 0.09, rng, 0.0016) for k in range(6)]
    for i in range(beats):
        add(x, int(i * len(x) / beats), six[(0, 4, 2, 5, 1, 3)[i % 6]], rng.uniform(0.75, 1.0), True)
    # The pipe ends under water now and then: gurgling.
    gurgle = times(band(noise(s, rng), 330, 1.6, True), wander(len(x), 90, rng, 0.0, 1.0))
    return level(mix(level(x, -17), level(gurgle, -25), level(low(noise(s, rng), 140), -31)), -20)
