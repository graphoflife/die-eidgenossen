class_name Summon
extends RefCounted
## Puts a vehicle, a boat or a horse down ready beside the player, at once and anywhere: on a slope, in a
## narrow lane, in a wood, on a roof, in the water, high in the air. Nobody drives or flies up to them, see
## OwnCraft and OwnCar for that. What needs room to take off and finds none begins in the air.
##
##     Summon.put(player, &"jet", true)

const KINDS: Array[StringName] = [&"horse", &"car", &"murmeli", &"aeroplane", &"helicopter", &"jet", &"motor_boat", &"rowing_boat"]
const BOATS: Array[StringName] = [&"motor_boat", &"rowing_boat"]
## Half its room on the ground: width, height, length, metres.
const HALF: Dictionary[StringName, Vector3] = {&"horse": Vector3(0.6, 0.8, 1.4), &"car": Vector3(0.95, 0.5, 2.2), &"murmeli": Vector3(0.95, 0.5, 2.2),
		&"helicopter": Vector3(5.0, 1.4, 5.0), &"motor_boat": Vector3(1.2, 0.5, 2.8), &"rowing_boat": Vector3(1.0, 0.4, 2.6)}
## So steep it may stand: upright part of the normal of the ground.
const FLATTEST: Dictionary[StringName, float] = {&"horse": 0.74, &"car": 0.80, &"murmeli": 0.80, &"helicopter": 0.94}
## Nearest place, and how far one looks, metres.
const NEAREST: Dictionary[StringName, float] = {&"horse": 2.4, &"car": 3.2, &"murmeli": 3.2, &"helicopter": 8.0}
const FARTHEST: Dictionary[StringName, float] = {&"horse": 150.0, &"car": 250.0, &"murmeli": 250.0, &"helicopter": 45.0}
## Aeroplane and jet take off from the ground when there is a runway so near, metres.
const RUNWAY_WITHIN: float = 60.0
## In the air: metres over the land, speed, and how far ahead the way must be free.
const IN_AIR: Dictionary[StringName, Vector3] = {&"helicopter": Vector3(25, 0, 40), &"aeroplane": Vector3(70, 28, 500), &"jet": Vector3(220, 170, 2500)}
const LAKE_WITHIN: float = 600.0
## Water it needs, metres.
const DEEP: Dictionary[StringName, float] = {&"motor_boat": 0.9, &"rowing_boat": 0.75}
## Further away than this the player is brought to it.
const REACH: float = 5.0
## So many of them stay standing about; the oldest one without a driver goes.
const MOST: int = 10
const GROUP: StringName = &"summoned"


## False = it cannot be here; the player has been told why.
static func put(player: Player, what: StringName, get_in: bool = false) -> bool:
	if what not in KINDS or Journey.is_busy() or not player.is_inside_tree():
		return false
	var at: Transform3D = _on_water(player, what) if what in BOATS else _on_ground(player, what)
	var flies: bool = not at.origin.is_finite() and IN_AIR.has(what)
	if flies:
		at = _in_air(player, what)
	if not at.origin.is_finite():
		Prompt.tell("There is no water near here." if what in BOATS else "There is no room for it here.", 2.5)
		return false
	_clear_away(player)
	var thing: Node3D = _make(what)
	player.get_parent().add_child(thing)
	thing.add_to_group(GROUP)
	var yaw: float = at.basis.get_euler().y
	if thing is Vehicle:
		(thing as Vehicle).put_at(at.origin, yaw)
	else:
		thing.global_transform = at
		Smooth.jump(thing)
	_make_ones_own(player, thing)
	if thing is Aircraft:
		(thing as Aircraft).home = thing.global_transform
	if get_in or flies:
		if flies:
			_let_fly(thing as Aircraft, IN_AIR[what].y)
		_seat(player, thing, yaw)
	return true


static func _make(what: StringName) -> Node3D:
	match what:
		&"horse": return Horse.new()
		&"car": return Car.new()
		&"murmeli": return Murmeli.new()
		&"aeroplane": return Aeroplane.new()
		&"helicopter": return Helicopter.new()
		&"jet": return Jet.new()
		&"motor_boat": return MotorBoat.new()
	return RowingBoat.new()


