class_name Pass1478Shape
extends SettledShape
## The Sattel in 1478 on its real heights: alp, forest edge, shelter, and the
## saddle at 1600 metres between the Entlebuch and Obwalden.

const MIDDLE := Vector2(648000, 190850)
## Top of the saddle, where one sees both ways.
const TOP := Vector2(338.0, 78.0)
## Pastures kept open by cattle and axe: middle and the metres over which they end.
const PASTURES: Array[Vector4] = [Vector4(-280, 0, 85, 150), Vector4(-130, 0, 50, 105), Vector4(130, 100, 40, 95), Vector4(330, 90, 110, 190)]

var _groves := FastNoiseLite.new()


func woods_at(x: float, z: float, height: float) -> float:
	var patches: float = _groves.get_noise_2d(x, z)
	# Below the alp the path climbs through dense spruces.
	var wood: float = maxf(wood_at(x, z, height), smoothstep(-0.1, 0.12, patches + smoothstep(1050.0, 900.0, height) * 0.5 - 0.12))
	var open: float = 1.0
	for pasture: Vector4 in PASTURES:
		open = minf(open, smoothstep(pasture.z, pasture.w, Vector2(x, z).distance_to(Vector2(pasture.x, pasture.y)) + patches * 60.0))
	# Only single trees stand near the ridge.
	return wood * open * smoothstep(1175.0, 1105.0, height + patches * 60.0)


func stony_at(height: float) -> float:
	return smoothstep(RockField.PASS_FROM, RockField.PASS_TO, growing_height(height))


func lone_tree_chance(x: float, z: float) -> float:
	return 0.007 if height_at(x, z) < 1150.0 else 0.0


func places() -> Dictionary:
	var trail: PackedVector2Array = trails.trail
	return {"Way up": trail[30], "Alp": Vector2(-262, 4), "Shelter": trails.shelter_turn(), "Pass": trail[trails.nearest_index(trail, TOP) - 5]}


func _prepare() -> void:
	zero = MIDDLE
	shelter_at = Vector2(128.0, 125.0)
	_groves.seed = 1478
	_groves.frequency = 0.012
	super()
	hamlet = SattelPlan.new()
	hamlet.level_plots(_wild_height)
