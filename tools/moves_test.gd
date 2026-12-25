extends Node
## Open one of the moves_test scenes and press F6. The player skis, dives,
## sails and rides in the test world by itself. Each scene runs one part.

@export var part: StringName = &"skis"

const TIME_SCALE: float = 2.0

var _player: Player
var _rig: Node3D
var _ground: PracticeGround
var _failures: int = 0
## Lowest place of the feet under the ground seen in a run, metres.
var _deepest: float = 0.0
var _fastest: float = 0.0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_ground = world.get_node("World/PracticeGround")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	var parts: Dictionary = {&"skis": _test_skis, &"sledge": _test_sledge, &"sledge_loads": _test_sledge_loads, &"sledge_moves": _test_sledge_moves, &"water": _test_water, &"ship": _test_ship, &"landing": _test_landing, &"horse": _test_horse}
	await (parts[part] as Callable).call()
	print("moves test %s: %d failure(s)" % [part, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	_fastest = maxf(_fastest, _player.velocity.length())
	_deepest = maxf(_deepest, TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z) - _player.global_position.y)


# --- Skis -------------------------------------------------------------------------

func _test_skis() -> void:
	Season.use(&"winter")
	await _wait(0.3)
	var skis: Skiing = await _ski(Vector2(70, -340), PI)
	var from: float = _player.global_position.y
	await _wait(5.0)
	_check("the skis run by themselves", _player.velocity.length() > 5.0 and from - _player.global_position.y > 8.0, "%.1f m/s, %.0f m down" % [_player.velocity.length(), from - _player.global_position.y])
	await _until(func() -> bool: return _player.velocity.length() < 0.4 and skis.state == Skiing.State.GLIDE, 60.0)
	_check("and come to rest at the bottom", _player.velocity.length() < 0.4 and _player.global_position.y < DevShape.LEVEL + 3.0, "at z %.0f, fastest %.1f m/s" % [_player.global_position.z, _fastest])
	_check("never through the ground", _deepest < 0.25, "%.2f m" % _deepest)

	# Snow plough.
	skis = await _ski(Vector2(70, -325), PI, 8.0)
	from = _player.global_position.z
	Input.action_press(&"move_back")
	await _until(func() -> bool: return _player.velocity.length() < 0.7, 12.0)
	_check("the plough stops on a steep slope", _player.velocity.length() < 0.8 and skis.state == Skiing.State.GLIDE, "after %.0f m" % (_player.global_position.z - from))
	_release()

	# A turn out of the fall line and standing across.
	skis = await _ski(Vector2(60, -325), PI, 8.0)
	Input.action_press(&"move_left")
	await _until(func() -> bool: return absf(angle_difference(skis.yaw, -PI * 0.5)) < 0.15, 6.0)
	_release()
	var way: Vector3 = _player.velocity
	_check("a turn leads across the slope", way.x > 2.5 and absf(way.z) < way.x * 0.6, "going %.1f, %.1f" % [way.x, way.z])
	var high: float = _player.global_position.y
	await _wait(3.0)
	_check("the edges hold", high - _player.global_position.y < 4.0 and skis.state == Skiing.State.GLIDE, "%.1f m lost, %.1f m/s" % [high - _player.global_position.y, _player.velocity.length()])

	# Uphill.
	skis = await _ski(Vector2(70, -190), 0.0)
	high = _player.global_position.y
	Input.action_press(&"move_forward")
	await _wait(10.0)
	_release()
	_check("climbs in herringbone steps", _player.global_position.y - high > 1.5, "%.1f m up" % (_player.global_position.y - high))
	skis = await _ski(Vector2(70, -170), -PI * 0.5)
	high = _player.global_position.y
	Input.action_press(&"run")
	await _wait(8.0)
	_release()
	_check("steps up sideways", _player.global_position.y - high > 0.8, "%.1f m up" % (_player.global_position.y - high))

	# On the flat.
	skis = await _ski(Vector2(70, -98), PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(5.0)
	_release()
	var pushed: float = _player.velocity.length()
	_check("the pole pushes on the flat", pushed > 1.8 and pushed < 4.5, "%.1f m/s" % pushed)

	# Kicker.
	skis = await _ski(Vector2(81, -300), PI, 9.0)
	var longest: Array[float] = [0.0]
	await _until(func() -> bool:
		if skis.state == Skiing.State.AIR:
			longest[0] = maxf(longest[0], skis.air_time)
		return _player.global_position.z > -235.0, 9.0)
	_check("the kicker throws the skier up", longest[0] > 0.3 and longest[0] < 3.5, "%.1f s in the air" % longest[0])

	# Into the wood: falls, stops, gets up, goes nowhere it should not.
	var wall := StaticBody3D.new()
	BuildingParts.add_box(wall, Vector3.ZERO, Vector3(12, 6, 0.5))
	add_child(wall)
	wall.global_position = TerrainShape.shared().on_ground(Vector2(70, -290))
	skis = await _ski(Vector2(70, -325), PI, 10.0)
	var fell: Array[bool] = [false]
	skis.did.connect(func(what: StringName) -> void: fell[0] = fell[0] or what == &"fell")
	await _wait(5.0)
	_check("a wall stops and throws, never lets through", fell[0] and _player.global_position.z < -290.0, "z %.1f" % _player.global_position.z)
	await _until(func() -> bool: return skis.state == Skiing.State.GLIDE and _player.velocity.length() < 1.0, 8.0)
	_check("and the skier gets up again", skis.state == Skiing.State.GLIDE, "")
	await _tap(&"put_away")
	_check("takes the skis off", _player.other_way == null, "")
	Input.action_press(&"move_back")
	await _wait(1.0)
	_release()
	_check("and walks", _player.velocity.length() > 0.8, "%.1f m/s" % _player.velocity.length())
	wall.queue_free()


func _ski(at: Vector2, yaw: float, speed: float = 0.0) -> Skiing:
	await _place(at, yaw)
	var skis := Skiing.new()
	_player.go_by(skis)
	_player.velocity = OtherWay.heading(yaw) * speed
	_deepest = 0.0
	_fastest = 0.0
	return skis


# --- Sledge -------------------------------------------------------------------------

## Pieces of the load that arrived last, -1 = none yet.
var _counted: Array[int] = [-1]


func _sledge_yard() -> SledgeYard:
	Season.use(&"winter")
	await _wait(0.3)
	var yard: SledgeYard = _ground.find_children("*", "SledgeYard", true, false)[0]
	yard.delivered.connect(func(pieces: int, _of: int, _s: float) -> void: _counted[0] = pieces)
	return yard


func _test_sledge() -> void:
	var yard: SledgeYard = await _sledge_yard()
	var counted: Array[int] = _counted

	# Careful with hay: everything arrives.
	yard.start(HornSledge.Load.HAY)
	_deepest = 0.0
	var ride: Sledging = yard.ride
	var seen: Dictionary[StringName, bool] = {}
	ride.did.connect(func(what: StringName) -> void: seen[what] = true)
	var seconds: float = await _drive(yard, 4.7, 120.0)
	_check("a careful driver brings all the hay", counted[0] == 4, "%d of 4 after %.0f s, on one runner %.1f s, did %s" % [counted[0], seconds, ride.one_runner, ", ".join(seen.keys())])
	_check("never through the ground", _deepest < 0.25, "%.2f m" % _deepest)
	counted[0] = -1

	# The same without heels: the hay goes over.
	yard.start(HornSledge.Load.HAY)
	ride = yard.ride
	seconds = await _drive(yard, 30.0, 60.0)
	_check("a careless one tips over", counted[0] < 4 and ride.sledge.pieces.size() < 4, "%d of 4, fastest %.1f m/s" % [ride.sledge.pieces.size(), _fastest])
	await _until(func() -> bool: return ride.state in [Sledging.State.FOOT, Sledging.State.RIDE], 12.0)
	_check("and gets up again", ride.state in [Sledging.State.FOOT, Sledging.State.RIDE] and absf(ride.tilt) < 0.2, "")


func _test_sledge_loads() -> void:
	var yard: SledgeYard = await _sledge_yard()
	var counted: Array[int] = _counted
	# An empty sledge may be driven quicker than hay.
	yard.start(HornSledge.Load.EMPTY)
	var quick: float = await _drive(yard, 8.0, 120.0)
	_check("an empty one is quicker", counted[0] == 0 and quick < 90.0, "%.0f s, %.1f s on one runner" % [quick, yard.ride.one_runner])
	counted[0] = -1
	yard.start(HornSledge.Load.WOOD)
	quick = await _drive(yard, 5.0, 120.0)
	_check("the logs arrive, too", counted[0] == 5, "%d of 5 after %.0f s" % [counted[0], quick])

	# Way to stop on the steepest part.
	var ride: Sledging
	var ways: Array[float] = []
	for load: HornSledge.Load in [HornSledge.Load.EMPTY, HornSledge.Load.WOOD]:
		ride = await _sledge(load, Vector2(54, -222), 5.0)
		var from: Vector3 = _player.global_position
		Input.action_press(&"move_back")
		await _until(func() -> bool: return ride.speed < 0.6, 8.0)
		_release()
		ways.append(_player.global_position.distance_to(from))
	_check("logs push, an empty sledge does not", ways[1] > ways[0] * 1.5, "%.0f m against %.0f m" % [ways[1], ways[0]])


func _test_sledge_moves() -> void:
	var yard: SledgeYard = await _sledge_yard()
	# Saved by steering out.
	var saved: Array[bool] = [false]
	var ride: Sledging = await _sledge(HornSledge.Load.HAY, SledgeRun.at(222.0), 8.0)
	ride.did.connect(func(what: StringName) -> void: saved[0] = saved[0] or what == &"saved")
	Input.action_press(&"move_right")
	await _until(func() -> bool: return absf(ride.tilt) > 0.09, 4.0)
	var lifted: float = ride.tilt
	_release()
	Input.action_press(&"move_left", 0.7)
	await _wait(0.7)
	_release()
	await _wait(1.5)
	_check("one runner in the air can be saved", lifted < -0.05 and saved[0] and ride.sledge.pieces.size() == 4, "leaned %.2f, %d of 4 left" % [lifted, ride.sledge.pieces.size()])

	# The weight inside lets it bear more.
	var leans: Array[float] = []
	for hang: bool in [false, true]:
		ride = await _sledge(HornSledge.Load.HAY, SledgeRun.at(222.0), 6.6)
		Input.action_press(&"move_right")
		if hang:
			Input.action_press(&"run")
		var most: float = 0.0
		for i: int in 160:
			await get_tree().physics_frame
			most = maxf(most, absf(ride.tilt))
		_release()
		leans.append(most)
	_check("throwing the weight inside holds it down", leans[1] < leans[0] * 0.6 and leans[0] > 0.02, "%.2f against %.2f" % [leans[1], leans[0]])

	# Over an edge.
	ride = await _sledge(HornSledge.Load.EMPTY, SledgeRun.at(98.0), 8.5, atan2(SledgeRun.at(98.0).x - SledgeRun.at(108.0).x, -10.0))
	var longest: Array[float] = [0.0]
	await _until(func() -> bool:
		longest[0] = maxf(longest[0], ride.air_time)
		return _player.global_position.z > SledgeRun.at(125.0).y, 5.0)
	_check("jumps over an edge", longest[0] > 0.12 and longest[0] < 1.5, "%.2f s in the air" % longest[0])

	# Wall, letting go, taking up again.
	var wall := StaticBody3D.new()
	BuildingParts.add_box(wall, Vector3.ZERO, Vector3(12, 6, 0.5))
	add_child(wall)
	wall.global_position = TerrainShape.shared().on_ground(Vector2(70, -290))
	ride = await _sledge(HornSledge.Load.WOOD, Vector2(70, -310), 7.0)
	await _wait(4.0)
	_check("a wall stops it", _player.global_position.z < -290.0 and ride.sledge.pieces.size() == 3, "z %.1f, %d logs left" % [_player.global_position.z, ride.sledge.pieces.size()])
	wall.queue_free()
	yard.start(HornSledge.Load.WOOD)
	await _wait(0.4)
	await _tap(&"put_away")
	_check("lets go of the horns", _player.other_way == null, "")
	Input.action_press(&"move_forward")
	await _wait(0.4)
	_release()
	await _wait(0.5)
	await _tap(&"interact")
	await _wait(0.2)
	_check("and takes them again", _player.other_way is Sledging, "%.1f m from it" % _player.global_position.distance_to(yard.ride_sledge.global_position))
	_player.on_foot()
	Input.action_press(&"move_back")
	await _wait(1.0)
	_release()
	_check("and walks", _player.velocity.length() > 0.8, "%.1f m/s" % _player.velocity.length())


func _sledge(load: HornSledge.Load, at: Vector2, speed: float, yaw: float = PI) -> Sledging:
	await _place(at, yaw)
	var ride := Sledging.new(HornSledge.new(load))
	_player.go_by(ride)
	_player.velocity = OtherWay.heading(yaw) * speed
	ride.speed = speed
	ride.seat = 1.0
	ride.state = Sledging.State.RIDE
	_fastest = 0.0
	return ride


## Follows the way like a person: looks ahead, steers with short presses, and
## puts the heels down above `most` m/s. Returns the seconds it took.
func _drive(yard: SledgeYard, most: float, longest: float) -> float:
	var ride: Sledging = yard.ride
	var done: Array[bool] = [false]
	yard.delivered.connect(func(_a: int, _b: int, _c: float) -> void: done[0] = true, CONNECT_ONE_SHOT)
	_fastest = 0.0
	var seconds: float = 0.0
	while not done[0] and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		if most > 20.0 and ride.state == Sledging.State.TIPPED:
			break
		var at: Vector3 = _player.global_position
		var down: float = at.z - SnowSlope.TOP.y
		var to: Vector2 = SledgeRun.at(down + 5.0 + 0.5 * maxf(ride.speed, 0.0)) if down < SledgeRun.TO - 6.0 else yard.goal()
		var turn: float = angle_difference(ride.yaw, atan2(-(to.x - at.x), -(to.y - at.z)))
		var steer: float = clampf(-turn * 2.6, -1.0, 1.0)
		# Careful people throw their weight into the bend in time.
		var hangs: bool = most < 20.0 and absf(ride.push_over) > ride.bears * 0.7
		var fast: bool = ride.speed > most or down > SledgeRun.TO - 4.0 and ride.speed > 1.4
		for action: Array in [[&"move_right", steer], [&"move_left", -steer], [&"move_back", 1.0 if fast else 0.0], [&"run", 1.0 if hangs else 0.0], [&"move_forward", 0.0 if fast else 1.0]]:
			if action[1] > 0.05:
				Input.action_press(action[0], action[1])
			else:
				Input.action_release(action[0])
	_release()
	return seconds


# --- Water ------------------------------------------------------------------------

func _test_water() -> void:
	# The realistic version; the playful one has a test of its own, swim_test.
	Levels.choose(Swimmer.LEVEL, Levels.Kind.REAL)
	Season.use(&"summer")
	var shape: TerrainShape = TerrainShape.shared()
	var surface: float = LakeBay.LEVEL
	await _place(Vector2(200, 66), -PI * 0.5)
	_player.global_position.y = surface - 1.3
	await _wait(0.5)
	var from: Vector3 = _player.global_position
	Input.action_press(&"move_forward")
	await _wait(6.0)
	_release()
	var far: float = from.distance_to(_player.global_position)
	_check("swims about as fast as before", far > 4.5 and far < 9.0, "%.2f m/s" % (far / 6.0))
	await _tap(&"sneak")
	var dive := _player.other_way as Diving
	_check("goes under", dive != null, "")
	if dive == null:
		return
	_rig.set("pitch", -0.9)
	_deepest = 0.0
	Input.action_press(&"move_forward")
	await _wait(9.0)
	_check("swims down where the camera looks", surface - _player.global_position.y > 4.0, "%.1f m deep" % (surface - _player.global_position.y))
	_check("never into the bed", _deepest < 0.15, "%.2f m" % _deepest)
	_release()
	Input.action_press(&"sneak")
	await _until(func() -> bool: return _player.global_position.y < shape.height_at(_player.global_position.x, _player.global_position.z) + 0.35, 12.0)
	Input.action_press(&"use")
	await _wait(1.0)
	Input.action_release(&"sneak")
	await _wait(1.0)
	_check("holds on to the bed", dive.holding and _player.velocity.length() < 0.3, "%.2f m/s" % _player.velocity.length())
	_release()
	dive.breath = 0.02
	await _until(func() -> bool: return _player.other_way == null, 30.0)
	_check("comes up without air, by itself", _player.other_way == null and _player.global_position.y > surface - 1.7, "%.1f" % (surface - _player.global_position.y))
	await _wait(0.6)
	_check("and swims again", _player.moves.kind == Moves.Kind.SWIM, "")

	# The cup in the wreck.
	await _place(Vector2(207.4, 46.4), 0.0)
	_player.go_by(Diving.new())
	_player.global_position.y = shape.height_at(207.4, 46.4) + 1.0
	dive = _player.other_way
	await _wait(0.6)
	await _tap(&"interact")
	_check("takes the cup out of the wreck", &"cup" in dive.found, str(dive.found))

	# Under the jetty, without air: planks above the head.
	await _place(LakeYard.JETTY + Vector2(4, 0), -PI * 0.5)
	_player.global_position.y = surface - 1.3
	_player.go_by(Diving.new())
	dive = _player.other_way
	dive.breath = 0.0
	await _until(func() -> bool: return _player.other_way == null, 40.0)
	_check("a dive under the jetty ends well too", _player.other_way == null, str(_player.global_position))
	await _wait(1.0)
	# Out of the water at the shore, on foot.
	await _place(Vector2(188, 80), PI * 0.5)
	_player.global_position.y = surface - 1.3
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.global_position.y > surface + 0.1, 30.0)
	_release()
	_check("wades ashore", _player.global_position.y > surface and not _player.moves.busy(), str(_player.global_position))
	# Cold.
	Season.use(&"winter")
	await _place(Vector2(200, 66), 0.0)
	_player.global_position.y = surface - 1.3
	var warm: float = (_player.get_node("Survival") as Survival).warmth
	await _wait(10.0)
	_check("winter water is cold", warm - (_player.get_node("Survival") as Survival).warmth > 0.06, "%.2f in 10 s" % (warm - (_player.get_node("Survival") as Survival).warmth))


# --- Ship -------------------------------------------------------------------------

func _test_ship() -> void:
	Season.use(&"summer")
	Weather.wind_override = 0.5
	var shape: TerrainShape = TerrainShape.shared()
	var ship: Nauen = find_children("*", "Nauen", true, false)[0]
	await _place(Vector2(LakeYard.JETTY.x + 3.0, LakeYard.JETTY.y), 0.0)
	_player.global_position.y = LakeBay.LEVEL + 0.7
	await _wait(0.5)
	await _tap(&"interact")
	_check("takes the helm from the jetty", _player.other_way is Helm, str(_player.other_way))
	Input.action_press(&"move_forward")
	await _wait(14.0)
	_check("four oarsmen move the boat", ship.speed() > 1.3 and ship.speed() < 2.2, "%.2f m/s" % ship.speed())
	_release()
	var at: Vector3 = ship.global_position
	await _wait(3.0)
	_check("it glides on by itself", ship.speed() > 0.7 and at.distance_to(ship.global_position) > 2.0, "%.2f m/s, %.1f m" % [ship.speed(), at.distance_to(ship.global_position)])
	var before: float = ship.global_rotation.y
	Input.action_press(&"move_forward")
	Input.action_press(&"move_right")
	await _wait(8.0)
	_release()
	_check("turns slowly to the right", angle_difference(before, ship.global_rotation.y) < -0.5, "%.0f degrees in 8 s" % rad_to_deg(angle_difference(before, ship.global_rotation.y)))

	# Under sail: before the wind quickly, against it not at all.
	Weather.wind_override = 8.0
	await _wait(0.5)
	var wind: Vector2 = Weather.wind.normalized()
	await _put(ship, LakeBay.MIDDLE - wind * 70.0, atan2(-wind.x, -wind.y))
	await _tap(&"jump")
	at = ship.global_position
	await _wait(18.0)
	_check("runs before the wind", ship.speed() > 1.9 and ship.speed() < 4.5 and at.distance_to(ship.global_position) > 20.0, "%.2f m/s, sail %.1f" % [ship.speed(), ship.sail.hoisted])
	await _put(ship, LakeBay.MIDDLE, atan2(wind.x, wind.y))
	await _wait(12.0)
	_check("never sails against the wind", ship.speed() < 0.1, "%.2f m/s" % ship.speed())
	var aside := Vector2(-wind.y, wind.x)
	await _put(ship, LakeBay.MIDDLE - aside * 30.0, atan2(-aside.x, -aside.y))
	await _wait(12.0)
	var drift: float = Vector2(ship.velocity.x, ship.velocity.z).dot(wind)
	_check("slides sideways with the wind from the side", drift > 0.15 and ship.speed() > 0.6 and absf(ship.hull.rotation.z) > 0.03, "ahead %.2f, aside %.2f m/s, heel %.0f degrees" % [ship.speed(), drift, rad_to_deg(ship.hull.rotation.z)])

	# Storm: the crew lets the sail down before something breaks.
	Weather.wind_override = 15.0
	await _put(ship, LakeBay.MIDDLE, atan2(-aside.x, -aside.y))
	ship.sail.wanted = 1.0
	ship.sail.hoisted = 1.0
	await _until(func() -> bool: return ship.sail.wanted < 0.5, 20.0)
	_check("too much wind: the sail comes down", ship.sail.wanted < 0.5, "")
	Weather.wind_override = -1.0


func _test_landing() -> void:
	Season.use(&"summer")
	var shape: TerrainShape = TerrainShape.shared()
	var ship: Nauen = find_children("*", "Nauen", true, false)[0]
	_player.go_by(Helm.new(ship))
	# Never on land, wherever it is driven.
	Weather.wind_override = 9.0
	var worst: float = -INF
	var least: float = INF
	for way: float in [0.0, 1.6, 3.1, 4.4]:
		await _put(ship, LakeBay.MIDDLE + Vector2.from_angle(way) * LakeBay.RADII * 0.62, -way - PI * 0.5)
		ship.velocity = -ship.global_basis.z * 3.0
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		var from: Vector3 = ship.global_position
		for i: int in 36:
			await _wait(0.5)
			for end: Vector3 in [Vector3(0, 0, -4.5), Vector3.ZERO, Vector3(0, 0, 4.5)]:
				var p: Vector3 = ship.global_transform * end
				worst = maxf(worst, shape.height_at(p.x, p.z) - LakeBay.LEVEL)
		least = minf(least, from.distance_to(ship.global_position))
		_release()
	_check("never sails on land", worst < 0.25 and least > 10.0, "land at most %.2f m above the water under it, went %.0f m or more" % [worst, least])

	# Back to the jetty, by a helmsman who can see it.
	Weather.wind_override = 1.0
	await _put(ship, Vector2(228, 68), PI * 0.5)
	var goal := Vector2(LakeYard.JETTY.x + 5.0, LakeYard.JETTY.y + 3.0)
	await _until(func() -> bool:
		var to: Vector2 = goal - Vector2(ship.global_position.x, ship.global_position.z)
		var off: float = angle_difference(ship.global_rotation.y, atan2(-to.x, -to.y))
		_steer_to(off if to.length() > 8.0 else angle_difference(ship.global_rotation.y, PI * 0.5), 1.0 if to.length() > 13.0 else (-1.0 if ship.speed() > 0.5 else 0.0))
		return to.length() < 6.0 and ship.speed() < 0.7, 90.0)
	_release()
	_check("reaches the jetty", Vector2(ship.global_position.x, ship.global_position.z).distance_to(goal) < 8.0, str(ship.global_position))
	await _tap(&"interact")
	await _wait(0.8)
	var feet: Vector3 = _player.global_position
	_check("the helmsman steps ashore", _player.other_way == null and _player.is_on_floor() and feet.y > LakeBay.LEVEL + 0.2 and not _player.moves.busy(), str(feet))
	Weather.wind_override = -1.0


func _put(ship: Nauen, at: Vector2, yaw: float) -> void:
	_release()
	ship.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, LakeBay.LEVEL, at.y))
	ship.velocity = Vector3.ZERO
	ship.turn_rate = 0.0
	await _wait(0.3)


