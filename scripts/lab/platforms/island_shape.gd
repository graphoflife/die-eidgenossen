class_name IslandShape
extends TerrainShape
## A block of wild land on the white floor of the lab, 64 metres wide, cut off
## straight on all four sides. Each platform is a class of its own.

## Level of the white floor.
const FLOOR: float = 0.0


func height_at(x: float, z: float) -> float:
	if deck().has_point(Vector2(x, z)):
		return deck_height()
	return super(x, z) if is_inside(x, z) else FLOOR


static func is_inside(x: float, z: float) -> bool:
	return maxf(absf(x), absf(z)) <= HALF


## The white deck beside the land, where one arrives: x, z.
func deck() -> Rect2:
	return Rect2()


func deck_height() -> float:
	return 2.6


## Where one looks first from the deck, degrees; 0 = north, 90 = west.
func first_look() -> float:
	return 0.0


## How much soil lies on the rock, 1 = as under a meadow in the valley.
func soil() -> float:
	return 1.0


## What stands on this block besides plants and rocks. Runs on another core.
func furnish(_to: Node3D) -> void:
	pass


func stands_alone() -> bool:
	return true


func is_free(x: float, z: float, margin: float) -> bool:
	return maxf(absf(x), absf(z)) < HALF - 0.7 - margin * 0.25 and super(x, z, margin)


func outer_forest_at(_x: float, _z: float) -> bool:
	return false


func has_farm_life(_x: float, _z: float) -> bool:
	return false


func boulder_spot(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(-HALF, HALF), rng.randf_range(-HALF, HALF)) * 0.9


func view_distance() -> float:
	return 3000.0


## The outermost pixels are bare: shaders ask beyond the edge and get their
## value, so no blade of grass stands in the air.
func _make_trodden_image() -> Image:
	return _bare_edge(super())


func _bare_edge(image: Image) -> Image:
	var last: int = image.get_width() - 1
	for i: int in last + 1:
		for at: Vector2i in [Vector2i(i, 0), Vector2i(i, last), Vector2i(0, i), Vector2i(last, i)]:
			image.set_pixelv(at, Color(1.0, 0.0, 0.0))
	return image
