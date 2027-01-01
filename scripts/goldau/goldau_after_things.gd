class_name GoldauAfterThings
extends SiteBuilder
## What stands in the debris in the first years: a stone cross where the chapel
## had been, a hut of boards beside the new road, a roof for those who dig, and
## two houses the slide did not reach. Quiet: nobody lies here to be looked at.

const Wall := LogHouse.Wall
const FRESH := Color(0.330, 0.220, 0.125, 0.0)
const CROSS_STONE := Color(0.360, 0.345, 0.310, 1.0)
const CROSS_HIGH: float = 2.1
## The bench, seen from the cross.
const BENCH := Vector2(5.6, -3.4)
const BENCH_TURN: float = -60.0
## Its legs are dug in a little. Height of the seat over the ground.
const BENCH_DUG: float = 0.13
const BENCH_HIGH: float = 0.35
## Small wooden crosses that relatives have put up: x, z, direction in degrees.
const SMALL_CROSSES: Array[Vector3] = [Vector3(28.9, 47.0, 130), Vector3(33.6, 52.6, 145), Vector3(36.8, 52.4, 120), Vector3(26.6, 45.2, 150)]
## Beams and boards that were pulled out of the mud.
const SALVAGE: Array[Vector3] = [Vector3(-45, -40, 40), Vector3(97, 24, -60)]


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_place_of_the_dead()
	_huts()
	_lean_to()
	for stack: Vector3 in SALVAGE:
		YardParts.timber_stack(at(Vector2(stack.x, stack.y)), Vector2(stack.x, stack.y), deg_to_rad(stack.z), 4.6)
	var cart := Vector2(-22, -45)
	StreetProps.handcart(at(cart).near, at(cart).local(Transform3D(Basis(Vector3.UP, 1.1), _shape.on_ground(cart))), at(cart).rng)
	at(cart).solid(_shape.on_ground(cart, 0.5), Vector3(1.1, 1.2, 1.5), Basis(Vector3.UP, 1.1))
	show_all()
	var bridge := PlankBridge.new()
	bridge.from = GoldauAfterPlan.BRIDGE[0]
	bridge.to = GoldauAfterPlan.BRIDGE[1]
	add_child(bridge)


## The cross stands on two steps of broken stone; a bench of one plank faces it.
func _place_of_the_dead() -> void:
	var site: SiteSketch = at(GoldauAfterPlan.CROSS)
	var foot: Vector3 = _shape.on_ground(GoldauAfterPlan.CROSS)
	var turn := Basis(Vector3.UP, deg_to_rad(137.0))
	for step: int in 2:
		var wide: float = 1.9 - step * 0.7
		site.block(foot + Vector3.UP * (0.02 + step * 0.26), Vector3(wide, 0.42, wide), site.shade(YardParts.DRY_STONE), turn * Basis(Vector3.UP, step * 0.04))
	var up: Vector3 = foot + Vector3.UP * 0.44
	site.block(up + Vector3.UP * CROSS_HIGH * 0.5, Vector3(0.30, CROSS_HIGH, 0.24), CROSS_STONE, turn)
	site.block(up + Vector3.UP * CROSS_HIGH * 0.70, Vector3(1.15, 0.28, 0.235), CROSS_STONE * 0.97, turn)
	site.solid(foot + Vector3.UP * 0.9, Vector3(1.7, 2.0, 1.7), turn)
	for cross: Vector3 in SMALL_CROSSES:
		_small_cross(Vector2(cross.x, cross.y), deg_to_rad(cross.z))
	var seat: Vector2 = GoldauAfterPlan.CROSS + BENCH
	StreetProps.bench(at(seat).near, at(seat).local(Transform3D(Basis(Vector3.UP, deg_to_rad(BENCH_TURN)), _shape.on_ground(seat, -BENCH_DUG))), 1.7, at(seat).rng)
	at(seat).solid(_shape.on_ground(seat, 0.22 - BENCH_DUG), Vector3(1.7, 0.45, 0.4), Basis(Vector3.UP, deg_to_rad(BENCH_TURN)))


func _small_cross(spot: Vector2, facing: float) -> void:
	var site: SiteSketch = at(spot)
	var foot: Vector3 = _shape.on_ground(spot)
	var turn := Basis(Vector3.UP, facing) * Basis(Vector3.BACK, site.rng.randf_range(-0.09, 0.09))
	var high: float = site.rng.randf_range(0.8, 1.15)
	site.post(foot - Vector3.UP * 0.3, foot + turn.y * high, 0.04, site.shade(BuildingParts.OLD_LOG))
	site.post(foot + turn * Vector3(-high * 0.27, high * 0.7, 0.03), foot + turn * Vector3(high * 0.27, high * 0.7, 0.03), 0.032, site.shade(BuildingParts.OLD_LOG))