## It hears the whistle from now on.
static func _make_ones_own(player: Player, thing: Node3D) -> void:
	if thing is Horse:
		OwnHorse.of(player).adopt(thing as Horse)
	elif thing is Car:
		OwnCar.of(player).adopt(thing as Car)
	elif thing is Aircraft:
		for one: OwnCraft in OwnCraft.all(player):
			if one.is_kind(thing as Vehicle):
				one.stop()
				one.take(thing as Aircraft)
				OwnCraft.choose(player, one)


static func _let_fly(craft: Aircraft, pace: float) -> void:
	craft.flying = true
	craft.throttle = 0.7
	if craft is Aeroplane:
		(craft as Aeroplane).pace = pace
		craft.speed = pace
		craft.velocity = craft.ahead() * pace
	elif craft is Helicopter:
		(craft as Helicopter).turning = 1.0


static func _seat(player: Player, thing: Node3D, yaw: float) -> void:
	var beside: Vector3 = thing.global_transform * Vector3(-1.6, 0.1, 0.0)
	if player.other_way != null or not player.is_physics_processing() or player.global_position.distance_to(thing.global_position) > REACH:
		player.put_at(beside, yaw)
	if thing is Horse:
		player.go_by(Riding.new(thing as Horse))
	elif thing is Vehicle:
		player.go_by((thing as Vehicle).taken_by())
	else:
		(thing as RowingBoat).board()


static func _clear_away(player: Player) -> void:
	var old: Array[Node] = player.get_tree().get_nodes_in_group(GROUP).filter(func(one: Node) -> bool:
		return not one.is_queued_for_deletion() and (one.get("driver") == null and one.get("rider") == null and one.get("_rower") == null))
	for i: int in old.size() - MOST + 1:
		old[i].queue_free()


# --- Where ---------------------------------------------------------------------------------

static func _nowhere() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3.INF)


static func _looks(player: Player) -> float:
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	var way: Vector3 = -camera.global_basis.z if camera != null else Vector3.FORWARD
	return atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.01 else 0.0


static func _way(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Before the eyes first, then to the sides, then behind.
static func _turns(count: int) -> Array[float]:
	var found: Array[float] = []
	for i: int in count:
		found.append(ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0) * TAU / count)
	return found


static func _on_ground(player: Player, what: StringName) -> Transform3D:
	if what == &"aeroplane" or what == &"jet":
		return _on_runway(player, what)
	# Whoever is high up: from the ground below them.
	var from: Vector3 = player.global_position
	var below: Dictionary = _cast(player, from + Vector3.UP * 0.5, from + Vector3.DOWN * 3000.0)
	from.y = below.position.y if not below.is_empty() else TerrainShape.shared().height_at(from.x, from.z)
	var looks: float = _looks(player)
	var box := BoxShape3D.new()
	box.size = HALF[what] * 2.0
	var away: float = NEAREST[what]
	while away <= FARTHEST[what]:
		for turn: float in _turns(clampi(ceili(TAU * away / 3.0), 8, 40)):
			var spot: Vector3 = from + _way(looks + turn) * away
			var at: Transform3D = _stands(player, what, spot, away, looks, box)
			if at.origin.is_finite():
				return at
		away = away * 1.18 + 0.6
	return _nowhere()


## Does it stand there, whichever way it is turned?
static func _stands(player: Player, what: StringName, spot: Vector3, away: float, looks: float, box: BoxShape3D) -> Transform3D:
	var shape: TerrainShape = TerrainShape.shared()
	if not Journey.stream.is_away() and maxf(absf(spot.x), absf(spot.z)) > TerrainShape.HALF - 10.0 or shape.building_distance(spot.x, spot.z) < HALF[what].x:
		return _nowhere()
	var land: float = shape.height_at(spot.x, spot.z)
	# Near by on whatever the player stands on, further away only on the land itself.
	var near: bool = away < 14.0
	var top: float = maxf(spot.y, land) + 2.5 if near else land + 3.0
	var hit: Dictionary = _cast(player, Vector3(spot.x, top, spot.z), Vector3(spot.x, land - 1.0, spot.z))
	if hit.is_empty() or (hit.normal as Vector3).y < FLATTEST[what] or not near and absf(hit.position.y - land) > 0.35:
		return _nowhere()
	var ground: Vector3 = hit.position
	if near and spot.y - ground.y > 6.0 and absf(ground.y - land) > 0.35 or shape.water_level_at(spot.x, spot.z) > ground.y + 0.15:
		return _nowhere()
	for k: int in (1 if what == &"helicopter" else 4):
		var yaw: float = looks + k * PI * 0.25
		var x: Vector3 = _way(yaw).cross(hit.normal).normalized()
		var lies := Basis(x, hit.normal, x.cross(hit.normal))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = box
		query.transform = Transform3D(lies, ground + (hit.normal as Vector3) * (HALF[what].y + 0.45))
		query.exclude = [player.get_rid()]
		if player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() and _holds(player, what, ground, lies):
			return Transform3D(Basis(Vector3.UP, yaw), ground + Vector3.UP * 0.08)
	return _nowhere()


