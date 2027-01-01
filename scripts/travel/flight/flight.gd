class_name Flight
extends Node3D
## A journey as one movement of the camera: the traveller walks off, the camera
## rises, a line is drawn over the land, and the camera sinks to where the
## traveller arrives. Meanwhile the old place goes and the new one is loaded.
##
## Sky and far land of the old place come along; under a cloud they take over
## from the place, and under a second cloud they hand over to the new one.
## Only one place exists at a time.

@export var walk_seconds: float = 0.6
@export var rise_seconds: float = 5.0
@export var sink_seconds: float = 7.0
## The line takes at least so long, however quickly the place is there.
@export var line_seconds: float = 7.0
## What loading takes, roughly; the line starts at the pace for it and then follows the truth.
@export var usual_load_seconds: float = 24.0
## From the eye to the middle of the picture, times the distance of the places, and least metres.
@export var far_share: float = 1.12
@export var least_far: float = 7000.0
@export var near_far: float = 4300.0
@export var look_down_deg: float = 42.0
@export var field_of_view: float = 50.0
## The cloud lies where the camera is so far from the ground, metres.
@export var cloud_at: float = 1700.0
## Its thickness, as a share of the way up (logarithm of the distance), and the
## part of it where nothing else is to be seen while the places change.
@export var cloud_depth: float = 0.95
@export var closed_depth: float = 0.16
## The line starts when so much of the way through the cloud lies behind.
@export var open_share: float = 0.6
## View downwards near the ground and up to the cloud, degrees.
@export var low_look_deg: float = 34.0
@export var middle_look_deg: float = 33.0
## Pleasant hours to arrive.
@export var latest_before_sunset: float = 1.0
@export var earliest_after_sunrise: float = 1.5
## Holding the interact key makes the journey so many times faster.
@export var hurry: float = 3.5
## Summer turns into winter below in so many seconds.
@export var season_seconds: float = 3.0
## A single long picture moves the camera on by no more than this, seconds. Where all pictures
## are slow it keeps up with the clock instead, up to slowest_picture.
@export var longest_step: float = 0.05
@export var slowest_picture: float = 0.4
## The weather counts the camera as no higher than this, metres.
@export var highest_eye: float = 1500.0

## Nearer than this no line is drawn, metres.
const NO_LINE: float = 500.0
const EDGE: float = 3.0      ## metres from the eye to the player at both ends, roughly
const BLEND: float = 45.0    ## below this distance the camera of the player takes part

signal arrived

## Hour of arrival, below 0 = as long as the way takes.
## Did the time of day run before the journey? Whoever stopped it finds it stopped.
var _time_ran: bool = true
var arrive_hour: float = -1.0

## For tests and pictures: 0 walking, 1 rising, 2 above, 3 sinking.
var stage: int = 0
var loader := PlaceLoader.new()
## Longest frame of each stage, milliseconds.
var longest := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

var _camera := Camera3D.new()
var _line := FlightLine.new()
var _head := MeshInstance3D.new()
var _head_material := ShaderMaterial.new()
var _cloud := MeshInstance3D.new()
var _cloud_material := ShaderMaterial.new()
var _signs := FlightSigns.new()
var _clouds := FlightClouds.new()
## The way between eye and player that keeps free of crowns and roofs: turned aside, and down, radians.
var _aside: float = 0.0
var _down: float = 0.6
var _yaw_place: float = 0.0
var _trip := Trip.new()
var _year_from: int = 0
var _year: Label = Ink.over_picture(Ink.label("", 92, Ink.PAPER, &"title"))
var _has_line: bool = true
## Things that lie on the land; moves when the zero point does.
var _on_land := Node3D.new()
var _towns: Node3D
var _sky: Node3D
var _far_land: FarLand

var _hidden: Array[CanvasLayer] = []

