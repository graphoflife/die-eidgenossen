class_name HighShape
extends IslandShape
## Platform "Rock and snow": alpine turf at about 2100 metres, two steps of rock
## with a grassy ramp between them, and a top that keeps its snow all summer.

const SEA_LEVEL_OF_ZERO: float = 2060.0
## The block counts so many times for the climate: from the last turf to lasting snow in 20 metres.
const CLIMATE: float = 14.0
const SNOW: float = 14.0
## Share of the usual length that the grass lacks.
const SHORT: float = 0.65
const TOWARDS_TOP := Vector2(-0.50, -0.866)
const DECK := Rect2(11.0, 32.0, 9.0, 6.0)
## Each step of rock: how far up it stands, its height, its depth where it is steep, all in metres.
const STEPS: Array[Vector3] = [Vector3(1.0, 6.6, 2.3), Vector3(20.0, 5.0, 2.1)]
## Where one can walk up instead: metres to the right of the middle, seen uphill.
const RAMPS: Array[float] = [13.0, -4.0]
const RAMP_WIDE: float = 6.0
const RAMP_LONG: float = 15.0
const TOP := Vector2(-15.5, -25.5)
## A horn of bare rock in the corner, cut through by both sides: place, height, reach.
const HORN := Vector2(-28.5, -29.0)
const HORN_HIGH: float = 14.5
const HORN_REACH: float = 11.0
const PATH: Array[Vector2] = [Vector2(15.5, 32.0), Vector2(15.0, 24.0), Vector2(14.5, 15.0), Vector2(12.8, 6.0), Vector2(9.5, -2.5), Vector2(4.0, -8.5),
	Vector2(-4.0, -12.0), Vector2(-9.5, -16.0), Vector2(-13.5, -21.5), Vector2(-15.0, -24.0)]
## Dwarfed by the wind: kind, place, size.
const TREES: Array[Array] = [["larch", Vector2(-19.5, 18.5), 0.62], ["spruce", Vector2(-22.0, 20.8), 0.34], ["spruce", Vector2(-17.2, 21.4), 0.27], ["larch", Vector2(26.5, 17.5), 0.50],
	["spruce", Vector2(24.2, 19.6), 0.25]]


func compute_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var up: float = at.dot(TOWARDS_TOP)
	var side: float = at.dot(Vector2(-TOWARDS_TOP.y, TOWARDS_TOP.x))
	var height: float = 4.2 + 0.085 * up
	for i: int in STEPS.size():
		var step: Vector3 = STEPS[i]
		var ramp: float = smoothstep(RAMP_WIDE + 3.5, RAMP_WIDE - 2.0, absf(side - RAMPS[i]))
		var winds: float = _forest.get_noise_2d(x * 6.0 + i * 70.0, z * 6.0) * 5.5 + _detail.get_noise_2d(x * 4.0, z * 4.0) * 3.0
		var into: float = up - step.x + winds * (1.0 - ramp * 0.8)
		var steep: float = clampf(into / step.z + 0.5, 0.0, 1.0)
		height += step.y * lerpf(steep, smoothstep(-RAMP_LONG * 0.5, RAMP_LONG * 0.5, into), ramp)
	var to_horn: float = at.distance_to(HORN) + _detail.get_noise_2d(x * 4.5 + 30.0, z * 4.5) * 6.5
	height += HORN_HIGH * pow(clampf(1.0 - to_horn / HORN_REACH, 0.0, 1.0), 0.85)
	# Humps and hollows of the turf.
	height += _detail.get_noise_2d(x * 1.4, z * 1.4) * 0.85 + _detail.get_noise_2d(x * 4.1 + 90.0, z * 4.1) * 0.28
	var to_deck: float = maxf(at.distance_to(Vector2(15.5, 33.0)) - 4.0, 0.0)
	return lerpf(deck_height() + 0.02, height, smoothstep(0.0, 9.0, to_deck))


func _shape_land() -> void:
	var way := GradedWay.new(PackedVector2Array(PATH), GradedWay.Kind.FOOT, 0.45)
	WayGrader.new(self).grade(way)
	way.tread = 0.02
	ways.append(way)
	ways_are_built = false
	# Wind and cold keep the turf short.
	grazed = Vector4(0.0, 0.0, HALF * 3.4, SHORT)


func furnish(to: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	SummitMarks.stone_man(sketch, body, on_ground(TOP, -0.08), 1.3, rng)
	to.add_child(body)
	BuildingParts.add_mesh(to, sketch)


## Rubble lies below the steps of rock, and nothing grows under lasting snow.
func bare_at(x: float, z: float) -> float:
	if height_at(x, z) > SNOW - 0.5:
		return 1.0
	const APART: float = 5.0
	var above: float = height_at(x + TOWARDS_TOP.x * APART, z + TOWARDS_TOP.y * APART) - height_at(x, z)
	return smoothstep(2.6, 4.4, above) * smoothstep(-0.15, 0.2, _forest.get_noise_2d(x * 9.0, z * 9.0) + 0.1)


func climate_share() -> float:
	return CLIMATE


func snow_line() -> float:
	return SNOW


func sea_height(height: float) -> float:
	return SEA_LEVEL_OF_ZERO + height * 16.0


func lime_at(_x: float, _z: float) -> float:
	return 0.85


func planted_trees() -> Array[Array]:
	return TREES


## Large blocks that have come down, then smaller ones around them.
func placed_rocks() -> Array[Vector3]:
	return [Vector3(-7.5, 10.5, 1.45), Vector3(-10.8, 12.0, 0.8), Vector3(-5.0, 13.5, 0.6), Vector3(4.5, 14.0, 0.95), Vector3(20.5, 8.5, 1.25), Vector3(23.5, 11.0, 0.6),
		Vector3(-24.0, 6.0, 1.1), Vector3(-15.0, 4.0, 0.9), Vector3(-1.0, 7.0, 0.8), Vector3(-26.5, 25.0, 0.8), Vector3(5.5, 26.0, 0.55), Vector3(20.0, -13.0, 1.0),
		Vector3(9.0, -16.0, 0.8), Vector3(-20.0, -9.0, 0.9), Vector3(16.0, -22.0, 0.7)]


func soil() -> float:
	return 0.30


func deck() -> Rect2:
	return DECK


func first_look() -> float:
	return 30.0


func places() -> Dictionary:
	return {"Deck": DECK.get_center(), "Below the rock": Vector2(1.0, 11.0), "On top": TOP + Vector2(2.2, 2.0)}
