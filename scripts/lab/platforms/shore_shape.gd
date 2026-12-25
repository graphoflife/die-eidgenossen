class_name ShoreShape
extends IslandShape
## Platform "Lake shore": a shallow bay with reeds and water lilies, a gravel
## beach, a jetty with a boat in deeper water. The lake is cut through like the
## land; panes of glass hold it.

const SEA_LEVEL_OF_ZERO: float = 432.0
const LEVEL: float = 3.5
## The bed never lies lower than this above the floor of the lab.
const LOWEST: float = 0.35
const DECK := Rect2(11.0, 32.0, 9.0, 6.0)
const PATH: Array[Vector2] = [Vector2(15.5, 32.0), Vector2(15.0, 24.0), Vector2(12.0, 16.0), Vector2(7.5, 10.0), Vector2(3.6, 7.4)]
## Branches off along the shore to the back.
const SHORE_PATH: Array[Vector2] = [Vector2(12.0, 16.0), Vector2(14.0, 7.0), Vector2(15.0, -4.0), Vector2(17.5, -14.0), Vector2(18.5, -24.0), Vector2(20.0, -32.0)]
const JETTY_FROM := Vector2(3.8, 7.5)
const JETTY_LONG: float = 13.0
const TREES: Array[Array] = [["willow", Vector2(8.0, -8.5), 1.15], ["willow", Vector2(6.0, 21.5), 0.95], ["alder", Vector2(12.0, -20.0), 1.05], ["alder", Vector2(15.0, -23.5), 0.85],
	["alder", Vector2(9.8, -25.5), 0.95], ["birch", Vector2(23.0, -8.0), 1.0], ["birch", Vector2(25.8, -10.5), 0.8], ["ash", Vector2(25.5, 6.0), 1.1],
	["hazel", Vector2(28.0, 0.5), 0.9], ["hazel", Vector2(27.5, 11.5), 0.8], ["hazel", Vector2(24.5, -18.0), 0.95], ["alder", Vector2(27.0, -24.0), 1.05], ["maple", Vector2(27.0, 22.0), 0.9],
	["hazel", Vector2(23.5, -28.0), 0.85], ["willow", Vector2(4.0, -28.5), 0.6]]


## Metres from the shoreline, above 0 on land.
func _ashore(x: float, z: float) -> float:
	# A bay in the north, a blunt spit before it.
	var line: float = 1.5 + 6.5 * smoothstep(-6.0, -17.0, z) - 5.5 * exp(-pow((z - 24.0) / 8.0, 2.0)) - 3.0 * exp(-pow((z + 3.0) / 5.5, 2.0))
	return x - line + _detail.get_noise_2d(x * 1.6, z * 1.6) * 2.2


func compute_height(x: float, z: float) -> float:
	var ashore: float = _ashore(x, z)
	var height: float = LEVEL
	if ashore > 0.0:
		height += 1.5 * smoothstep(0.0, 15.0, ashore) + ashore * 0.022
		height += _detail.get_noise_2d(x * 1.5, z * 1.5) * 0.5 * smoothstep(1.0, 9.0, ashore)
	else:
		# Reeds want a wide shallow bed; at the jetty it soon gets deep.
		var shelf: float = smoothstep(-1.0, -9.0, z)
		var out: float = -ashore
		var steep: float = 0.30 * out + 1.6 * smoothstep(3.0, 9.0, out)
		var flat: float = 0.055 * out + 2.7 * smoothstep(12.0, 21.0, out)
		height -= lerpf(steep, flat, shelf)
		height += _detail.get_noise_2d(x * 2.0, z * 2.0) * 0.22 * smoothstep(0.0, 3.0, out)
	height = maxf(height, LOWEST + 0.1 * _detail.get_noise_2d(x * 3.0, z * 3.0))
	var to_deck: float = maxf(Vector2(x, z).distance_to(Vector2(15.5, 33.0)) - 4.0, 0.0)
	return lerpf(deck_height() + 0.02, height, smoothstep(0.0, 9.0, to_deck))


func _shape_land() -> void:
	for line: Array[Vector2] in [PATH, SHORE_PATH]:
		var way := GradedWay.new(PackedVector2Array(line), GradedWay.Kind.FOOT, 0.55)
		WayGrader.new(self).grade(way)
		way.tread = 0.02
		ways.append(way)
	ways_are_built = false


func water_level_at(x: float, z: float) -> float:
	# Falls off gently inland: the stored grid is too coarse for an edge.
	return LEVEL - maxf(_ashore(x, z) - 3.0, 0.0) * 0.3 if is_inside(x, z) else super(x, z)


func is_still_water(_x: float, _z: float) -> bool:
	return true


func has_reeds() -> bool:
	return true


func furnish(to: Node3D) -> void:
	to.add_child(PlatformWater.new(self))
	to.add_child(ShoreJetty.new(self))


func sea_height(height: float) -> float:
	return height + SEA_LEVEL_OF_ZERO


func lone_tree_chance(_x: float, _z: float) -> float:
	return 0.0


func has_orchard(_x: float, _z: float) -> bool:
	return false


func planted_trees() -> Array[Array]:
	return TREES


## Along the edge of the water, where waves have washed them free.
func placed_rocks() -> Array[Vector3]:
	return [Vector3(0.5, 13.0, 0.7), Vector3(-0.8, 14.6, 0.45), Vector3(1.6, 1.0, 0.55), Vector3(-1.8, -1.6, 0.9), Vector3(-3.4, -3.0, 0.5), Vector3(-6.5, 25.0, 0.8), Vector3(18.5, 13.0, 0.6)]


func deck() -> Rect2:
	return DECK


func deck_height() -> float:
	return 5.2


func first_look() -> float:
	return 56.0


func places() -> Dictionary:
	return {"Deck": DECK.get_center(), "Jetty": JETTY_FROM + Vector2(1.5, 0.0), "By the reeds": Vector2(11.0, -14.0)}
