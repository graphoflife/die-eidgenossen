extends Node
## Goes over the end of places as a player does: on skis from the Lauberhorn, on foot, and counts
## what must not be: a cloud or dark picture, another player, a leap, no ground, a long picture.
## Without a window a place is built in one go: only a window shows the true waiting.

@export var region: StringName = &"lauberhorn_2026"
@export var year: int = 2026
@export var season: StringName = &"winter"
## Swiss coordinates of the start, the way as (east, north), and metres to go.
@export var from := Vector2(637190, 160330)
@export var way := Vector2(-1.0, 0.25)
@export var metres: float = 1500.0
## So far along the way it begins, metres.
@export var begins: float = 0.0
@export var on_skis: bool = false
## car, horse, boat, touring_skis, sledge, swim, dive, log, helicopter, aeroplane, jet: driven with the keys, straight on. Empty = the feet, or on_skis.
@export var ride: StringName = &""
## The body runs so fast, m/s: hands on the keys are too slow for a test.
@export var pace: float = 9.0
## 0 = as long as the way takes, and half as much again.
@export var seconds_most: float = 0.0
## Says so often how it goes, seconds of the game; 0 = never.
@export var trace_every: float = 0.0
## Says so often what the game holds in memory, seconds; 0 = never.
@export var memory_every: float = 0.0
## Pictures into .godot/walk_on/, every so many metres; 0 = none.
@export var pictures_every: float = 0.0
@export var needs_changes: int = 1
## Share of the trees that must stay; along a river less, its trees stand only in a place.
@export var trees_stay: float = 0.9
@export var hour: float = 12.0
## After so many metres one turns round at once and goes back; 0 = never.
@export var turns_after: float = 0.0
## In this place one must stand at the end; empty = in any.
@export var arrives_in: StringName = &""
## In a window no picture may take the game so much work of its own, milliseconds.
@export var most_work: float = 100.0
## Metres that nobody may leap; into a modelled place more, its ground lies a little higher or lower.
@export var most_leap: float = 0.8

## Trees are counted so far around: farther away, outside of the place, one stands for a few.
const COUNTS: float = 150.0
## So many trees may go or come at a change without being judged.
const FEW_TREES: int = 2

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	await _run()
	print("walk on test: %d failure(s)" % _failures)
	Journey.farewell.quit()


func _run() -> void:
	if memory_every > 0.0:
		add_child(MemoryWatch.new(memory_every))
	await _open()
	await _go()


func _open() -> void:
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	if region == &"open":
		OpenShape.choose(from)
	get_tree().change_scene_to_file(Journey.scene_of(region))
	await get_tree().create_timer(4.0).timeout
	# As the title and every journey do: opened directly, the shaders would be missing until the first change.
	if DisplayServer.get_name() != "headless":
		var shelf := Thread.new()
		shelf.start(func() -> void: ShaderShelf.make_ready(func() -> bool: return false))
		while shelf.is_alive():
			await get_tree().process_frame
		shelf.wait_to_finish()
	_errors.take()


## Cells of the country in which a full-grown tree is seen, so many metres around the player.
## smallest: young growth is only planted close by, so small trees count for staying, never as new.
func _trees_around(far: float, smallest: float = 0.4) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	var land: TrueShape = Journey.stream.land_now()
	var spots := TreeSpots.on(land)
	var at: Vector3 = _player().global_position
	var here := Vector2(at.x, at.z)
	for tree: StandingTrees.One in StandingTrees.around(at, far):
		if tree.kind != "young" and tree.place.basis.y.length() > smallest and (Journey.stream.is_changed() or Journey.stream.land.shape == null or Journey.stream.land.shape.inner != null) and here.distance_to(Vector2(tree.foot().x, tree.foot().z)) < far:
			found[spots.cell_at(tree.foot().x, tree.foot().z)] = true
			_kinds[spots.cell_at(tree.foot().x, tree.foot().z)] = "%s %.2f of the place" % [tree.kind, tree.place.basis.y.length()]
	for woods: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if woods is StreamSquares and (woods as StreamSquares).is_visible_in_tree():
			for trunk: Vector2 in (woods as StreamSquares).trees_near(here, far):
				if not (woods as StreamSquares).hole.has_point(trunk - Vector2((woods as Node3D).position.x, (woods as Node3D).position.z)):
					found[spots.cell_at(trunk.x, trunk.y)] = true
					_kinds.get_or_add(spots.cell_at(trunk.x, trunk.y), "outside")
	return found


