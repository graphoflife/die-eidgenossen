"""Powder: a pot that bursts, and the fuse before it."""
import math

from .dsp import *


def burst(rng):
    """A hard crack, a push of air that drops in pitch, clods and shards coming down."""
    seconds = 2.6
    n = int(seconds * RATE)
    x = silence(seconds)
    phase = 0.0
    for i in range(n):  # the push: a tone that falls from 105 to 32 Hz
        t = i / RATE
        phase += TAU * (32 + 73 * math.exp(-t * 11)) / RATE
        x[i] += math.sin(phase) * math.exp(-t * 4.6) * min(t / 0.002, 1.0)
    roar = low(low(noise(seconds, rng), 520), 900)
    x = mix(x, gain(times(roar, [math.exp(-3.4 * i / RATE) * min(i / 60, 1.0) for i in range(n)]), 2.6))
    add(x, 0, times(low(noise(0.09, rng), 5200), [math.exp(-i / RATE * 60) for i in range(int(0.09 * RATE))]), 1.1)
    for _ in range(26):
        at = 0.30 + 1.5 * rng.random() ** 1.5
        add(x, int(at * RATE), tick(rng, rng.uniform(0.004, 0.012), rng.uniform(300, 2200), 1.0), 0.30 * (1 - at / 2.6) * rng.random())
    x = [math.tanh(1.7 * v) for v in x]
    return peak(fade_ends(room(x, 1.5, 1500, 0.35), 0.0005, 0.4), 0.95)


def fuse(rng):
    """Burning cord: an even hiss with small crackles."""
    s = 3.0
    x = mix(level(band(noise(s, rng), 5200, 0.7, True), -27), level(band(noise(s, rng), 2300, 0.9, True), -31))
    grains = [tick(rng, rng.uniform(0.0006, 0.002), rng.uniform(2500, 7000), 1.2) for _ in range(30)]
    return level(scatter(x, grains, 70, rng, 0.05, 2.0, g=0.5), -22)
