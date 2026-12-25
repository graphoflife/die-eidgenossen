"""Hands that clap out in the open, a small group."""
from . import dsp


def group(people, seconds):
    def make(rng):
        out = dsp.silence(seconds)
        for _ in range(people):
            tone = rng.uniform(750, 1500)
            beat = rng.uniform(0.19, 0.27)
            loud = rng.uniform(0.35, 1.0)
            at = rng.uniform(0.02, 0.45)
            stops = seconds * rng.uniform(0.6, 0.92)
            while at < stops:
                clap = dsp.band(dsp.noise(0.07, rng), tone * rng.uniform(0.92, 1.08), 1.3)
                start = int(at * dsp.RATE)
                fade = loud * min(1.0, 2.2 * (1 - at / stops)) * rng.uniform(0.7, 1.0)
                for i in range(min(len(clap), len(out) - start)):
                    out[start + i] += clap[i] * fade * 2.718 ** (-i / (0.011 * dsp.RATE))
                at += beat * rng.uniform(0.88, 1.14)
        top = max(max(out), -min(out))
        return [v * 0.7 / top for v in out]
    return make