var _old: Node3D
var _player: Player
var _land: SwissLand
var _route := PackedVector2Array()
var _zero := Vector2.ZERO
var _start := Vector3.ZERO
var _goal := Vector3.ZERO
var _seconds: float = 0.0
## 0-1: way up, share of the line, way down.
var _lift: float = 0.0
var _grown: float = 0.0
var _sunk: float = 0.0
var _is_flying: bool = false
var _is_prepared: bool = false
var _ready_below: bool = false
var _far: float = 10000.0
var _yaw_start: float = 0.0
var _yaw_above: float = 0.0
var _yaw_goal: float = 0.0
var _pitch_start: float = 0.0
var _pitch_goal: float = -0.08
var _leaves_at: float = 0.0
var _takes_hours: float = 0.0
var _last_tick: int = 0
## What one picture takes lately, seconds.
var _usual_delta: float = 0.0
## Tasks on other cores, and what is to be done with what they made.
var _far_tasks: Dictionary[int, Callable] = {}
var _awaits_big_map: bool = false
## For tests: milliseconds of the clock from the beginning of the journey to each step.
var clock: Dictionary[StringName, int] = {}
var _began: int = Time.get_ticks_msec()


## Is there a place to rise from?
static func can_start(tree: SceneTree) -> bool:
	return tree.current_scene != null and tree.current_scene.has_node(^"Player") and tree.current_scene.has_node(^"Sky") and TerrainShape.shared() is TrueShape


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100   # after the player's camera
	add_child(loader)
	add_child(_camera)
	add_child(_on_land)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_cloud_material.shader = preload("res://shaders/flight_cloud.gdshader")
	_cloud_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_cloud_material.render_priority = 100
	_head_material.shader = preload("res://shaders/flight_head.gdshader")
	_head_material.render_priority = 21
	for pair: Array in [[_cloud, _cloud_material, self], [_head, _head_material, _on_land]]:
		var node: MeshInstance3D = pair[0]
		node.mesh = quad
		node.material_override = pair[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 16000.0
		node.visible = false
		(pair[2] as Node).add_child(node)
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.add_child(_signs)
	_year.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_year.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_year.offset_top = -190.0
	_year.visible = false
	layer.add_child(_year)
	add_child(layer)


## Returns when the player has control again, false if the place could not be opened.
func fly(trip: Trip, scene: String) -> bool:
	_trip = trip
	arrive_hour = trip.hour
	_year_from = WorldTime.year
	var id: StringName = trip.to
	var point: Vector2 = trip.point
	var shape: TrueShape = TerrainShape.shared()
	_old = get_tree().current_scene
	_land = SwissLand.big_now()
	if _land == null:
		_land = shape.land
	_zero = shape.zero
	_player = _old.get_node(^"Player")
	_is_flying = true
	_start = _player.global_position
	_yaw_start = _player.get_node(^"CameraRig").get(&"yaw")
	_pitch_start = _eye_of(_player).global_rotation.x
	_leaves_at = DayClock.hours
	_last_tick = Time.get_ticks_usec()
	_hide_words(_old)
	Prompt.visible = false
	_old.get_node(^"Sky").connect(&"clouds_painted", _paint_cloud)
	LandRelief.softly = true
	Weather.highest_eye = maxf(highest_eye, _start.y + 100.0)
	note(&"asked")
	loader.fetch(scene)
	var region: Dictionary = Regions.find(id)
	var middle: Vector2 = region.middle if not region.is_empty() else point
	var goal: Vector2 = point if point != Vector2.INF else middle + WayFinder.arrival_of(id, TerrainShape.place)
	_set_goal(goal)
	# Whoever rides, sits or drives a boat stays there and gets small.
	if _player.is_walking():
		_player.led = _way_off()
	var from: Vector2 = shape.to_swiss(_start.x, _start.z)
	_has_line = from.distance_to(goal) > NO_LINE
	_route = WayFinder.between(_land, from, goal) if _has_line else PackedVector2Array([from, goal + Vector2(1.0, 0.0)])
	note(&"way")
	_line.lay(_land, _route, _zero)
	_takes_hours = _pleasant(WayFinder.hours_on_foot(_land, _route)) if _has_line or arrive_hour >= 0.0 else 0.0
	_line.grow_to(0.0, 0.0)
	_on_land.add_child(_line)
	note(&"line")
	# Nobody waits for the rest: it comes while the camera rises.
	_is_prepared = true
	_begin_far_things(shape)
	while stage < 1:
		await get_tree().process_frame
	await get_tree().process_frame
	_signs.set_up(_land, _route, _zero)
	await get_tree().process_frame
	_on_land.add_child(_clouds)
	_clouds.scatter(_start.lerp(_goal, 0.55), _far, _line.points)
	note(&"signs")
	# From inside the cloud on nobody sees the old place any more.
	while _sky == null:
		await get_tree().process_frame
	await loader.take_down(_old)
	# They read land and year of the start.
	while _awaits_big_map or not _far_tasks.is_empty():
		await get_tree().process_frame
	await Journey.stream.clear_up()
	TerrainShape.between = null
	Prompt.clear()
	_move_zero(middle)
	Journey.came_from = TerrainShape.place
	var colours: Vector4 = Season.SHARES[Season.current]
	trip.change_time()
	_turn_season(colours)
	trip.choose_land()
	await loader.build(id)
	if loader.place == null:
		return false
	_move_zero((TerrainShape.shared() as TrueShape).zero)
	if trip.year != _year_from:
		_change_land()
	_hidden.clear()
	await loader.put_up(_before)
	_hide_words(loader.place)
	_ready_below = true
	await arrived
	return true


## The towns to be seen from above and, where a place has only a small square of its own, the big map: on
## other cores, and in the picture as soon as they are ready.
func _begin_far_things(shape: TrueShape) -> void:
	_towns = preload("res://scripts/land/far_towns.gd").new()
	_towns.set(&"shape", shape)
	_towns.set(&"leaves_place_out", false)
	_towns.set(&"bends", false)
	_towns.set(&"larger", 1.7)
	_towns.set(&"farthest", 90000.0)
	_far_tasks[Ahead.add(Ahead.build.bind(_towns), true, "towns of the journey")] = func() -> void:
		_towns.visible = _sky != null
		_on_land.add_child(_towns)
		note(&"towns")
	if not _land.is_big_map():
		_awaits_big_map = true
		SwissLand.warm_up(true)


## The same way on the finer heights.
func _lay_on_big_map(big: SwissLand) -> void:
	var line := FlightLine.new()
	_far_tasks[Ahead.add(line.lay.bind(big, _route, _zero), true, "line on the big map")] = func() -> void:
		_land = big
		_line.take_over(line)
		line.free()
		if _far_land != null:
			_far_land.use_land(_land)
		note(&"big_map")


func _take_far_things() -> void:
	if _awaits_big_map and SwissLand.big_now() != null:
		_awaits_big_map = false
		_lay_on_big_map(SwissLand.big_now())
	for task: int in _far_tasks.keys():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			var put_up: Callable = _far_tasks[task]
			_far_tasks.erase(task)
			put_up.call()


func _exit_tree() -> void:
	for task: int in _far_tasks:
		Ahead.wait_for(task)
	_far_tasks.clear()
	if _towns != null and _towns.get_parent() == null:
		_towns.free()


func _before(part: Node) -> void:
	_hide_words.call_deferred(part)
	if part.name != &"Player":
		return
	_player = part as Player
	loader.place.call(&"greet", _player)
	_yaw_goal = _player.rotation.y
	_eye_of(_player).current = false
	_camera.make_current.call_deferred()


func note(step: StringName) -> void:
	if not clock.has(step):
		clock[step] = Time.get_ticks_msec() - _began


static func _eye_of(player: Node) -> Camera3D:
	return player.get_node(^"CameraRig").find_children("*", "Camera3D", true, false)[0]


## The land below changes its colours slowly.
func _turn_season(from: Vector4) -> void:
	var to: Vector4 = Season.SHARES[Season.current]
	if from != to:
		create_tween().tween_method(func(now: Vector4) -> void: RenderingServer.global_shader_parameter_set(&"season", now), from, to, season_seconds)


## Lakes, towns and names as they are in the new year.
func _change_land() -> void:
	var now: SwissLand = (TerrainShape.shared() as TrueShape).land
	if now.is_big_map():
		_land = now
		_far_land.use_land(now)
	_signs.set_up(_land, _route, _zero)
	var fresh: Node3D = preload("res://scripts/land/far_towns.gd").new()
	for id: StringName in [&"leaves_place_out", &"bends", &"larger", &"farthest"]:
		fresh.set(id, _towns.get(id))
	# It is built around the zero point of now, the rest around the one of the start.
	fresh.position = -_on_land.position
	_towns.queue_free()
	_towns = fresh
	_on_land.add_child(fresh)


func _set_goal(goal: Vector2) -> void:
	_goal = Vector3(goal.x - _zero.x, _land.height_at(goal.x, goal.y) - TrueShape.SEA_LEVEL_OF_ZERO, _zero.y - goal.y)
	var way := Vector2(_goal.x - _start.x, _goal.z - _start.z)
	# Neighbours are reached low over the land.
	_far = maxf(way.length() * far_share, lerpf(near_far, least_far, smoothstep(1500.0, 6000.0, way.length())))
	var towards: float = atan2(-way.x, -way.y)
	# Between where one looks already and where one goes.
	_yaw_above = towards + clampf(angle_difference(towards, _yaw_start), -0.55, 0.55)


## The first steps go towards the goal, where the ground is open and dry.
func _way_off() -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	var towards := Vector3(_goal.x - _start.x, 0.0, _goal.z - _start.z).normalized()
	var best: Vector3 = towards
	var least: float = INF
	var query := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, _player.collision_mask, [_player.get_rid()])
	for k: int in range(-6, 7):
		var way: Vector3 = towards.rotated(Vector3.UP, k * 0.42)
		var cost: float = absf(k) * 0.35
		query.from = _start + Vector3.UP * 0.9
		query.to = query.from + way * 6.0
		if not _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			cost += 8.0
		for far: float in [2.0, 4.0, 6.0]:
			var at: Vector3 = _start + way * far
			cost += shape.trodden_distance(at.x, at.z) * 0.25 + (6.0 if shape.is_wet(at.x, at.z) else 0.0)
		if cost < least:
			least = cost
			best = way
	return best * 0.75