func _go() -> void:
	var stream: WorldStream = Journey.stream
	var who: Player = _player()
	var shape: TrueShape = TerrainShape.shared()
	var at: Vector2 = shape.from_swiss(from + way.normalized() * begins)
	who.put_at(shape.on_ground(at, 0.1), atan2(-way.x, way.y))
	await get_tree().physics_frame
	who.gear.choose(&"axe")
	who.life.left = 3.5
	who.get_node(^"Survival").set("dampness", 0.4)
	if on_skis:
		who.go_by(AlpineSkiing.new(false))
		(who.get_node(^"Body") as Node3D).global_rotation.y = atan2(-way.x, way.y)
	if ride != &"":
		await _get_on(who, atan2(-way.x, way.y))
	var look: Object = (who.get_node(^"Body") as Figure).look
	var began: int = Time.get_ticks_msec()
	var walked: float = 0.0
	var played: float = 0.0
	var before: Vector3 = _swiss()
	var turn: float = NAN
	var clouds: int = 0
	var leap: float = 0.0
	var sink: float = 0.0
	var turned: float = 0.0
	var longest: int = 0
	var tick: int = Time.get_ticks_msec()
	var simple: float = 0.0
	var others: int = 0
	var had: Array = []
	var states: Dictionary[String, int] = {}
	var photo: float = 0.0
	var first: int = stream.arrived
	var changes: int = first
	var was_away: bool = false
	var turns: float = turns_after
	var knocks: int = 0
	var most: float = seconds_most if seconds_most > 0.0 else metres / pace * 1.5
	var slow: Dictionary[String, Array] = {}
	var doing_before: String = ""
	var waits_since: int = 0
	var kept: bool = true
	var quick_before: float = 0.0
	var unseen: int = 0
	var trees: Dictionary[Vector2i, bool] = {}
	var known: Dictionary[Vector2i, String] = {}
	var trees_at: int = 0
	var worst_trees: float = 1.0
	var is_changed: bool = false
	var steps_before: int = Engine.get_physics_frames()
	var own_most: int = 0
	var trail: Array[String] = []
	var next_trace: float = 0.0
	var cost: Array[int] = _cost()
	var spent_on := PictureTime.new(get_viewport())
	var usual: Array[int] = []
	var spent_before: float = 0.0
	var trees_from := Vector3.ZERO
	var zero_before := Vector2.ZERO
	# To count a few thousand trees takes 40 to 70 ms: in a window, where pictures are timed, one would measure that.
	var counts_trees: bool = DisplayServer.get_name() == "headless"
	while walked < metres and played < most:
		# The trees around, just before the change and just after it.
		if stream.is_changed() and not is_changed and not trees.is_empty():
			var after: Dictionary[Vector2i, bool] = _trees_around(COUNTS + 20.0, 0.15)
			var stay: int = trees.keys().filter(func(one: Vector2i) -> bool: return after.has(one)).size()
			# Since the count before one has gone on: farther away nobody had looked.
			var gone_on: float = _swiss().distance_to(trees_from)
			var fresh: int = _trees_around(COUNTS - gone_on).keys().filter(func(one: Vector2i) -> bool: return not trees.has(one)).size()
			var lost: Dictionary[String, int] = {}
			for one: Vector2i in trees:
				if not after.has(one):
					lost[known[one]] = lost.get(known[one], 0) + 1
			if not lost.is_empty():
				print("      lost: %s, cells %s, between zero %s and now %s" % [lost, trees.keys().filter(func(one: Vector2i) -> bool: return not after.has(one)).slice(0, 8), zero_before, stream.land_now().zero])
			if fresh > FEW_TREES:
				var new_kinds: Dictionary[String, int] = {}
				for one: Vector2i in _trees_around(COUNTS - gone_on):
					if not trees.has(one):
						new_kinds[_kinds.get(one, "of the woods around")] = new_kinds.get(_kinds.get(one, "of the woods around"), 0) + 1
				print("      new: %s" % new_kinds)
			print("      %d trees within %.0f m before the change, %d of them stay, %d new ones; went on %.0f m since" % [trees.size(), COUNTS, stay, fresh, gone_on])
			# Of a modelled place nobody has been to nothing is known: its trees come with it.
			if TerrainShape.place == &"open":
				# Among a handful of trees one or two are many per cent: so few are printed, not judged.
				if trees.size() - stay > FEW_TREES or fresh > FEW_TREES:
					worst_trees = minf(worst_trees, minf(stay / float(trees.size()), 1.0 - fresh / float(maxi(after.size(), 1))))
			trees.clear()
		elif counts_trees and stream.doing == "wait" and Time.get_ticks_msec() - trees_at > 200:
			trees_at = Time.get_ticks_msec()
			_kinds.clear()
			trees = _trees_around(COUNTS)
			zero_before = stream.land.shape.inner.zero if stream.land.shape.inner != null else Vector2.ZERO
			known = _kinds.duplicate()
			trees_from = _swiss()
		is_changed = stream.is_changed()
		was_away = was_away or stream.state == WorldStream.State.AWAY
		if turns > 0.0 and walked > turns:
			turns = 0.0
			way = -way
			turn = NAN
			print("      %4.0f m: turned round" % walked)
		played += get_process_delta_time()
		if stream.state != WorldStream.State.HOME or had.is_empty():
			had = [who.life.left, who.get_node(^"Survival").get("dampness")]
		# A test runs with a steady hand: straight on, whatever stands there.
		who = _player()
		if who == null or Journey.is_busy():
			clouds += 1
			if clouds > 5:
				break
			await get_tree().process_frame
			continue
		var ahead := Vector3(way.x, 0.0, -way.y).normalized()
		who.get_node(^"CameraRig").set("yaw", atan2(-ahead.x, -ahead.z))
		if on_skis:
			var skis := who.other_way as AlpineSkiing
			if skis == null:
				_check(false, "still on skis, water %.1f m deep here" % stream.land_now().water_depth_at(who.global_position.x, who.global_position.z))
				break
			skis.run.yaw = atan2(-ahead.x, -ahead.z)
			skis.run.velocity = ahead * pace + Vector3.UP * skis.run.velocity.y
			skis._set_speed = who.velocity
			if _hangs(who):
				who.global_position += _way_round(who, ahead, 0.4)
				before = _swiss()
		elif ride != &"":
			if who.other_way == null:
				_check(false, "still on the way with %s" % ride)
				break
			_steer(who, atan2(-ahead.x, -ahead.z))
			_push_on(who, ahead)
			if _hangs(who):
				# A tree or a wall: back and past it, as anybody would.
				knocks += 1
				var aside: Vector3 = _way_round(who, ahead, 1.4 if _with is Vehicle else 0.6)
				trail.append("put aside by %s" % aside)
				var on: Array[Node3D] = who.other_way.carries()
				who.global_position += aside
				for one: Node3D in on:
					one.global_position += aside
				before = _swiss()
		else:
			who.led = ahead
			who.velocity = Vector3(ahead.x * pace, who.velocity.y, ahead.z * pace)
			if _hangs(who):
				# A tree or a wall: around it, as anybody would.
				who.global_position += _way_round(who, ahead, 0.4)
				before = _swiss()
		await get_tree().process_frame
		who = _player()
		if who == null:
			continue
		_each_picture(who)
		var now: Vector3 = _swiss()
		var pace_now: float = now.distance_to(before)
		# On a busy computer one picture shows several steps of the physics.
		var spent: float = maxf(get_process_delta_time(), float(Engine.get_physics_frames() - steps_before + 1) / Engine.physics_ticks_per_second)
		steps_before = Engine.get_physics_frames()
		var took: int = Time.get_ticks_msec() - tick
		longest = maxi(longest, took)
		if trace_every > 0.0 and played > next_trace:
			next_trace = played + trace_every
			print("      %4.0f m, %3.0f s of the game: %.2f over the land, on the floor %s, %.1f m/s, %s %s" % [walked, played, who.global_position.y - stream.land_now().height_at(who.global_position.x, who.global_position.z), who.is_on_floor(), who.velocity.length(), WorldStream.State.keys()[stream.state], who.other_way.get(&"state") if who.other_way != null else ""])
		if stream.doing != "wait":
			waits_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - waits_since > 15000:
			waits_since = Time.get_ticks_msec()
			var other: OtherWay = who.other_way
			print("      %4.0f m: waits long: can change %s, %.0f m inside of the next place, outside of the old one %s, %s steady %s state %s" % [walked, Going.can_change(who),
					stream.next.inside(), stream.land.shape.inner == null or stream.land.is_outside(stream._player), other, other == null or other.is_steady(), other.get(&"state") if other != null else ""])
			print("           awake %s, on the floor %s, busy %s (%s), a floor %.2f m below" % [who.is_physics_processing(), who.is_on_floor(), who.moves.busy(), Moves.Kind.keys()[who.moves.kind], who.global_position.y - (stream.land.shape as StreamShape).drawn_at(who.global_position.x, who.global_position.z) if stream.land.shape != null else 0.0])
		if took > 60:
			var where: String = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing]
			if not slow.has(where):
				slow[where] = []
			slow[where].append(took)
			var now_stands: Array[int] = _cost()
			own_most = maxi(own_most, now_stands[0] - cost[0])
			if took > 100 or now_stands[0] - cost[0] > 40:
				print("      %4.0f m: a picture of %d ms, %s, just before: %s; %d pages from disk, relief: %s; %s" % [walked, took, where, doing_before,
						now_stands[1] - cost[1], LandRelief.stage, spent_on.take()])
		else:
			usual.append(took)
		spent_on.take()
		cost = _cost()
		doing_before = stream.next.loader.doing if stream.next != null else ""
		tick = Time.get_ticks_msec()
		# Whoever falls or slides down a slope is quick, but does not leap.
		# After a long picture the drawn motion catches up one picture later.
		var further: float = pace_now - maxf(spent, spent_before) * maxf(pace * 2.0, maxf(who.velocity.length(), quick_before) * 1.3)
		quick_before = who.velocity.length()
		spent_before = spent
		if further > maxf(leap, 0.5):
			print("      %4.0f m: a leap of %.2f m, %s %s, %s" % [walked, further, WorldStream.State.keys()[stream.state], stream.doing, now - before])
			print("        " + "\n        ".join(trail.slice(-5)))
		leap = maxf(leap, further)
		walked += Vector2(now.x - before.x, now.z - before.z).length()
		before = now
		var land: TrueShape = stream.land_now()
		var trail_now: String = "%.0f m %s: %.2f over the land, v %s, at %s, floor %s" % [walked, WorldStream.State.keys()[stream.state], who.global_position.y - land.height_at(who.global_position.x, who.global_position.z), who.velocity.round(), who.global_position.round(), who.is_on_floor()]
		trail.append(trail_now)
		if trail.size() > 14:
			trail.pop_front()
		if sink < 1.0 and land.height_at(who.global_position.x, who.global_position.z) - who.global_position.y > 1.0:
			print("      into the ground:\n        " + "\n        ".join(trail))
		if stream.state != WorldStream.State.HOME and not stream.is_changed() and is_instance_valid(stream.land.far_land) and not stream.land.far_land.fits_everywhere():
			unseen += 1
		sink = maxf(sink, maxf(land.height_at(who.global_position.x, who.global_position.z), land.water_level_at(who.global_position.x, who.global_position.z) - 3.0) - who.global_position.y)
		var yaw: float = who.get_node(^"CameraRig").get("yaw")
		if not is_nan(turn):
			turned = maxf(turned, absf(angle_difference(turn, yaw)))
		turn = yaw
		if stream.state == WorldStream.State.AWAY or stream.state == WorldStream.State.COMING:
			simple += spent
		if get_tree().get_nodes_in_group(&"player").size() != 1:
			others += 1
		var name_of: String = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing]
		if not states.has(name_of) or stream.arrived != changes:
			print("      %4.0f m, %5.1f s: %s in %s, %.1f over the land" % [walked, (Time.get_ticks_msec() - began) / 1000.0, name_of, TerrainShape.place, who.global_position.y - land.height_at(who.global_position.x, who.global_position.z)])
			if stream.arrived != changes:
				states.clear()
				# Asked at once: with time everything heals and dries.
				kept = kept and absf(who.life.left - (had[0] as float)) < 0.6 and absf((who.get_node(^"Survival").get("dampness") as float) - (had[1] as float)) < 0.15
			changes = stream.arrived
			states[name_of] = 0
		if pictures_every > 0.0 and walked >= photo:
			photo += pictures_every
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute("res://.godot/walk_on")
			get_viewport().get_texture().get_image().save_png("res://.godot/walk_on/%s_%04d_%s.png" % [region, int(walked), WorldStream.State.keys()[stream.state].to_lower()])
			tick = Time.get_ticks_msec()
	for key: StringName in [&"move_forward", &"move_back", &"run"]:
		Input.action_release(key)
	if is_instance_valid(who):
		who.led = Vector3.ZERO
	if knocks > 0:
		print("      %d times round a tree or a wall" % knocks)
	print("      %.0f m in %.0f s of the game, %.0f s of it on simple land, %d changes of place" % [walked, played, simple, changes - first])
	_check(walked >= metres, "came so far")
	_check(changes - first >= needs_changes and (needs_changes > 0 or was_away), "over the end of a place")
	if arrives_in != &"":
		_check(TerrainShape.place == arrives_in, "arrived in %s" % TerrainShape.place)
	if DisplayServer.get_name() != "headless":
		_check(own_most <= most_work, "no picture takes %.0f ms of work, at most %d" % [most_work, own_most])
	_check(clouds == 0, "no cloud and no dark picture")
	_check(others == 0, "always exactly one player")
	_check(leap < most_leap, "no leap, at most %.2f m" % leap)
	_check(turned < (0.3 if on_skis or ride != &"" else 0.02), "the view never turns by itself, at most %.3f" % turned)
	_check(worst_trees > trees_stay, "the trees stay where they stand, at worst %.0f %%" % (worst_trees * 100.0))
	_check(unseen == 0, "the land around is drawn wherever one is, not in %d pictures" % unseen)
	_check(sink < 0.6, "never in the ground, at most %.2f m" % sink)
	usual.sort()
	print("      %d pictures, half of them below %d ms; load %s" % [usual.size(), usual[usual.size() / 2.0] if not usual.is_empty() else 0, FileAccess.open("/proc/loadavg", FileAccess.READ).get_line() if FileAccess.file_exists("/proc/loadavg") else "?"])
	print("      longest picture %d ms, most own work in one %d ms" % [longest, own_most])
	for where: String in slow:
		var times: Array = slow[where]
		times.sort()
		times.reverse()
		print("        %s: %d over 60 ms, the longest %s" % [where, times.size(), times.slice(0, 6)])
	print("      slow parts: %s" % [stream.next.loader.slow_parts if stream.next != null else stream.slow_parts])
	if not is_instance_valid(who) or changes == first and needs_changes > 0:
		return
	if ride != &"":
		_check(who.other_way != null and (_with == null or is_instance_valid(_with) and _with in who.other_way.carries() and _with.get_parent() == who.get_parent()), "still with the same %s" % ride)
	_check(who.gear.chosen == &"axe" and kept and (who.get_node(^"Body") as Figure).look == look, "the same weapon, hearts, wetness and clothes")
	_check(get_viewport().get_camera_3d() != null and who.is_ancestor_of(get_viewport().get_camera_3d()), "one looks through one's own eyes")
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "no errors %s" % (str(found.size()) + ": " + found[0] if not found.is_empty() else ""))


