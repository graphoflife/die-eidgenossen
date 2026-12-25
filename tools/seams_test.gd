extends Node
## Open tools/seams_test.tscn and press F6, works headless. The ground under the feet is made of
## squares. Here somebody runs, rides, drives, skis and sledges at full speed over the seams between
## them, on the flat and up, down and across slopes, each time also on one single square: nobody may
## be thrown up, stopped, lose the ground or fall through at a seam more than without one.

## Length of a run, half of it before the seam, metres.
@export var length: float = 44.0
## Runs for each way of moving and each kind of slope.
@export var runs: int = 6
## Loose things begin so far before the seam, metres.
@export var loose_from: float = 3.0
## The single square is as wide as the whole land.
const ONE: int = 1 << 14

## From this steepness, to this one, and how the way lies to the slope.
const SLOPES: Dictionary[String, Array] = {"flat": [0.0, 5.0, 0], "down": [9.0, 24.0, 1], "up": [9.0, 24.0, -1], "across": [9.0, 24.0, 2]}
@export var ways: Array[StringName] = [&"run", &"horse", &"car", &"skis", &"sledge", &"ball", &"box"]
const START_SPEED: Dictionary[StringName, float] = {&"run": 0.0, &"horse": 10.0, &"car": 20.0, &"skis": 14.0, &"sledge": 11.0, &"ball": 12.0, &"box": 14.0}
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump"]

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _shape: TerrainShape
var _terrain: Node3D
var _car: Car
var _rng := RandomNumberGenerator.new()
var _squares: int = 256


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	# Whoever walks about would come into the way of one run and not of the other.
	for part: String in ["People", "SmallLife", "Flowers", "Grass"]:
		world.get_node("World/" + part).free()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_terrain = world.get_node("World/Terrain")
	_shape = TerrainShape.shared()
	_squares = _terrain.get("solid_size")
	_rng.seed = 11
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	await _wait(3.0)
	var squares: int = _ground()[0].get_child_count()
	_check(_ground().size() == 1 and squares > 1, "the ground is one body of %d squares" % squares)
	await _rays()
	var tracks: Dictionary[String, Array] = {}
	for slope: String in SLOPES:
		tracks[slope] = _find(slope)
		print("   %s: %s" % [slope, tracks[slope].map(func(t: Array) -> String: return "(%.0f, %.0f)" % [t[0].x, t[0].y])])
		_check(tracks[slope].size() >= 2, "%d clear ways, %s" % [tracks[slope].size(), slope])
	for way: StringName in ways:
		Season.use(&"winter" if way in [&"skis", &"sledge"] else &"summer")
		await _wait(0.5)
		for slope: String in SLOPES:
			var both: Array[Array] = []
			# The single square twice: so much two runs differ anyway.
			for size: int in [ONE, ONE, _squares]:
				await _lay(size)
				var seen: Array = []
				for track: Array in tracks[slope]:
					seen.append(await _go(way, track))
				both.append(seen)
			_compare(way, slope, both, tracks[slope])
	print("seams test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## Straight down onto the seams, exactly on them and beside them.
func _rays() -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var missed: int = 0
	var off: float = 0.0
	var asked: int = 0
	for i: int in 6000:
		var seam: float = _seam()
		var at := Vector2(seam + [0.0, 0.0005, -0.0005, 0.02][i % 4], _rng.randf_range(-480, 480))
		if i % 2 == 1:
			at = Vector2(at.y, at.x)
		if i % 50 == 0:
			at = Vector2(_seam(), _seam())
		var high: float = _shape.height_at(at.x, at.y)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, high + 0.5, at.y), Vector3(at.x, high - 0.5, at.y))
		var hit: Dictionary = space.intersect_ray(ray)
		asked += 1
		if hit.is_empty():
			missed += 1
		elif String((hit.collider as Node).name).begins_with("Ground"):
			off = maxf(off, absf((hit.position as Vector3).y - high))
	_check(missed == 0 and off < 0.12, "rays onto the seams: %d of %d fell through, at most %.3f m beside the height" % [missed, asked, off])
	await get_tree().physics_frame


func _seam() -> float:
	var count: int = roundi(TerrainShape.SIZE / _squares)
	return _rng.randi_range(1, count - 1) * _squares - TerrainShape.HALF


