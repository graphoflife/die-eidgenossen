extends Node
## Every house of the valley town in every state: it must stay the same house, and be shut
## when nobody is at home. Open town_states_test.tscn, press F6; also with --headless.

const SAME: float = 0.001
const EYE: float = 1.1

var _shape: TerrainShape
var _failures: int = 0


func _ready() -> void:
	TerrainShape.use(&"valley")
	_shape = TerrainShape.shared()
	var places := TownPlaces.new("res://data/valley/town_places.json")
	for building: Dictionary in places.buildings:
		if building.kind == "chapel":
			await _chapel()
		else:
			await _house(building)
	await _asked_for(places.buildings)
	print("town states test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _house(building: Dictionary) -> void:
	var first: KitHouse = _built(building.wish, building)
	var luck: int = first._rng.state
	var body: Node3D = first.node()
	add_child(body)
	await _settle()
	var opened: bool = building.wish.get("room", "") != "" or building.wish.get("gate", "") == "open"
	_check("%s, open: the way in is %s" % [building.name, "free" if opened else "shut"], _way_in_is_free(first) == opened, "")
	body.free()
	for state: String in ["shuttered", "dead"]:
		var wish: Dictionary = building.wish.duplicate()
		wish.state = state
		var house: KitHouse = _built(wish, building)
		var same: bool = house._rng.state == luck and house.outline() == first.outline() and absf(house.wall_top - first.wall_top) < SAME \
				and house.door.distance_to(first.door) < SAME and house.chimney.distance_to(first.chimney) < SAME
		_check("%s, %s: still the same house" % [building.name, state], same, "luck %s" % ("equal" if house._rng.state == luck else "differs"))
		body = house.node()
		add_child(body)
		await _settle()
		_check("%s, %s: shut and nobody at home" % [building.name, state], not house.lived_in and not _way_in_is_free(house), "")
		body.free()


func _built(wish: Dictionary, building: Dictionary) -> KitHouse:
	var land := func(at: Vector2) -> float: return _shape.height_at(at.x, at.y)
	var water := func(at: Vector2) -> float: return _shape.water_level_at(at.x, at.y)
	var house := KitHouse.new(KitWish.from(wish), Vector2(building.at[0], building.at[1]), deg_to_rad(building.facing), land, water)
	house.draw()
	return house


## Does a line through the main way in, gate or door, meet nothing for a metre and a half?
func _way_in_is_free(house: KitHouse) -> bool:
	var x: float = house._forge.gate.x if house._forge != null else (house.foot.place.affine_inverse() * house.door).x
	var front: float = house.look.depth * 0.5
	return _free(house.foot.place * Vector3(x, EYE, front + 0.5), house.foot.place * Vector3(x, EYE, front - 1.0))


func _free(from: Vector3, to: Vector3) -> bool:
	return get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to)).is_empty()


func _chapel() -> void:
	for can_enter: bool in [true, false]:
		var chapel := Chapel.new()
		chapel.can_enter = can_enter
		add_child(chapel)
		await _settle()
		var front: float = chapel.size.y * 0.5
		var free: bool = _free(Vector3(0, EYE + Chapel.BASE, front + 0.6), Vector3(0, EYE + Chapel.BASE, front - 1.0))
		_check("a chapel that is %s" % ("open lets one in" if can_enter else "closed keeps one out"), free == can_enter, "")
		if not can_enter:
			_check("and has no inside", chapel.find_children("*", "NearPart", true, false).is_empty(), "")
		chapel.free()


## What a quest says must reach the town.
func _asked_for(buildings: Array) -> void:
	var one: Dictionary = buildings.filter(func(b: Dictionary) -> bool: return b.kind != "chapel")[0]
	TownStates.change(&"valley", one.name, "dead")
	_check("a quest can change a house", TownStates.words(&"valley", one).get("state", "") == "dead", one.name)
	_check("and the recipe stays", not one.wish.has("state"), "")
	TownStates.change(&"valley", one.name, "cleared")
	_check("the state of the table is a room", TownStates.words(&"valley", one).get("room", "") == "cleared", "")
	TownStates.forget()
	_check("and it can be forgotten", TownStates.words(&"valley", one) == one.wish, "")


func _settle() -> void:
	for i: int in 3:
		await get_tree().physics_frame


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok    " if good else "FAILED", what, detail])
	if not good:
		_failures += 1
