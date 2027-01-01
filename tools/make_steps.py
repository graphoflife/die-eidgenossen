"""Builds the steps of the player in assets/audio/feet/, plain Python. A step has
layers: a soft low body (the weight), a short contact (the sole), and what the
ground says. The ground's voice comes from the single steps in
assets/audio/recorded/, cleaned of the hiss between them, or is calculated.
Every file begins with the blow itself and all of one gait are equally loud;
how loud a ground is in the game stands in scripts/audio/footsteps.gd.
Check with tools/measure_steps.py, then open the project once."""
import array
import math
import random
import time
import wave
from multiprocessing import Pool

from measure_steps import AUDIO, files, loudness, read
from sounds.dsp import RATE, add, band, envelope, fade_ends, gain, high, level, low, mix, noise, peak, ring_down, shelf, silence, strength, tick, times, wander

OUTPUT = AUDIO / "feet"
PROCESSES = 4
ONLY = []                # only names beginning with one of these, [] = all
SEED = 1478
LOUD = -24.0             # loudest tenth of a second of every file, as the ear weighs it, dB
UNEVEN = 0.7             # so much a single file may differ, dB
HARDER = 0.28            # one step may come down so much harder or softer on heel or ball, share
BRIGHTER = 2.5           # and sound so much brighter or duller, dB
TOP = 0.89               # no point is higher

# Of each gait: how many versions, seconds, when the heel and the ball of the foot come down
# (a range, so that no two steps have the same rhythm), and how hard each is.
GAITS = {
    "walk": dict(versions=10, long=0.34, ball=(0.062, 0.098), hard=(0.85, 0.50), low=1.0, voice="step"),
    "run": dict(versions=10, long=0.27, ball=(0.010, 0.024), hard=(0.70, 0.90), low=1.12, voice="run"),
    "sneak": dict(versions=8, long=0.40, ball=(0.110, 0.160), hard=(0.40, 0.34), low=0.75, voice="step"),
}

# Of each ground: hz and fade of the body; its share; how the sole sounds (hz, seconds, share);
# recording to take the voice from ("" = none), its share, everything outside of (low, high) Hz
# taken away, seconds until it has faded; calculated voice.
GROUNDS = {
    "grass": dict(hz=78, fade=0.034, body=1.0, sole=(420, 0.010, 0.16), take="leaves", share=0.20, keep=(320, 2600), dies=0.075, voice="blades"),
    "tall_grass": dict(hz=74, fade=0.032, body=0.85, sole=(400, 0.010, 0.10), take="leaves", share=0.24, keep=(350, 3400), dies=0.11, voice="stalks"),
    "dirt": dict(hz=92, fade=0.030, body=1.0, sole=(560, 0.008, 0.34), take="gravel", share=0.17, keep=(300, 3000), dies=0.050, voice="crumbs"),
    "gravel": dict(hz=96, fade=0.026, body=0.75, sole=(700, 0.006, 0.20), take="gravel", share=0.52, keep=(420, 5200), dies=0.090, voice="pebbles"),
    "stone": dict(hz=118, fade=0.020, body=0.75, sole=(640, 0.007, 0.70), take="stone", share=0.26, keep=(260, 3800), dies=0.035, voice="slab"),
    "cobbles": dict(hz=112, fade=0.021, body=0.75, sole=(560, 0.007, 0.60), take="stone", share=0.24, keep=(260, 3400), dies=0.045, voice="slab"),
    "wood": dict(hz=104, fade=0.034, body=0.70, sole=(480, 0.007, 0.36), take="wood", share=0.55, keep=(90, 3000), dies=0.075, voice="boards"),
    "bridge": dict(hz=88, fade=0.042, body=0.70, sole=(430, 0.008, 0.30), take="bridge", share=0.60, keep=(70, 2800), dies=0.100, voice="boards"),
    "lab": dict(hz=126, fade=0.026, body=0.95, sole=(520, 0.009, 0.55), take="", share=0.0, keep=(0, 0), dies=0.0, voice="smooth"),
    "sand": dict(hz=70, fade=0.040, body=0.85, sole=(340, 0.014, 0.08), take="snow", share=0.22, keep=(260, 2400), dies=0.090, voice="drift"),
    "leaves": dict(hz=80, fade=0.030, body=0.65, sole=(420, 0.010, 0.10), take="leaves", share=0.62, keep=(300, 5600), dies=0.120, voice=""),
    "snow": dict(hz=84, fade=0.036, body=0.70, sole=(380, 0.012, 0.10), take="snow", share=0.66, keep=(160, 3600), dies=0.120, voice=""),
    "mud": dict(hz=76, fade=0.040, body=0.85, sole=(360, 0.014, 0.20), take="mud", share=0.50, keep=(120, 3200), dies=0.110, voice=""),
}
# Cloth and strap that swing along: a dull, soft brush.
CLOTH = dict(versions=12, long=(0.13, 0.22), hz=(520, 1500), top=3200)


