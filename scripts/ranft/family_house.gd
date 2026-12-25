class_name FamilyHouse
extends LogHouse
## The house Niklaus built for his family about 1450: a log house on a stone
## cellar. Rebuilt in 1946 "in form, not in material", so the form of today's
## house gives the cellar and the size; stairs and cellar door are guessed.
## Hamlet gives it the values of a farm, this adds what is different.

const CELLAR: float = 1.75
const CELLAR_DOOR := Vector3(2.5, 1.25, 1.50)   ## along the front, width, height
const DOOR_AT: float = 0.55
const STAIR_WIDE: float = 1.10
const STEP := Vector2(0.27, 0.19)               ## run and rise


func _ready() -> void:
	base_height = CELLAR
	roof_rise = 1.95
	openings.assign([
		{side = Wall.RIGHT, at = DOOR_AT, width = 0.95, bottom = 0.0, height = 1.85, kind = "door"},
		{side = Wall.LEFT, at = -1.2, width = 0.65, bottom = 0.9, height = 0.55, kind = "window"},
		{side = Wall.FRONT, at = 0.0, width = 0.55, bottom = 2.85, height = 0.48, kind = "window"},
	])
	# The living room looks to the front: a row of small windows, one bright in the evening.
	for i: int in 4:
		openings.append({side = Wall.FRONT, at = -2.9 + i * 1.05, width = 0.62, bottom = 0.85, height = 0.55, kind = "lit" if i == 1 else "window"})
	super()


func _build_base() -> void:
	super()
	var front: float = size.y * 0.5 + 0.22
	var at := Vector3(CELLAR_DOOR.x, CELLAR_DOOR.z * 0.5, front)
	_sketch.box(at, Vector3(CELLAR_DOOR.y, CELLAR_DOOR.z, 0.06), BuildingParts.DARK * 0.5)
	for i: int in 5:
		_sketch.box(at + Vector3(((i + 0.5) / 5.0 - 0.5) * CELLAR_DOOR.y, 0.0, 0.04), Vector3(CELLAR_DOOR.y / 5.0 - 0.015, CELLAR_DOOR.z - 0.04, 0.06), BuildingParts.shade(BuildingParts.PLANK * 0.8, _rng, 0.25))
	for end: float in [-1.0, 1.0]:
		for i: int in 4:
			_sketch.box(at + Vector3(end * (CELLAR_DOOR.y * 0.5 + 0.13), (i + 0.5) * CELLAR_DOOR.z / 4.0 - at.y, 0.05), Vector3(0.27 + _rng.randf_range(0.0, 0.10), CELLAR_DOOR.z / 4.0 - 0.02, 0.20), StoneWork.tone(BuildingParts.STONE, _rng, 0.14))
	_sketch.box(at + Vector3(0, CELLAR_DOOR.z * 0.5 + 0.10, 0.06), Vector3(CELLAR_DOOR.y + 0.75, 0.24, 0.24), StoneWork.tone(BuildingParts.STONE, _rng, 0.1))
	# A slit lets air into the cellar.
	_sketch.box(Vector3(-1.7, CELLAR * 0.62, front - 0.01), Vector3(0.62, 0.34, 0.05), StoneWork.tone(BuildingParts.STONE * 1.1, _rng, 0.1))
	_sketch.box(Vector3(-1.7, CELLAR * 0.62, front + 0.02), Vector3(0.40, 0.16, 0.05), BuildingParts.DARK * 0.4)


## Stone stairs along the wall, under the gallery, to a landing before the door.
func _build_steps(side: Wall, opening: Dictionary) -> void:
	if side != Wall.RIGHT:
		return
	var x: float = size.x * 0.5 + 0.13 + STAIR_WIDE * 0.5
	var from: float = float(opening.at) + 0.65
	_sketch.box(Vector3(x, CELLAR * 0.5 - 0.2, opening.at), Vector3(STAIR_WIDE, CELLAR + 0.36, 1.30), StoneWork.tone(BuildingParts.STONE, _rng, 0.08))
	BuildingParts.add_box(_body, Vector3(x, CELLAR * 0.5, opening.at), Vector3(STAIR_WIDE, CELLAR, 1.30))
	var steps: int = ceili(CELLAR / STEP.y) - 1
	for i: int in steps:
		var high: float = CELLAR * (steps - i) / (steps + 1.0)
		_sketch.box(Vector3(x, high * 0.5 - 0.2, from + (i + 0.5) * STEP.x), Vector3(STAIR_WIDE + _rng.randf_range(-0.04, 0.04), high + 0.4, STEP.x + 0.02), StoneWork.tone(BuildingParts.STONE, _rng, 0.13))
	var top := Vector3(x, CELLAR, from)
	var foot := Vector3(x, 0.0, from + (steps + 1.0) * STEP.x)
	var slope := Basis(Vector3.RIGHT, atan2(top.y - foot.y, foot.z - top.z))
	BuildingParts.add_box(_body, (top + foot) * 0.5 - slope.y * 0.15, Vector3(STAIR_WIDE, 0.30, top.distance_to(foot)), slope)
