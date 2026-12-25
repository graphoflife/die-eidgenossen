class_name WorldStream
extends Node
## Flying without a stop, see docs/STREAMING.md. Whoever flies out of a place
## takes sky and far land along; the place goes, squares of simple woods come and
## go around the flier, and where one gets slow and low the place below is built
## on other cores and takes over. Hangs below Journey; the place asks it first
## when somebody flies over the end of its square.

enum State {
	HOME,     ## a place stands and one is in it
	LEAVING,  ## the old place still stands, the flier is outside
	AWAY,     ## only far land and squares
	COMING,   ## the next place is being built
}

## Slower than this and lower than that a place is opened below, m/s and metres.
@export var slow: float = 45.0
@export var low: float = 450.0
@export var must_last: float = 0.35
## The old place goes when the flier is so far from its border, metres.
@export var leaves_after: float = 250.0
## Main thread per frame for taking away and putting up, milliseconds.
@export var budget_ms: float = 3.0
## The next place is laid around where the flier will be then, seconds.
@export var ahead_seconds: float = 2.0

## Zero follows the flier when it is so far away, metres: far from it numbers get coarse.
@export var zero_after: float = 20000.0
## The fine square of a place melts into the big map within so many seconds, twice.
@export var melt_seconds: float = 1.2
## The towns of the old place stay at most so long until the new ones stand, seconds.
@export var towns_wait: float = 12.0
## Before the end of all heights a flier gets slower within so many metres and turns back.
@export var end_soft: float = 4000.0
@export var end_hard: float = 1200.0
## How far mountains throw their shadows once zero has moved, half the side of their map in metres.
@export var shadows_reach: float = 60000.0

## Light of the night sky on land and woods below a flier; 0 = black in the shadow of the moon.
@export var night_fill: float = 1.6
## The land seen while flying melts into the real place in this time.
@export var picture_seconds: float = 0.8

## These of the old place fly along.
const KEPT: Array[String] = ["Sky", "Player", "Rain", "Snowfall", "Soundscape", "DebugPanel", "World"]

## Off, flying goes on from square to square with a pause each time. Box in the F1 menu.
var is_on: bool = true

var state: State = State.HOME
## So often a place has come in, for tests.
var arrived: int = 0
## What happens just now, for tests.
var doing: String = ""
## Parts of the last place that took more than budget_ms on the main thread: [name, ms, of them own work].
var slow_parts: Array = []
## The stream's own work on the main thread, milliseconds: in the last frame and the longest since reset, for tests.
var spent_ms: float = 0.0
var measures: bool = false
var longest_ms: float = 0.0
## Which part of the stream took how long in the longest frame.
var longest_parts: Dictionary[String, float] = {}
## So often zero has moved, for tests.
var moved_zero: int = 0

var _place: Node3D
var _player: Player
var _far_land: FarLand
var _towns: Node3D
var _wide_towns: StreamTowns
var _relief: StreamRelief
## The big map, for places that have only a small square of their own; read on another core.
var _big: SwissLand
var _reading: int = -1
var _squares: StreamSquares
var _shape: StreamShape
var _slow_for: float = 0.0
## The end of the country slows the flier down: that is no wish to land.
var _held: bool = false
var _parts: Dictionary[String, float] = {}
var _tick: float = 0.0
var _loader: PlaceLoader


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func is_away() -> bool:
	return state != State.HOME


## Somebody begins to fly: what a start from here needs is read ahead.
func prepare() -> void:
	var home := TerrainShape.shared() as TrueShape
	if is_on and home != null and not home.land.is_big_map() and _big == null and _reading < 0:
		_reading = Ahead.add(func() -> void: _big = SwissLand.new(), false, "the big map")


## The big map, null while it is still being read.
func _big_map(home: TrueShape) -> SwissLand:
	if home.land.is_big_map():
		return home.land
	prepare()
	if _reading >= 0:
		if not WorkerThreadPool.is_task_completed(_reading):
			return null
		WorkerThreadPool.wait_for_task_completion(_reading)
		_reading = -1
	return _big


func _exit_tree() -> void:
	if _reading >= 0:
		Ahead.wait_for(_reading)


