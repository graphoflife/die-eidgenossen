class_name OpenShape
extends SettledShape
## Any spot of the big map that nobody has modelled: real relief, water of the
## year, and woods, meadows and alps by rule.

## Squares begin only at every so many metres, so one always finds the same
## land again.
const GRID: float = 256.0

## Swiss coordinates of the middle. Set by Journey before the scene opens.
static var middle := Vector2(661075, 202850)


static func choose(point: Vector2) -> void:
	middle = (point / GRID).round() * GRID
	TerrainShape.forget()


func forest_at(x: float, z: float, height: float) -> float:
	var wood: float = wood_at(x, z, height) * smoothstep(2.0, 14.0, shores.lake_distance(x, z))
	return wood if hamlet == null else wood * smoothstep(CLEARING.x, CLEARING.y, building_distance(x, z))


func lone_tree_chance(x: float, z: float) -> float:
	return 0.006 * (1.0 - bare_at(x, z)) if height_at(x, z) * CLIMATE_SHARE < 370.0 else 0.0


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_at(x, z, compute_height(x, z)) > 0.5


func _prepare() -> void:
	zero = middle
	super()
	hamlet = LoneHutsPlan.around(self)
	if hamlet != null:
		hamlet.level_plots(_wild_height)


func has_valley_life() -> bool:
	return hamlet != null and hamlet.farmed
