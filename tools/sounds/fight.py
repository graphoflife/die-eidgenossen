"""Practice weapons, a small shield, bodies, and the crossbow: single short sounds."""
import math

from .dsp import RATE, add, band, cut_silence, fade_ends, gain, low, mix, noise, peak, ring_down, room, silence, tick, times


def boss(rng):
    """Wood on the iron boss of a buckler: a small dull bell."""
    hz = rng.uniform(410, 520)
    body = ring_down([(hz, 0.7, 0.085), (hz * 2.31, 0.5, 0.060), (hz * 3.87, 0.3, 0.035), (hz * 6.1, 0.18, 0.015), (150, 0.8, 0.025)], 0.6, rng, 0.0003)
    x = silence(0.8)
    add(x, 60, mix(body, gain(tick(rng, 0.004, 3200, 0.6), 0.6)), 1.0)
    return peak(cut_silence(room(x, 0.4, 2600, 0.10)), 0.75)


def whoosh(rng):
    """A blade through the air: a band of noise that rises and falls."""
    seconds = rng.uniform(0.22, 0.30)
    n = int(seconds * RATE)
    deep = band(noise(seconds, rng), rng.uniform(520, 700), 1.1)
    high = band(noise(seconds, rng), rng.uniform(1500, 2100), 1.3)
    swell = [math.sin(math.pi * (i / n) ** 1.5) ** 3 for i in range(n)]
    late = [math.sin(math.pi * (i / n) ** 2.1) ** 4 for i in range(n)]
    return peak(fade_ends(mix(times(deep, swell), gain(times(high, late), 0.7)), 0.005, 0.03), 0.6)


def thud(rng):
    """Wood on a padded coat, and the air going out of it."""
    x = silence(0.5)
    body = ring_down([(rng.uniform(78, 98), 1.0, 0.045), (rng.uniform(150, 190), 0.6, 0.025)], 0.3, rng, 0.0015)
    cloth = low(noise(0.09, rng), 1500)
    n = len(cloth)
    cloth = times(cloth, [math.exp(-7.0 * i / n) for i in range(n)])
    add(x, 60, mix(body, gain(cloth, 0.9), gain(tick(rng, 0.004, 900, 0.6), 0.5)), 1.0)
    return peak(cut_silence(x), 0.8)
