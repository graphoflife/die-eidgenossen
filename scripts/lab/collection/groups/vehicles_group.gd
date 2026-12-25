extends CollectionGroup
## What drives, floats, slides and flies.

const THREE_QUARTERS: float = PI - 0.6


func _init() -> void:
	word = "collection.vehicles"


func fill() -> void:
	line("collection.engines")
	for script: GDScript in heirs(&"Vehicle"):
		if has_value(script, "body"):
			add("vehicle." + String(script.get_global_name()).to_snake_case(), _body_of.bind(script), {"turn": THREE_QUARTERS})
	line("collection.boats")
	add("vehicle.rowing_boat", func() -> Node3D: return RowingBoat.new(), {"turn": THREE_QUARTERS})
	add("vehicle.nauen", func() -> Node3D: return Nauen.new(), {"turn": THREE_QUARTERS})
	add("vehicle.float_log", func() -> Node3D: return FloatLog.new(), {"turn": THREE_QUARTERS})
	line("collection.snow")
	for load_of: String in HornSledge.Load:
		add("vehicle.sledge_" + load_of.to_lower(), func() -> Node3D: return HornSledge.new(HornSledge.Load[load_of]), {"turn": THREE_QUARTERS})
	add("vehicle.old_skis", _skis.bind(func() -> Node3D: return SkiGear.new()))
	add("vehicle.race_skis", _skis.bind(func() -> Node3D: return PisteGear.new(true)))
	add("vehicle.free_skis", _skis.bind(func() -> Node3D: return PisteGear.new(false)))
	line("collection.air")
	add("vehicle.parachute", _parachute, {"foot": Vector2(2.0, 2.0)})
	add("vehicle.wing_suit", func() -> Node3D: return WingCloth.new())


## Only what one sees of it, without engine, sound and driver.
func _body_of(script: GDScript) -> Node3D:
	var vehicle: Node = script.new()
	var body: Node3D = vehicle.get(&"body")
	body.owner = null
	if body.get_parent() != null:
		body.get_parent().remove_child(body)
	vehicle.free()
	return body


## Side by side instead of all in one place.
func _skis(how: Callable) -> Node3D:
	var gear: Node3D = how.call()
	for i: int in (gear.get(&"skis") as Array).size():
		(gear.get(&"skis")[i] as Node3D).position.x = (i - 0.5) * 0.24
	var poles: Array = gear.get(&"poles") if gear is PisteGear else [gear.get(&"pole")]
	for i: int in poles.size():
		(poles[i] as Node3D).position = Vector3((i - 0.5) * 0.8 if poles.size() > 1 else 0.4, 0, 0)
	return gear


func _parachute() -> Node3D:
	var canopy := Parachute.new()
	canopy._process(10.0)
	return canopy