## Who flies towards the end of all heights is held back softly.
func hold_back(at: Vector3, flight: Vector3) -> Vector3:
	var shape := TerrainShape.shared() as TrueShape
	_held = false
	if state == State.HOME or shape == null:
		return flight
	var asked: Vector3 = flight
	var here: Vector2 = shape.to_swiss(at.x, at.z)
	var last: Vector2 = SwissLand.WIDE_CORNER + Vector2(SwissLand.WIDE.get_width(), -SwissLand.WIDE.get_height()) * SwissLand.WIDE_STEP
	var room := Vector4(here.x - SwissLand.WIDE_CORNER.x, last.x - here.x, SwissLand.WIDE_CORNER.y - here.y, here.y - last.y)
	if flight.x < 0.0:
		flight.x *= smoothstep(end_hard, end_soft, room.x)
	else:
		flight.x *= smoothstep(end_hard, end_soft, room.y)
	# z counts southwards.
	if flight.z < 0.0:
		flight.z *= smoothstep(end_hard, end_soft, room.z)
	else:
		flight.z *= smoothstep(end_hard, end_soft, room.w)
	_held = flight.distance_to(asked) > 0.05
	return flight


## False if this cannot be done here, then the old way has to serve.
func leave() -> bool:
	if state != State.HOME:
		return true
	if not is_on:
		return false
	var home := TerrainShape.shared() as TrueShape
	_place = get_tree().current_scene as Node3D
	if home == null or _place == null or not _place.has_node(^"World/Terrain"):
		return false
	var big: SwissLand = _big_map(home)
	if big == null:
		# One flies on over the far land and asks again in a moment.
		return true
	_player = _place.get_node(^"Player")
	_far_land = _place.find_children("*", "FarLand", true, false)[0]
	_shape = StreamShape.around(home.zero, big)
	_shape.inner = home
	TerrainShape.between = _shape
	_far_land.reparent(_place)
	_far_land.close_hole()
	_far_land.material().set_shader_parameter(&"smooth_wide", 1.0)
	_fill_night(night_fill)
	if big != home.land:
		_far_land.change_land(big, melt_seconds)
	_towns = _place.get_node_or_null(^"World/FarTowns")
	if _towns != null:
		_towns.reparent(_place)
	_squares = StreamSquares.new(StreamShape.around(home.zero, big))
	# The woods of the place reach some way over its end.
	_squares.hole = home.half + 790.0 + StreamSquares.SIDE * 0.5
	_place.add_child(_squares)
	_relief = StreamRelief.new(_far_land)
	_place.add_child(_relief)
	state = State.LEAVING
	set_process(true)
	return true


## A journey begins: nothing may be half done. The old place stays a place with
## Sky, Player and FarLand, which is all a Flight needs.
func settle() -> void:
	while state == State.COMING or state == State.LEAVING:
		await get_tree().process_frame
	if state == State.AWAY:
		state = State.HOME
		set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if not measures:
		_go_along(delta)
		return
	# By the clock it counts waiting for a busy computer, by the core also what came just before: the smaller one is true.
	var began: int = Time.get_ticks_usec()
	var worked: float = Ahead.own_ms()
	_go_along(delta)
	spent_ms = minf((Time.get_ticks_usec() - began) / 1000.0, Ahead.own_ms() - worked)
	if spent_ms > longest_ms:
		longest_ms = spent_ms
		longest_parts = _parts.duplicate()
	_parts.clear()


## Fades the light of the night sky in or out.
func _fill_night(to: float) -> void:
	var land: ShaderMaterial = _far_land.material()
	var from: Variant = land.get_shader_parameter(&"night_fill")
	var fade: Tween = _far_land.create_tween()
	fade.tween_method(func(share: float) -> void:
		land.set_shader_parameter(&"night_fill", share)
		if is_instance_valid(_squares):
			_squares.fill_night(share * 0.6), from if from is float else 0.0, to, 2.0)


func _mark(part: String) -> void:
	if not measures:
		return
	var now: float = Time.get_ticks_usec() / 1000.0
	if part != "":
		_parts[part] = now - _tick
	_tick = now