def body(rng, hz, fade):
    """The weight: a low tone that sags, with a little of its octave for small loudspeakers."""
    hz *= rng.uniform(0.92, 1.08)
    phase, tone = 0.0, array.array("d")
    n, rise = int(fade * 7 * RATE), 0.004
    for i in range(n):
        t = i / RATE
        phase += math.tau * hz * (1 + 0.55 * math.exp(-t / 0.014)) / RATE
        up = 0.5 - 0.5 * math.cos(math.pi * min(t / rise, 1.0))
        tone.append(up * (math.sin(phase) * math.exp(-t / fade) + 0.38 * math.sin(2.03 * phase) * math.exp(-t / fade * 1.7)))
    # Never a pure tone: a soft, dull thud goes with it.
    dull = low(low(noise(n / RATE, rng), hz * 3.0), hz * 4.0)
    dull = times(dull, [min(i / 150, 1.0) * math.exp(-i / RATE / (fade * 0.7)) for i in range(n)])
    return fade_ends(mix(gain(tone, 0.62), gain(peak(dull, 1.0), 0.50)), 0.0005, 0.01)


def sole(rng, hz, seconds):
    """The sole meets the ground: a dull tap without a pitch."""
    n = int(seconds * 6 * RATE)
    x = low(band(noise(n / RATE, rng), hz * rng.uniform(0.85, 1.18), 0.6), hz * 3.5)
    return peak(times(x, [min(i / 40, 1.0) * math.exp(-i / RATE / seconds) for i in range(n)]), 1.0)


