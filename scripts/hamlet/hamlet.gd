extends Node3D
## Puts all buildings where HamletPlan says and gives each its character.

const HOUSE := LogHouse.Wall

var _plan: HamletPlan = HamletPlan.current()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	if _plan == null:
		return
	if _plan.sites.has(&"inn"):
		_place(Inn.new(), &"inn")
	if _plan.sites.has(&"chapel"):
		var chapel := Chapel.new()
		chapel.size = _plan.sites[&"chapel"].size
		_place(chapel, &"chapel")
	add_child(YardProps.new())

	_add_houses(&"hut", {build_seed = 3, smoke = true, lit_from = 18.0, lit_until = 6.8, wall_height = 2.5, roof_rise = 1.4, openings = [
		_hole(HOUSE.FRONT, -1.6, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, 1.2, 0.8, 0.85, 0.6, "lit"),
		_hole(HOUSE.LEFT, 1.6, 0.6, 0.9, 0.5, "window")]})
	_add_houses(&"brook_farm", {gable_overhang = 1.3, build_seed = 11, smoke = true, lit_from = 18.4, lit_until = 21.3, wall_height = 4.0, roof_rise = 1.6, gallery_height = 2.25, base_height = 0.6, openings = [
		_hole(HOUSE.RIGHT, 1.8, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, -1.7, 0.65, 0.9, 0.55, "window"),
		_hole(HOUSE.FRONT, -0.5, 0.65, 0.9, 0.55, "lit"), _hole(HOUSE.FRONT, 0.7, 0.65, 0.9, 0.55, "window"), _hole(HOUSE.FRONT, 0.0, 0.5, 2.9, 0.45, "window")]})
	_add_houses(&"slope_farm", {gable_overhang = 1.3, build_seed = 17, smoke = true, lit_from = 18.6, lit_until = 20.8, wall_height = 3.75, roof_rise = 1.5, gallery_height = 2.2, base_height = 0.7, openings = [
		_hole(HOUSE.LEFT, 1.7, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, -1.2, 0.65, 0.9, 0.55, "lit"),
		_hole(HOUSE.FRONT, 0.1, 0.65, 0.9, 0.55, "window"), _hole(HOUSE.FRONT, 1.4, 0.65, 0.9, 0.55, "window")]})
	# House and stable stand apart here (HLS 010998); each farm has its own age and wood.
	_add_houses(&"gate_farm", {gable_overhang = 1.45, build_seed = 29, smoke = true, lit_from = 18.2, lit_until = 21.6, wall_height = 4.1, roof_rise = 1.55, gallery_height = 2.3, front_gallery = true, base_height = 0.75,
		wood = Color(0.255, 0.150, 0.075, 0.0), shutter = Color(0.300, 0.120, 0.060, 0.0), openings = [
		_hole(HOUSE.FRONT, 2.2, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, -2.3, 0.65, 0.9, 0.55, "window"),
		_hole(HOUSE.FRONT, -1.2, 0.65, 0.9, 0.55, "lit"), _hole(HOUSE.FRONT, -0.1, 0.65, 0.9, 0.55, "lit"), _hole(HOUSE.RIGHT, 0.6, 0.65, 0.9, 0.55, "window")]})
	_add_houses(&"bridge_farm", {gable_overhang = 1.1, build_seed = 41, smoke = true, lit_from = 18.7, lit_until = 20.9, wall_height = 3.0, roof_rise = 1.7, base_height = 0.9,
		wood = Color(0.165, 0.098, 0.056, 0.0), openings = [
		_hole(HOUSE.FRONT, -2.2, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, 0.2, 0.65, 0.9, 0.55, "lit"), _hole(HOUSE.FRONT, 1.5, 0.65, 0.9, 0.55, "window"),
		_hole(HOUSE.LEFT, -1.2, 0.6, 0.9, 0.5, "window")]})
	_add_houses(&"high_farm", {gable_overhang = 1.6, build_seed = 53, smoke = true, lit_from = 18.0, lit_until = 20.4, wall_height = 2.7, roof_rise = 1.45, base_height = 1.0,
		wood = Color(0.225, 0.170, 0.118, 0.0), openings = [
		_hole(HOUSE.RIGHT, 1.5, 0.95, 0.0, 1.85, "door"), _hole(HOUSE.FRONT, -1.3, 0.6, 0.9, 0.5, "window"), _hole(HOUSE.FRONT, 0.9, 0.65, 0.9, 0.55, "lit")]})
	for id: StringName in [&"hut_barn", &"brook_barn", &"slope_barn"]:
		_add_houses(id, {dressed = false, build_seed = id.hash(), wood = BuildingParts.OLD_LOG, wall_height = 3.25, roof_rise = 1.5, base_height = 0.35, woodpile = false, openings = [
			_hole(HOUSE.FRONT, 0.4, 2.2, 0.0, 2.3, "gate")]})


## Every site that is built like this one, see HamletPlan.sites.
func _twins(id: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	for site: StringName in _plan.sites:
		if site == id or _plan.sites[site].get("like", &"") == id:
			found.append(site)
	return found


func _hole(side: LogHouse.Wall, at: float, width: float, bottom: float, height: float, kind: String) -> Dictionary:
	return {side = side, at = at, width = width, bottom = bottom, height = height, kind = kind}


func _add_houses(id: StringName, values: Dictionary) -> void:
	for site: StringName in _twins(id):
		var own: Dictionary = values.duplicate()
		if site != id:
			own.build_seed = absi(hash(_plan.sites[site].at)) % 1000
		if own.get("smoke", false) and not _plan.is_lived_in():
			own.smoke = false
			# No hour of the day: the windows stay dark.
			own.lit_from = 30.0
			own.lit_until = 31.0
		_add_house(site, own)


func _add_house(id: StringName, values: Dictionary) -> void:
	# A site may name a script of its own that extends LogHouse.
	var house: LogHouse = _plan.sites[id].get("house", LogHouse).new()
	house.size = _plan.sites[id].size
	for key: StringName in values:
		if key == &"openings":
			house.openings.assign(values[key])
		else:
			house.set(key, values[key])
	_place(house, id)


func _place(building: Node3D, id: StringName) -> void:
	var site: Dictionary = _plan.sites[id]
	var at: Vector2 = site.at
	building.name = String(id).to_pascal_case()
	building.position = Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y), at.y)
	building.rotation_degrees.y = site.facing
	add_child(building)
