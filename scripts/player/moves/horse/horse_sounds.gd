class_name HorseSounds
extends RefCounted
## What one hears of a horse: which ground answers the hoof, and its voice.
## Files: assets/audio/recorded/horse/, cut by tools/cut_horse.py.

## Volume of a hoof in walk, trot, canter and gallop, dB.
const GAITS: Array[float] = [-13.0, -8.0, -5.0, -3.0]
## Louder or softer than that on some grounds, dB.
const GROUNDS: Dictionary[StringName, float] = {&"horse/hoof_stone": 1.0, &"horse/hoof_wood": 1.0, &"horse/hoof_snow": -4.0, &"horse/hoof_grass": -1.0}
## The hind hooves sound a little lower.
const HIND: float = 0.92
## From here on snow answers instead of the ground, as with the steps of people.
const SNOWY: float = 0.35
## So high above the land it is a floor or a bridge, metres; so near to a path it is earth.
const ABOVE: float = 0.3
const PATH: float = 1.1
## Grounds that a place names itself: the hall of the lab, and sand.
const FLOORS: Dictionary[StringName, StringName] = {&"lab": &"horse/hoof_stone", &"sand": &"horse/hoof_dirt"}
const VOICES: Array[StringName] = [&"horse/snort", &"horse/neigh", &"horse/breath", &"horse/lands", &"horse/saddle", &"horse/hoof_grass", &"horse/hoof_dirt"]


static func hoof(horse: Node3D, which: int, gait: int) -> void:
	var id: StringName = ground(horse.global_position)
	SkillSounds.play(horse, id, horse.global_position, GAITS[gait] + GROUNDS.get(id, 0.0), 1.0 if which < 2 else HIND)


static func voice(horse: Node3D, id: StringName, db: float, pitch: float = 1.0) -> void:
	SkillSounds.play(horse, id, horse.global_position + Vector3.UP * 1.5, db, pitch)


static func lands(horse: Node3D) -> void:
	SkillSounds.play(horse, &"horse/lands", horse.global_position, 2.0)
	SkillSounds.play(horse, ground(horse.global_position), horse.global_position, 0.0, HIND)


static func ground(at: Vector3) -> StringName:
	var shape: TerrainShape = TerrainShape.shared()
	var own: StringName = shape.floor_kind_at(at.x, at.z)
	if own in FLOORS:
		return FLOORS[own]
	if at.y > shape.height_at(at.x, at.z) + ABOVE:
		return &"horse/hoof_wood"
	if shape.water_depth_at(at.x, at.z) > 0.05:
		return &"horse/hoof_water"
	if Weather.snow_cover_at(at.y) > SNOWY:
		return &"horse/hoof_snow"
	if shape.is_paved(at.x, at.z):
		return &"horse/hoof_stone"
	if shape.trodden_distance(at.x, at.z) > PATH:
		return &"horse/hoof_grass"
	return &"horse/hoof_gravel" if shape.is_town() else &"horse/hoof_dirt"
