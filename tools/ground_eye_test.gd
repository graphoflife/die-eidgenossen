extends "res://tools/jitter_test_rides.gd"
## Open tools/ground_eye_test.tscn and press F6; run it with --headless --fixed-fps 97. Real land consists of small
## flat pieces: do body, camera and tilt knock at their edges? On a meadow and on a road, on foot, on horseback, in
## the car and in a rolling aeroplane. The floor of the lab never shows it.

## Allowed for 95 of 100 pictures: up and down of the body and of the camera, millimetres; tilt, degrees.
@export var body_mm: float = 4.0
@export var eye_mm: float = 3.0
@export var tilt_deg: float = 0.10
## Only these; empty = all: walk, run, horse, car, aeroplane.
@export var only: Array[StringName] = []
## As long as this a stretch must be free, metres.
@export var stretch: float = 95.0

var _land: TerrainShape
var _eye_y: Array[float] = []
var _body_y: Array[float] = []
var _pitch: Array[float] = []
var _roll: Array[float] = []
var _under: Node3D
var _on_floor: int = 0


func _process(delta: float) -> void:
	super(delta)
	if not _records:
		return
	var lies: Transform3D = Smooth.seen(_under)
	_body_y.append(lies.origin.y)
	_eye_y.append(get_viewport().get_camera_3d().global_position.y)
	_pitch.append(rad_to_deg(asin(clampf(-lies.basis.z.normalized().y, -1.0, 1.0))))
	_roll.append(rad_to_deg(asin(clampf(lies.basis.x.normalized().y, -1.0, 1.0))))
	_on_floor += int(_player.is_on_floor())


func _ride_land() -> void:
	_land = TerrainShape.shared()
	for road: bool in [false, true]:
		var way: Array[Vector3] = _find_way(road)
		if way.is_empty():
			print("FAIL  no %s found" % ("road" if road else "meadow"))
			_failures += 1
			continue
		var where: String = "on the road" if road else "on the meadow"
		print("      %s: from %s to %s" % [where, way[0], way[1]])
		for what: StringName in [&"walk", &"run", &"horse", &"car", &"aeroplane"]:
			if only.is_empty() or what in only:
				await _go(what, where, way[0], way[1])


func _go(what: StringName, where: String, from: Vector3, to: Vector3) -> void:
	var yaw: float = atan2(from.x - to.x, from.z - to.z)
	var thing: Node3D
	_player.put_at(from + Vector3.UP * 0.1, yaw)
	_under = _player
	match what:
		&"horse":
			Levels.choose(Horse.LEVEL, Levels.Kind.PLAYFUL)
			var horse := Horse.new()
			thing = horse
			horse.position = from + Vector3.UP * 0.05
			horse.rotation.y = yaw
			_world.add_child(horse)
			_player.go_by(Riding.new(horse))
			_under = horse.body
		&"car", &"aeroplane":
			var vehicle: Vehicle = Car.new() if what == &"car" else Aeroplane.new()
			thing = vehicle
			_world.add_child(vehicle)
			vehicle.put_at(from + Vector3.UP * 0.1, yaw)
			_player.go_by(vehicle.taken_by())
			_under = (vehicle.get("body") as Node).get("_shell")
			if vehicle is Aeroplane:
				# It shall roll, not rise.
				(vehicle as Aeroplane).lifts = Vector2(100, 100)
				(vehicle as Aeroplane).rolls_to = 15.0
	_look(yaw)
	await _wait(1.0)
	var keys: Array[StringName] = [&"move_forward"]
	if what != &"walk" and what != &"aeroplane":
		keys.append(&"run")
	for list: Array in [_eye_y, _body_y, _pitch, _roll]:
		list.clear()
	_on_floor = 0
	for key: StringName in keys:
		Input.action_press(key)
	await _wait(1.6)
	_times.clear()
	_points.clear()
	_held.clear()
	_camera_at.clear()
	_turned.clear()
	for list: Array in [_eye_y, _body_y, _pitch, _roll]:
		list.clear()
	_thing = null
	_records = true
	var began: Vector3 = _player.global_position
	await _wait(2.0)
	_records = false
	for key: StringName in keys:
		Input.action_release(key)
	var body: Vector3 = _knocks(_body_y) * 1000.0
	var eye: Vector3 = _knocks(_eye_y) * 1000.0
	var pitch: Vector3 = _knocks(_pitch)
	var roll: Vector3 = _knocks(_roll)
	var fine: bool = body.y < body_mm and eye.y < eye_mm and maxf(pitch.y, roll.y) < tilt_deg
	_failures += int(not fine)
	print("%s  %s %s: usually, 95 of 100, worst: body %.1f %.1f %.1f mm, camera %.1f %.1f %.1f mm, pitch %.2f %.2f %.2f, roll %.2f %.2f %.2f degrees (%d pictures, on the floor %d, %.1f m)" % ["ok  " if fine else "FAIL", what, where,
			body.x, body.y, body.z, eye.x, eye.y, eye.z, pitch.x, pitch.y, pitch.z, roll.x, roll.y, roll.z, _times.size(), _on_floor, began.distance_to(_player.global_position)])
	_player.on_foot()
	if thing != null:
		thing.queue_free()
	await _wait(0.3)


## How far each value lies beside the line between its neighbours: usual, 95 of 100 below, worst.
func _knocks(values: Array[float]) -> Vector3:
	var off: Array[float] = []
	for i: int in range(1, values.size() - 1):
		var share: float = (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1])
		off.append(absf(values[i] - lerpf(values[i - 1], values[i + 1], share)))
	off.sort()
	return Vector3(off[off.size() >> 1], off[int(off.size() * 0.95)], off[-1])


## A free straight stretch, the same one each time: open grass with a gentle rise, or the best of the road.
func _find_way(road: bool) -> Array[Vector3]:
	var best: float = -INF
	var found: Array[Vector3] = []
	var reach: float = 380.0
	for i: int in 4000:
		var at := Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach))
		if road and _land.trodden_distance(at.x, at.y) > 0.6:
			continue
		var turn: float = _rng.randf() * TAU
		for k: int in (24 if road else 1):
			var way := Vector2.from_angle(turn + k * TAU / 24.0)
			var good: float = _rate(at, way, road)
			if good > best:
				best = good
				var end: Vector2 = at + way * stretch
				found = [_land.on_ground(at, 0.05), _land.on_ground(end, 0.05)]
	return found if best > 0.0 else [] as Array[Vector3]


## Below 0 = useless, else the higher the better.
func _rate(at: Vector2, way: Vector2, road: bool) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var good: float = 1.0
	var before: float = _land.height_at(at.x, at.y)
	for down: float in range(0, int(stretch), 5):
		var here: Vector2 = at + way * down
		var high: float = _land.height_at(here.x, here.y)
		var beside: float = _land.trodden_distance(here.x, here.y)
		if absf(high - before) > 1.0 or _land.water_level_at(here.x, here.y) > high - 0.05 or _land.building_distance(here.x, here.y) < 6.0:
			return -1.0
		if road:
			good += 1.0 if beside < 1.4 else -1.5
		elif beside < 6.0 or _land.forest_at(here.x, here.y, high) > 0.05:
			return -1.0
		before = high
	var from: Vector3 = _land.on_ground(at, 1.3)
	for side: float in [-1.6, 0.0, 1.6]:
		var last: Vector3 = from
		for down: float in range(5, int(stretch), 5):
			var there: Vector2 = at + way * down + way.orthogonal() * side
			var next: Vector3 = _land.on_ground(there, 1.3)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(last, next)).is_empty():
				return -1.0
			last = next
	return good