const FLIES_AT: float = 160.0

var _with: Node3D


func _get_on(who: Player, yaw: float) -> void:
	var at: Vector3 = who.global_position
	_with = null
	match ride:
		&"car":
			_with = Car.new()
		&"boat":
			_with = MotorBoat.new()
			at.y = TerrainShape.shared().water_level_at(at.x, at.z)
		&"horse":
			_with = Horse.new()
		&"sledge":
			_with = HornSledge.new()
		&"helicopter":
			_with = Helicopter.new()
			OwnHelicopter.of(who).take(_with as Aircraft)
		&"aeroplane":
			_with = Aeroplane.new()
			OwnPlane.of(who).take(_with as Aircraft)
		&"jet":
			_with = Jet.new()
			OwnJet.of(who).take(_with as Aircraft)
	if _with != null:
		who.get_parent().add_child(_with)
	if _with is Aircraft:
		_with.put_at(at + Vector3.UP * FLIES_AT, yaw)
		_with.set(&"flying", true)
		_with.set(&"turning" if ride == &"helicopter" else &"pace", 1.0 if ride == &"helicopter" else pace)
		who.go_by((_with as Vehicle).taken_by())
		await get_tree().physics_frame
		return
	if _with is Vehicle:
		(_with as Vehicle).put_at(at, yaw)
		who.go_by((_with as Vehicle).taken_by())
	elif _with is Horse:
		_with.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
		OwnHorse.of(who).adopt(_with as Horse)
		who.go_by(Riding.new(_with as Horse))
	elif _with is HornSledge:
		who.go_by(Sledging.new(_with as HornSledge))
	elif ride == &"swim" or ride == &"dive":
		var level: float = TerrainShape.shared().water_level_at(at.x, at.z)
		who.global_position.y = level - (3.0 if ride == &"dive" else 0.6)
		who.go_by(Diving.new() if ride == &"dive" else Swimmer.new())
	elif ride == &"log":
		_with = FloatLog.new()
		_with.position = at
		who.get_parent().add_child(_with)
		who.go_by(LogRide.new(_with as FloatLog))
		return
	else:
		who.go_by(Skiing.new())
	await get_tree().create_timer(1.0).timeout
	Input.action_press(&"move_forward")
	Input.action_press(&"run")