## Nobody arrives in the dark: they walk a little faster or sleep on the way.
func _pleasant(hours: float) -> float:
	if arrive_hour >= 0.0:
		return fposmod(arrive_hour - _leaves_at, 24.0)
	var latest: float = DayClock.sunset() - latest_before_sunset
	var arrives: float = _leaves_at + hours
	if arrives <= latest and arrives >= DayClock.sunrise() + earliest_after_sunrise:
		return hours
	if arrives > latest and _leaves_at < latest - 2.0 and _leaves_at > DayClock.sunrise() - 1.0:
		return latest - _leaves_at
	return fposmod(DayClock.sunrise() + earliest_after_sunrise - _leaves_at, 24.0)


func _process(delta: float) -> void:
	# Not "_player == null": that is also true once the old place is taken down with its traveller, and the
	# camera then stood in the cloud until the new place was there, a minute and more.
	if not _is_flying:
		return
	var now: int = Time.get_ticks_usec()
	longest[stage] = maxf(longest[stage], (now - _last_tick) / 1000.0)
	_last_tick = now
	_take_far_things()
	# A single long frame must not make the camera jump; the line may catch up. But on a busy computer five
	# seconds once became forty, because every frame was long.
	_usual_delta = lerpf(_usual_delta, minf(delta, slowest_picture), 0.2)
	var line_delta: float = minf(delta, 0.3)
	delta = minf(delta, maxf(longest_step, _usual_delta * 1.2))
	# Holding the key hurries everything that need not wait for loading.
	if Input.is_action_pressed(&"interact") and _seconds > 0.8:
		delta *= hurry
		line_delta *= hurry
	_seconds += delta
	match stage:
		0:
			if _seconds >= walk_seconds and _is_prepared:
				stage = 1
				note(&"rises")
				_find_free_way(_yaw_start)
				_camera.global_transform = _eye_of(_player).global_transform
				_camera.far = 900000.0
				_camera.make_current()
		1:
			_lift = minf(_lift + delta / rise_seconds, 1.0)
			if _sky == null:
				_start = _player.global_position
				if _distance() > cloud_at:
					_leave_place()
			elif _is_open_above():
				# The last seconds of the rise are slow: whoever sees the country sees the line move.
				_grow(line_delta)
			if _lift >= 1.0:
				stage = 2
		2:
			_grow(line_delta)
			if _grown >= 1.0 and _ready_below:
				stage = 3
				_goal = _player.global_position
				_find_free_way(_yaw_goal)
				_look_into_place()
		3:
			var waits: bool = _distance() < 60.0 and not loader.is_awake
			_sunk = minf(_sunk + (0.0 if waits else delta / sink_seconds), 1.0)
			if _sky != null and _distance() < cloud_at:
				_enter_place()
			if _sky == null and _distance() < 12.0:
				_player.led = _last_steps(Vector3(-sin(_yaw_goal), 0.0, -cos(_yaw_goal)))
			if _sunk >= 1.0:
				_hand_over()
				return
	if stage > 0:
		_place_camera()
		if not _camera.current:
			_camera.make_current()


