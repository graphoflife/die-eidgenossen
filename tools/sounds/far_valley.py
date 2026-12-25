"""What one hears from a bench high above a valley: a steamer, a train, a stone
that falls far off in a rock wall. All calculated."""
import math

from . import dsp


def steam_whistle(rng):
    """Paddle steamers have a deep whistle of several pipes; here three notes."""
    seconds = 2.6 + rng.random() * 0.6
    n = int(seconds * dsp.RATE)
    rise = dsp.envelope(n, [(0, 0), (0.10, 0.55), (0.35, 1), (seconds - 0.45, 0.92), (seconds - 0.08, 0.1), (seconds, 0)])
    sway = dsp.wander(n, 9, rng, -0.004, 0.004)
    out = dsp.silence(seconds)
    for hz, loud in ((262.0, 1.0), (330.0, 0.8), (392.0, 0.55)):
        phase = 0.0
        for i in range(min(n, len(out))):
            # The pitch climbs while the pressure builds up.
            phase += dsp.TAU * hz * (0.94 + 0.06 * min(1.0, rise[i] * 1.1) + sway[i]) / dsp.RATE
            out[i] += loud * (math.sin(phase) + 0.30 * math.sin(2 * phase) + 0.12 * math.sin(3 * phase))
    breath = dsp.gain(dsp.band(dsp.noise(seconds, rng), 900, 0.7), 0.9)
    whole = dsp.times(dsp.mix(out, breath), rise)
    return dsp.peak(dsp.room(dsp.low(whole, 1500), 2.6, 1600, 0.7, 2.6), 0.8)


def far_train(rng):
    """Rolling wheels, for as long as the line runs in the open."""
    seconds = 11.0 + rng.random() * 3.0
    n = int(seconds * dsp.RATE)
    hum = dsp.gain(dsp.band(dsp.noise(seconds, rng), 310, 0.8), 1.2)
    rush = dsp.gain(dsp.band(dsp.noise(seconds, rng), 950, 0.6), 0.45)
    beat = dsp.wander(n, int(seconds * 7), rng, 0.72, 1.0)
    swell = dsp.envelope(n, [(0, 0), (1.2, 0.25), (seconds * 0.4, 1), (seconds * 0.65, 0.8), (seconds - 1.5, 0.15), (seconds, 0)])
    return dsp.peak(dsp.room(dsp.times(dsp.times(dsp.mix(hum, rush), beat), swell), 1.8, 1800, 0.4, 1.8), 0.7)


def rockfall(rng):
    """A block breaks loose, jumps down the wall and draws small stones after it."""
    out = dsp.silence(6.0)
    at, gap, loud = 0.15, 0.62, 1.0
    while at < 4.2 and loud > 0.05:
        hz = 120 + rng.random() * 160
        knock = dsp.ring_down([(hz, 1.0, 0.10), (hz * 2.3, 0.6, 0.06), (hz * 4.1, 0.4, 0.03)], 0.7, rng)
        dsp.add(out, int(at * dsp.RATE), knock, loud * (0.6 + 0.4 * rng.random()))
        at += gap * (0.7 + 0.6 * rng.random())
        gap *= 0.86
        loud *= 0.84
    trickle = dsp.times(dsp.band(dsp.noise(6.0, rng), 1500, 0.8), dsp.envelope(len(out), [(0.3, 0), (1.8, 0.10), (3.5, 0.05), (5.8, 0)]))
    return dsp.peak(dsp.room(dsp.low(dsp.mix(out, trickle), 1900), 2.8, 1500, 0.9, 2.4), 0.75)