func _steer(who: Player, yaw: float) -> void:
	if _with is Vehicle:
		(_with as Vehicle)._yaw = yaw
	elif not _with is Horse:
		who.other_way.set(&"yaw", yaw)


## Whoever swims or drifts is slow, and a diver runs out of air: a test need not wait for that.
func _push_on(who: Player, ahead: Vector3) -> void:
	if _with is Aircraft:
		var over: float = _with.global_position.y - Journey.stream.land_now().height_at(_with.global_position.x, _with.global_position.z) - FLIES_AT
		if ride == &"helicopter":
			Input.action_press(&"move_forward")
		else:
			_press(&"move_forward", clampf(over / 250.0, 0.0, 0.8))
			_press(&"move_back", clampf(-over / 80.0, 0.0, 0.6))
	elif ride == &"log":
		(who.other_way as LogRide).speed = pace
	elif ride == &"swim":
		who.velocity = Vector3(ahead.x * pace, who.velocity.y, ahead.z * pace)
	elif ride == &"dive":
		(who.other_way as Diving).breath = 1.0
		var level: float = Journey.stream.land_now().water_level_at(who.global_position.x, who.global_position.z)
		who.velocity = Vector3(ahead.x * pace, clampf(level - 3.0 - who.global_position.y, -2.0, 2.0), ahead.z * pace)


