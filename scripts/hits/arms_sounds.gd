class_name ArmsSounds
extends RefCounted
## Which recording belongs to which weapon: taken in hand, put away, swung, and on what it
## meets. Files: assets/audio/recorded/arms/ and tools/, made by tools/cut_style.py (all that swings and
## hits), cut_arms.py and cut_tools.py.
## A row is [sound, volume in dB, pitch].

const BLADES: Array[StringName] = [&"sword", &"two_hander", &"halberd", &"spear", &"dagger"]
## These hang in a sheath, everything else is only gripped.
const SHEATHED: Array[StringName] = [&"sword", &"two_hander", &"dagger"]
const WORK: Array[StringName] = [&"axe", &"pickaxe"]
## The reward for a guard in the last moment.
const RING: StringName = &"arms/ring"
const MISSILES: Array[StringName] = [&"arrow", &"bolt"]

const SWISHES: Dictionary[StringName, Array] = {
	&"fist": [&"arms/swish_fist", 0.0, 1.0],
	&"dagger": [&"arms/swish_light", 0.0, 1.0],
	&"sword": [&"arms/swish", 0.0, 1.0],
	&"spear": [&"arms/swish_light", 0.0, 0.88],
	&"cudgel": [&"arms/swish_club", 0.0, 1.0],
	&"axe": [&"arms/swish_heavy", 0.0, 1.06],
	&"pickaxe": [&"arms/swish_heavy", 0.0, 1.0],
	&"two_hander": [&"arms/swish_broad", 0.0, 1.12],
	&"halberd": [&"arms/swish_broad", 0.0, 0.98],
}
## With all force: longer and lower. Only the sword has recordings of its own for it.
const STRONG_SWISHES: Dictionary[StringName, Array] = {&"sword": [&"arms/swish_strong", 0.0, 1.0]}
const STRONG_DB: float = 3.0
const STRONG_PITCH: float = 0.88
## The same recordings sound smaller or larger for smaller and larger weapons.
const SIZES: Dictionary[StringName, float] = {&"dagger": 1.18, &"spear": 1.06, &"two_hander": 0.92, &"halberd": 0.88}

const BLADE_HITS: Dictionary[StringName, Array] = {
	&"wood": [[&"arms/blade_wood", 0.0, 1.0]],
	&"stone": [[&"arms/blade_stone", 0.0, 1.0]],
	&"iron": [[&"arms/clash", 0.0, 1.0]],
	&"shield": [[&"arms/shield", 0.0, 1.0]],
}
const WORK_HITS: Dictionary[StringName, Array] = {
	&"wood": [[&"tools/axe_wood", 0.0, 1.0]],
	&"stone": [[&"tools/pick_stone", 0.0, 1.0]],
	&"iron": [[&"tools/iron", 0.0, 1.0]],
}
## And what the work itself sets off.
const WORK_AFTER: Dictionary[StringName, Array] = {
	&"axe": [&"tools/axe_out", &"tools/leaves", &"tools/tree_creak", &"tools/tree_crack", &"tools/tree_lands", &"tools/log_lands"],
	&"pickaxe": [&"tools/stone_breaks", &"tools/stone_lands"],
}
const CLUB_HITS: Dictionary[StringName, Array] = {
	&"wood": [[&"arms/clack", 0.0, 0.9]],
	&"stone": [[&"arms/clack", 0.0, 1.05]],
	&"shield": [[&"arms/shield", 0.0, 0.9]],
}
const NO_HITS: Dictionary[StringName, Array] = {}
## Only a strong blow has the weight of the whole body under it, from this strength on. dB.
const DEEP: StringName = &"arms/deep"
const DEEP_FROM: float = 1.25
const DEEP_DB: float = 0.0
const MISSILE_HITS: Dictionary[StringName, Array] = {
	&"flesh": [[&"arms/arrow_body", 0.0, 1.0]],
	&"wood": [[&"arms/arrow_wood", 0.0, 1.0]],
	&"stone": [[&"arms/arrow_stone", 0.0, 1.0]],
	&"iron": [[&"arms/arrow_stone", 0.0, 1.15]],
	&"straw": [[&"arms/arrow_earth", 0.0, 1.2]],
	&"earth": [[&"arms/arrow_earth", 0.0, 1.0]],
	&"snow": [[&"arms/arrow_earth", -5.0, 0.9]],
}


static func swish(tool: StringName) -> Array:
	return SWISHES.get(tool, SWISHES[&"sword"])


static func strong_swish(tool: StringName) -> Array:
	var row: Array = swish(tool)
	return STRONG_SWISHES.get(tool, [row[0], float(row[1]) + STRONG_DB, float(row[2]) * STRONG_PITCH])


static func drawn(tool: StringName) -> Array:
	return [&"arms/blade_draw", -9.0, _size(tool)] if tool in SHEATHED else [&"arms/grab", -11.0, 1.0]


static func put_away(tool: StringName) -> Array:
	return [&"arms/blade_away", -11.0, _size(tool)] if tool in SHEATHED else [&"arms/grab", -15.0, 0.9]


static func _hits(tool: StringName) -> Dictionary[StringName, Array]:
	if tool in WORK:
		return WORK_HITS
	if tool == &"cudgel":
		return CLUB_HITS
	return BLADE_HITS if tool in BLADES else NO_HITS


## The iron is pulled out of the wood again.
static func comes_free() -> Array:
	return [&"tools/axe_out", -9.0, 1.0]


## Taken in hand and put away: always ready, see Gear.
const IN_HAND: Array[StringName] = [&"arms/blade_draw", &"arms/blade_away", &"arms/grab", &"tools/gear"]


## To read from the disk before the first blow.
static func all_of(tool: StringName) -> Array[StringName]:
	var ids: Array[StringName] = [DEEP, SwingAir.GATHERS, swish(tool)[0], strong_swish(tool)[0], put_away(tool)[0], hit(tool, &"flesh")[0][0], blocked(tool)[0], RING]
	ids.append_array(WORK_AFTER.get(tool, []))
	ids.append_array(HitFeel.sounds())
	var hits: Dictionary[StringName, Array] = _hits(tool)
	for material: StringName in hits:
		for row: Array in hits[material]:
			ids.append(row[0])
	return ids


## What one hears where a tool meets a material. [] = the usual, see HitFeel.
static func hit(tool: StringName, material: StringName) -> Array:
	if tool in MISSILES:
		return MISSILE_HITS.get(material, [])
	if material == &"flesh":
		# Whoever has switched off the blood hears no blade go in either.
		if Options.blood and (tool in BLADES or tool in WORK):
			return [[&"arms/cut", 0.0, SIZES.get(tool, 1.0)]]
		return [[&"arms/club" if tool == &"cudgel" else &"arms/blunt", 0.0, 1.0]]
	var rows: Array = _hits(tool).get(material, [])
	return rows.map(func(row: Array) -> Array: return [row[0], row[1], float(row[2]) * float(SIZES.get(tool, 1.0))])


## A blow is caught with this in the hand.
static func blocked(tool: StringName) -> Array:
	if tool == &"fist":
		return [&"arms/blunt", -4.0, 1.1]
	return [&"arms/guard", 0.0, SIZES.get(tool, 1.0)] if tool in BLADES or tool in WORK else [&"arms/clack", 0.0, 1.0]


## A dagger rings higher than a sword for two hands.
static func _size(tool: StringName) -> float:
	return {&"dagger": 1.22, &"two_hander": 0.86}.get(tool, 1.0)