## The first cloud lies behind and the country below.
func _is_open_above() -> bool:
	return log(_distance() / cloud_at) > cloud_depth * open_share


## How far the eye is from what it looks at, metres; grows and shrinks by equal shares.
func _distance() -> float:
	if stage == 3:
		return exp(lerpf(log(_far * 0.94), log(EDGE), _ease(_sunk)))
	return exp(lerpf(log(EDGE), log(_far), _ease(_lift))) * lerpf(1.0, 0.94, smoothstep(0.0, 1.0, _grown))


static func _ease(t: float) -> float:
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _place_camera() -> void:
	var distance: float = _distance()
	var high: float = clampf((distance - EDGE) / (_far - EDGE), 0.0, 1.0)
	var above: Vector3 = _start.lerp(_goal, lerpf(0.46, 0.58, smoothstep(0.0, 1.0, _grown)))
	var end: Vector3 = _start
	if stage == 3:
		end = _player.global_position if _sky == null else _goal
		if _sky == null:
			# A walk or a bench may have taken the traveller and the view by now.
			_yaw_goal = _eye_of(_player).global_rotation.y
			_pitch_goal = _eye_of(_player).global_rotation.x
		high = minf(high / 0.94, 1.0)
	var focus: Vector3 = (end + Vector3.UP * 1.6).lerp(above, high)
	# Backwards and up where the air is free, so that the traveller stays in the picture.
	var climb: float = log(distance / EDGE) / log(_far / EDGE)
	var away: float = log(distance)
	var steep: float = lerpf(-_down, -deg_to_rad(middle_look_deg), smoothstep(log(45.0), log(400.0), away))
	steep = lerpf(steep, -deg_to_rad(look_down_deg), smoothstep(log(900.0), log(_far), away))
	var pitch: float = lerpf(_pitch_goal if stage == 3 else _pitch_start, steep, smoothstep(log(EDGE), log(14.0), away))
	var drift: float = 0.05 * _grown * smoothstep(0.8, 1.0, climb)
	var near_yaw: float = _yaw_goal if stage == 3 else _yaw_start
	if stage == 3:
		near_yaw = lerp_angle(near_yaw, _yaw_place, smoothstep(log(60.0), log(260.0), away))
	var yaw: float = lerp_angle(near_yaw, _yaw_above, smoothstep(log(260.0 if stage == 3 else 60.0), log(_far * 0.7), away)) + drift
	yaw += _aside * smoothstep(log(EDGE), log(14.0), away) * smoothstep(log(500.0), log(60.0), away)
	var turn := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var at := Transform3D(turn, focus + turn.z * distance)
	at.origin.y = maxf(at.origin.y, _ground(at.origin) + minf(distance * 0.25, 60.0))
	var fov: float = lerpf(68.0, field_of_view, smoothstep(0.25, 0.9, climb))
	if distance < BLEND and is_instance_valid(_player):
		var share: float = smoothstep(BLEND, EDGE * 1.2, distance)
		var eye: Camera3D = _eye_of(_player)
		at = at.interpolate_with(eye.global_transform, share)
		fov = lerpf(fov, eye.fov, share)
	_camera.global_transform = at
	_camera.fov = fov
	_camera.near = clampf(distance * 0.01, 0.05, 40.0)
	_show_signs(distance)
	_blow_cloud(distance)


