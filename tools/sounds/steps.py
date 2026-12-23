"""Footsteps in soft leather shoes without a hard heel. A step is a load that
rolls from heel to toe; the ground answers with a thud, a tone of its own and
thousands of small breaks whose number follows the load (Farnell, Cook)."""
import math

from .dsp import *

# Length, moments of heel and ball of the foot, their force, for each gait.
GAITS = {
    "walk": dict(long=0.50, heel=0.012, ball=(0.070, 0.115), hard=(0.75, 0.55), slow=1.0),
    "run": dict(long=0.42, heel=0.008, ball=(0.022, 0.050), hard=(0.80, 1.0), slow=0.62),
    "land": dict(long=0.60, heel=0.045, ball=(0.006, 0.014), hard=(1.0, 0.9), slow=1.25),
}


class Load:
    """How the weight comes down in this one step."""

    def __init__(self, gait, rng):
        g = GAITS[gait]
        self.gait, self.rng, self.seconds = gait, rng, g["long"]
        self.n = int(g["long"] * RATE)
        self.heel = g["heel"] + rng.uniform(0, 0.004)
        self.ball = rng.uniform(*g["ball"])
        self.hard = (g["hard"][0] * rng.uniform(0.85, 1.1), g["hard"][1] * rng.uniform(0.8, 1.15))
        self.slow = g["slow"] * rng.uniform(0.9, 1.15)
        self.blows = ((self.heel, self.hard[0]), (self.ball, self.hard[1]))

    def curve(self, rise, fall):
        """The pressure over time, 0-1."""
        x = [0.0] * self.n
        for at, hard in self.blows:
            start = int(at * RATE)
            up, down = rise * RATE, fall * self.slow * RATE
            for i in range(start, self.n):
                t = i - start
                v = hard * (t / up if t < up else math.exp(-(t - up) / down))
                if v < 0.0005 and t > up:
                    break
                x[i] += v
        end = int(0.05 * RATE)
        return array.array("d", [v * min((self.n - i) / end, 1.0) for i, v in enumerate(x)])

    def thud(self, hz, decay, click=0.25):
        """The dull blow of the body's weight: a sagging low tone, no beep."""
        x = silence(self.seconds)
        for at, hard in self.blows:
            f = hz * self.rng.uniform(0.88, 1.12)
            n = int(min(decay * 7, self.seconds - at - 0.01) * RATE)
            phase, piece = 0.0, array.array("d")
            for i in range(n):
                t = i / RATE
                phase += TAU * f * (1 + 0.9 * math.exp(-t / 0.012)) / RATE
                piece.append(math.sin(phase) * math.exp(-t / decay) * min(t / 0.003, 1.0))
            body = times(low(noise(n / RATE, self.rng), hz * 3.2), [min(i / 90, 1) * math.exp(-i / RATE / (decay * 0.8)) for i in range(n)])
            add(x, int(at * RATE), mix(gain(piece, 0.55), gain(body, 1.5)), hard)
            add(x, int(at * RATE), low(tick(self.rng, 0.006, 700, 0.6), 1500), click * hard)
        return x

    def grains(self, stock, count, rise, fall, least=0.07, steep=1.7):
        """Breaks, clicks and rustles where the load changes."""
        x = silence(self.seconds)
        press = self.curve(rise, fall)
        top = max(press) or 1.0
        placed = tries = 0
        while placed < count and tries < count * 40:
            tries += 1
            at = self.rng.randrange(self.n)
            if self.rng.random() * top < press[at]:
                add(x, at, self.rng.choice(stock), strength(self.rng, least, steep) * self.rng.choice((-1, 1)))
                placed += 1
        return x

    def brush(self, hz, q, rise, fall, speed=60):
        """Soft rubbing whose strength trembles."""
        x = band(noise(self.seconds, self.rng), hz * self.rng.uniform(0.88, 1.12), q)
        return times(times(x, self.curve(rise, fall)), wander(self.n, int(self.seconds * speed) + 2, self.rng, 0.15, 1.0, 1.4, 8))

    def struck(self, modes, spread=0.05):
        """The ground as a sounding body."""
        x = silence(self.seconds)
        for at, hard in self.blows:
            own = [(hz * self.rng.uniform(1 - spread, 1 + spread), g * self.rng.uniform(0.6, 1.2), d) for hz, g, d in modes]
            add(x, int(at * RATE), ring_down(own, min(self.seconds - at - 0.01, 0.35), self.rng, 0.0015), hard)
        return x


