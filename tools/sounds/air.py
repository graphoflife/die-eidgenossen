"""In the air: cloth of a wingsuit, and a parachute that opens."""
import math

from .dsp import *


def wing_flap(rng):
    """Tight cloth trembling in a strong wind: quick soft slaps, never quite even."""
    s = 5.0
    x = times(level(band(noise(s, rng), 420, 0.7, True), -28), wander(int(s * RATE), 210, rng, 0.3, 1.0))
    slaps = [times(low(noise(0.03, rng), rng.uniform(500, 1100)), envelope(int(0.03 * RATE), [(0, 0), (0.15, 1), (1, 0)])) for _ in range(24)]
    return level(scatter(x, slaps, 34, rng, 0.2, 1.5, g=0.5), -25)


def chute_open(rng):
    """The rush of cloth, then the canopy fills with one deep clap."""
    n = int(1.1 * RATE)
    x = silence(1.1)
    rush = times(band(noise(0.42, rng), 1500, 0.6), envelope(int(0.42 * RATE), [(0, 0), (0.8, 1), (1, 0.2)]))
    add(x, 0, rush, 0.35)
    add(x, int(0.36 * RATE), ring_down([(62, 1.0, 0.09), (118, 0.7, 0.06), (240, 0.35, 0.03)], 0.5, rng, 0.004), 1.0)
    add(x, int(0.36 * RATE), times(low(noise(0.22, rng), 900), envelope(int(0.22 * RATE), [(0, 0), (0.05, 1), (1, 0)])), 0.8)
    add(x, int(0.62 * RATE), times(band(noise(0.4, rng), 500, 0.7), envelope(int(0.4 * RATE), [(0, 0.6), (1, 0)])), 0.18)
    return fade_ends(peak(x[:n], 0.7), 0.004, 0.1)


def plane_engine(rng):
    """Four big cylinders without much silencer, and two propeller blades that chop the air: 72 strokes a second."""
    s = 2.0
    beats = 144
    x = silence(s)
    four = [ring_down([(72, 0.9, 0.014), (144 + 5 * k, 0.9, 0.010), (216, 0.5, 0.008), (432 - 11 * k, 0.32, 0.005), (900 + 40 * k, 0.12, 0.002)], 0.06, rng, 0.0009) for k in range(4)]
    for i in range(beats):
        add(x, int(i * len(x) / beats), four[(0, 2, 3, 1)[i % 4]], rng.uniform(0.86, 1.0), True)
    n = len(x)
    # The blades: broad air, louder with each passing.
    chop = [0.35 + 0.65 * abs(math.sin(math.pi * beats * i / n)) ** 3 for i in range(n)]
    air = times(band(noise(s, rng), 620, 0.6, True), chop)
    return level(mix(level(x, -18), level(air, -27), level(band(noise(s, rng), 210, 0.7, True), -33)), -20)

def rotor_blades(rng):
    """Five blades beat the air: a deep soft thud, fourteen times a second, with air around it."""
    s = 2.0
    beats = 28
    x = silence(s)
    thuds = [mix(level(ring_down([(41 + 2 * k, 1.0, 0.030), (83, 0.5, 0.018), (160 + 9 * k, 0.16, 0.009)], 0.13, rng, 0.004), -15),
                 level(times(band(noise(0.13, rng), 300 + 25 * k, 0.6), envelope(int(0.13 * RATE), [(0, 0), (0.2, 1), (1, 0)])), -25)) for k in range(5)]
    for i in range(beats):
        add(x, int(i * len(x) / beats), thuds[i % 5], rng.uniform(0.88, 1.0), True)
    n = len(x)
    swish = [0.3 + 0.7 * abs(math.sin(math.pi * beats * i / n)) ** 2 for i in range(n)]
    air = times(band(noise(s, rng), 700, 0.5, True), swish)
    return level(mix(level(x, -16), level(air, -30)), -19)


def rotor_turbine(rng):
    """The turbine: a thin steady whistle in a rush of air, kept low so that it does not hurt."""
    s = 2.0
    n = int(s * RATE)
    whistle = [0.5 * math.sin(2 * math.pi * 1180 * i / RATE) + 0.25 * math.sin(2 * math.pi * 1770 * i / RATE) for i in range(n)]
    rush = band(noise(s, rng), 1500, 0.8, True)
    return level(mix(level(whistle, -38), level(rush, -27), level(band(noise(s, rng), 380, 0.7, True), -29)), -26)