func _go_along(delta: float) -> void:
	_mark("")
	var at: Vector3 = _player.global_position
	_far_land.follow(at)
	_mark("far land")
	_squares.follow(at, _player.velocity)
	_mark("squares")
	_relief.follow(at, _player.velocity)
	_mark("relief")
	if is_instance_valid(_wide_towns):
		_wide_towns.follow(at, _player.velocity, delta)
		_mark("towns")
	if state == State.LEAVING and doing == "":
		if maxf(absf(at.x), absf(at.z)) > _shape.inner.half + leaves_after and _squares.is_complete():
			_let_go()
		elif maxf(absf(at.x), absf(at.z)) < _shape.inner.half - 60.0:
			_turn_back()
	elif state == State.AWAY and doing == "":
		if maxf(absf(at.x), absf(at.z)) > zero_after:
			_follow_with_zero(at)
			_mark("zero")
			return
		var over: float = at.y - _shape.height_at(at.x, at.z)
		_slow_for = _slow_for + delta if over < low and (_player.velocity.length() < slow and not _held or _wants_down()) else 0.0
		if _slow_for > must_last:
			_come_down()


func _wants_down() -> bool:
	return _player.other_way is Flying and (_player.other_way as Flying).sinks


## Came back before the place was gone.
func _turn_back() -> void:
	TerrainShape.between = null
	_squares.queue_free()
	_relief.queue_free()
	_far_land.follow(Vector3.ZERO)
	_far_land.material().set_shader_parameter(&"smooth_wide", 0.0)
	_fill_night(0.0)
	var home := TerrainShape.shared() as TrueShape
	if home.land != _far_land.land():
		_far_land.change_land(home.land, melt_seconds)
	var world: Node = _place.get_node(^"World")
	_far_land.reparent(world.get_node(^"Terrain"))
	if _towns != null:
		_towns.reparent(world)
	state = State.HOME
	set_process(false)


## The old place goes, a few parts per frame.
func _let_go() -> void:
	doing = "let go"
	var world: Node3D = _place.get_node(^"World")
	world.visible = false
	world.process_mode = Node.PROCESS_MODE_DISABLED
	_far_land.fill_middle()
	_far_land.leave_water()
	_far_land.forget_place()
	_squares.fill_hole()
	_shape.inner = null
	var parts: Array[Node] = []
	for child: Node in _place.get_children():
		if not String(child.name) in KEPT and child != _far_land and child != _towns and child != _squares and child != _relief and not child is OtherWay:
			parts.append(child)
	for child: Node in world.get_children():
		parts.append(child)
	for part: Node in parts:
		await _take_away(part)
	_renew_towns()
	doing = ""
	state = State.AWAY


func _take_away(part: Node) -> void:
	if not is_instance_valid(part):
		return
	part.process_mode = Node.PROCESS_MODE_DISABLED
	if part is Node3D:
		(part as Node3D).visible = false
	var loader := PlaceLoader.new()
	add_child(loader)
	loader.budget_ms = budget_ms
	await loader.take_down(part)
	loader.queue_free()


## Towns that come along, also where the old place stood. The old ones stay until
## the new ones stand around.
func _renew_towns() -> void:
	_wide_towns = StreamTowns.new(_squares.shape)
	_wide_towns.position = _squares.position
	_wide_towns.visible = false
	_place.add_child(_wide_towns)
	var fresh: StreamTowns = _wide_towns
	var began: int = Time.get_ticks_msec()
	while is_instance_valid(fresh) and not fresh.is_complete() and Time.get_ticks_msec() - began < towns_wait * 1000.0:
		await get_tree().process_frame
	if not is_instance_valid(fresh):
		return
	fresh.visible = true
	if is_instance_valid(_towns):
		_towns.queue_free()
	_towns = null


## The flier is far from zero: zero comes along, and with it everything that flies.
func _follow_with_zero(at: Vector3) -> void:
	_move_zero(_shape.to_swiss(at.x, at.z).round())


