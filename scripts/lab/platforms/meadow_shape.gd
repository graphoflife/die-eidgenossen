class_name MeadowShape
extends IslandShape
## Platform "Meadow with wood's edge": a flower meadow at about 750 metres that
## rises to a mixed wood in the north-west. One old lime tree stands in the open.

const SEA_LEVEL_OF_ZERO: float = 745.0
## The wood begins so many metres from the middle, towards the north-west.
const WOOD_FROM: float = 7.0
const WOOD_DEEP: float = 7.0
const TOWARDS_WOOD := Vector2(-0.62, -0.785)
const TREE := Vector2(12.5, -3.5)
const DECK := Rect2(11.0, 32.0, 9.0, 6.0)
const PATH: Array[Vector2] = [Vector2(15.5, 32.0), Vector2(14.0, 25.0), Vector2(8.5, 17.5), Vector2(4.5, 9.5), Vector2(-0.5, 2.5), Vector2(-7.0, -3.5),
	Vector2(-11.5, -11.0), Vector2(-19.0, -17.0), Vector2(-24.0, -25.0), Vector2(-25.5, -32.0)]


## Trees that make the picture: kind, place, size.
const ALONE: Array[Array] = [["lime_tree", TREE, 1.3], ["birch", Vector2(3.5, -21.0), 0.95], ["birch", Vector2(6.5, -23.5), 0.78], ["maple", Vector2(-13.5, 6.5), 0.9],
	["cherry", Vector2(-22.5, 14.0), 0.85], ["oak", Vector2(-2.5, -9.5), 1.05],
	["spruce", Vector2(-14.5, -4.5), 1.15], ["spruce", Vector2(-7.0, -17.5), 1.35], ["spruce", Vector2(-20.5, -3.0), 1.3], ["fir", Vector2(-17.0, -26.0), 1.3],
	["spruce", Vector2(-27.5, -14.0), 1.4], ["spruce", Vector2(-3.0, -26.5), 1.2]]


## How far towards the wood, metres; the edge winds.
func _into_wood(x: float, z: float) -> float:
	return Vector2(x, z).dot(TOWARDS_WOOD) + _forest.get_noise_2d(x * 5.5, z * 5.5) * 9.0 - WOOD_FROM


func compute_height(x: float, z: float) -> float:
	var up: float = Vector2(x, z).dot(TOWARDS_WOOD)
	var height: float = 3.1 + 4.6 * smoothstep(-14.0, 44.0, up)
	# A soft hollow across the meadow and a rise under the old tree.
	height -= 0.95 * exp(-pow((up + 13.0) / 7.5, 2.0))
	height += 1.25 * exp(-Vector2(x, z).distance_squared_to(TREE) / 95.0)
	height += _detail.get_noise_2d(x, z) * 0.75 + _detail.get_noise_2d(x * 3.1 + 90.0, z * 3.1) * 0.22
	var to_deck: float = maxf(Vector2(x, z).distance_to(Vector2(15.5, 33.0)) - 4.0, 0.0)
	return lerpf(deck_height() + 0.02, height, smoothstep(0.0, 9.0, to_deck))


func _shape_land() -> void:
	var way := GradedWay.new(PackedVector2Array(PATH), GradedWay.Kind.FOOT, 0.55)
	WayGrader.new(self).grade(way)
	way.tread = 0.02
	ways.append(way)
	ways_are_built = false


func forest_at(x: float, z: float, _height: float) -> float:
	return smoothstep(0.0, WOOD_DEEP, _into_wood(x, z))


func leaf_wood_at(_x: float, _z: float, _height: float) -> float:
	return 0.62


func lone_tree_chance(_x: float, _z: float) -> float:
	return 0.0


func has_orchard(_x: float, _z: float) -> bool:
	return false


func sea_height(height: float) -> float:
	return height + SEA_LEVEL_OF_ZERO


func planted_trees() -> Array[Array]:
	return ALONE + _edge() + _closing()


## Hazels and young trees crowd along the edge, two rows deep: a dark wall with
## one opening where the path goes in.
func _edge() -> Array[Array]:
	const KINDS: Array[String] = ["hazel", "hazel", "beech", "hazel", "young", "maple", "hazel", "birch"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var trees: Array[Array] = []
	for i: int in 900:
		var at := Vector2(rng.randf_range(-HALF + 1.5, HALF - 1.5), rng.randf_range(-HALF + 1.5, HALF - 1.5))
		var deep: float = _into_wood(at.x, at.y)
		if deep < -0.5 or deep > 4.5 or trodden_distance(at.x, at.y) < 2.0:
			continue
		if trees.any(func(other: Array) -> bool: return (other[1] as Vector2).distance_to(at) < 2.1):
			continue
		var kind: String = KINDS[rng.randi() % KINDS.size()]
		trees.append([kind, at, rng.randf_range(0.65, 1.0) if kind == "hazel" else (rng.randf_range(0.14, 0.34) if kind == "young" else rng.randf_range(0.30, 0.50))])
	return trees


## Young trees and bushes close the back of the wood, so that nobody looks
## through between the trunks onto the white floor.
func _closing() -> Array[Array]:
	const KINDS: Array[String] = ["beech", "hazel", "maple", "hazel", "birch", "young"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var trees: Array[Array] = []
	for row: int in 2:
		for step: int in 25:
			var along: float = -HALF + 1.5 + step * 2.5 + rng.randf_range(-0.8, 0.8)
			var from_edge: float = -HALF + 1.4 + row * 3.0 + rng.randf_range(-0.6, 0.9)
			for at: Vector2 in [Vector2(along, from_edge), Vector2(from_edge, along)]:
				if forest_at(at.x, at.y, 0.0) < 0.35 or trodden_distance(at.x, at.y) < 1.4:
					continue
				var kind: String = KINDS[rng.randi() % KINDS.size()]
				trees.append([kind, at, rng.randf_range(0.8, 1.05) if kind == "hazel" else rng.randf_range(0.30, 0.52)])
	return trees


func placed_rocks() -> Array[Vector3]:
	return [Vector3(8.0, 3.0, 0.95), Vector3(19.5, 9.0, 0.55), Vector3(-3.5, 15.5, 0.7), Vector3(-6.0, -9.0, 1.1)]


func deck() -> Rect2:
	return DECK


func first_look() -> float:
	return 34.0


func places() -> Dictionary:
	return {"Deck": DECK.get_center(), "Under the lime tree": TREE + Vector2(2.5, 3.0), "In the wood": Vector2(-18.0, -15.0)}