def stock(rng, count, seconds, pitch, q=0.9):
    return [tick(rng, rng.uniform(*seconds), rng.uniform(*pitch), q) for _ in range(count)]


def finish(x, top):
    """The highest point stays the same for all steps of one kind, a little uneven."""
    return peak(cut_silence(high(x, 38)), top)


def grass(load, rng):
    blades = stock(rng, 60, (0.002, 0.009), (1300, 4200), 0.7)
    return mix(gain(load.thud(68, 0.030, 0.10), 0.75), level(load.brush(1700, 0.6, 0.020, 0.060), -34), level(load.brush(3900, 0.7, 0.028, 0.045), -40),
               level(load.grains(blades, 110, 0.015, 0.060), -35))


def tall_grass(load, rng):
    """The leg pushes through stalks before the foot arrives and after."""
    blades = stock(rng, 80, (0.003, 0.012), (1500, 6500), 0.7)
    sweep = times(times(band(noise(load.seconds, rng), 3100, 0.55), envelope(load.n, [(0, 0.05), (0.10, 0.9), (0.20, 0.45), (0.31, 0.75), (load.seconds, 0)])), wander(load.n, 26, rng, 0.2, 1.0, 1.5, 8))
    return mix(gain(load.thud(64, 0.028, 0.08), 0.55), level(sweep, -33), level(load.brush(1500, 0.6, 0.03, 0.08), -36), level(load.grains(blades, 190, 0.04, 0.09), -33))


def dirt(load, rng):
    crumbs = stock(rng, 60, (0.0008, 0.004), (900, 5200))
    return mix(gain(load.thud(82, 0.026, 0.40), 1.0), level(load.brush(820, 0.6, 0.006, 0.030, 110), -33), level(load.grains(crumbs, 85, 0.006, 0.045), -37))


def gravel(load, rng):
    stones = []
    for _ in range(90):
        hz = rng.uniform(1500, 5600)
        stones.append(peak(mix(ring_down([(hz, 0.6, 0.0012), (hz * 1.58, 0.45, 0.0009), (hz * 0.55, 0.35, 0.0018)], 0.014, rng, 0.0001), gain(tick(rng, 0.001, hz, 0.8), 0.7)), 1.0))
    return mix(gain(load.thud(88, 0.022, 0.3), 0.55), level(load.grains(stones, 330, 0.018, 0.060, 0.06, 1.6), -27), level(load.brush(2300, 0.5, 0.01, 0.05, 90), -39))


def stone(load, rng):
    """A leather sole claps flat on a slab, with a little grit under it."""
    grit = stock(rng, 50, (0.0006, 0.002), (2500, 7500))
    clap = load.struck(((340, 0.5, 0.0065), (610, 0.42, 0.005), (1130, 0.30, 0.0035), (2050, 0.15, 0.002)), 0.12)
    slap = times(low(high(noise(load.seconds, rng), 350), 2600), load.curve(0.0008, 0.0065))
    return mix(gain(load.thud(108, 0.014, 0.5), 0.55), gain(clap, 0.42), gain(slap, 0.55), level(load.grains(grit, 34, 0.004, 0.040), -42), level(load.brush(2400, 0.6, 0.012, 0.030, 120), -45))


def cobbles(load, rng):
    """The foot rocks from one round stone to the next."""
    x = stone(load, rng)
    knock = ring_down(((290, 0.6, 0.007), (520, 0.5, 0.005), (1500, 0.25, 0.002)), 0.08, rng, 0.0008)
    for _ in range(rng.randint(1, 3)):
        add(x, int((load.ball + rng.uniform(-0.03, 0.06)) * RATE), knock, rng.uniform(0.08, 0.28))
    grit = stock(rng, 50, (0.0006, 0.003), (2000, 7000))
    return mix(x, level(load.grains(grit, 70, 0.006, 0.05), -40))