## Ways [middle, direction] over a seam where nothing stands.
func _find(slope: String) -> Array:
	var found: Array = []
	var wish: Array = SLOPES[slope]
	for i: int in 200000:
		if found.size() == runs:
			break
		var middle := Vector2(_seam(), _rng.randf_range(-440, 440))
		if i % 2 == 1:
			middle = Vector2(middle.y, middle.x)
		var normal: Vector3 = _shape.normal_at(middle.x, middle.y)
		var steep: float = rad_to_deg(acos(clampf(normal.y, -1.0, 1.0)))
		if steep < wish[0] or steep > wish[1]:
			continue
		var down: Vector2 = Vector2(normal.x, normal.z).normalized()
		var way: Vector2 = Vector2.RIGHT.rotated(_rng.randf() * TAU)
		if wish[2] == 1:
			way = down
		elif wish[2] == -1:
			way = -down
		elif wish[2] == 2:
			way = down.orthogonal()
		# Over the seam, not along it.
		if absf(way.x if i % 2 == 0 else way.y) < 0.45:
			continue
		if found.all(func(t: Array) -> bool: return middle.distance_to(t[0]) > 8.0) and _is_clear(middle, way, wish):
			found.append([middle, way])
	return found


func _is_clear(middle: Vector2, way: Vector2, wish: Array) -> bool:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 1.5
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	var side: Vector2 = way.orthogonal()
	for k: int in 23:
		for s: float in [-2.0, 0.0, 2.0]:
			var at: Vector2 = middle + way * (k / 22.0 - 0.5) * (length + 6.0) + side * s
			if absf(at.x) > TerrainShape.HALF - 20.0 or absf(at.y) > TerrainShape.HALF - 20.0:
				return false
			if (_shape as ValleyShape).is_outside(_shape.on_ground(at)) or _shape.is_wet(at.x, at.y, 1.0):
				return false
			var normal: Vector3 = _shape.normal_at(at.x, at.y)
			if rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))) > float(wish[1]) + 4.0:
				return false
			ask.transform.origin = _shape.on_ground(at, 2.4)
			for hit: Dictionary in space.intersect_shape(ask, 8):
				if hit.collider != null and not String((hit.collider as Node).name).begins_with("Ground"):
					return false
	return true


func _ground() -> Array[Node]:
	return _terrain.get_children().filter(func(one: Node) -> bool: return String(one.name).begins_with("Ground"))


func _lay(size: int) -> void:
	_off()
	for old: Node in _ground():
		old.free()
	_terrain.set("solid_size", size)
	_terrain.call("_build_collision")
	await _wait(0.2)


func _off() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)
	_player.on_foot()
	_player.velocity = Vector3.ZERO


## One run. Per step: [place, height over the ground, upward pace].
func _go(what: StringName, track: Array) -> Array:
	_off()
	var way: Vector2 = track[1]
	# Loose things are soon stopped by the ground: they begin right before the seam.
	var is_loose: bool = what in [&"ball", &"box"]
	var from: Vector2 = track[0] - way * (loose_from if is_loose else length * 0.5)
	var yaw: float = atan2(-way.x, -way.y)
	var pace: float = START_SPEED[what]
	var ahead := Vector3(way.x, 0, way.y)
	var who: Node3D = _player
	_player.put_at(_shape.on_ground(from, 0.05), yaw)
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.3)
	var keys: Array[StringName] = [&"move_forward", &"run"]
	match what:
		&"horse":
			var horse := Horse.new()
			OwnHorse.of(_player).adopt(horse)
			_player.get_parent().add_child(horse)
			horse.global_transform = Transform3D(Basis(Vector3.UP, yaw), _shape.on_ground(from, 0.05))
			_player.go_by(Riding.new(horse))
			await _wait(0.8)
			horse.global_transform = Transform3D(Basis(Vector3.UP, yaw), _shape.on_ground(from, 0.05))
			horse.speed = pace
			who = horse
		&"car":
			if _car == null:
				_car = Car.new()
				_player.get_parent().add_child(_car)
			_car.put_at(_shape.on_ground(from, 0.05), yaw)
			_player.go_by(Driving.new(_car))
			await _wait(0.5)
			_car.put_at(_shape.on_ground(from, 0.05), yaw)
			_car.velocity = ahead * pace
			keys = [&"move_forward"]
			who = _car
		&"skis":
			_player.go_by(Skiing.new())
			_player.velocity = ahead * pace
			keys = []
		&"sledge":
			var ride := Sledging.new(HornSledge.new(HornSledge.Load.HAY))
			_player.go_by(ride)
			_player.velocity = ahead * pace
			ride.speed = pace
			ride.seat = 1.0
			ride.state = Sledging.State.RIDE
			keys = []
		&"ball", &"box":
			who = _thing(what)
			who.global_transform = Transform3D(Basis(Vector3.UP, yaw), _shape.on_ground(from, 0.45))
			(who as RigidBody3D).linear_velocity = ahead * pace
	for key: StringName in keys:
		Input.action_press(key)
	var seen: Array = []
	var last: Vector3 = who.global_position
	for i: int in 60 * (3 if is_loose else 9):
		_rig.set("yaw", yaw)
		await get_tree().physics_frame
		var at: Vector3 = who.global_position
		seen.append([at, at.y - _shape.height_at(at.x, at.z), (at.y - last.y) * 60.0, Vector2(at.x - last.x, at.z - last.z).length() * 60.0])
		last = at
		if (Vector2(at.x, at.z) - from).dot(way) > length:
			break
	_off()
	if what == &"horse" or who is RigidBody3D:
		who.free()
	return seen


