extends Node
## Does whoever walks between the places touch what is drawn? And does nobody sink when the place takes over, also
## when single pictures take long? Lands at rough spots, runs, and holds the game up again and again.

@export var spots: Array[Vector2] = [Vector2(633000, 210500), Vector2(631800, 211300)]
@export var year: int = 1478
## One picture in `every` takes so long, milliseconds.
@export var held_up: int = 200
@export var every: int = 12
## Feet lower than this under the drawn land have sunk, metres.
@export var may_sink: float = 0.15
@export var limit: float = 265.0
## Instead: hangs a hand over the ground while the place takes over, where its land is highest over the simple one.
@export var hangs_low: bool = false

var _failures: int = 0
var _errors := ErrorCount.new()
var _pictures: int = 0
var _deepest: float = INF
var _deepest_at: String = ""
var _watches: bool = false
## Pictures with the feet near the ground; those of them between the places.
var _stood: int = 0
var _simple: int = 0


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"summer")
	DayClock.set_hours(12.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	await _ground_is_the_drawn_one()
	OpenShape.choose(spots[0] + Vector2(1500.0, -300.0))
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	if hangs_low:
		await _hang_low(spots[0])
	else:
		for spot: Vector2 in spots:
			await _land_at(spot)
	_check("no errors", _errors.take().is_empty(), "")
	print("ground gap test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _ground_is_the_drawn_one() -> void:
	_check("points as far apart as the drawn ones", StreamGround.CELL == FarLand.FINE_CELL, "%.0f m" % StreamGround.CELL)
	var shape := StreamShape.around(spots[0], SwissLand.big())
	var ground := StreamGround.new(shape)
	var worst: float = 0.0
	add_child(ground)
	var tiles: Array[Vector2i] = [Vector2i.ZERO, Vector2i(-2, 1)]
	for tile: Vector2i in tiles:
		ground._hang(tile, ground._points(tile, 0.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	# In the middle of both triangles of each square, as the physics finds it.
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	for tile: Vector2i in tiles:
		for i: int in StreamGround.CELLS * StreamGround.CELLS:
			@warning_ignore("integer_division")
			var cell := Vector2(tile * StreamGround.CELLS + Vector2i(i % StreamGround.CELLS, i / StreamGround.CELLS))
			for part: float in [0.33, 0.67]:
				var at: Vector2 = (cell + Vector2.ONE * part) * StreamGround.CELL
				var y: float = shape.drawn_at(at.x, at.y)
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 100.0, at.y), Vector3(at.x, y - 100.0, at.y)))
				worst = maxf(worst, absf((hit.position as Vector3).y - y) if not hit.is_empty() else 100.0)
	# A place whose end lies in the middle of tiles, like the Lauberhorn: none of this ground inside, all of it outside.
	ground.hole = StreamGround.SIDE * 1.5
	var wrong: int = 0
	for tile: Vector2i in [Vector2i(1, 0), Vector2i(-2, 0), Vector2i(-2, -2), Vector2i(1, 1)]:
		if ground._tiles.has(tile):
			ground._tiles[tile].free()
		ground._hang(tile, ground._points(tile, ground.hole))
		await get_tree().physics_frame
		await get_tree().physics_frame
		for i: int in 400:
			@warning_ignore("integer_division")
			var at: Vector2 = (Vector2(tile) + Vector2(i % 20 + 0.52, i / 20 + 0.52) / 20.0) * StreamGround.SIDE
			var is_out: bool = maxf(absf(at.x), absf(at.y)) > ground.hole
			var y: float = shape.drawn_at(at.x, at.y)
			wrong += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 100.0, at.y), Vector3(at.x, y - 100.0, at.y))).is_empty() == is_out)
	_check("none of it where a place stands, up to its very end", wrong == 0, "%d of 1600 spots wrong" % wrong)
	ground.free()
	_check("the ground is the drawn land", worst < 0.01, "%.3f m off at most" % worst)


