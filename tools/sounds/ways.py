"""Skis, hoofs, sail and the world under water: sounds of the ways to move."""
import array
import math

from .dsp import *
from .voices import throat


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


def hoof(rng):
    """A hoof on firm soil: a round knock, the weight behind it, a little earth."""
    hz = rng.uniform(150, 190)
    x = silence(0.32)
    add(x, 0, ring_down([(hz, 0.7, 0.016), (hz * 2.3, 0.30, 0.009), (hz * 4.4, 0.10, 0.005)], 0.12, rng, 0.0015), 0.8)
    add(x, int(0.006 * RATE), ring_down([(58, 0.9, 0.050), (92, 0.5, 0.030)], 0.30, rng, 0.004), 0.9)
    earth = band(noise(0.16, rng), 900, 0.6)
    earth = times(level(earth, -24), envelope(len(earth), [(0, 0), (0.06, 1), (0.35, 0.35), (1, 0)]))
    add(x, int(0.004 * RATE), earth)
    return fade_ends(peak(x, 0.55))


def horse_snort(rng):
    """Air through loose nostrils: noise that flutters and falls."""
    s = 0.85
    x = mix(level(band(noise(s, rng), 480, 0.7), -20), level(band(noise(s, rng), 1500, 0.5), -23), level(band(noise(s, rng), 3300, 0.6), -29))
    n = len(x)
    flutter = array.array("d", bytes(8 * n))
    phase = 0.0
    for i in range(n):
        part = i / n
        phase += TAU * (31 - 13 * part) / RATE
        flutter[i] = 1.0 - (0.75 * min(part * 5, 1.0)) * (0.5 + 0.5 * math.sin(phase)) ** 1.5
    x = times(x, flutter)
    return fade_ends(peak(times(x, envelope(n, [(0, 0), (0.05, 1), (0.30, 0.75), (0.7, 0.35), (1, 0)])), 0.5))


def horse_neigh(rng):
    """High start, a long shaken fall, and a grumble at the end."""
    pitch = [520, 980, 1080, 960, 820, 640, 430, 250]
    tracks = ((700, 1100, 1000, 750, 520), 160, 1.0), ((1700, 2100, 1900, 1600, 1300), 260, 0.6), ((2900, 3300, 3000, 2700, 2500), 420, 0.28)
    return peak(throat(rng, 1.7, pitch, tracks, loud=((0, 0), (0.08, 0.7), (0.3, 1), (0.75, 0.7), (1, 0)), jitter=0.02, rough=0.25, breath=0.16, tilt=3200, shake=0.085, shake_hz=11.5), 0.6)