func _press(key: StringName, much: float) -> void:
	if much > 0.02:
		Input.action_press(key, much)
	else:
		Input.action_release(key)


var _stuck: int = 0
## What stands in each cell that was counted last, for the eye.
var _kinds: Dictionary[Vector2i, String] = {}
var _was := Vector3.ZERO

## Milliseconds the main thread has worked, and pages the whole game had to fetch from the disk or swap.
func _cost() -> Array[int]:
	var pages: int = 0
	var file := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if file != null:
		var text: String = file.get_line()
		pages = int(text.substr(text.rfind(")") + 2).split(" ")[9])
	return [int(Ahead.own_ms()), pages]


## Where anybody would go on who has met a tree, a wall or a bank: beside it, dry, and with room.
func _way_round(who: Player, ahead: Vector3, room: float) -> Vector3:
	var land: TrueShape = Journey.stream.land_now()
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = room
	query.shape = ball
	query.collision_mask = who.collision_mask
	query.exclude = [who.get_rid()]
	if _with is CollisionObject3D:
		query.exclude += [(_with as CollisionObject3D).get_rid()]
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	for step: int in 24:
		for sign_of: float in [1.0, -1.0]:
			var off: Vector3 = side * sign_of * (1.5 + step * room) + ahead * room
			var there: Vector3 = who.global_position + off
			there.y = land.height_at(there.x, there.z) + 0.5
			query.transform = Transform3D(Basis.IDENTITY, there + Vector3.UP * (room + 0.4))
			if land.is_wet(there.x, there.z, 1.0) != _in_water() or land.normal_at(there.x, there.z).y < 0.8 or land.building_distance(there.x, there.z) < room \
					or not who.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				continue
			if _in_water():
				there.y = land.water_level_at(there.x, there.z)
			return there - who.global_position
	# Nowhere is free: a step aside, on the ground there. Let fall from above, it would count as a leap.
	var aside: Vector3 = who.global_position + side * 1.5
	aside.y = maxf(land.height_at(aside.x, aside.z), land.water_level_at(aside.x, aside.z) if _in_water() else -INF) + 0.1
	return aside - who.global_position


func _in_water() -> bool:
	return ride in [&"boat", &"swim", &"dive", &"log"]


func _hangs(who: Player) -> bool:
	var at: Vector3 = who.global_position
	_stuck = _stuck + 1 if Vector2(at.x - _was.x, at.z - _was.z).length() < 0.02 else 0
	_was = at
	if _stuck < 20:
		return false
	_stuck = 0
	return true


## For tests that look at more.
func _each_picture(_who: Player) -> void:
	pass


func _swiss() -> Vector3:
	var at: Vector3 = _player().global_position
	var here: Vector2 = Journey.stream.land_now().to_swiss(at.x, at.z)
	return Vector3(here.x, at.y, here.y)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _check(good: bool, what: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s" % ["ok  " if good else "FAIL", what])