func _ground(at: Vector3) -> float:
	return _land.height_at(_zero.x + at.x, _zero.y - at.z) - TrueShape.SEA_LEVEL_OF_ZERO


func _show_signs(distance: float) -> void:
	var seen: float = smoothstep(cloud_at * 1.3, minf(cloud_at * 3.0, _far * 0.9), distance)
	if _sky == null:
		seen = 0.0
	_show_year(seen)
	_line.grow_to(_grown, seen if _has_line else 0.0)
	_head.visible = seen > 0.01 and _grown > 0.0 and _has_line
	_head.position = _line.point_at(_grown)
	_head_material.set_shader_parameter(&"strength", seen)
	_signs.follow(_camera, seen, get_process_delta_time())
	if _far_land != null:
		_far_land.shade(_clouds.drift(get_process_delta_time(), _camera, smoothstep(cloud_at * 1.15, cloud_at * 2.6, distance), _must_be_seen()))


## The years roll by, slowly at first and at the end.
func _show_year(seen: float) -> void:
	_year.visible = _trip.year != _year_from and seen > 0.01
	_year.text = str(roundi(lerpf(_year_from, _trip.year, smoothstep(0.06, 0.88, _grown))))
	_year.modulate.a = seen


## Names, the line and its head, on the screen.
func _must_be_seen() -> Array[Rect2]:
	var kept: Array[Rect2] = _signs.taken.duplicate()
	for i: int in range(0, _line.points.size(), 6):
		var at: Vector3 = _on_land.position + _line.points[i]
		if not _camera.is_position_behind(at):
			kept.append(Rect2(_camera.unproject_position(at), Vector2.ZERO).grow(12.0))
	return kept


