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

## These of the old place fly along.
const KEPT: Array[String] = ["Sky", "Player", "Rain", "Snowfall", "Soundscape", "DebugPanel", "World"]

## Still a trial: off, flying goes on as before, from square to square. Box in the F1 menu.
var is_on: bool = false

var state: State = State.HOME
## So often a place has come in, for tests.
var arrived: int = 0
## What happens just now, for tests.
var doing: String = ""
## Parts of the last place that took more than budget_ms on the main thread: [name, ms, of them own work].
var slow_parts: Array = []

var _place: Node3D
var _player: Player
var _far_land: FarLand
var _towns: Node3D
var _squares: StreamSquares
var _shape: StreamShape
var _slow_for: float = 0.0
var _loader: PlaceLoader


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func is_away() -> bool:
	return state != State.HOME


## False if this cannot be done here, then the old way has to serve.
func leave() -> bool:
	if state != State.HOME:
		return true
	if not is_on:
		return false
	var home := TerrainShape.shared() as TrueShape
	_place = get_tree().current_scene as Node3D
	if home == null or _place == null or not home.land.is_big_map() or not _place.has_node(^"World/Terrain"):
		return false
	_player = _place.get_node(^"Player")
	_far_land = _place.find_children("*", "FarLand", true, false)[0]
	_shape = StreamShape.around(home.zero, home.land)
	_shape.inner = home
	TerrainShape.between = _shape
	_far_land.reparent(_place)
	_far_land.close_hole()
	_towns = _place.get_node_or_null(^"World/FarTowns")
	if _towns != null:
		_towns.reparent(_place)
	_squares = StreamSquares.new(StreamShape.around(home.zero, home.land))
	_squares.hole = 1300.0 + StreamSquares.SIDE * 0.5
	_place.add_child(_squares)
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
	var at: Vector3 = _player.global_position
	_far_land.follow(at)
	_squares.follow(at, _player.velocity)
	if state == State.LEAVING and doing == "":
		if maxf(absf(at.x), absf(at.z)) > _shape.inner.half + leaves_after and _squares.is_complete():
			_let_go()
		elif maxf(absf(at.x), absf(at.z)) < _shape.inner.half - 60.0:
			_turn_back()
	elif state == State.AWAY:
		var over: float = at.y - _shape.height_at(at.x, at.z)
		_slow_for = _slow_for + delta if over < low and (_player.velocity.length() < slow or _wants_down()) else 0.0
		if _slow_for > must_last:
			_come_down()


func _wants_down() -> bool:
	return _player.other_way is Flying and (_player.other_way as Flying).sinks


## Came back before the place was gone.
func _turn_back() -> void:
	TerrainShape.between = null
	_squares.queue_free()
	_far_land.follow(Vector3.ZERO)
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
		if not String(child.name) in KEPT and child != _far_land and child != _towns and child != _squares and not child is OtherWay:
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


## Towns seen from everywhere, also where the old place stood.
func _renew_towns() -> void:
	var fresh: Node3D = preload("res://scripts/land/far_towns.gd").new()
	fresh.set(&"leaves_place_out", false)
	fresh.set(&"farthest", 60000.0)
	fresh.set(&"shape", _squares.shape)
	var task: int = WorkerThreadPool.add_task(Ahead.build.bind(fresh))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if not is_instance_valid(_place) or not is_instance_valid(_squares) or state == State.HOME:
		fresh.free()
		return
	fresh.position = _squares.position
	_place.add_child(fresh)
	if is_instance_valid(_towns):
		_towns.queue_free()
	_towns = fresh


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
	_shape = StreamShape.around(zero, _shape.land)
	_far_land.move_zero(zero)
	_squares.position += by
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


## In one frame: the new place is seen, the new player flies on where the old one was.
func _swap(old_place: Node3D) -> void:
	var old_player: Player = _player
	var old_rig: Node3D = old_player.get_node(^"CameraRig")
	_place = _loader.place
	_player = _place.get_node(^"Player")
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
	old_place.visible = false
	old_place.process_mode = Node.PROCESS_MODE_DISABLED
	old_place.set(&"forgets", false)
	for layer: Node in old_place.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_far_land = null
	_squares = null
	_towns = null
	set_process(false)
