extends Node3D
## Puts the houses of GoldauPlan on their ground and gives each its character:
## log houses with weighted shingle roofs, barns, small stores for grain.

const Build := GoldauPlan.Build
const Wall := LogHouse.Wall


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var number: int = 0
	for site: Dictionary in HamletPlan.current().sites.values():
		if site.has("build"):
			_put(_house(site, number), site)
			number += 1
	var chapel := Chapel.new()
	chapel.size = GoldauPlan.CHAPEL.size
	_put(chapel, GoldauPlan.CHAPEL)
	var bridge := PlankBridge.new()
	bridge.from = GoldauPlan.BRIDGE[0]
	bridge.to = GoldauPlan.BRIDGE[1]
	add_child(bridge)


func _house(site: Dictionary, number: int) -> LogHouse:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 37 + 1469
	var house := LogHouse.new()
	house.size = site.size
	house.build_seed = number * 5 + 3
	house.wood = BuildingParts.OLD_LOG if rng.randf() < 0.45 else BuildingParts.LOG
	match site.build:
		Build.FARM, Build.BIG_FARM:
			var big: bool = site.build == Build.BIG_FARM
			var side: Wall = Wall.LEFT if number % 2 else Wall.RIGHT
			house.wall_height = 4.3 if big else rng.randf_range(3.6, 4.1)
			house.roof_rise = 1.9 if big else rng.randf_range(1.45, 1.7)
			house.gallery_height = 2.3
			house.gable_overhang = 1.3
			house.base_height = rng.randf_range(0.55, 0.8)
			house.openings.assign([_hole(side, 1.7, 0.95, 0.0, 1.85, "door"), _hole(Wall.FRONT, 0.0, 0.5, 2.95, 0.45, "window")])
			for i: int in 4 if big else 3:
				house.openings.append(_hole(Wall.FRONT, (i - (1.5 if big else 1.0)) * 1.3, 0.65, 0.9, 0.55, "lit" if i == number % 3 else "window"))
		Build.COTTAGE:
			house.wall_height = rng.randf_range(2.45, 2.75)
			house.roof_rise = 1.4
			house.openings.assign([_hole(Wall.FRONT, -1.5, 0.95, 0.0, 1.85, "door"), _hole(Wall.FRONT, 1.1, 0.8, 0.85, 0.6, "lit"), _hole(Wall.LEFT, 1.3, 0.6, 0.9, 0.5, "window")])
		Build.BARN:
			_plain(house, 3.3, 1.55, 0.35)
			house.openings.assign([_hole(Wall.FRONT, 0.4, 2.2, 0.0, 2.3, "gate")])
		Build.STORE:
			_plain(house, 2.5, 1.0, 0.75)
			house.eaves = 0.7
			house.openings.assign([_hole(Wall.FRONT, 0.0, 0.85, 0.0, 1.6, "door")])
	if house.dressed:
		house.smoke = true
		house.lit_from = rng.randf_range(17.9, 18.9)
		house.lit_until = rng.randf_range(20.4, 21.6)
	return house


func _plain(house: LogHouse, high: float, rise: float, base: float) -> void:
	house.dressed = false
	house.woodpile = false
	house.wood = BuildingParts.OLD_LOG
	house.wall_height = high
	house.roof_rise = rise
	house.base_height = base


func _hole(side: Wall, at: float, width: float, bottom: float, height: float, kind: String) -> Dictionary:
	return {side = side, at = at, width = width, bottom = bottom, height = height, kind = kind}


func _put(building: Node3D, site: Dictionary) -> void:
	building.position = TerrainShape.shared().on_ground(site.at)
	building.rotation_degrees.y = site.facing
	add_child(building)