## Flies in from 1.5 km away, lands there, runs over the simple land and over the change, on in the place.
func _land_at(spot: Vector2) -> void:
	await _fly_to(spot)
	var stream: WorldStream = Journey.stream
	_deepest = INF
	_stood = 0
	_watches = true
	Input.action_press(&"put_away")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"put_away")
	while _player().other_way != null and _in_time():
		await get_tree().process_frame
	Input.action_press(&"move_forward")
	var after: int = 0
	while after < 120 and _in_time():
		await get_tree().process_frame
		after = after + 1 if not stream.is_away() else 0
	Input.action_release(&"move_forward")
	_watches = false
	_check("landed and ran at %.0f, %.0f" % [spot.x, spot.y], after >= 120 and _stood > 60, "%d pictures near the ground, %d of them on simple land" % [_stood, _simple])
	_check("never sunk in there", _deepest > -may_sink, "at least %.2f m over it, %s" % [_deepest, _deepest_at])


func _fly_to(spot: Vector2) -> void:
	var stream: WorldStream = Journey.stream
	Flying.toggle(_player())
	var land: TrueShape = stream.land_now()
	var at: Vector2 = land.to_swiss(_player().global_position.x, _player().global_position.z)
	while at.distance_to(spot) > 1.0 and _in_time():
		await get_tree().process_frame
		at = at.move_toward(spot, 60.0 * get_process_delta_time())
		var who: Player = _player()
		if not who.other_way is Flying:
			break
		var way: Vector2 = (spot - at).normalized() * 60.0
		land = stream.land_now()
		var there: Vector2 = land.from_swiss(at)
		who.global_position = Vector3(there.x, land.height_at(there.x, there.y) + 60.0, there.y)
		(who.other_way as Flying)._flight = Vector3(way.x, 0.0, -way.y)
		who.velocity = (who.other_way as Flying)._flight


func _hang_low(spot: Vector2) -> void:
	await _fly_to(spot)
	var stream: WorldStream = Journey.stream
	var there := Vector3.INF
	var higher: float = 0.0
	while (stream.doing != "swap" or stream.state != WorldStream.State.COMING) and _in_time():
		await get_tree().process_frame
		var who: Player = _player()
		var land: TrueShape = stream.land_now()
		if stream.doing == "swap" or not land is StreamShape:
			continue
		var next: TrueShape = TerrainShape.built() as TrueShape
		if there == Vector3.INF and stream.doing == "put up" and next != null:
			for x: int in range(-300, 301, 5):
				for z: int in range(-300, 301, 5):
					var here: Vector2 = land.from_swiss(next.to_swiss(x, z))
					var more: float = next.height_at(x, z) - (land as StreamShape).drawn_at(here.x, here.y)
					if more > higher and not next.is_wet(x, z) and not land.is_wet(here.x, here.y):
						higher = more
						there = Vector3(here.x, 0.0, here.y)
			print("      the place lies %.2f m higher at %s" % [higher, there])
		if there != Vector3.INF and next != null:
			who.global_position = Vector3(there.x, (land as StreamShape).drawn_at(there.x, there.z) + 0.2, there.z)
			_watches = true
		(who.other_way as Flying)._flight = Vector3.ZERO
		who.velocity = Vector3.ZERO
	while stream.is_away() and _in_time():
		await get_tree().process_frame
	_watches = false
	_check("the change came low over the ground", higher > 0.3 and _stood > 0 and not stream.is_away(), "the place is %.2f m higher there" % higher)
	_check("never under the ground there", _deepest > -may_sink, "at least %.2f m over it, %s" % [_deepest, _deepest_at])


func _process(_delta: float) -> void:
	_pictures += 1
	if not _watches:
		return
	if _pictures % every == 0:
		OS.delay_msec(held_up)
	var stream: WorldStream = Journey.stream
	var who: Player = stream._player if stream.is_away() else _player()
	if who == null or not is_instance_valid(who):
		return
	var at: Vector3 = who.global_position
	var land: TrueShape = stream.land_now()
	if land.is_wet(at.x, at.z):
		return
	var over: float = at.y - ((land as StreamShape).drawn_at(at.x, at.z) if land is StreamShape else land.height_at(at.x, at.z))
	if over < 2.0:
		_stood += 1
		_simple += int(stream.land_now() is StreamShape)
	if over < _deepest:
		_deepest = over
		_deepest_at = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing]


func _in_time() -> bool:
	return Time.get_ticks_msec() < limit * 1000.0


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _check(what: String, good: bool, how: String) -> void:
	_failures += int(not good)
	print("%s  %s  (%s)" % ["ok  " if good else "FAIL", what, how])
