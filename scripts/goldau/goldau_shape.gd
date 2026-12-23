class_name GoldauShape
extends SettledShape
## Goldau before the slide: a village on a road between two lakes. The heights
## come from data/land/patches/goldau_before_1806.

const MIDDLE := Vector2(684297, 211370)


func _prepare() -> void:
	zero = MIDDLE
	super()
	hamlet = GoldauPlan.new()
	hamlet.level_plots(_wild_height)


## Farmers have cleared the floor of the valley.
func woods_at(x: float, z: float, height: float) -> float:
	return wood_at(x, z, height) * smoothstep(150.0, 330.0, Vector2(x - 60.0, (z - 30.0) * 1.25).length())


func lone_tree_chance(x: float, z: float) -> float:
	for orchard: PackedVector2Array in GoldauPlan.ORCHARDS:
		if Geometry2D.is_point_in_polygon(Vector2(x, z), orchard):
			return 0.05
	return 0.005


func places() -> Dictionary:
	return {"From Arth": GoldauPlan.ROAD_FROM_ARTH[1], "Bridge": GoldauPlan.ROAD[1], "Chapel": Vector2(20, 34), "Fork": Vector2(180, 122)}