## Coming down one sees the middle of the place behind the traveller.
func _look_into_place() -> void:
	_yaw_place = _yaw_goal
	var middle := Vector2(-_goal.x, -_goal.z)
	if middle.length() > 60.0:
		_yaw_place = _yaw_goal + clampf(angle_difference(_yaw_goal, atan2(-middle.x, -middle.y)), -1.3, 1.3)


## Tries ways backwards and up from the player and takes the one with the fewest
## crowns and roofs in it.
func _find_free_way(yaw: float) -> void:
	var from: Vector3 = _player.global_position + Vector3.UP * 1.6
	var shape: TerrainShape = TerrainShape.shared()
	var trees: Array[StandingTrees.One] = StandingTrees.around(from, 75.0)
	var least: float = INF
	for aside: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95]:
		for down_deg: float in [low_look_deg, 44.0, 55.0, 66.0]:
			var back := Vector3(sin(yaw + aside) * cos(deg_to_rad(down_deg)), sin(deg_to_rad(down_deg)), cos(yaw + aside) * cos(deg_to_rad(down_deg)))
			var cost: float = absf(aside) * 1.6 + maxf(down_deg - low_look_deg, 0.0) * 0.07
			for step: int in 20:
				var at: Vector3 = from + back * (4.0 + step * 3.2)
				if shape.building_distance(at.x, at.z) < 2.5 and at.y < shape.height_at(at.x, at.z) + 15.0:
					cost += 3.0
				for tree: StandingTrees.One in trees:
					var foot: Vector3 = tree.foot()
					var tall: float = tree.height()
					var reach: float = 1.2 + tall * 0.2
					if at.y > foot.y + tall * 0.15 and at.y < foot.y + tall + 1.0 and Vector2(at.x - foot.x, at.z - foot.z).length_squared() < reach * reach:
						cost += 1.0
			if cost < least:
				least = cost
				_aside = aside
				_down = deg_to_rad(down_deg)


func _blow_cloud(distance: float) -> void:
	var off: float = log(distance / cloud_at)
	var thick: float = smoothstep(cloud_depth, 0.0, absf(off))
	_cloud.visible = thick > 0.01
	_cloud_material.set_shader_parameter(&"thick", thick)
	_cloud_material.set_shader_parameter(&"closed", smoothstep(closed_depth, closed_depth * 0.35, absf(off)))
	_cloud_material.set_shader_parameter(&"way", (-off if stage == 3 else off) * 1.1 + 5.0 + _seconds * 0.05)