func _steer_to(off: float, ahead: float) -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
		Input.action_release(action)
	if absf(off) > 0.05:
		Input.action_press(&"move_left" if off > 0.0 else &"move_right", clampf(absf(off) * 2.0, 0.3, 1.0))
	if ahead != 0.0:
		Input.action_press(&"move_forward" if ahead > 0.0 else &"move_back")


# --- Horse -------------------------------------------------------------------------

func _test_horse() -> void:
	# The realistic version; the playful one has a test of its own, ride_test.
	Levels.choose(Horse.LEVEL, Levels.Kind.REAL)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	var horse: Horse = find_children("*", "Horse", true, false)[0]
	await _wait(1.0)
	_check("stands in its meadow", horse.is_on_floor() and horse.global_position.distance_to(TerrainShape.shared().on_ground(RideYard.PLACE)) < 9.0, str(horse.global_position))
	var beside: Vector3 = horse.global_transform * Vector3(-1.1, 0, 0)
	await _place(Vector2(beside.x, beside.z), horse.rotation.y)
	await _tap(&"interact")
	_check("gets on", _player.other_way is Riding, str(_player.other_way))
	await _wait(2.0)
	_check("and sits in the saddle", (_player.other_way as Riding).state == Riding.State.RIDING, "")

	# An open lane to the south-west, away from the jumps.
	await _lead(horse, Vector2(-60, 130), PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(0.8)
	_check("walks first", horse.body.gait.kind == HorseGait.Kind.WALK and horse.speed > 0.8, "%.1f m/s" % horse.speed)
	await _wait(3.0)
	_check("then trots", horse.body.gait.kind == HorseGait.Kind.TROT, "%.1f m/s" % horse.speed)
	Input.action_press(&"run")
	await _until(func() -> bool: return horse.speed > 9.0, 9.0)
	_check("gallops", horse.speed > 9.0 and horse.body.gait.kind == HorseGait.Kind.GALLOP, "%.1f m/s" % horse.speed)
	var from: Vector3 = horse.global_position
	_release()
	Input.action_press(&"move_back")
	await _until(func() -> bool: return horse.speed < 0.2, 8.0)
	var far: float = from.distance_to(horse.global_position)
	_check("needs its way to stop", far > 5.0 and far < 18.0 and horse.speed < 0.25, "%.0f m" % far)
	_release()

	# Turning circles.
	await _lead(horse, Vector2(-60, 120), 0.0)
	var circles: Array[float] = []
	for fast: bool in [false, true]:
		horse.speed = 6.4 if fast else 1.6
		Input.action_press(&"move_forward", 0.5 if not fast else 1.0)
		if fast:
			Input.action_press(&"run")
		Input.action_press(&"move_left")
		await _wait(1.5)
		circles.append(absf(horse.speed) / maxf(absf(horse.turning), 0.01))
		_release()
	_check("wider circles when fast", circles[1] > circles[0] * 1.8, "%.1f m and %.1f m" % [circles[0], circles[1]])

	# Over a hurdle, and not through it.
	var jump: Array = RideYard.JUMPS[1]
	var turn: float = deg_to_rad(jump[1])
	var at: Vector2 = RideYard.PLACE + (jump[0] as Vector2)
	var ahead := Vector2(-sin(turn), -cos(turn))
	for asks: bool in [true, false]:
		await _lead(horse, at - ahead * 17.0, turn)
		horse.trust = 0.5
		(_player.other_way as Riding).rest(5.0)
		var flew: Array[bool] = [false]
		var top: float = 0.0
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		for i: int in 360:
			await get_tree().physics_frame
			var way: float = (Vector2(horse.global_position.x, horse.global_position.z) - at).dot(ahead)
			if asks and way > -5.5 and way < -1.5 and not horse.flying and not flew[0]:
				horse.ask_jump()
			flew[0] = flew[0] or horse.flying
			top = maxf(top, horse.global_position.y - TerrainShape.shared().height_at(horse.global_position.x, horse.global_position.z))
			if way > 7.0:
				break
		_release()
		var beyond: float = (Vector2(horse.global_position.x, horse.global_position.z) - at).dot(ahead)
		if asks:
			_check("jumps the hurdle", flew[0] and beyond > 3.0, "%.2f m high, %.1f m beyond" % [top, beyond])
		else:
			_check("refuses when nobody asks", not flew[0] and beyond < -0.3, "stops %.1f m before it" % -beyond)

	# Its own will.
	await _lead(horse, Vector2(-60, 120), 0.0)
	horse.frighten(1.0)
	await _wait(1.2)
	_check("bolts when frightened", horse.speed > 1.8, "%.1f m/s" % horse.speed)
	await _wait(1.0)
	var afraid: float = horse.fear
	Input.action_press(&"move_back")
	await _wait(2.5)
	_release()
	await _tap(&"use")
	_check("a hand on the neck calms it", horse.fear < afraid - 0.3, "%.2f to %.2f" % [afraid, horse.fear])
	horse.wind = 0.05
	horse.speed = 9.0
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(5.0)
	_check("out of breath it only trots", horse.speed < 4.8, "%.1f m/s" % horse.speed)
	_release()

	# Deep water: driven at the lake from the shore.
	horse.wind = 1.0
	await _lead(horse, Vector2(150, 72), -PI * 0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var deepest: float = 0.0
	for i: int in 30:
		await _wait(0.4)
		deepest = maxf(deepest, TerrainShape.shared().water_depth_at(horse.global_position.x, horse.global_position.z))
	_release()
	_check("does not go into deep water", deepest < 1.0, "%.2f m deep" % deepest)
	_check("never through the ground", _under(horse) < 0.3, "%.2f m" % _under(horse))

	# Off again, in a free place, also with a wall on the left.
	await _lead(horse, Vector2(-60, 120), 0.0)
	var wall := StaticBody3D.new()
	add_child(wall)
	BuildingParts.add_box(wall, horse.global_transform * Vector3(-1.0, 1.0, 0), Vector3(0.6, 3.0, 5.0))
	await _wait(0.2)
	await _tap(&"interact")
	await _wait(2.2)
	var seen: Vector3 = horse.to_local(_player.global_position)
	_check("gets off on the free side", _player.other_way == null and seen.x > 0.6 and _player.is_on_floor(), str(seen))
	_check("and the horse stays there", absf(horse.speed) < 1.0 and not horse.ridden, "")
	wall.queue_free()


func _under(horse: Horse) -> float:
	return TerrainShape.shared().height_at(horse.global_position.x, horse.global_position.z) - horse.global_position.y


## The horse, with whoever sits on it, to another place.
func _lead(horse: Horse, at: Vector2, yaw: float) -> void:
	_release()
	horse.global_transform = Transform3D(Basis(Vector3.UP, yaw), TerrainShape.shared().on_ground(at, 0.05))
	horse.speed = 0.0
	horse.turning = 0.0
	horse.velocity = Vector3.ZERO
	horse.flying = false
	horse.fear = 0.0
	_rig.set("yaw", yaw)
	(_player.other_way as Riding).rest()
	await _wait(0.3)


# --- Helpers -------------------------------------------------------------------------

func _place(at: Vector2, yaw: float) -> void:
	_release()
	_player.on_foot()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	(_player.get_node("Body") as Node3D).rotation.y = yaw
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.4)


func _tap(action: StringName) -> void:
	# Timers end after the nodes have looked at the keys of this frame.
	await get_tree().physics_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"sneak", &"use", &"aim", &"interact"]:
		Input.action_release(action)


func _until(done: Callable, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0 and not done.call():
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