def boards(rng, hollow):
    size = rng.uniform(0.92, 1.09)
    if hollow:  # thick planks over open water
        return ((78 * size, 0.55, 0.055), (121 * size, 0.75, 0.050), (197 * size, 0.85, 0.036), (318 * size, 0.75, 0.024), (540 * size, 0.52, 0.014), (910 * size, 0.34, 0.008), (1500 * size, 0.18, 0.004))
    return ((98 * size, 0.5, 0.026), (163 * size, 0.75, 0.022), (255 * size, 0.8, 0.016), (430 * size, 0.65, 0.011), (760 * size, 0.45, 0.007), (1280 * size, 0.28, 0.004), (2100 * size, 0.14, 0.002))


def plank(load, rng, hollow):
    x = mix(gain(load.struck(boards(rng, hollow)), 0.42), gain(times(low(high(noise(load.seconds, rng), 200), 1500), load.curve(0.0012, 0.006)), 0.55),
            level(load.brush(1500, 0.6, 0.02, 0.05, 80), -46))
    if hollow:  # the loose plank answers on its beam
        add(x, int((load.ball + rng.uniform(0.02, 0.05)) * RATE), ring_down([(hz * 1.25, g, d * 0.7) for hz, g, d in boards(rng, True)], 0.2, rng, 0.001), rng.uniform(0.03, 0.12))
        x = room(x, 0.35, 900, 0.22)
    if rng.random() < 0.34:
        from .water import groan
        add(x, int(rng.uniform(0.05, 0.12) * RATE), groan(rng, rng.uniform(0.10, 0.22), rng.uniform(70, 120), rng.uniform(100, 190), ((420, 60, 1.0), (880, 110, 0.6), (1900, 260, 0.2))), rng.uniform(0.012, 0.05))
    return x


def wood(load, rng):
    return plank(load, rng, False)


def bridge(load, rng):
    return plank(load, rng, True)


def mud(load, rng):
    """Wet earth gives way, closes around the sole and lets go with a smack."""
    push = load.curve(0.022, 0.050)
    squeeze = formants(times(noise(load.seconds, rng), push), (((280, 520, 390, 300), 170, 1.0), ((900, 1500, 1100, 800), 420, 0.45)))
    pops = [bubble(rng, rng.uniform(2.6, 9.0), 0.45) for _ in range(40)] + stock(rng, 30, (0.002, 0.006), (600, 2400))
    return mix(gain(load.thud(66, 0.032, 0.2), 0.8), level(times(squeeze, wander(load.n, 40, rng, 0.2, 1.0, 1.5, 8)), -30), level(load.grains(pops, 46, 0.03, 0.09), -34))


def snow(load, rng):
    """Crystals break as long as the weight grows: a dry creaking crunch."""
    crystals = stock(rng, 120, (0.0006, 0.0035), (700, 3900), 1.1)
    x = load.grains(crystals, 1050, 0.075 * load.slow, 0.038, 0.10, 2.2)
    # The snow yields in jerks, which gives the crunch its low creak.
    jerk, phase, comb = rng.uniform(85, 125), 0.0, array.array("d")
    for i in range(load.n):
        phase += jerk * (1 - 0.35 * i / load.n) / RATE
        comb.append(0.35 + 0.9 * (1 - phase % 1.0) ** 2)
    return mix(gain(load.thud(62, 0.030, 0.0), 0.5), level(times(x, comb), -27), level(load.brush(520, 0.7, 0.07, 0.045, 60), -37))


def water(load, rng):
    from .water import splash
    big = {"walk": 0.62, "run": 0.95, "land": 1.2}[load.gait]
    x = splash(rng, 0.85, big, 0.9)
    add(x, int(load.ball * RATE), splash(rng, 0.7, big * 0.7, 0.7), 0.5)
    return mix(gain(load.thud(70, 0.03, 0.1), 0.35), gain(x, 0.8))


def leaves(load, rng):
    """Dry beech leaves: crackling skins that fold and break."""
    crackle = []
    for _ in range(110):
        hz = rng.uniform(1500, 6500)
        crackle.append(peak(mix(tick(rng, rng.uniform(0.001, 0.006), hz, 0.8), ring_down([(hz * 0.5, 0.4, 0.002)], 0.012, rng)), 1.0))
    return mix(gain(load.thud(66, 0.028, 0.08), 0.5), level(load.grains(crackle, 300, 0.028, 0.080, 0.05, 1.5), -28), level(load.brush(2600, 0.5, 0.03, 0.08, 90), -36))


