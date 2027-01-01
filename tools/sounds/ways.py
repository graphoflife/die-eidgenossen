"""Skis, sail and the world under water: sounds of the ways to move."""
import math

from .dsp import *


def ski_glide(rng):
    """Smooth wood on dry snow: an even soft hiss with tiny grains in it."""
    s = 7.0
    x = mix(level(band(noise(s, rng), 900, 0.5, True), -31), level(band(noise(s, rng), 3100, 0.6, True), -29), level(band(noise(s, rng), 210, 0.8, True), -34))
    x = times(x, wander(len(x), 60, rng, 0.70, 1.0))
    grains = [tick(rng, rng.uniform(0.001, 0.003), rng.uniform(2200, 5200), 1.2) for _ in range(40)]
    return level(scatter(x, grains, 170, rng, 0.012, 2.2, g=0.5), -25)


def ski_carve(rng):
    """The edge scrapes and throws snow: rougher, in quick surges."""
    s = 6.0
    x = mix(level(band(noise(s, rng), 520, 0.6, True), -27), level(band(noise(s, rng), 1700, 0.5, True), -25), level(high(noise(s, rng), 4200, 0.7, True), -36))
    x = times(x, wander(len(x), 150, rng, 0.35, 1.0))
    grains = [tick(rng, rng.uniform(0.002, 0.008), rng.uniform(500, 2600), 0.9) for _ in range(60)]
    return level(scatter(x, grains, 260, rng, 0.02, 2.0, g=0.7), -23)


def under_water(rng):
    """The own ears under water: a dark hum, blood, and far little bubbles."""
    s = 12.0
    x = mix(level(band(noise(s, rng), 95, 0.7, True), -27), level(band(noise(s, rng), 240, 1.1, True), -33))
    x = times(x, wander(len(x), 20, rng, 0.55, 1.0))
    stock = [bubble(rng, rng.uniform(2.5, 9.0), rng.choice((0.05, 0.15, 0.3))) for _ in range(40)]
    y = scatter(silence(s), stock, 5, rng, 0.05, 2.4)
    return level(mix(x, level(y, -33)), -25)


def ship_wash(rng):
    """Water along a flat hull: low rush, gurgling under the bow."""
    s = 11.0
    x = mix(level(band(noise(s, rng), 420, 0.6, True), -27), level(band(noise(s, rng), 1300, 0.6, True), -31))
    x = times(x, wander(len(x), 26, rng, 0.45, 1.0))
    stock = [bubble(rng, rng.uniform(2.0, 7.0), rng.choice((0.05, 0.12, 0.25))) for _ in range(60)]
    y = scatter(silence(s), stock, 26, rng, 0.08, 2.0)
    return level(mix(x, level(y, -28)), -24)


def ship_creak(rng):
    """Wet planks and rope that work against each other, slow and dry."""
    s = 12.0
    y = silence(s)
    at = 0.3
    while at < s - 1.4:
        seconds = rng.uniform(0.35, 1.0)
        hz = rng.uniform(150, 330)
        piece = silence(seconds)
        t = 0.0
        speed = rng.uniform(38, 70)
        while t < seconds - 0.05:  # stick and slip: a row of small knocks
            part = t / seconds
            add(piece, int(t * RATE), ring_down([(hz * (1 + 0.15 * part), 0.6, 0.022), (hz * 2.7, 0.35, 0.012), (hz * 5.1, 0.18, 0.007)], 0.05, rng), math.sin(math.pi * part) * rng.uniform(0.5, 1.0))
            t += 1.0 / (speed * (0.7 + 0.8 * part)) * rng.uniform(0.85, 1.15)
        add(y, int(at * RATE), piece, rng.uniform(0.3, 1.0))
        at += seconds + rng.uniform(0.2, 1.5)
    return level(y, -24)