## The line keeps just behind what has been loaded, and never stands still.
func _grow(delta: float) -> void:
	note(&"line_moves")
	var pace: float
	if _ready_below:
		# Home quickly, but never quicker than a line can be followed.
		pace = maxf(1.0 / line_seconds, (1.0 - _grown) / 2.0)
	else:
		pace = (1.0 - _grown) / maxf(usual_load_seconds * (1.0 - loader.share), 4.0)
		pace = minf(pace, 1.0 / line_seconds) * smoothstep(1.0, 0.80, _grown)
		pace = maxf(pace, 0.002 if _grown < 0.96 else 0.0)
	_grown = minf(_grown + pace * delta, 1.0)
	var now: float = _leaves_at + _takes_hours * _grown
	if now >= 24.0:
		# Midnight has passed.
		_leaves_at -= 24.0
		now -= 24.0
		Season.next_day()
	DayClock.set_hours(now)


## Lands walking, but not into water and not over an edge.
func _last_steps(way: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for ahead: float in [0.8, 1.6]:
		var at: Vector3 = _player.global_position + way * ahead
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.7)
		ray.exclude = [_player.get_rid()]
		var ground: Dictionary = space.intersect_ray(ray)
		if ground.is_empty() or ground.position.y < TerrainShape.shared().water_level_at(at.x, at.z):
			return Vector3.ZERO
	return way * 0.6


## Under the first cloud: sky and far land go on alone.
func _leave_place() -> void:
	_player.led = Vector3.ZERO
	_time_ran = DayClock.running
	DayClock.running = false
	_sky = _old.get_node(^"Sky")
	_far_land = _old.find_children("*", "FarLand", true, false)[0]
	_sky.reparent(self)
	_sky.set(&"aloft", true)
	_far_land.reparent(self)
	_far_land.fill_middle()
	_far_land.go_aloft()
	if _land.is_big_map() and not (TerrainShape.shared() as TrueShape).land.is_big_map():
		_far_land.use_land(_land)
	# Up here only the clouds that one sees throw shadows.
	var shadow: Node = _sky.get_node(^"MountainShadow")
	shadow.set(&"cloud_strength", 0.0)
	(shadow.get(&"_wide") as Node).set(&"cloud_strength", 0.0)
	_towns.visible = true
	note(&"in_the_cloud")
	_old.visible = false
	_old.process_mode = Node.PROCESS_MODE_DISABLED


func _paint_cloud(light: Vector3, shadow: Vector3) -> void:
	_cloud_material.set_shader_parameter(&"bright", light)
	_cloud_material.set_shader_parameter(&"shade", light.lerp(shadow, 0.55))
	_clouds.paint(light, shadow)


## Everything up here follows when x = 0, z = 0 becomes another point.
func _move_zero(zero: Vector2) -> void:
	if zero == _zero:
		return
	var by := Vector3(_zero.x - zero.x, 0.0, zero.y - _zero.y)
	_zero = zero
	_far_land.move_zero(zero)
	_far_land.follow(Vector3.ZERO)
	_sky.get_node(^"MountainShadow").call(&"move_zero", zero, maxf(60000.0, _far * 1.8))
	_on_land.position += by
	_signs.shift(by)
	_start += by
	_goal += by
	_place_camera()


## Words and signs of a place do not belong into the picture up here.
func _hide_words(place: Node) -> void:
	for layer: Node in place.find_children("*", "CanvasLayer", true, false):
		if (layer as CanvasLayer).visible:
			(layer as CanvasLayer).visible = false
			_hidden.append(layer)


## Under the second cloud: the new place takes over.
func _enter_place() -> void:
	_far_land.free()
	_sky.free()
	_sky = null
	_on_land.visible = false
	loader.show_up()
	loader.place.get_node(^"Sky").connect(&"clouds_painted", _paint_cloud)
	DayClock.running = _time_ran
	Journey.begin_card(loader.place)
	loader.wake()


func _hand_over() -> void:
	_player.led = Vector3.ZERO
	_eye_of(_player).make_current()
	for layer: CanvasLayer in _hidden:
		layer.visible = true
	Prompt.visible = true
	Weather.highest_eye = INF
	LandRelief.softly = false
	set_process(false)
	arrived.emit()