GROUNDS = {"grass": grass, "tall_grass": tall_grass, "dirt": dirt, "gravel": gravel, "stone": stone, "cobbles": cobbles,
           "wood": wood, "bridge": bridge, "mud": mud, "snow": snow, "water": water, "leaves": leaves}


def step(ground, gait):
    def make(rng):
        return finish(GROUNDS[ground](Load(gait, rng), rng), {"walk": 0.42, "run": 0.60, "land": 0.75}[gait])
    return make


# --- The toe leaves the ground: a separate small sound, half a step later. ---

def lift(ground):
    def make(rng):
        s = 0.26
        n = int(s * RATE)
        press = envelope(n, [(0, 0), (0.05, 0.5), (0.09, 1.0), (0.13, 0.35), (s, 0)])
        push = lambda hz, q: times(times(band(noise(s, rng), hz, q), press), wander(n, 24, rng, 0.15, 1.0, 1.4, 8))
        x = silence(s)

        def throw(pieces, count, least=0.08):
            for _ in range(count):
                add(x, int(rng.gauss(0.09, 0.028) * RATE), rng.choice(pieces), strength(rng, least, 1.7) * 0.3)
        if ground in ("grass", "tall_grass"):
            throw(stock(rng, 40, (0.002, 0.008), (1500, 5000), 0.7), 40)
            x = mix(x, gain(push(2600, 0.6), 0.35))
        elif ground in ("gravel", "leaves", "snow", "dirt"):
            pitch, count = {"gravel": ((1700, 6000), 70), "leaves": ((1600, 6500), 90), "snow": ((800, 3600), 180), "dirt": ((1000, 5000), 26)}[ground]
            throw(stock(rng, 60, (0.0008, 0.004), pitch), count)
            x = mix(x, gain(push(sum(pitch) * 0.33, 0.6), 0.12))
        elif ground == "mud":
            pull = formants(times(noise(s, rng), press), (((300, 420, 900), 160, 1.0), ((800, 1300, 2200), 350, 0.4)))
            x = mix(pull, gain(low(tick(rng, 0.012, 650, 1.0), 1800), 0.0))
            add(x, int(0.11 * RATE), bubble(rng, rng.uniform(4, 8), 0.6), 0.5)
        elif ground == "water":
            for _ in range(16):
                add(x, int(rng.uniform(0.03, 0.2) * RATE), bubble(rng, rng.uniform(0.9, 5.0), 0.2), rng.uniform(0.05, 0.3))
            x = mix(x, gain(push(1300, 0.5), 0.35))
        else:
            throw(stock(rng, 30, (0.0006, 0.002), (2200, 7000)), 14)
            x = mix(x, gain(push(1500 if ground in ("wood", "bridge") else 2300, 0.6), 0.22))
        return fade_ends(peak(x, 0.42), 0.002, 0.03)
    return make


# --- What the traveller wears ---

def gear(rng):
    """Wool rubs on wool, a leather strap creaks, now and then a buckle clicks."""
    from .water import groan
    s = 0.40
    n = int(s * RATE)
    swish = envelope(n, [(0, 0), (rng.uniform(0.06, 0.12), 1), (rng.uniform(0.18, 0.26), 0.35), (s, 0)])
    x = times(times(band(noise(s, rng), rng.uniform(1100, 2100), 0.5), swish), wander(n, 22, rng, 0.2, 1.0, 1.3, 8))
    x = level(x, -34)
    if rng.random() < 0.6:
        strap = groan(rng, rng.uniform(0.07, 0.16), rng.uniform(120, 200), rng.uniform(160, 300), ((620, 110, 1.0), (1250, 210, 0.7), (2500, 420, 0.3)))
        add(x, int(rng.uniform(0.03, 0.14) * RATE), strap, rng.uniform(0.03, 0.10))
    if rng.random() < 0.3:
        hz = rng.uniform(2600, 4200)
        add(x, int(rng.uniform(0.02, 0.2) * RATE), ring_down([(hz, 0.5, 0.012), (hz * 1.47, 0.35, 0.008), (hz * 2.09, 0.2, 0.005)], 0.07, rng, 0.0002), rng.uniform(0.02, 0.05))
    return peak(fade_ends(x, 0.005, 0.05), 0.3)