def cleaned(rng, path, keep, dies, seconds):
    """A recorded step that begins with the blow and has no hiss of the place in its gaps."""
    x = read(path)
    x = low(low(high(high(x, keep[0], 0.54), keep[0], 1.3), keep[1], 0.54), keep[1], 1.3)
    size = RATE // 200
    env = [math.sqrt(sum(v * v for v in x[i:i + size]) / size) for i in range(0, len(x) - size, size)]
    top = max(env)
    start = max(next(i for i, v in enumerate(env) if v > top * 0.35) * size - 40, 0)
    hiss = sorted(env)[len(env) // 8]
    x = x[start:start + int(seconds * RATE)]
    # Quiet places become quieter still.
    goal = [min(max((v - 1.5 * hiss) / (v + 1e-9), 0.0) * 1.6, 1.0) for v in env[start // size:]] + [0.0, 0.0]
    out, g = array.array("d"), goal[0]
    for i, v in enumerate(x):
        aim = goal[min(i // size, len(goal) - 1)]
        g += (aim - g) * (0.010 if aim > g else 0.0018)
        out.append(v * g * min(i / 60, 1.0) * math.exp(-max(i / RATE - 0.05, 0.0) / dies))
    return peak(out, 1.0)


# --- What the ground says, calculated. blows: (second, strength) of heel and ball ---

def grains(rng, n, blows, stock, count, spread):
    x = silence(n / RATE)
    for at, hard in blows:
        for _ in range(int(count * hard)):
            add(x, int((at + rng.expovariate(1 / spread)) * RATE), rng.choice(stock), strength(rng, 0.08, 1.8) * rng.choice((-1, 1)))
    return x


def brush(rng, n, blows, hz, rise, fall):
    x = band(noise(n / RATE, rng), hz * rng.uniform(0.88, 1.12), 0.55)
    curve = array.array("d", bytes(8 * n))
    for at, hard in blows:
        for i in range(int(at * RATE), n):
            t = i / RATE - at
            curve[i] += hard * (t / rise if t < rise else math.exp(-(t - rise) / fall))
    return times(times(x, curve), wander(n, int(n / RATE * 70), rng, 0.25, 1.0, 1.3, 8))


def blades(rng, n, blows):
    stock = [tick(rng, rng.uniform(0.002, 0.007), rng.uniform(900, 2600), 0.7) for _ in range(40)]
    return mix(level(brush(rng, n, blows, 1150, 0.010, 0.036), -30), level(grains(rng, n, blows, stock, 60, 0.035), -36))


def stalks(rng, n, blows):
    stock = [tick(rng, rng.uniform(0.002, 0.009), rng.uniform(1000, 3600), 0.7) for _ in range(50)]
    sweep = times(band(noise(n / RATE, rng), 1900, 0.55), envelope(n, [(0, 0.25), (0.03, 0.8), (0.12, 0.45), (0.2, 0.55), (n / RATE, 0)]))
    return mix(level(times(sweep, wander(n, 18, rng, 0.2, 1.0, 1.4, 8)), -31), level(grains(rng, n, blows, stock, 90, 0.05), -34))


def crumbs(rng, n, blows):
    stock = [tick(rng, rng.uniform(0.001, 0.004), rng.uniform(700, 3000)) for _ in range(40)]
    return mix(level(brush(rng, n, blows, 700, 0.004, 0.024), -31), level(grains(rng, n, blows, stock, 45, 0.026), -36))


def drift(rng, n, blows):
    """Sand gives way: a dense, soft rush of the finest grains, no single one to be heard."""
    return level(times(low(brush(rng, n, blows, 1500, 0.022, 0.055), 2800), wander(n, 16, rng, 0.6, 1.0, 1.0, 8)), -29)


def pebbles(rng, n, blows):
    stock = []
    for _ in range(50):
        hz = rng.uniform(1100, 3600)
        stock.append(peak(ring_down([(hz, 0.6, 0.0016), (hz * 1.58, 0.35, 0.001), (hz * 0.55, 0.45, 0.0024)], 0.014, rng, 0.0002), 1.0))
    return level(grains(rng, n, blows, stock, 90, 0.038), -29)


def slab(rng, n, blows):
    """Stone does not ring: a few very short tones and a trace of grit."""
    x = silence(n / RATE)
    for at, hard in blows:
        own = [(hz * rng.uniform(0.88, 1.12), g * rng.uniform(0.6, 1.2), d) for hz, g, d in ((290, 0.6, 0.009), (520, 0.45, 0.006), (980, 0.25, 0.004))]
        add(x, int(at * RATE), ring_down(own, 0.08, rng, 0.0012), hard)
    stock = [tick(rng, rng.uniform(0.0008, 0.002), rng.uniform(1800, 4200)) for _ in range(30)]
    return mix(gain(x, 0.34), level(grains(rng, n, blows, stock, 16, 0.024), -44))


def boards(rng, n, blows):
    x = silence(n / RATE)
    size = rng.uniform(0.92, 1.09)
    for at, hard in blows:
        own = [(hz * size * rng.uniform(0.96, 1.04), g * rng.uniform(0.6, 1.2), d) for hz, g, d in ((148, 0.6, 0.030), (236, 0.6, 0.022), (395, 0.40, 0.014), (690, 0.20, 0.008))]
        add(x, int(at * RATE), ring_down(own, 0.2, rng, 0.0015), hard)
    return gain(x, 0.26)


def smooth(rng, n, blows):
    """The even floor of the lab: warm and clean, like a soft shoe in a big, quiet hall."""
    x = silence(n / RATE)
    for at, hard in blows:
        own = [(hz * rng.uniform(0.95, 1.05), g * rng.uniform(0.7, 1.15), d) for hz, g, d in ((205, 0.6, 0.026), (318, 0.35, 0.018), (560, 0.12, 0.010))]
        add(x, int(at * RATE), ring_down(own, 0.2, rng, 0.002), hard)
    return mix(gain(x, 0.26), level(brush(rng, n, blows, 1300, 0.004, 0.018), -46))


VOICES = {"blades": blades, "stalks": stalks, "crumbs": crumbs, "pebbles": pebbles, "drift": drift, "slab": slab, "boards": boards, "smooth": smooth}


def step(rng, ground, gait, i):
    g, how = GROUNDS[ground], GAITS[gait]
    n = int(how["long"] * RATE)
    blows = [(0.0, how["hard"][0] * rng.uniform(1 - HARDER, 1 + HARDER)), (rng.uniform(*how["ball"]), how["hard"][1] * rng.uniform(1 - HARDER, 1 + HARDER))]
    x = silence(how["long"])
    for k, (at, hard) in enumerate(blows):
        # The ball of the foot is lighter than the heel.
        add(x, int(at * RATE), body(rng, g["hz"] * (1.0 + 0.16 * k), g["fade"] * (1.0 - 0.2 * k)), 0.62 * g["body"] * hard * how["low"])
        add(x, int(at * RATE), sole(rng, g["sole"][0] * (1.0 + 0.2 * k), g["sole"][1]), g["sole"][2] * hard * (0.35 if gait == "sneak" else 0.6))
    if g["voice"]:
        x = mix(x, VOICES[g["voice"]](rng, n, blows))
    if g["take"]:
        found = files(f"{how['voice']}_{g['take']}")
        add(x, 0, cleaned(rng, found[i % len(found)], g["keep"], g["dies"], how["long"]), g["share"] * (0.75 if gait == "sneak" else 1.0))
    x = shelf(x, 900, rng.uniform(-BRIGHTER, BRIGHTER) - (5 if gait == "sneak" else 0))
    return high(x, 45)


def cloth(rng):
    seconds = rng.uniform(*CLOTH["long"])
    n = int(seconds * RATE)
    x = mix(band(noise(seconds, rng), rng.uniform(*CLOTH["hz"]), 0.6), gain(band(noise(seconds, rng), 260, 0.7), 0.5))
    x = low(low(x, CLOTH["top"]), CLOTH["top"])
    middle = rng.uniform(0.3, 0.5) * seconds
    return times(times(x, envelope(n, [(0, 0), (middle, 1), (seconds, 0)])), wander(n, 9, rng, 0.35, 1.0, 1.2, 8))


def make(job):
    name, ground, gait, i = job
    rng = random.Random(f"{SEED} {name}")
    x = cloth(rng) if gait == "" else step(rng, ground, gait, i)
    x = fade_ends(x, 0.0004, min(0.08, len(x) / RATE * 0.3))
    x = gain(x, 10 ** ((LOUD + rng.uniform(-UNEVEN, UNEVEN) - loudness(x)) / 20))
    top = max(max(x), -min(x))
    if top > TOP:  # round off the highest point instead of making the whole step quieter
        x = array.array("d", [math.tanh(v / TOP) * TOP for v in x])
    with wave.open(str(OUTPUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(array.array("h", [int(v * 32767) for v in x]).tobytes())
    return top


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    jobs = [(f"{ground}_{gait}_{i + 1}", ground, gait, i) for ground in GROUNDS for gait in GAITS for i in range(GAITS[gait]["versions"])]
    jobs += [(f"cloth_{i + 1}", "", "", i) for i in range(CLOTH["versions"])]
    jobs = [job for job in jobs if not ONLY or job[0].startswith(tuple(ONLY))]
    start = time.time()
    with Pool(PROCESSES) as pool:
        tops = pool.map(make, jobs, 4)
    print(f"{len(jobs)} files in {time.time() - start:.0f} s, highest point before rounding {max(tops):.2f}")
