extends Node
## Open tools/moving_test.tscn and press F6. Heavy things in their lane: by hand
## and with the hoist, the three tasks, people, rock and water.

var _failures: int = 0
var _player: Player
var _lane: LabLane
var _hall: LabHall
var _rig: Node3D
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	_hall = get_tree().get_first_node_in_group(&"lab")
	_hall.go_to(&"moving")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_lane = _hall.lane(&"moving")
	_errors.take()
	_hall.choose(&"moving", &"hands")
	await _wait(0.5)
	await _by_hand()
	await _beam()
	await _wheel()
	await _stone()
	await _people()
	await _uphill()
	await _planks()
	await _cart()
	await _groups()
	_hall.choose(&"moving", &"hoist")
	await _by_hoist()
	await _hoist_tasks()
	await _throw()
	await _water()
	_hall.choose(&"moving", &"hands")
	var errors: Array = _errors.take()
	_check("no errors", errors.is_empty(), "%s" % [errors.slice(0, 3)])
	print("moving test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _by_hand() -> void:
	var crates: Array[HeavyThing] = _all(HeavyThing.Kind.CRATE)
	var one: HeavyThing = crates[1]
	var other: HeavyThing = crates[0]
	_check("takes hold", await _grab(one, Vector3(0, 0, 1.0)), "")
	var from: Vector3 = _at(one)
	await _push(&"move_forward", func() -> bool: return _at(one).z < -9.9, 4.0)
	_check("pushes a crate to the wall", _at(one).z < -9.7 and absf(_at(one).x - from.x) < 0.4, "%s to %s, player %s" % [from, _at(one), _at(_player)])
	await _push(&"move_back", func() -> bool: return _at(one).z > -8.9, 3.0)
	_check("pulls it back", _at(one).z > -9.0, str(_at(one)))
	var turned: float = one.global_rotation.y
	await _push(&"move_right", func() -> bool: return absf(angle_difference(one.global_rotation.y, turned)) > 0.8, 2.0)
	_check("turns it", absf(angle_difference(one.global_rotation.y, turned)) > 0.7, "%.2f" % angle_difference(one.global_rotation.y, turned))
	await _tap(&"interact")
	await _wait(0.4)
	_check("lets go", _player.skill == null and one.holder == null, "")
	_lane.put_back()
	await _wait(0.4)
	crates = _all(HeavyThing.Kind.CRATE)
	one = crates[1]
	other = crates[0]
	other.global_position = _lane.to_global(Vector3(-4.6, 0.5, -9.9))
	await _grab(one, Vector3(0, 0, 1.0))
	await _push(&"move_forward", func() -> bool: return _at(one).z < -8.8, 3.0)
	await _tap(&"jump")
	await _wait(1.2)
	_check("heaves one onto the other", _at(one).y > 1.4 and absf(_at(one).x - _at(other).x) < 0.15, str(_at(one)))
	await _put(Vector3(_at(one).x, 0, -8.6))
	await _climb()
	_check("climbs on both", _at(_player).y > 1.9, str(_at(_player)))
	await _climb()
	_check("and is at the high edge, task 1", _at(_player).y > 4.0, str(_at(_player)))
	Input.action_press(&"move_forward")
	await _wait(0.7)
	Input.action_release(&"move_forward")
	var barrel: HeavyThing = _all(HeavyThing.Kind.BARREL)[0]
	await _grab(barrel, Vector3(0, 0, 0.9))
	await _tap(&"use")
	await _wait(1.6)
	_check("tips a barrel over", not barrel.stands(), "%.2f" % barrel.global_basis.y.y)
	await _grab(barrel, Vector3(0.9, 0, 0))
	var fastest: Array[float] = [0.0]
	await _push(&"move_forward", func() -> bool:
		fastest[0] = maxf(fastest[0], barrel.angular_velocity.length())
		return _at(barrel).x < -2.6, 3.0)
	_check("and rolls it", fastest[0] > 4.0 and _at(barrel).x < -2.4, "%.1f rad/s, at %s" % [fastest[0], _at(barrel)])
	await _drop()


func _climb() -> void:
	Input.action_press(&"move_forward")
	await _wait(0.25)
	await _tap(&"jump")
	await _wait(1.1)
	Input.action_release(&"move_forward")
	await _wait(0.3)


func _drop() -> void:
	if _player.skill != null:
		_player.put_away()
	await _wait(0.4)


func _beam() -> void:
	_lane.put_back()
	await _wait(0.4)
	var beam: HeavyThing = _all(HeavyThing.Kind.BEAM)[0]
	_check("the beam stands", beam.stands(), str(_at(beam)))
	_check("takes hold of the beam", await _grab(beam, Vector3(0, 0, 0.9)), str(_at(_player)))
	await _tap(&"use")
	await _wait(4.0)
	_check("it falls over the gap", not beam.stands() and _at(beam).y > 1.7 and _at(beam).y < 2.4, str(_at(beam)))
	await _put(Vector3(_at(beam).x, 1.95, -14.0))
	Input.action_press(&"move_forward")
	var lowest: float = 9.0
	for i: int in 300:
		await get_tree().physics_frame
		if _at(_player).z < -21.5:
			break
		lowest = minf(lowest, _at(_player).y)
	Input.action_release(&"move_forward")
	_check("one walks across, task 2", lowest > 1.8 and _at(_player).z < -21.4, "%s, lowest %.2f" % [_at(_player), lowest])


func _wheel() -> void:
	_lane.put_back()
	await _wait(0.4)
	var wheel: TurningWheel = _lane.get(&"_wheel")
	await _put(Vector3(4.2, 0, -31.8))
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var farthest: float = 0.0
	for i: int in 300:
		await get_tree().physics_frame
		farthest = minf(farthest, _at(_player).z)
		if farthest < -46.0:
			break
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	_check("nobody runs past the wheel", farthest > -40.5, "%.1f" % farthest)
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[2]
	await _put(Vector3(4.2, 0, -29.0))
	crate.global_position = _lane.to_global(Vector3(3.5, 0.5, -31.4))
	crate.rotation = Vector3.ZERO
	await _grab(crate, Vector3(0, 0, 1.0))
	await _push(&"move_forward", func() -> bool: return wheel.is_stopped(), 5.0)
	_check("a crate stops it", wheel.is_stopped(), "crate %s, wheel turns %.2f" % [_at(crate), wheel.get(&"_now")])
	await _drop()
	await _wait(1.0)
	_check("and it stays stopped", wheel.is_stopped(), "")
	await _put(Vector3(4.9, 0, -30.0))
	for i: int in 6:
		await _climb()
		if _at(_player).z < -40.0:
			break
	Input.action_press(&"move_forward")
	await _wait(2.5)
	Input.action_release(&"move_forward")
	_check("one gets past, task 3", _at(_player).z < -41.5, str(_at(_player)))
	# Deep in the way it once stopped an arm right across it.
	for deep: float in [-35.4, -37.2]:
		_lane.put_back()
		await _wait(0.4)
		wheel = _lane.get(&"_wheel")
		crate = _all(HeavyThing.Kind.CRATE)[2]
		await _put(Vector3(4.2, 0, -29.0))
		crate.global_position = _lane.to_global(Vector3(4.3, 0.5, deep))
		crate.rotation = Vector3.ZERO
		crate.linear_velocity = Vector3.ZERO
		await _wait(2.8)
		var stops: bool = wheel.is_stopped()
		await _put(Vector3(5.3, 0, -30.0))
		Input.action_press(&"move_forward")
		for i: int in 480:
			await get_tree().physics_frame
			if _at(_player).z < -42.0:
				break
		Input.action_release(&"move_forward")
		_check("a crate %.1f m in stops it, and one walks past" % absf(deep + 32.8), stops and _at(_player).z < -41.5, "crate %s, player %s" % [_at(crate), _at(_player)])


func _stone() -> void:
	_lane.put_back()
	await _wait(0.6)
	var stone: HeavyThing = _all(HeavyThing.Kind.STONE)[0]
	var wall: RockWall
	var people: Array[Figure] = []
	for one: Node in (_lane.get(&"_loose") as Node).get_children():
		if one is RockWall and not one.is_queued_for_deletion():
			wall = one
		elif one is Figure and not one.is_queued_for_deletion():
			people.append(one)
	_check("takes hold of the stone", await _grab(stone, Vector3(0, 0, 1.15)), str(_at(_player)))
	await _push(&"move_forward", func() -> bool: return _at(stone).z < -27.2, 6.0)
	await _drop()
	await _wait(5.0)
	var hurt: int = people.filter(func(one: Figure) -> bool: return one.blow != null and (one.blow.is_down() or one.blow.life < FigureBlow.LIFE)).size()
	_check("it rolls down the slope", _at(stone).z < -34.0, str(_at(stone)))
	_check("and breaks the rock", wall.stages_done > 0, "%d layers, %d people hurt" % [wall.stages_done, hurt])


## Slowly pushed they step aside, unhurt; a child is gone long before, also from a fast thing.
func _people() -> void:
	_lane.put_back()
	await _wait(0.4)
	var loose: Node3D = _lane.get(&"_loose")
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[1]
	crate.global_position = _lane.to_global(Vector3(-0.8, 0.5, -23.0))
	var rng := RandomNumberGenerator.new()
	var both: Array[Figure] = []
	for childlike: float in [0.0, 1.0]:
		var one: Figure = Fighters.make(Fighters.Kind.ROBBER, rng)
		one.look.childlike = childlike
		one.position = Vector3(-0.8 + childlike * 0.3, 0, -25.6 - childlike * 3.0)
		loose.add_child(one)
		both.append(one)
	await _grab(crate, Vector3(0, 0, 1.0))
	await _push(&"move_forward", func() -> bool: return _at(crate).z < -28.5, 5.0)
	await _drop()
	for i: int in 2:
		var gone: float = both[i].blow.held().origin.distance_to(both[i].global_position) if both[i].blow != null else 0.0
		_check("%s steps aside, unhurt" % ["the child" if i == 1 else "a man"], gone > 0.5 and both[i].blow.life == FigureBlow.LIFE, "%.2f m, crate at %s" % [gone, _at(crate)])
	var child: Figure = both[1]
	var at: Vector3 = child.blow.held().origin
	crate.global_position = at + Vector3(0, 0.6, 5.0)
	crate.linear_velocity = Vector3(0, 0, -9.0)
	await _wait(1.5)
	_check("a fast crate never hurts a child", child.blow.life == FigureBlow.LIFE and not child.blow.is_down(), "")


## Over the ramp of the second task.
func _uphill() -> void:
	_lane.put_back()
	await _wait(0.4)
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[1]
	crate.global_position = _lane.to_global(Vector3(5.0, 0.5, -5.2))
	await _wait(0.2)
	await _grab(crate, Vector3(0, 0, 1.0))
	await _push(&"move_forward", func() -> bool: return _at(crate).z < -12.4, 7.0)
	_check("pushes a crate up a ramp", _at(crate).y > 2.2, "%s" % _at(crate))
	await _drop()


## A plank up to the roof of the house of the wheel.
func _planks() -> void:
	_lane.put_back()
	await _wait(0.4)
	await _put(Vector3(-1.0, 0, -27.1))
	var spot: PlankSpot = PlankSpot.find(_player, Vector3.FORWARD, Plank.LONG)
	_check("a plank fits as a ramp", spot != null, "")
	if spot != null:
		var board: LaidPlank = LaidPlank.lay(_lane, spot.place, spot.place, Plank.LONG)
		await _wait(1.0)
		for kind: HeavyThing.Kind in [HeavyThing.Kind.CRATE, HeavyThing.Kind.BARREL]:
			var one: HeavyThing = _all(kind)[0]
			one.global_position = _lane.to_global(Vector3(-1.0, 0.52, -26.2))
			one.global_basis = Basis.IDENTITY
			one.linear_velocity = Vector3.ZERO
			await _wait(0.3)
			await _grab(one, Vector3(0, 0, 0.95))
			var flat: Array[float] = [1.0]
			await _push(&"move_forward", func() -> bool:
				flat[0] = minf(flat[0], one.global_basis.y.y if _at(one).z < -28.5 and _at(one).z > -32.0 else 1.0)
				return _at(one).z < -34.1, 8.0)
			_check("a %s goes up the plank" % HeavyThing.KINDS[kind].name, _at(one).y > 3.0 and _at(one).y < 4.0 and _at(one).z < -33.8 and flat[0] > 0.88, "%s, upright %.2f" % [_at(one), flat[0]])
			await _drop()
			one.global_position = _lane.to_global(Vector3(0.0, 0.5, -10.0))
		board.queue_free()
	await _wait(0.2)


## Let go, it rolls on; its wheels turn as fast as it goes; what lies on it stays there.
func _cart() -> void:
	_lane.put_back()
	await _wait(0.4)
	var cart: HeavyThing = _all(HeavyThing.Kind.CART)[0]
	cart.global_position = _lane.to_global(Vector3(-0.8, 0.46, -14.0))
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[0]
	crate.global_position = cart.global_position + Vector3(0, 0.97, 0)
	_all(HeavyThing.Kind.LOG)[0].global_position = _lane.to_global(Vector3(0, 0.3, -48.0))
	await _wait(0.5)
	var axle: Node3D = (cart.get(&"_axles") as Array)[0]
	await _grab(cart, Vector3(0, 0, 1.5))
	var turned: Array[float] = [0.0]
	var before: Array[Basis] = [axle.basis]
	var way: Array[float] = [0.0]
	var from: float = _at(cart).z
	await _push(&"move_forward", func() -> bool:
		turned[0] += before[0].y.angle_to(axle.basis.y)
		before[0] = axle.basis
		way[0] = from - _at(cart).z
		if _at(cart).z < -19.0:
			_player.put_away()
		return false, 4.0)
	_check("the wheels turn with the way", absf(turned[0] * HeavyThing.WHEEL - way[0]) < 0.35 and way[0] > 4.0, "%.2f m on the wheels, %.2f m on the ground" % [turned[0] * HeavyThing.WHEEL, way[0]])
	var left: float = _at(cart).z
	await _wait(3.5)
	_check("it rolls on and comes to rest", left - _at(cart).z > 0.6 and cart.linear_velocity.length() < 1.5, "%.2f m further, %.2f m/s" % [left - _at(cart).z, cart.linear_velocity.length()])
	_check("the crate on it came along", _at(crate).distance_to(_at(cart) + Vector3(0, 0.95, 0)) < 0.45, "%s on %s" % [_at(crate), _at(cart)])


## As towns put them up: they stand still and nobody starts awake.
func _groups() -> void:
	_lane.put_back()
	await _wait(0.4)
	await _put(Vector3(5.0, 0, -4.0))
	for kind: String in HeavyThings.GROUPS:
		var all: Array[HeavyThing] = HeavyThings.put_up(_lane, kind, Transform3D(Basis(Vector3.UP, 0.7), _lane.to_global(Vector3(-0.8, 0, -25.0))), 2)
		var before: Array = all.map(func(one: HeavyThing) -> Vector3: return one.global_position)
		for one: HeavyThing in all:
			one.sleeping = false
		await _wait(1.0)
		var most: float = 0.0
		for i: int in all.size():
			most = maxf(most, all[i].global_position.distance_to(before[i]))
		_check("a group of %s stands" % kind, most < 0.06, "moved %.3f m" % most)
		for one: HeavyThing in all:
			one.queue_free()
		await _wait(0.1)


## Over there with the thing on the hoist, and let go when it hangs right.
func _hang(goal: Vector3, pictures: int = 200) -> void:
	for i: int in pictures:
		await _look_at(goal, 1)
		if _hoist() == null or _hoist().thing == null:
			return
		_hoist().set(&"_far", (_lane.to_global(goal) - (_hoist().call(&"_before_chest") as Vector3)).length())
		if _at(_hoist().thing).distance_to(goal) < 0.12 and i > 60:
			return


## Tasks 2 and 3 without a hand on anything.
func _hoist_tasks() -> void:
	_lane.put_back()
	await _wait(0.4)
	var beam: HeavyThing = _all(HeavyThing.Kind.BEAM)[0]
	await _put(Vector3(5.0, 1.95, -12.2))
	await _draw_hoist()
	await _look_at(_at(beam) + Vector3.DOWN * 1.5)
	await _tap(&"use")
	await _wait(0.2)
	Input.action_press(&"aim")
	await _wait(0.5)
	Input.action_release(&"aim")
	await _hang(Vector3(5.0, 2.6, -18.05))
	_check("the hoist tips the beam level", _hoist() != null and not beam.stands() and absf(beam.global_basis.y.dot(_lane.global_basis.z)) > 0.95, "%s, %s" % [_at(beam), beam.global_basis.y])
	await _tap(&"use")
	await _wait(1.2)
	_player.put_away()
	await _put(Vector3(_at(beam).x, 1.95, -14.0))
	Input.action_press(&"move_forward")
	await _wait(2.6)
	Input.action_release(&"move_forward")
	_check("task 2 with the hoist", _at(_player).y > 1.7 and _at(_player).z < -20.8, "%s, beam %s" % [_at(_player), _at(beam)])
	await _firm(beam)
	_lane.put_back()
	await _wait(0.4)
	var wheel: TurningWheel = _lane.get(&"_wheel")
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[-1]
	await _put(Vector3(4.2, 0, -28.0))
	await _draw_hoist()
	await _look_at(_at(crate))
	await _tap(&"use")
	await _wait(0.2)
	_check("takes the crate at the wheel", _hoist().thing == crate, str(_at(crate)))
	await _hang(Vector3(4.3, 1.2, -33.4))
	await _tap(&"use")
	await _wait(2.0)
	_check("task 3 with the hoist: it stops", wheel.is_stopped(), "crate %s" % _at(crate))


## Whoever walks over a laid beam or log does not kick it away; everything else still moves it.
func _firm(beam: HeavyThing) -> void:
	# Farther out than 0.1 m the foot can slide off the corner of its end, see step_up in player.gd.
	for aside: float in [0.0, 0.1, -0.1]:
		var lay: Transform3D = beam.global_transform
		await _put(Vector3(_at(beam).x + aside, 1.95, -14.0))
		Input.action_press(&"move_forward")
		await _wait(2.6)
		Input.action_release(&"move_forward")
		_check("over the beam %.2f m beside its middle" % aside, _at(_player).y > 1.7 and _at(_player).z < -20.8, str(_at(_player)))
		_check("and it lies still", beam.global_position.distance_to(lay.origin) < 0.01 and beam.global_basis.y.angle_to(lay.basis.y) < 0.01, "%.3f m" % beam.global_position.distance_to(lay.origin))
	await _put(Vector3(_at(beam).x, 1.95, -14.2))
	await _wait(0.5)
	var before: Vector3 = _at(beam)
	var firm: bool = beam.freeze
	Hit.strike(beam, &"cudgel", 3.0, Vector3.RIGHT, beam.global_position, _player)
	await _wait(0.6)
	_check("a blow still shoves it", firm and _at(beam).distance_to(before) > 0.02, "firm %s, %.3f m" % [firm, _at(beam).distance_to(before)])
	await _wait(0.6)
	before = _at(beam)
	firm = beam.freeze
	Blast.at(_lane, beam.global_position + Vector3(0.6, -0.8, 0), null, 5.0, 1.0)
	await _wait(0.5)
	_check("powder still throws it", firm and _at(beam).distance_to(before) > 0.2, "firm %s, %.2f m" % [firm, _at(beam).distance_to(before)])
	# A log over a gap lies firm, on the floor it rolls.
	_lane.put_back()
	await _wait(0.4)
	var log_: HeavyThing = _all(HeavyThing.Kind.LOG)[0]
	var under: Array[StaticBody3D] = [LabParts.box(_lane, Vector3(-1.2, 0, -19.0), Vector3(0.5, 0.6, 1.0)), LabParts.box(_lane, Vector3(1.2, 0, -19.0), Vector3(0.5, 0.6, 1.0))]
	log_.global_position = _lane.to_global(Vector3(0, 0.92, -19.0))
	log_.linear_velocity = Vector3.ZERO
	log_.sleeping = false
	await _put(Vector3(0, 0, -18.0))
	await _wait(1.0)
	_check("a log over a gap lies firm", log_.freeze, str(_at(log_)))
	for one: StaticBody3D in under:
		one.queue_free()
	await _wait(0.8)
	_check("what it lay on is gone, it falls", _at(log_).y < 0.5, str(_at(log_)))
	await _wait(0.6)
	_check("on the floor it can roll", not log_.freeze, "")


## Swung round and let go, it flies and throws somebody down.
func _throw() -> void:
	_lane.put_back()
	await _wait(0.4)
	var crate: HeavyThing = _all(HeavyThing.Kind.CRATE)[1]
	await _put(Vector3(0.0, 0, -3.6))
	crate.global_position = _lane.to_global(Vector3(0.0, 0.5, -7.6))
	await _wait(0.2)
	await _draw_hoist()
	await _look_at(_at(crate))
	await _tap(&"use")
	await _hang(Vector3(0, 1.6, -8.4), 70)
	var flies: Array[float] = [0.0]
	_hoist().let_go.connect(func(_what: HeavyThing, pace: float) -> void: flies[0] = pace)
	var from: float = float(_rig.get("yaw"))
	for i: int in 22:
		_rig.set("yaw", from + 1.5 * (i + 1) / 22.0)
		await get_tree().physics_frame
	await _tap(&"use")
	var loose_at: Vector3 = _at(crate)
	await _wait(1.6)
	_check("a swing throws it", flies[0] > 7.0 and _at(crate).distance_to(loose_at) > 4.0, "%.1f m/s, %.1f m" % [flies[0], _at(crate).distance_to(loose_at)])
	var man: Figure = Fighters.make(Fighters.Kind.ROBBER, RandomNumberGenerator.new())
	man.position = Vector3(-2.3, 0, -20.0)
	(_lane.get(&"_loose") as Node3D).add_child(man)
	crate.global_position = _lane.to_global(Vector3(-2.3, 1.2, -14.0))
	crate.linear_velocity = Vector3(0, 1.5, -flies[0])
	await _wait(1.2)
	_check("so fast it throws a man down", man.blow != null and man.blow.is_down(), "crate %s" % _at(crate))


func _by_hoist() -> void:
	_lane.put_back()
	await _wait(0.4)
	var crates: Array[HeavyThing] = _all(HeavyThing.Kind.CRATE)
	await _put(Vector3(-4.6, 0, -3.6))
	await _draw_hoist()
	await _look_at(_at(crates[1]))
	await _tap(&"use")
	await _wait(0.1)
	_check("the hoist takes a crate", _hoist().thing == crates[1], str(_hoist().seen))
	var low: float = _at(crates[1]).y
	await _look_at(Vector3(-4.6, 2.6, -8.0), 60)
	_check("and lifts it", _at(crates[1]).y > low + 0.8, "%.2f to %.2f" % [low, _at(crates[1]).y])
	var before: Basis = crates[1].global_basis
	await _tap(&"aim")
	await _wait(0.6)
	_check("turns it", before.x.angle_to(crates[1].global_basis.x) > 0.6, "%.2f" % before.x.angle_to(crates[1].global_basis.x))
	# Onto the first one: look so that it hangs over it.
	for i: int in 160:
		var goal: Vector3 = _at(crates[0]) + Vector3.UP * 1.25
		await _look_at(goal, 1)
		_hoist().set(&"_far", (_lane.to_global(goal) - (_hoist().call(&"_before_chest") as Vector3)).length())
		if _at(crates[1]).distance_to(goal) < 0.15 and i > 60:
			break
	await _tap(&"use")
	await _wait(1.0)
	_check("and stacks it", absf(_at(crates[1]).x - _at(crates[0]).x) < 0.2 and _at(crates[1]).y > 1.4, "%s on %s" % [_at(crates[1]), _at(crates[0])])
	# Whoever stands on it does not fly.
	await _put(_at(crates[2]) + Vector3(0, 0.55, 0))
	await _draw_hoist()
	await _look_at(_at(crates[2]))
	await _tap(&"use")
	await _wait(0.5)
	_check("nobody lifts what they stand on", _hoist() == null or _hoist().thing == null, "")
	# The beam, across the gap from the side.
	var beam: HeavyThing = _all(HeavyThing.Kind.BEAM)[0]
	await _put(Vector3(5.0, 1.95, -12.2))
	await _draw_hoist()
	await _look_at(_at(beam) + Vector3.DOWN * 1.5)
	await _tap(&"use")
	await _wait(0.2)
	_check("the hoist takes the beam", _hoist().thing == beam, "")
	_player.put_away()
	await _wait(0.2)
	_check("put away: it falls", beam.holder == null and beam.gravity_scale == 1.0, "")


## In the lake of the boats: wood swims, stone sinks, a beam lies flat.
func _water() -> void:
	_hall.go_to(&"boat")
	await _wait(1.5)
	var shape: TerrainShape = TerrainShape.shared()
	var lake: Vector3 = _hall.lane(&"boat").to_global(Vector3(-20, 0, -60))
	var wet := Vector2(lake.x, lake.z)
	var level: float = shape.water_level_at(wet.x, wet.y)
	_check("the lake of the boats is deep", level - shape.height_at(wet.x, wet.y) > 2.0 and absf(level - lake.y - LabLake.LEVEL) < 0.05, "%s, %.2f deep" % [wet, level - shape.height_at(wet.x, wet.y)])
	var all: Array[HeavyThing] = []
	for kind: HeavyThing.Kind in [HeavyThing.Kind.CRATE, HeavyThing.Kind.BARREL, HeavyThing.Kind.BEAM, HeavyThing.Kind.STONE]:
		var one := HeavyThing.new(kind)
		_hall.add_child(one)
		one.global_position = Vector3(wet.x, level + 4.5 + all.size() * 0.1, wet.y - all.size() * 3.0)
		one.rotation.z = 0.12
		all.append(one)
	await _wait(6.0)
	var off: Array = all.map(func(one: HeavyThing) -> String: return "%.2f" % (one.global_position.y - level))
	_check("wood floats", absf(all[0].global_position.y - level) < 0.5 and absf(all[1].global_position.y - level) < 0.5 and absf(all[2].global_position.y - level) < 0.5, str(off))
	_check("a beam lies flat on it", not all[2].stands(), "%.2f" % all[2].global_basis.y.y)
	_check("a stone sinks", all[3].global_position.y < level - 1.0, str(off))
	for one: HeavyThing in all:
		one.queue_free()


# --- Helpers --------------------------------------------------------------------

func _hands() -> HandMoving:
	return _player.skill as HandMoving


func _hoist() -> Hoisting:
	return _player.skill as Hoisting


func _all(kind: HeavyThing.Kind) -> Array[HeavyThing]:
	var found: Array[HeavyThing] = []
	for one: Node in (_lane.get(&"_loose") as Node).get_children():
		if one is HeavyThing and (one as HeavyThing).kind == kind and not one.is_queued_for_deletion():
			found.append(one)
	return found


func _at(one: Node3D) -> Vector3:
	return _lane.to_local(one.global_position)


## Beside a thing, looking at it, and takes hold.
func _grab(one: HeavyThing, from: Vector3) -> bool:
	var stand: Vector3 = _at(one) + from
	stand.y = _at(one).y - one.half_along(Vector3.UP)
	await _put(stand, atan2(from.x, from.z))
	await _tap(&"interact")
	await _wait(0.15)
	return _hands() != null and _hands().thing == one


## Pushes on until the thing is there or time is over.
func _push(action: StringName, there: Callable, most: float) -> void:
	Input.action_press(action)
	var time: float = 0.0
	while time < most and _hands() != null and not there.call():
		await get_tree().physics_frame
		time += 1.0 / 60.0
	Input.action_release(action)
	await _wait(0.15)


func _put(at: Vector3, yaw: float = 0.0) -> void:
	_player.put_at(_lane.to_global(at) + Vector3.UP * 0.05, yaw)
	await _wait(0.5)


func _draw_hoist() -> void:
	_player.gear.choose(&"hoist")
	_player.gear.draw()
	await _wait(0.3)


func _look_at(at: Vector3, pictures: int = 30) -> void:
	var goal: Vector3 = _lane.to_global(at)
	var eye: Camera3D = _rig.get_node(^"Arm/Camera")
	for i: int in pictures:
		var to: Vector3 = (goal - eye.global_position).normalized()
		var now: Vector3 = -eye.global_basis.z
		_rig.set("yaw", float(_rig.get("yaw")) + angle_difference(atan2(-now.x, -now.z), atan2(-to.x, -to.z)))
		_rig.set("pitch", float(_rig.get("pitch")) + (asin(to.y) - asin(now.y)))
		await get_tree().process_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _wait(0.06)
	Input.action_release(action)
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
