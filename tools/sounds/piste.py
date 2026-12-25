"""Modern skis on a hard piste: base, steel edges, ice, a drift, the wind at the helmet."""
import math

from .dsp import *


def piste_glide(rng):
    """The smooth base over fine snow: a light, even hiss."""
    s = 7.0
    x = mix(level(band(noise(s, rng), 1500, 0.5, True), -31), level(band(noise(s, rng), 4600, 0.6, True), -30), level(band(noise(s, rng), 330, 0.7, True), -35))
    return level(times(x, wander(len(x), 70, rng, 0.75, 1.0)), -26)


def piste_edge(rng):
    """A carving edge: a tight tearing hiss, like cloth being cut, with a low push under it."""
    s = 6.0
    x = mix(level(band(noise(s, rng), 2300, 0.9, True), -25), level(band(noise(s, rng), 760, 0.8, True), -28), level(band(noise(s, rng), 6200, 0.7, True), -33), level(band(noise(s, rng), 130, 0.8, True), -31))
    x = times(x, wander(len(x), 230, rng, 0.55, 1.0))
    grains = [tick(rng, rng.uniform(0.001, 0.004), rng.uniform(1800, 5200), 1.4) for _ in range(50)]
    return level(scatter(x, grains, 240, rng, 0.012, 2.0, g=0.6), -23)


def piste_ice(rng):
    """Steel rattles over ice: a dry scrape with quick knocks and a glassy edge."""
    s = 6.0
    x = mix(level(band(noise(s, rng), 3300, 1.6, True), -26), level(band(noise(s, rng), 1250, 1.2, True), -28))
    n = len(x)
    beats = [0.0] * n
    step = RATE / 38.0  # knocks per second; whole number of them in the loop
    count = round(n / step)
    for i in range(n):
        part = (i * count / n) % 1.0
        beats[i] = 0.35 + 0.65 * math.exp(-part * 5.0)
    x = times(x, beats)
    stock = [ring_down([(rng.uniform(2300, 3900), 0.5, 0.006), (rng.uniform(5200, 7400), 0.25, 0.003), (rng.uniform(600, 900), 0.4, 0.008)], 0.05, rng) for _ in range(24)]
    return level(scatter(x, stock, 46, rng, 0.05, 1.6, g=0.5), -23)


def piste_skid(rng):
    """Skis across: broad roar of snow being pushed away."""
    s = 6.0
    x = mix(level(band(noise(s, rng), 430, 0.5, True), -24), level(band(noise(s, rng), 1300, 0.5, True), -25), level(high(noise(s, rng), 3600, 0.7, True), -31))
    x = times(x, wander(len(x), 120, rng, 0.45, 1.0))
    grains = [tick(rng, rng.uniform(0.003, 0.010), rng.uniform(300, 1800), 0.8) for _ in range(60)]
    return level(scatter(x, grains, 300, rng, 0.03, 1.8, g=0.8), -22)


def piste_wind(rng):
    """Air that tears past the helmet: deep buffeting, a whistle in the vents."""
    s = 11.0
    low_part = level(band(noise(s, rng), 170, 0.5, True), -22)
    low_part = times(low_part, wander(len(low_part), 90, rng, 0.35, 1.0))
    rush = level(band(noise(s, rng), 760, 0.5, True), -26)
    rush = times(rush, wander(len(rush), 40, rng, 0.60, 1.0))
    whistle = level(band(noise(s, rng), 2150, 5.0, True), -37)
    whistle = times(whistle, wander(len(whistle), 22, rng, 0.15, 1.0))
    return level(mix(low_part, rush, whistle), -23)


def piste_click(rng):
    """The heel snaps into the binding: two hard clicks and the plate below."""
    x = silence(0.30)
    for at, g in ((0.0, 0.6), (0.055, 1.0)):
        add(x, int(at * RATE), ring_down([(1450, 0.6, 0.007), (3100, 0.5, 0.005), (5600, 0.25, 0.003), (240, 0.8, 0.018)], 0.12, rng, 0.0005), g)
    return fade_ends(peak(x, 0.6))


def piste_pole(rng):
    """A bendy gate pole is knocked aside and shivers."""
    x = silence(0.9)
    add(x, 0, ring_down([(310, 0.9, 0.030), (820, 0.6, 0.016), (1900, 0.4, 0.008)], 0.2, rng, 0.0006), 1.0)
    tail = ring_down([(74, 0.7, 0.22), (151, 0.3, 0.12)], 0.85, rng, 0.004)
    add(x, int(0.01 * RATE), tail, 0.5)
    return fade_ends(peak(x, 0.6))


def gate_good(rng):
    """A gate taken: two light bells, the second a fifth higher."""
    x = silence(0.8)
    for at, pitch, g in ((0.0, 1046.5, 0.8), (0.075, 1568.0, 1.0)):
        add(x, int(at * RATE), ring_down([(pitch, 0.9, 0.16), (pitch * 2.0, 0.30, 0.08), (pitch * 3.01, 0.10, 0.04)], 0.6, rng, 0.0008), g)
    return fade_ends(peak(x, 0.6))


def gate_missed(rng):
    """A gate missed: one low wooden knock that sinks."""
    x = silence(0.6)
    add(x, 0, ring_down([(196, 0.9, 0.09), (392, 0.4, 0.05), (610, 0.2, 0.02)], 0.35, rng, 0.001), 0.8)
    add(x, int(0.11 * RATE), ring_down([(147, 1.0, 0.14), (294, 0.4, 0.06)], 0.45, rng, 0.001), 1.0)
    return fade_ends(peak(x, 0.6))