func _thing(what: StringName) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = 40.0
	var solid := CollisionShape3D.new()
	if what == &"ball":
		var ball := SphereShape3D.new()
		ball.radius = 0.35
		solid.shape = ball
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(0.7, 0.7, 0.7)
		solid.shape = box
	body.add_child(solid)
	add_child(body)
	return body


## [upward jump of the pace in one step, drop of the pace in one step, highest over the ground,
## deepest in it] in the metres around the seam.
func _at_seam(seen: Array, track: Array) -> Array[float]:
	var result: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var by_x: bool = absf(fposmod(track[0].x + TerrainShape.HALF, _squares)) < 0.001
	for i: int in range(3, seen.size()):
		var at: Vector3 = seen[i][0]
		if absf((at.x - track[0].x) if by_x else (at.z - track[0].y)) > 2.5:
			continue
		result[0] = maxf(result[0], seen[i][2] - seen[i - 1][2])
		result[1] = maxf(result[1], seen[i - 1][3] - seen[i][3])
		result[2] = maxf(result[2], seen[i][1])
		result[3] = maxf(result[3], -seen[i][1])
	# Fallen through at the seam, seen only later.
	if seen[-1][1] < -1.0:
		result[3] = -seen[-1][1]
	return result


func _compare(way: StringName, slope: String, all: Array[Array], tracks: Array) -> void:
	const MORE: Array[float] = [0.5, 0.5, 0.10, 0.05]
	const NAMES: Array[String] = ["kick m/s", "brake m/s", "over m", "in m"]
	var worst: Array = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
	var crossed: Array[int] = [0, 0, 0]
	var apart: Array[float] = [0.0, 0.0]
	var odd: Array[String] = []
	for i: int in tracks.size():
		var sides: Array = []
		var over: Array[bool] = []
		for s: int in 3:
			var run: Array = all[s][i]
			sides.append(_at_seam(run, tracks[i]))
			var end: Vector3 = run[-1][0]
			over.append((Vector2(end.x, end.z) - (tracks[i][0] as Vector2)).dot(tracks[i][1]) > 3.0)
			crossed[s] += int(over[s])
			for k: int in 4:
				worst[s][k] = maxf(worst[s][k], sides[s][k])
			for k: int in mini(run.size(), all[0][i].size()) if s > 0 else 0:
				apart[s - 1] = maxf(apart[s - 1], (all[0][i][k][0] as Vector3).distance_to(run[k][0]))
		for k: int in 4:
			# A tumbling box never tumbles twice the same way: it must only stay on top.
			if (way != &"box" or k == 3) and sides[2][k] > maxf(sides[0][k], sides[1][k]) + MORE[k]:
				odd.append("%s %.2f instead of %.2f and %.2f at %s" % [NAMES[k], sides[2][k], sides[0][k], sides[1][k], tracks[i][0]])
		if way != &"box" and not over[2] and (over[0] or over[1]):
			odd.append("stops at %s" % tracks[i][0])
	var say: Callable = func(w: Array) -> String: return "kick %.2f, brake %.2f, over %.2f, in %.2f" % w
	_check(odd.is_empty() and (crossed[2] > 0 or slope == "up"), "%s %s: one square %s and %s | seams %s | over it %s of %d | apart %.2f (one square twice), %.2f m" % [way, slope, say.call(worst[0]), say.call(worst[1]), say.call(worst[2]), crossed, tracks.size(), apart[0], apart[1]])
	for one: String in odd:
		print("      ", one)


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
