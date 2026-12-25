"""The list of all sounds: name, how it is made, how many versions."""
from collections import namedtuple

from . import fire_bells_wood as things
from . import air, applause, cars, far_valley, fight, piste, powder, steps, voices, water, ways, weather

# loop: played round and round. dull: nothing above 9 kHz, stored smaller.
Entry = namedtuple("Entry", "make loop dull")
SOUNDS = {}


def one(name, make, loop=False, dull=False):
    SOUNDS[name] = Entry(make, loop, dull)


def some(name, make, count, dull=False):
    for i in range(1, count + 1):
        one(f"{name}_{i}", make, dull=dull)


for name in ("wind_low", "wind_needles", "wind_gap", "rain_far", "rain_roof", "rain_grass", "rain_light", "rain_water"):
    one(name, getattr(weather, name), True, True)
for name in ("wind_grass", "wind_leaves", "rain_leaves", "rain_stone"):
    one(name, getattr(weather, name), True)
some("drip", weather.drip, 8)
some("thunder", weather.thunder, 3, True)
some("thunder_near", weather.thunder_near, 3, True)

for name in ("river", "lake", "mill"):
    one(name, getattr(water, name), True, True)
one("brook", water.brook, True, True)
some("oar", water.oar, 5, True)
some("oar_creak", water.oar_creak, 4, True)

one("fire", things.fire, True)
some("chapel_bell", things.bell(742.0, 8.0, 3.6, 0.85), 2, True)
some("town_bell", things.bell(233.0, 14.0, 7.5, 0.80), 1, True)
some("cowbell", things.cowbell, 6, True)
some("creak", things.creak, 5, True)
some("door_open", things.door_open, 4, True)
some("door_close", things.door_close, 4, True)
some("chop", things.chop, 5, True)
some("anvil", things.anvil, 2)
some("mallet", things.mallet, 3, True)
some("cart", things.cart, 2, True)

one("murmur", voices.murmur, True, True)
some("speech_man", lambda rng: voices.speech(rng, False), 5, True)
some("speech_woman", lambda rng: voices.speech(rng, True), 5, True)
some("breath_in", lambda rng: voices.breath(rng, True), 5, True)
some("breath_out", lambda rng: voices.breath(rng, False), 5, True)
some("cough", voices.cough, 5, True)
some("whistle_tune", voices.lips, 5, True)
some("whistle_call", voices.call, 3, True)
one("life_bee", voices.bee, True, True)
for name, count, dull in (
        ("blackbird", 12, True), ("robin", 10, False), ("finch", 6, False), ("tit", 6, False), ("titcall", 6, False), ("sparrow", 8, False),
        ("swallow", 7, False), ("wagtail", 4, False), ("cuckoo", 2, True), ("pigeon", 4, True), ("owl", 3, True), ("crow", 6, True), ("raven", 4, True),
        ("jackdaw", 6, True), ("chough", 6, True), ("kite", 4, True), ("gull", 5, True), ("duck", 7, True), ("coot", 5, True), ("heron", 3, True),
        ("hen", 7, True), ("cock", 3, True), ("cow", 5, True), ("goat", 5, True), ("dog", 5, True), ("cat", 4, True), ("marmot", 5, False),
        ("stag", 4, True), ("frog", 5, True), ("cricket", 4, True), ("grasshopper", 5, False), ("flutter", 6, True)):
    some("life_" + name, getattr(voices, name), count, dull)
some("life_plop", water.plop, 6, True)

for ground in steps.GROUNDS:
    dull = ground in ("grass", "tall_grass", "dirt", "wood", "bridge", "mud", "snow")
    some(f"step_{ground}", steps.step(ground, "walk"), 7, dull)
    some(f"run_{ground}", steps.step(ground, "run"), 6, dull)
    some(f"land_{ground}", steps.step(ground, "land"), 2, dull)
    some(f"lift_{ground}", steps.lift(ground), 4, True)
some("gear", steps.gear, 8, True)

for name in ("ski_glide", "ski_carve", "under_water", "ship_wash", "ship_creak"):
    one(name, getattr(ways, name), True, True)
for name in ("piste_glide", "piste_edge", "piste_ice", "piste_skid", "piste_wind"):
    one(name, getattr(piste, name), True, True)
one("piste_click", piste.piste_click, False, True)
one("piste_pole", piste.piste_pole, False, True)
one("gate_good", piste.gate_good, False, False)
one("gate_missed", piste.gate_missed, False, True)
some("hoof", ways.hoof, 4, True)
one("horse_snort", ways.horse_snort, False, True)
one("horse_neigh", ways.horse_neigh, False, False)
for name, count in (("clack", 5), ("boss", 4), ("whoosh", 4), ("thud", 4), ("string", 3)):
    some("fight_" + name, getattr(fight, name), count)

one("chute_open", air.chute_open, False, True)
one("plane_engine", air.plane_engine, True, True)
one("rotor_blades", air.rotor_blades, True, True)
one("rotor_turbine", air.rotor_turbine, True, True)
one("wing_flap", air.wing_flap, True, True)

# What one hears from a bench high above a valley.
some("far_whistle", far_valley.steam_whistle, 2, True)
some("far_train", far_valley.far_train, 2, True)
some("far_rockfall", far_valley.rockfall, 3, True)

# A handful of people at the edge of a ring.
some("applause", applause.group(7, 3.2), 2)

# A small car of about 1970.
one("car_engine", cars.car_engine, True, True)
one("car_skid", cars.car_skid, True, True)
one("car_roll", cars.car_roll, True, True)
some("car_bump", cars.car_bump, 3, True)
some("car_pop", cars.car_pop, 3, True)
one("car_horn", cars.car_horn, False, False)
one("car_door", cars.car_door, False, True)
one("car_start", cars.car_start, False, True)
one("murmeli_hum", cars.murmeli_hum, True, True)
one("murmeli_start", cars.murmeli_start, False, True)
one("murmeli_surge", cars.murmeli_surge, False, True)
one("boat_engine", cars.boat_engine, True, True)

# A pot of powder.
some("bomb_burst", powder.burst, 3, True)
one("bomb_fuse", powder.fuse, True, False)
