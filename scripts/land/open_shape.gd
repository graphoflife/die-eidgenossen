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


func wood_at(x: float, z: float, height: float) -> float:
	return wood_outside(x, z, height)


## No grass and no flowers where terrain.gdshader paints the rock, rubble and ice of the maps.
func bare_at(x: float, z: float) -> float:
	return maxf(super(x, z), mapped_bare(x, z))


func mapped_kind(x: float, z: float) -> int:
	return kind_of_map(x, z)


func dry_at(x: float, z: float) -> float:
	return mapped_dry(x, z)


func bog_at(x: float, z: float) -> float:
	return mapped_bog(x, z)


func lone_tree_chance(x: float, z: float) -> float:
	return 0.006 * (1.0 - bare_at(x, z)) if height_at(x, z) * CLIMATE_SHARE < 370.0 else 0.0


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_at(x, z, compute_height(x, z)) > 0.5


func _prepare() -> void:
	zero = middle
	known = TrueHeights.shared()
	super()
	hamlet = LoneHutsPlan.around(self)
	if hamlet != null:
		hamlet.level_plots(_wild_height)


func has_streams() -> bool:
	return true


func has_valley_life() -> bool:
	return hamlet != null and hamlet.farmed