## The place below is built while one flies on.
func _come_down() -> void:
	state = State.COMING
	_slow_for = 0.0
	var soon: Vector3 = _player.global_position + _player.velocity * ahead_seconds
	var point: Vector2 = _shape.to_swiss(soon.x, soon.z)
	var region: Dictionary = Regions.at(point, 30.0)
	var id: StringName = StringName(region.get("id", &"open"))
	Journey.came_from = &""
	Journey.arrive_at = Vector2.INF
	Journey.arrive_turn = INF
	_loader = PlaceLoader.new()
	_loader.budget_ms = budget_ms
	_loader.gently = true
	add_child(_loader)
	_loader.fetch(Journey.scene_of(id))
	doing = "read"
	while not _loader.is_fetched():
		await get_tree().process_frame
	if id == &"open":
		OpenShape.choose(point)
	doing = "build"
	await _loader.build(id)
	var next: TrueShape = TerrainShape.built()
	var here: Vector2 = next.from_swiss(_shape.to_swiss(_player.global_position.x, _player.global_position.z))
	if maxf(absf(here.x), absf(here.y)) > next.half + 150.0:
		# The flier is long gone: this one comes too late.
		doing = "throw away"
		await _loader.throw_away()
		_loader.queue_free()
		doing = ""
		state = State.AWAY
		return
	doing = "move zero"
	_move_zero(next.zero)
	TerrainShape.between = null
	doing = "put up"
	var old_place: Node3D = _place
	await _loader.put_up(_before)
	doing = "swap"
	_swap(old_place)
	await _loader.wake(&"Player")
	doing = "clear up"
	await _take_away(old_place)
	slow_parts = _loader.slow_parts
	_loader.queue_free()
	doing = ""
	arrived += 1
	state = State.HOME
	set_process(false)


## Everything that flies along gets the numbers of the next place.
func _move_zero(zero: Vector2) -> void:
	var by := Vector3(_shape.zero.x - zero.x, 0.0, zero.y - _shape.zero.y)
	moved_zero += 1
	_shape = StreamShape.around(zero, _shape.land)
	if TerrainShape.between != null:
		TerrainShape.between = _shape
	_far_land.move_zero(zero, true)
	_relief.shift(Vector2(by.x, by.z))
	_place.get_node(^"Sky").call(&"move_zero", _shape, by, shadows_reach)
	_squares.position += by
	if is_instance_valid(_wide_towns):
		_wide_towns.position += by
	if is_instance_valid(_towns):
		_towns.position += by
	_player.global_position += by
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.global_position += by


func _before(part: Node) -> void:
	if part.name != &"Player":
		for layer: Node in part.find_children("*", "CanvasLayer", true, false):
			layer.set_meta(&"was_seen", (layer as CanvasLayer).visible)
		return
	# From now on the parts of the new place find their own player.
	_player.remove_from_group(&"player")
	(part as Node3D).position = _player.global_position
	var camera: Camera3D = part.get_node(^"CameraRig/Arm/Camera")
	# On other ways Place.greet() does this.
	camera.far = TerrainShape.shared().view_distance()
	# Until all parts are there one still looks through the old one.
	camera.current = false


## In one frame: the new place is seen, the new player flies on where the old one was.
func _swap(old_place: Node3D) -> void:
	var old_player: Player = _player
	var old_rig: Node3D = old_player.get_node(^"CameraRig")
	_place = _loader.place
	_player = _place.get_node(^"Player")
	PictureMelt.begin(get_viewport(), picture_seconds)
	_loader.show_up()
	_player.put_at(old_player.global_position, old_rig.get("yaw"))
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("pitch", old_rig.get("pitch"))
	var old_way := old_player.other_way as Flying
	if old_way != null:
		var way := Flying.new()
		_player.go_by(way)
		way.take_over(old_way)
	rig.call(&"snap")
	(rig.get_node(^"Arm/Camera") as Camera3D).make_current()
	_player.velocity = old_player.velocity
	for land: FarLand in _place.find_children("*", "FarLand", true, false):
		land.take_relief(_far_land)
	old_place.visible = false
	old_place.process_mode = Node.PROCESS_MODE_DISABLED
	old_place.set(&"forgets", false)
	for layer: Node in old_place.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_far_land = null
	_squares = null
	_relief = null
	_towns = null
	_wide_towns = null
	set_process(false)