## Ground under all four corners, not the edge of a roof or a bank.
static func _holds(player: Player, what: StringName, ground: Vector3, lies: Basis) -> bool:
	for corner: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		var at: Vector3 = ground + lies * (corner * HALF[what] * 0.85)
		if _cast(player, at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8).is_empty():
			return false
	return true


## Where it would come down at a whistle; there it looks back along its free way.
static func _on_runway(player: Player, what: StringName) -> Transform3D:
	var own: OwnPlane = OwnJet.of(player) if what == &"jet" else OwnPlane.of(player)
	return own.runway(RUNWAY_WITHIN) if player.is_on_floor() else _nowhere()


## High enough over the land, looking where the way ahead is lowest.
static func _in_air(player: Player, what: StringName) -> Transform3D:
	var shape: TerrainShape = TerrainShape.shared()
	var from: Vector3 = player.global_position
	var looks: float = _looks(player)
	var best: float = INF
	var yaw: float = looks
	for turn: float in _turns(16):
		var highest: float = -INF
		for i: int in range(1, 11):
			var there: Vector3 = from + _way(looks + turn) * IN_AIR[what].z * i / 10.0
			highest = maxf(highest, shape.height_at(there.x, there.z) - i * 8.0)
		# A little higher does no harm: rather where one looks.
		var cost: float = highest + absf(turn) * 12.0
		if cost < best:
			best = cost
			yaw = looks + turn
	from.y = maxf(maxf(shape.height_at(from.x, from.z), shape.water_level_at(from.x, from.z)) + IN_AIR[what].x, from.y + 12.0)
	return Transform3D(Basis(Vector3.UP, yaw), from)


## The nearest water that carries it, looking out over the open lake.
static func _on_water(player: Player, what: StringName) -> Transform3D:
	var from: Vector3 = player.global_position
	var looks: float = _looks(player)
	var box := BoxShape3D.new()
	box.size = HALF[what] * 2.0
	# With room to turn if possible, else just afloat.
	for room: float in [9.0, 3.2]:
		var away: float = 2.0
		while away <= LAKE_WITHIN:
			for turn: float in _turns(clampi(ceili(TAU * away / 8.0), 12, 90)):
				var spot: Vector3 = from + _way(looks + turn) * away
				if not _floats(spot, room, DEEP[what]):
					continue
				spot.y = TerrainShape.shared().water_level_at(spot.x, spot.z)
				var yaw: float = _open_water(spot, DEEP[what])
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = box
				query.transform = Transform3D(Basis(Vector3.UP, yaw), spot + Vector3.UP * 0.5)
				query.exclude = [player.get_rid()]
				if player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
					return Transform3D(Basis(Vector3.UP, yaw), spot)
			away = away * 1.12 + 2.0
	return _nowhere()


static func _is_deep(at: Vector3, deep: float) -> bool:
	var shape: TerrainShape = TerrainShape.shared()
	if not Journey.stream.is_away() and maxf(absf(at.x), absf(at.z)) > TerrainShape.HALF - 10.0:
		return false
	return shape.water_level_at(at.x, at.z) - shape.height_at(at.x, at.z) > deep


static func _floats(at: Vector3, room: float, deep: float) -> bool:
	if not _is_deep(at, deep):
		return false
	for i: int in 8:
		if not _is_deep(at + _way(i * TAU / 8.0) * room, deep):
			return false
	return true


static func _open_water(at: Vector3, deep: float) -> float:
	var best: float = 0.0
	var longest: float = -1.0
	for i: int in 16:
		var long: float = 0.0
		while long < 200.0 and _is_deep(at + _way(i * TAU / 16.0) * (long + 8.0), deep):
			long += 8.0
		if long > longest:
			longest = long
			best = i * TAU / 16.0
	return best


static func _cast(player: Player, from: Vector3, to: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, player.collision_mask, [player.get_rid()]))