func _huts() -> void:
	var hut := LogHouse.new()
	hut.wood = FRESH
	hut.wall_height = 2.3
	hut.roof_rise = 1.0
	hut.base_height = 0.2
	hut.smoke = true
	hut.lit_from = 17.6
	hut.openings.assign([_hole(Wall.FRONT, -0.9, 0.9, 1.8, "door"), {side = Wall.FRONT, at = 1.1, width = 0.5, bottom = 0.95, height = 0.45, kind = "lit"}])
	_put(hut, GoldauAfterPlan.HUT)
	var house := LogHouse.new()
	house.wood = BuildingParts.OLD_LOG
	house.wall_height = 3.8
	house.roof_rise = 1.6
	house.gallery_height = 2.3
	house.base_height = 0.6
	house.smoke = true
	house.build_seed = 44
	house.openings.assign([_hole(Wall.LEFT, 1.7, 0.95, 1.85, "door")])
	for i: int in 3:
		house.openings.append({side = Wall.FRONT, at = (i - 1) * 1.3, width = 0.65, bottom = 0.9, height = 0.55, kind = "lit" if i == 0 else "window"})
	_put(house, GoldauAfterPlan.LEFT_OVER[0])
	var barn := LogHouse.new()
	barn.wood = BuildingParts.OLD_LOG
	barn.wall_height = 3.3
	barn.dressed = false
	barn.woodpile = false
	barn.build_seed = 45
	barn.openings.assign([_hole(Wall.FRONT, 0.4, 2.2, 2.3, "gate")])
	_put(barn, GoldauAfterPlan.LEFT_OVER[1])


func _hole(side: Wall, along: float, width: float, height: float, kind: String) -> Dictionary:
	return {side = side, at = along, width = width, bottom = 0.0, height = height, kind = kind}


func _put(house: LogHouse, site: Dictionary) -> void:
	house.size = site.size
	house.position = _shape.on_ground(site.at)
	house.rotation_degrees.y = site.facing
	add_child(house)


## Boards on six posts, a fire in front of it.
func _lean_to() -> void:
	var plan: Dictionary = GoldauAfterPlan.LEAN_TO
	var site: SiteSketch = at(plan.at)
	var turn := Basis(Vector3.UP, deg_to_rad(plan.facing))
	var middle: Vector3 = _shape.on_ground(plan.at)
	var half: Vector2 = (plan.size as Vector2) * 0.5
	for side: int in 3:
		var x: float = (side - 1) * (half.x - 0.15)
		site.pile(middle + turn * Vector3(x, -0.4, half.y), middle + turn * Vector3(x, 2.35, half.y), 0.08, site.shade(FRESH))
		site.pile(middle + turn * Vector3(x, -0.4, -half.y), middle + turn * Vector3(x, 1.35, -half.y), 0.08, site.shade(FRESH))
		site.solid(middle + turn * Vector3(x, 1.0, half.y), Vector3(0.2, 2.4, 0.2), turn)
	var lean: float = atan2(1.0, half.y * 2.0)
	var boards: int = int(plan.size.x / 0.34)
	for i: int in boards + 1:
		site.block(middle + turn * Vector3((float(i) / boards - 0.5) * (plan.size.x + 0.3), 1.95 + site.rng.randf_range(0.0, 0.05), 0), Vector3(0.33, 0.045, plan.size.y * 1.32), site.shade(FRESH, 0.35), turn * Basis(Vector3.RIGHT, -lean))
	site.solid(middle + turn * Vector3(0, 1.97, 0), Vector3(plan.size.x + 0.3, 0.05, plan.size.y * 1.32), turn * Basis(Vector3.RIGHT, -lean))
	site.block(middle + turn * Vector3(0, 0.45, -half.y + 0.05), Vector3(plan.size.x, 1.1, 0.05), site.shade(BuildingParts.PLANK), turn)
	site.solid(middle + turn * Vector3(0, 0.6, -half.y), Vector3(plan.size.x, 1.6, 0.2), turn)
	StreetProps.bench(site.near, site.local(Transform3D(turn, middle + turn * Vector3(0.4, 0, -half.y + 0.5))), 2.4, site.rng)
	var fire := HearthFire.new()
	fire.position = _shape.on_ground(GoldauAfterPlan.FIRE, 0.08)
	fire.light_range = 7.0
	add_child(fire)
	for i: int in 9:
		var around: float = i * TAU / 9.0
		site.thing(fire.position + Vector3(cos(around) * 0.42, 0.02, sin(around) * 0.42), Vector3(0.2, 0.18, 0.16), site.shade(YardParts.DRY_STONE, 0.3), Basis(Vector3.UP, around))
