extends Node
## Open tools/jump_out_test.tscn and press F6. Out of the jet at full speed, low over a village and over a wood, and down on the
## parachute: ground to touch, trees and houses must be there before the feet are. When does the real place stand? Works with --headless.

@export var year: int = 2026
@export var season: StringName = &"summer"
@export var names: Array[String] = ["village", "wood"]
## Swiss coordinates: where one jumps out.
@export var spots: Array[Vector2] = [Vector2(652271, 215117), Vector2(640500, 206500)]
## The place that must stand there, one for each spot; empty = any.
@export var into: Array[StringName] = []
## So far before that the flight begins, metres.
@export var begins: float = 9000.0
@export var over_ground: float = 300.0
@export var limit: float = 600.0
## So far around the feet everything has to be there, metres.
@export var around: float = 150.0
## Below this height the ground must be there to touch, metres.
@export var needs_ground: float = 60.0
## The real place stands at the latest so long after the landing, seconds; only told without a window, where it is built in one go.
@export var place_within: float = 12.0
@export var pictures: String = ""
## No real place comes: down on the simple land, and there onto the roof of a simple house.
@export var on_a_roof: bool = false
## The parachute is opened at once, and below these heights over the land one steers round to go straight back, metres.
@export var turns_below: Array[float] = []

