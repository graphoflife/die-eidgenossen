extends "res://tools/jitter_test.gd"
## Open one of tools/jitter_test_<ride>.tscn and press F6. As jitter_test, for everything that carries the player:
## rider, thing and a part of it must run smoothly in the picture, and stay together. On a busy computer run it with
## --headless --fixed-fps 97: the pictures then fall between the physics steps in every way, however slow it is.

## Which ways of moving to try, see the functions _ride_*().
@export var rides: Array[StringName] = [&"horse"]
## Allowed: rider and thing against each other, millimetres beside an even way.
@export var together_limit: float = 5.0

const LANE_WATER: float = LabLake.LEVEL

var _world: Node
var _even: bool = "--fixed-fps" in OS.get_cmdline_args()
var _points: Dictionary[String, Callable] = {}
var _seen: Dictionary[String, PackedVector2Array] = {}
## The rider in the space of the thing.
var _held: Array[Vector3] = []
var _thing: Node3D
var _turned: Array[float] = []


func _ready() -> void:
	_rng.seed = 3
	process_priority = 1000
	Options.for_tools = true
	HowTo.at_boards = false
	_world = (load(scene) as PackedScene).instantiate()
	_world.name = "Main"
	add_child(_world)
	_player = _world.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(1.5)
	for one: StringName in rides:
		await call("_ride_%s" % one)
	print("jitter test of rides: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _process(delta: float) -> void:
	_clock += delta
	if _records:
		var camera: Camera3D = get_viewport().get_camera_3d()
		var eye: Transform3D = camera.global_transform
		var scale: float = 540.0 / tan(deg_to_rad(camera.fov) * 0.5)
		for one: String in _points:
			var there: Vector3 = eye.affine_inverse() * (_points[one].call() as Vector3)
			_seen[one].append(Vector2(there.x, -there.y) / -there.z * scale)
		if _thing != null:
			_held.append(Smooth.seen(_thing).affine_inverse() * _head())
		_camera_at.append(eye.origin)
		_turned.append(eye.basis.get_euler().y)
		_times.append(_clock)
	if not _even:
		OS.delay_usec(int(_rng.randf_range(quickest, slowest) * 1e6))


## The head of the player, where it is drawn: bones move in the beat of the screen.
func _head() -> Vector3:
	var figure: Figure = _player.get_node(^"Body")
	var bones: Skeleton3D = figure.get("_bones")
	return Smooth.seen(figure) * (figure.global_transform.affine_inverse() * bones.global_transform * bones.get_bone_global_pose(FigureRig.HEAD)).origin


func _record(what: String, keys: Array, settle: float, points: Dictionary[String, Callable]) -> void:
	_points = points
	_points["head"] = _head
	for key: StringName in keys:
		Input.action_press(key)
	await _wait(settle)
	_seen.clear()
	for one: String in _points:
		_seen[one] = PackedVector2Array()
	_held.clear()
	_camera_at.clear()
	_turned.clear()
	_times.clear()
	_records = true
	await _wait(seconds)
	_records = false
	for key: StringName in keys:
		Input.action_release(key)
	var words := PackedStringArray()
	var fine: bool = true
	for one: String in _points:
		var off: float = _uneven(func(i: int) -> Vector3: return Vector3(_seen[one][i].x, _seen[one][i].y, 0.0))
		words.append("%s %.2f" % [one, off])
		fine = fine and off < body_limit
	# A fast bend is no trembling: a jet at 260 m/s lies 18 mm beside the straight line from one picture to the next.
	var camera: float = _uneven_in_bend(_camera_at) * 1000.0
	var held: float = _uneven(func(i: int) -> Vector3: return _held[i]) * 1000.0 if not _held.is_empty() else 0.0
	var turned: float = _uneven(func(i: int) -> Vector3: return Vector3(angle_difference(_turned[0], _turned[i]), 0, 0)) * 1000.0
	fine = fine and camera < camera_limit * 2.0 and held < together_limit and turned < 1.0
	_failures += int(not fine)
	print("%s  %s: pixels: %s; camera %.1f mm and %.2f mrad, rider against it %.1f mm (%d pictures, %.1f m)" % ["ok  " if fine else "FAIL", what, ", ".join(words), camera, turned, held,
			_times.size(), _camera_at[0].distance_to(_camera_at[-1])])
	if not fine:
		_tell_worst()


## How far each value lies beside the straight line between its neighbours, on the average.
func _uneven(value: Callable) -> float:
	var sum: float = 0.0
	for i: int in range(1, _times.size() - 1):
		var share: float = (_times[i] - _times[i - 1]) / (_times[i + 1] - _times[i - 1])
		var before: Vector3 = value.call(i - 1)
		sum += ((value.call(i) as Vector3) - before.lerp(value.call(i + 1), share)).length_squared()
	return sqrt(sum / maxf(_times.size() - 2, 1.0))


## The same against the curve through two pictures before and two after. A steady bend counts nothing, a trembling to
## and fro counts even a third more than against the straight line.
func _uneven_in_bend(values: Array[Vector3]) -> float:
	var sum: float = 0.0
	var count: int = 0
	for i: int in range(2, values.size() - 2):
		var curve := Vector3.ZERO
		for k: int in [i - 2, i - 1, i + 1, i + 2]:
			var share: float = 1.0
			for other: int in [i - 2, i - 1, i + 1, i + 2]:
				if other != k:
					share *= (_times[i] - _times[other]) / (_times[k] - _times[other])
			# From here: far from zero the products would round.
			curve += (values[k] - values[i]) * share
		sum += curve.length_squared()
		count += 1
	return sqrt(sum / maxf(count, 1.0))


## Where in time the camera went astray.
func _tell_worst() -> void:
	var worst := Vector2.ZERO
	for i: int in range(1, _times.size() - 1):
		var off: float = _camera_at[i].distance_to((_camera_at[i - 1] + _camera_at[i + 1]) * 0.5)
		worst = Vector2(off, i) if off > worst.x else worst
	for i: int in range(maxi(int(worst.y) - 2, 0), mini(int(worst.y) + 3, _times.size())):
		print("      picture %d: camera %s, body on screen %s, rider in the thing %s" % [i, _camera_at[i], _seen["head"][i], _held[i] if not _held.is_empty() else Vector3.ZERO])


func _look(yaw: float) -> void:
	_rig.set("yaw", yaw)
	_rig.call("snap")


## The lane of the lab with open water, or another; its middle line.
func _lane(id: StringName) -> float:
	var hall: Node = get_tree().get_first_node_in_group(&"lab")
	hall.call("go_to", id)
	await _wait(0.6)
	return (hall.call("lane", id) as Node3D).global_position.x


func _done() -> void:
	_player.put_at(start)
	_thing = null
	await _wait(0.5)


# --- One by one ----------------------------------------------------------------------

func _ride_horse() -> void:
	for level: int in [Levels.Kind.PLAYFUL, Levels.Kind.REAL]:
		Levels.choose(Horse.LEVEL, level)
		var horse := Horse.new()
		horse.position = Vector3(150.0, 0.05, 8.0)
		horse.rotation.y = PI * 0.5
		_world.add_child(horse)
		_player.put_at(Vector3(150.0, 0.05, 9.2), PI * 0.5)
		_player.go_by(Riding.new(horse))
		_look(PI * 0.5)
		_thing = horse.body
		var points: Dictionary[String, Callable] = {"back": func() -> Vector3: return Smooth.seen(horse.body) * HorseBody.SEAT, "muzzle": func() -> Vector3: return Smooth.seen(horse.body) * horse.body.on_head(HorseBody.BIT)}
		var kind: String = "playful" if level == Levels.Kind.PLAYFUL else "real"
		await _wait(1.6)
		await _record("horse %s, walk or trot" % kind, [&"move_forward"], 1.5, points)
		await _record("horse %s, gallop" % kind, [&"move_forward", &"run"], 2.5, points)
		await _record("horse %s, gallop in a bend" % kind, [&"move_forward", &"run", &"move_left"], 0.3, points)
		await _done()
		horse.queue_free()


func _ride_rowing() -> void:
	var x: float = await _lane(&"boat")
	var boat := RowingBoat.new()
	boat.position = Vector3(x, LANE_WATER, -40.0)
	_world.add_child(boat)
	_player.put_at(boat.position + Vector3(1.5, 0.5, 0), 0.0)
	boat.call("board")
	_look(0.0)
	_thing = boat
	var points: Dictionary[String, Callable] = {"bow": func() -> Vector3: return Smooth.seen(boat) * Vector3(0, 0.6, -2.2), "blade": func() -> Vector3: return Smooth.seen(boat.get("_oars")[0]) * Vector3(-RowingBoat.OUTSIDE, 0, 0)}
	await _record("rowing boat", [&"move_forward"], 2.5, points)
	await _record("rowing boat in a bend", [&"move_forward", &"move_left"], 0.6, points)
	boat.let_off()
	_player.stand_up(start)
	await _done()
	boat.queue_free()


func _ride_nauen() -> void:
	var x: float = await _lane(&"boat")
	var boat := Nauen.new()
	boat.position = Vector3(x, LANE_WATER, -60.0)
	_world.add_child(boat)
	_player.put_at(boat.position + Vector3(0, 0.7, 4.0), 0.0)
	_player.go_by(Helm.new(boat))
	_look(0.0)
	_thing = boat.hull
	var crew: BoatCrew = boat.get("_crew")
	var points: Dictionary[String, Callable] = {"mast": func() -> Vector3: return Smooth.seen(boat.hull) * Vector3(0, 4.0, -1.35), "blade": func() -> Vector3: return Smooth.seen(crew.get("_oars")[0]) * Vector3(-BoatCrew.OUTSIDE, 0, 0)}
	await _record("Nauen, rowed", [&"move_forward", &"run"], 4.0, points)
	boat.toggle_sail()
	await _record("Nauen, sail and rudder", [&"move_forward", &"run", &"move_left"], 3.0, points)
	await _done()
	boat.queue_free()


func _ride_motor() -> void:
	var x: float = await _lane(&"boat")
	var boat := MotorBoat.new()
	_world.add_child(boat)
	boat.put_at(Vector3(x, LANE_WATER, -40.0), 0.0)
	_player.put_at(boat.position + Vector3(1.0, 0.5, 0), 0.0)
	_player.go_by(boat.taken_by())
	_look(0.0)
	_thing = boat
	var points: Dictionary[String, Callable] = {"bow": func() -> Vector3: return Smooth.seen(boat) * Vector3(0, 0.6, -2.2), "seat": func() -> Vector3: return Smooth.seen(boat.body.get("_shell")) * boat.seat}
	await _record("motor boat at the jetty, still", [], 1.0, points)
	await _record("motor boat", [&"move_forward"], 2.0, points)
	await _record("motor boat in a bend", [&"move_forward", &"move_left"], 0.4, points)
	await _done()
	boat.queue_free()


func _ride_car() -> void:
	for car: Car in [Car.new(), Murmeli.new()]:
		_world.add_child(car)
		car.put_at(Vector3(260.0, 0.05, 40.0), PI * 0.5)
		_player.put_at(car.position + Vector3(0, 0.1, 1.5), PI * 0.5)
		_player.go_by(car.taken_by())
		_look(PI * 0.5)
		_thing = car
		var shell: Node3D = car.body.get("_shell")
		var points: Dictionary[String, Callable] = {"hood": func() -> Vector3: return Smooth.seen(shell) * Vector3(0, 0.8, -1.5), "wheel": func() -> Vector3: return Smooth.seen(car.body.get("_wheels")[0]).origin}
		var kind: String = "Murmeli" if car is Murmeli else "old car"
		await _record("%s, standing" % kind, [], 1.2, points)
		await _record(kind, [&"move_forward"], 1.5, points)
		await _record("%s in a bend" % kind, [&"move_forward", &"move_left"], 0.4, points)
		await _record("%s in a slide" % kind, [&"move_forward", &"move_right", &"jump"], 0.3, points)
		await _done()
		car.queue_free()


func _ride_plane() -> void:
	await _fly(Aeroplane.new(), "aeroplane")


## At its true speeds, not at those of the small room of the lab.
func _ride_jet() -> void:
	var jet := Jet.new()
	jet.small_share = 1.0
	await _fly(jet, "jet", FlightRoom.of(Vector2(0.0, 0.0), Vector2(60000.0, 60000.0), 900.0), 250.0)


func _ride_helicopter() -> void:
	await _fly(Helicopter.new(), "helicopter")


func _fly(craft: Aircraft, what: String, room: FlightRoom = FlightRoom.here(), pace: float = 28.0) -> void:
	craft.room = room
	_world.add_child(craft)
	craft.put_at(Vector3(260.0, 60.0, 40.0), PI * 0.5)
	craft.flying = true
	if craft is Aeroplane:
		(craft as Aeroplane).pace = pace
	else:
		(craft as Helicopter).turning = 1.0
	_player.put_at(craft.position, PI * 0.5)
	_player.go_by(craft.taken_by())
	_look(PI * 0.5)
	_thing = craft.get("body").get("_shell")
	var points: Dictionary[String, Callable] = {"nose": func() -> Vector3: return Smooth.seen(_thing) * Vector3(0, 1.3, -2.5), "tail": func() -> Vector3: return Smooth.seen(_thing) * Vector3(0, 1.3, 3.0)}
	await _record(what, [], 1.5, points)
	await _record("%s, full on" % what, [&"run"], 1.0, points)
	await _record("%s in a bend" % what, [&"move_left"], 0.6, points)
	if craft is Helicopter:
		(craft as Helicopter).trick(1.0)
		points["hook"] = func() -> Vector3: return Smooth.seen((craft as Helicopter).winch.get("_hook")).origin
		await _record("%s with the rope out, forward" % what, [&"move_forward"], 1.2, points)
	await _done()
	craft.queue_free()


## Bow and sword from the saddle: the head against the weapon tells whether it stays in the hand.
func _ride_saddle() -> void:
	Levels.choose(Horse.LEVEL, Levels.Kind.PLAYFUL)
	var horse := Horse.new()
	horse.position = Vector3(150.0, 0.05, 8.0)
	horse.rotation.y = PI * 0.5
	_world.add_child(horse)
	_player.put_at(Vector3(150.0, 0.05, 9.2), PI * 0.5)
	_player.go_by(Riding.new(horse))
	_look(PI * 0.5)
	await _wait(1.2)
	var bow := Archery.new()
	_player.take_up(bow)
	_thing = bow.get("_nocked")
	var back: Callable = func() -> Vector3: return Smooth.seen(horse.body) * HorseBody.SEAT
	await _record("bow drawn at a gallop", [&"move_forward", &"use"], 1.6, {"back": back, "arrow": func() -> Vector3: return Smooth.seen(bow.get("_nocked")).origin} as Dictionary[String, Callable])
	_player.put_away()
	horse.global_position = Vector3(150.0, 0.05, 8.0)
	Smooth.jump(horse)
	await _wait(0.3)
	var sword := Wielding.new()
	_player.take_up(sword)
	_thing = sword.get("_model")
	await _record("sword in the hand at a gallop", [&"move_forward"], 1.6, {"back": back, "hilt": func() -> Vector3: return Smooth.seen(sword.get("_model")).origin} as Dictionary[String, Callable])
	await _done()
	horse.queue_free()


func _swims(what: String, dives: bool) -> void:
	var x: float = await _lane(&"boat")
	_player.put_at(Vector3(x, LANE_WATER - 0.9, -60.0), 0.0)
	_look(0.0)
	await _wait(0.8)
	var points: Dictionary[String, Callable] = {"body": func() -> Vector3: return Smooth.seen(_player.get_node(^"Body")) * Vector3(0, 0.8, 0)}
	await _record("%s: crawl" % what, [&"move_forward"], 1.0, points)
	await _record("%s: fast in a bend" % what, [&"move_forward", &"run", &"move_left"], 0.6, points)
	if dives:
		await _tap(&"sneak")
		await _record("%s: under water" % what, [&"move_forward"], 1.0, points)
	await _done()


func _tap(key: StringName) -> void:
	Input.action_press(key)
	await _wait(0.1)
	Input.action_release(key)


func _ride_swimming() -> void:
	PlayWays.choose(Swimmer.LEVEL, &"swimmer")
	await _swims("swimming", true)
	PlayWays.choose(Swimmer.LEVEL, Dolphin.WAY)
	await _swims("dolphin", true)


func _ride_wingsuit() -> void:
	for kind: WingSuit.Kind in [WingSuit.Kind.GLIDE, WingSuit.Kind.DIVE]:
		_player.put_at(Vector3(260.0, 190.0, 40.0), PI * 0.5)
		_player.velocity = Vector3(-24.0, 0, 0)
		var suit := WingSuit.new(kind)
		_player.go_by(suit)
		_look(PI * 0.5)
		var points: Dictionary[String, Callable] = {"body": func() -> Vector3: return Smooth.seen(_player.get_node(^"Body")) * Vector3(0, 0.95, 0), "hand": func() -> Vector3: return Smooth.seen(_player.get_node(^"Body")) * WingCloth.HAND}
		var name_of: String = "wingsuit, %s" % ("glide" if kind == WingSuit.Kind.GLIDE else "dive")
		await _record(name_of, [], 1.0, points)
		await _record("%s in a bend" % name_of, [&"move_left"], 0.4, points)
		await _tap(&"jump")
		await _wait(0.8)
		_thing = suit.get("_chute")
		await _record("parachute in a bend", [&"move_left"], 0.4, points)
		await _done()


func _ride_hook() -> void:
	_player.put_at(Vector3(260.0, 0.05, 40.0), PI * 0.5)
	_look(PI * 0.5)
	var way := OnRope.new()
	_player.go_by(way)
	var hold := HookHold.new()
	hold.at = Vector3(225.0, 26.0, 40.0)
	hold.normal = Vector3.DOWN
	hold.stand = Vector3.INF
	var points: Dictionary[String, Callable] = {"body": func() -> Vector3: return Smooth.seen(_player.get_node(^"Body")) * Vector3(0, 0.95, 0)}
	way.catch(hold, false)
	await _record("pulled by the rope", [], 0.15, points)
	way.drop()
	_player.put_at(Vector3(260.0, 6.0, 40.0), PI * 0.5)
	way = OnRope.new()
	_player.go_by(way)
	hold.at = Vector3(252.0, 24.0, 40.0)
	way.catch(hold, true)
	await _record("swinging on the rope", [], 0.4, points)
	way.drop()
	await _done()


## As with F2: through the air without a craft.
func _ride_flying() -> void:
	_player.put_at(Vector3(260.0, 60.0, 40.0), PI * 0.5)
	Flying.toggle(_player)
	_look(PI * 0.5)
	var points: Dictionary[String, Callable] = {"body": func() -> Vector3: return Smooth.seen(_player.get_node(^"Body")) * Vector3(0, 0.95, 0)}
	await _record("flying", [&"move_forward"], 1.2, points)
	_rig.set("yaw", 0.0)
	await _record("flying fast", [&"move_forward", &"run"], 1.2, points)
	await _done()