var _failures: int = 0
var _errors := ErrorCount.new()
var _player: Player
var _jet: Jet
var _stream: WorldStream


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(11.0)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_watch()
	_tell_states()
	for i: int in spots.size():
		await _jump_over(names[i], spots[i])
	print("jump out test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


## Out of the jet above the spot, or somewhere else first. False if it does not get there.
func _fly_to(what: String, spot: Vector2, before: float = 130.0) -> bool:
	if i_am_first():
		OpenShape.choose(spot - Vector2(begins, 0.0))
		get_tree().change_scene_to_file(Journey.scene_of(&"open"))
		await get_tree().create_timer(3.0).timeout
		_errors.take()
	_player = get_tree().get_first_node_in_group(&"player")
	_stream = Journey.stream
	_stream.is_on = true
	if on_a_roof:
		_stream.falls_from = 0.0
		_stream.slow = 0.0
		_stream.low = 0.0
	_take_off(spot)
	while true:
		var land := TerrainShape.shared() as TrueShape
		var at: Vector3 = _jet.global_position
		var way: Vector2 = spot - land.to_swiss(at.x, at.z)
		# On the way on for a moment before the parachute holds.
		if way.length() < before:
			break
		if way.length() > begins * 3.0:
			_check(what, false, "the jet lost its way")
			return false
		_steer(atan2(-way.x, way.y), at, land)
		await get_tree().process_frame
	for key: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back", &"run"]:
		Input.action_release(key)
	return true


func _jump_over(what: String, spot: Vector2) -> void:
	if not await _fly_to(what, spot):
		return
	print("      %s: out at %.0f km/h, %.0f m over the land, %s, nearest hole in the woods %.0f m" % [what, _jet.velocity.length() * 3.6, _over(), WorldStream.State.keys()[_stream.state], _nearest_hole()])
	var steps: int = Engine.get_physics_frames()
	var clock: int = Time.get_ticks_msec()
	var arrived: int = _stream.arrived
	_player.other_way.call(&"_leave")
	if on_a_roof:
		# Straight down: with the speed of the jet one lands a kilometre behind the village.
		_player.velocity = Vector3.ZERO
	var ground_from: float = -1.0
	var all_from: float = -1.0
	var place_from: float = -1.0
	var late: int = 0
	var shots: int = 0
	var lacked: Array[String] = []
	var turned: int = 0
	var straight: int = 0
	var heads: float = INF
	var built: Array[Vector2] = []
	var guess: Vector2 = _swiss((_player.other_way as WingSuit).lands_about())
	var house := Transform3D()
	var highest: float = -INF
	while _player.other_way is WingSuit:
		await get_tree().physics_frame
		if on_a_roof and _over() < 60.0:
			if house == Transform3D():
				house = _nearest_house()
				if house == Transform3D():
					_check(what, false, "no simple house within 250 m")
					return
			# A steady hand on the lines: straight above the ridge.
			_player.global_position.x = house.origin.x
			_player.global_position.z = house.origin.z
			highest = _player.global_position.y - house.origin.y
		if not turns_below.is_empty() and _player.other_way is WingSuit:
			var hangs := _player.other_way as WingSuit
			if hangs.state == WingSuit.State.FALLS:
				_tap(&"jump", Engine.get_physics_frames() % 30 < 2)
			elif hangs.state == WingSuit.State.HANGS:
				_tap(&"jump", false)
				if turned < turns_below.size() and _over() < turns_below[turned]:
					turned += 1
					heads = wrapf(hangs.yaw + PI, -PI, PI)
					print("      turns round %.0f m over the land, would have landed at %s" % [_over(), _swiss(hangs.lands_about()).round()])
				var off_by: float = angle_difference(hangs.yaw, heads) if heads != INF else 0.0
				_hold(&"move_left", clampf(off_by * 1.5, 0.0, 1.0))
				_hold(&"move_right", clampf(-off_by * 1.5, 0.0, 1.0))
				# Straight on again for three seconds: from now on nobody steers.
				straight = straight + 1 if absf(off_by) < 0.15 else 0
				if turned > 0 and straight == Engine.physics_ticks_per_second * 3:
					guess = _swiss(hangs.lands_about())
		if _stream.next != null and _stream.next.covers.has_area() and (built.is_empty() or built[-1] != _stream.next.covers.get_center()):
			built.append(_stream.next.covers.get_center())
			print("      %5.1f s: a place is built round %s" % [_since(steps), built[-1].round()])
		var time: float = _since(steps)
		var has: bool = _has_ground()
		if has or _over() > needs_ground:
			ground_from = time if ground_from < 0.0 else ground_from
		else:
			late += 1
		var lacks: String = _missing()
		if lacks != "" and (lacked.is_empty() or lacked[-1] != lacks):
			lacked.append(lacks)
		if lacks == "":
			all_from = time if all_from < 0.0 else all_from
		else:
			all_from = -1.0
		if place_from < 0.0 and (_stream.arrived > arrived or _stream.state == WorldStream.State.COMING and _stream.is_changed()):
			place_from = time
		if pictures != "" and time > shots * 8.0:
			shots += 1
			_shoot("%s_%03d" % [what, int(time)])
	for key: StringName in [&"move_left", &"move_right", &"jump"]:
		Input.action_release(key)
	var down: float = _since(steps)
	var off: float = _swiss(_player.global_position).distance_to(guess)
	_check(what + ": lands where it was guessed", off < 150.0 or on_a_roof, "%.0f m away" % off)
	var missing: String = _missing()
	if pictures != "":
		_shoot(what + "_down")
	_check(what + ": ground to touch all the way down", ground_from >= 0.0 and ground_from < 1.0 and late == 0, "there after %.1f s, missing in %d steps, feet down after %.1f s (%.1f s by the clock), %.2f m over the land" % [ground_from, late, down, (Time.get_ticks_msec() - clock) / 1000.0, _over()])
	_check(what + ": trees and houses around before the feet touch", missing == "" and all_from >= 0.0 and all_from < down - 1.0, "all there after %.1f s%s" % [all_from, " (before that missing: %s)" % ", ".join(lacked.slice(0, 5)) if missing == "" and not lacked.is_empty() else "" if missing == "" else ", missing at the end: " + missing])
	if on_a_roof:
		var tall: float = house.basis.y.length()
		_check(what + ": touches the roof where it is drawn", absf(highest - tall * 1.02) < 0.8, "%.1f m up, the ridge is at %.1f m; stands %.1f m over the land, %s" % [highest, tall * 1.02, _over(), _solid_count()])
		var began_there: Vector3 = _player.global_position
		await get_tree().create_timer(3.0).timeout
		_check(what + ": and does not sink in", _player.global_position.y - house.origin.y > tall * 0.4 or StreamTowns.from_wall(house, Vector2(_player.global_position.x, _player.global_position.z)) > -0.3, "after 3 s %.1f m over the land, %.1f m from where it was" % [_over(), _player.global_position.distance_to(began_there)])
		return
	# Who touched the edge of a roof may slide off it: a few seconds until they stand.
	var hearts: float = _player.life.left
	var touched: float = _over()
	var slid: int = 0
	await get_tree().physics_frame
	while not _player.is_on_floor() and slid < 240:
		await get_tree().physics_frame
		slid += 1
	print("      touched %.1f m over the land, stands after %.1f s %.1f m over it, hearts %.1f -> %.1f" % [touched, slid / 60.0, _over(), hearts, _player.life.left])
	var at: Vector3 = _player.global_position
	var is_wet: bool = _stream.land_now().is_wet(at.x, at.z)
	_check(what + (": in the water" if is_wet else ": stands on something solid"), is_wet or _over() > -0.5 and _player.is_on_floor(), "%.1f m over the land, %s" % [_over(), _solid_count()])
	if not turns_below.is_empty():
		_check(what + ": turned as often as wanted", turned == turns_below.size(), "%d times, places built round %s" % [turned, built])
	# The place itself, with every blade of grass.
	var began: int = Time.get_ticks_msec()
	while not _in_real_place() and Time.get_ticks_msec() - began < 120000:
		await get_tree().physics_frame
	if place_from < 0.0:
		place_from = _since(steps)
	_check(what + ": the real place comes", _in_real_place(), "stood after %.1f s, %.1f s %s the feet touched" % [place_from, absf(place_from - down), "before" if place_from < down else "after"])
	var wanted: StringName = into[names.find(what)] if not into.is_empty() else &""
	_check(what + ": the right place", wanted in [&"", TerrainShape.place], String(TerrainShape.place))
	# Near its end the next place waits already, and the towns are those of the stream.
	if _stream.state != WorldStream.State.COMING:
		await _towns_come(what)
	Ahead.times.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("      built: %s" % [", ".join(Ahead.times.slice(0, 14).map(func(one: Array) -> String: return "%s %d (%d)" % one))])
	if DisplayServer.get_name() != "headless":
		_check(what + ": the real place does not keep one waiting", place_from < down + place_within, "")
	var said: Array = _errors.take()
	_check(what + ": no errors", said.is_empty(), str(said.slice(0, 3)))


## The towns far away come last; until then those stand that flew along.
func _towns_come(what: String) -> void:
	var world: Node = _stream._place.get_node(^"World")
	var had: bool = world.has_node(^"LateTowns")
	var began: int = Time.get_ticks_msec()
	while world.has_node(^"LateTowns") and Time.get_ticks_msec() - began < 60000:
		await get_tree().physics_frame
	var own: Node = null
	for one: Node in world.get_children():
		if one.get_script() == preload("res://scripts/land/far_towns.gd"):
			own = one
	_check(what + ": then the far towns of the place itself", own != null and own.get_child_count() > 0 and not world.has_node(^"LateTowns"), "after %.1f s, %s" % [(Time.get_ticks_msec() - began) / 1000.0, "others stood until then" if had else "there already"])


func _swiss(at: Vector3) -> Vector2:
	var land: TrueShape = _stream.land_now()
	return land.to_swiss(at.x, at.z)


func _nearest_house() -> Transform3D:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var best := Transform3D()
	var nearest: float = INF
	for house: Transform3D in _stream.land.houses_near(here, 250.0):
		var away: float = Vector2(house.origin.x, house.origin.z).distance_to(here)
		if away < nearest:
			nearest = away
			best = house
	return best


func _tell_states() -> void:
	var was: String = ""
	while true:
		await get_tree().physics_frame
		if _stream == null or not is_instance_valid(_player):
			continue
		var now: String = "%s %s" % [WorldStream.State.keys()[_stream.state], _stream.doing]
		if now != was:
			was = now
			print("        %5.1f s: %s, %.0f m over the land, %s, %s" % [Time.get_ticks_msec() / 1000.0, now, _over(), Vector2(_player.global_position.x, _player.global_position.z).round(), "in the air" if _player.other_way != null else "on foot"])


func _in_real_place() -> bool:
	return _stream.state == WorldStream.State.HOME or _stream.state == WorldStream.State.LEAVING or _stream.land.shape != null and _stream.land.shape.inner != null and not _stream.land.is_outside(_stream._player)


func i_am_first() -> bool:
	return get_tree().current_scene == null


func _take_off(spot: Vector2) -> void:
	_jet = Jet.new()
	_jet.kind = Aeroplane.Kind.EASY
	OwnJet.of(_player).take(_jet)
	_player.get_parent().add_child(_jet)
	var land := TerrainShape.shared() as TrueShape
	var at: Vector3 = _player.global_position
	var way: Vector2 = spot - land.to_swiss(at.x, at.z)
	_jet.put_at(Vector3(at.x, land.height_at(at.x, at.z) + over_ground, at.z), atan2(-way.x, way.y))
	_jet.flying = true
	_jet.pace = 200.0
	_player.go_by(_jet.taken_by())


func _steer(yaw: float, at: Vector3, land: TrueShape) -> void:
	var off: float = angle_difference(_jet.heading(), yaw)
	_hold(&"move_left", clampf(off * 2.0, 0.0, 1.0))
	_hold(&"move_right", clampf(-off * 2.0, 0.0, 1.0))
	var over: float = at.y - land.height_at(at.x, at.z) - over_ground
	_hold(&"move_forward", clampf(over / 250.0, 0.0, 0.8))
	_hold(&"move_back", clampf(-over / 80.0, 0.0, 0.6))
	_hold(&"run", 1.0)


func _tap(key: StringName, is_down: bool) -> void:
	if is_down:
		Input.action_press(key)
	else:
		Input.action_release(key)


func _hold(key: StringName, much: float) -> void:
	if much > 0.02:
		Input.action_press(key, much)
	else:
		Input.action_release(key)


func _since(steps: int) -> float:
	return float(Engine.get_physics_frames() - steps) / Engine.physics_ticks_per_second


func _over() -> float:
	var at: Vector3 = _player.global_position
	return at.y - TerrainShape.shared().height_at(at.x, at.z)


func _nearest_hole() -> float:
	return _stream.land.squares.nearest_hole() if is_instance_valid(_stream.land.squares) and not _stream.is_changed() else INF


## Asked of the physics itself: whatever stands there, a square of the stream or a place.
func _has_ground() -> bool:
	var at: Vector3 = _player.global_position
	var low: float = TerrainShape.shared().height_at(at.x, at.z)
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, maxf(at.y, low) + 1.0, at.z), Vector3(at.x, low - 6.0, at.z))
	query.exclude = [_player.get_rid()]
	return not _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## What is not there yet around whoever falls; "" = everything.
func _missing() -> String:
	if _stream.is_changed() or _stream.state == WorldStream.State.HOME or _stream.state == WorldStream.State.LEAVING:
		return ""
	if _nearest_hole() < around + StreamSquares.SIDE:
		return "woods %.0f m away" % _nearest_hole()
	var towns: StreamTowns = _stream.land.wide_towns
	if is_instance_valid(towns):
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		for i: int in towns._all.size():
			if (not towns._towns.has(i) or towns._towns[i] == null) and towns._middle(i).distance_to(here - Vector2(towns.position.x, towns.position.z)) < around + 1200.0:
				return "houses of %s" % towns._all[i].name
	return ""


func _solid_count() -> String:
	if _stream.is_changed() or _stream.state == WorldStream.State.HOME:
		return "in the real place"
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	return "%d boxes and posts around, %d houses and %d trees within 60 m" % [_stream.land.solids._shapes.size(), _stream.land.houses_near(here, 60.0).size(), _stream.land.squares.trees_near(here, 60.0).size()]


func _shoot(as_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/jump_%s.jpg" % [pictures, as_name], 0.9)


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	Journey.farewell.quit(1)


func _check(what: String, good: bool, says: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, says])
