extends "res://tools/stream_look.gd"
## Flies at each of `speeds` and tells what is missing around the flier meanwhile: woods, towns, measured heights,
## relief; and how long pictures take. Then how long a spot takes until everything stands. Needs a window.
## crossings > 0: to and fro over the same land instead, and what the memory does.

@export var speeds: Array[float] = [100.0, 250.0, 300.0]
@export var seconds: float = 20.0
@export var over_ground: float = 200.0
@export var from := Vector2(630000, 205000)
@export var way := Vector2(1.0, -0.25)
@export var crossings: int = 0
@export var crossing_metres: float = 60000.0


func _look(_spot: Dictionary) -> void:
	if crossings > 0:
		await _cross_often()
		return
	for speed: float in speeds:
		var began: int = Time.get_ticks_msec()
		await _go(from)
		print("REACH at rest: everything stands after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		await _fly(speed, seconds, from)


func _go(to: Vector2) -> void:
	var over: float = over_ground
	await _stand({"name": "start", "at": to, "over": over, "turn": rad_to_deg(atan2(way.x, way.y)), "pitch": 0.0})


func _fly(speed: float, long: float, begins: Vector2) -> void:
	var flight := _player.other_way as Flying
	var on: Vector2 = way.normalized()
	var samples: Array[Array] = []
	var frames: Array[float] = []
	var works: Array[float] = []
	var streams: Array[float] = []
	var gone: float = 0.0
	var next: float = 2.0
	var last: int = Time.get_ticks_usec()
	var own: float = Ahead.own_ms()
	_stream.work.is_on = true
	var relief_first: int = _stream.land.relief.shown
	while gone < long:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var step: float = (now - last) / 1.0e6
		last = now
		gone += step
		frames.append(step * 1000.0)
		works.append(Ahead.own_ms() - own)
		own = Ahead.own_ms()
		streams.append(_stream.work.last_ms)
		# Straight on at this speed, whatever the pilot would do.
		var shape := TerrainShape.shared() as TrueShape
		var to: Vector2 = shape.from_swiss(begins + on * speed * gone)
		_player.global_position = Vector3(to.x, lerpf(_player.global_position.y, shape.compute_height(to.x, to.y) + over_ground, minf(step * 0.8, 1.0)), to.y)
		flight._flight = Vector3(on.x, 0.0, -on.y) * speed
		_player.velocity = flight._flight
		if gone > next:
			next += 0.25
			samples.append(_missing(Vector2(on.x, -on.y)))
	frames.sort()
	works.sort()
	streams.sort()
	print("REACH %3.0f m/s: pictures usual %.1f, 99 of 100 below %.1f, longest %.0f ms; own work usual %.1f, 99 of 100 below %.1f, longest %.0f; stream longest %.1f ms; relief painted %d times" % [speed, frames[frames.size() >> 1],
			frames[int(frames.size() * 0.99)], frames[-1], works[works.size() >> 1], works[int(works.size() * 0.99)], works[-1], streams[-1], _stream.land.relief.shown - relief_first])
	for i: int in WHAT.size():
		var row: Array = samples.map(func(one: Array) -> float: return one[i])
		row.sort()
		print("REACH %3.0f m/s:   %-52s usual %6.0f, worst tenth %6.0f, worst %6.0f" % [speed, WHAT[i], row[row.size() >> 1], row[int(row.size() * (0.1 if i in LOW_IS_BAD else 0.9))], row[0 if i in LOW_IS_BAD else -1]])


const WHAT: Array[String] = ["woods stand so far ahead, metres (most 1500)", "squares of woods missing within 1500 m", "towns missing within 9 km", "nearest missing town, metres",
	"height tiles missing: level 0 (2 m)", "level 1 (4 m)", "level 2 (8 m)", "level 3 (16 m)", "levels 4 and 5", "painted relief reaches so far ahead, metres", "map of cover missing (1 = yes)"]
const LOW_IS_BAD: Array[int] = [0, 3, 9]


## What is not there now, in the order of WHAT.
func _missing(on: Vector2) -> Array[float]:
	var found: Array[float] = []
	var squares: StreamSquares = _stream.land.squares
	var ahead: float = 1500.0
	var count: int = 0
	for square: Vector2i in squares._around(squares._flier, 1500.0):
		if not squares._squares.has(square) or squares._tasks.has(square):
			count += 1
			var off: Vector2 = squares._middle(square) - squares._flier
			if off.normalized().dot(on) > 0.5:
				ahead = minf(ahead, maxf(off.length() - StreamSquares.SIDE * 0.5, 0.0))
	found.append(ahead)
	found.append(count)
	var towns: StreamTowns = _stream.land.wide_towns
	var here := Vector2(_player.global_position.x - towns.position.x, _player.global_position.z - towns.position.z)
	var late: int = 0
	var nearest: float = 45000.0
	for i: int in towns._all.size():
		if towns._towns.get(i) == null:
			var away: float = towns._middle(i).distance_to(here)
			late += int(away < 9000.0)
			nearest = minf(nearest, away)
	found.append(late)
	found.append(nearest)
	var layers: TrueLayers = _stream.land.far_land.true_layers()
	var levels: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	if layers != null:
		var zero: Vector2 = (TerrainShape.shared() as TrueShape).zero
		var at := Vector2(zero.x + _player.global_position.x, zero.y - _player.global_position.z)
		for level: int in TrueHeights.LEVELS:
			var middle: Vector3i = TrueHeights.tile_at(at.x, at.y, level)
			for y: int in range(-1, 2):
				for x: int in range(-1, 2):
					var tile: Vector3i = middle + Vector3i(x, y, 0)
					if TrueLayers._away(tile, at) < layers.reach[level] and layers._heights.has_tile(tile) and not layers._lies(tile):
						levels[mini(level, 4)] += 1.0
	found.append_array(levels)
	var relief: StreamRelief = _stream.land.relief
	var off: Vector2 = Vector2(_player.global_position.x, _player.global_position.z) - relief._middle
	found.append(relief._side * 0.5 - off.dot(on))
	var cover: CoverLayers = _stream.land.far_land.cover_layers()
	found.append(float(cover != null and not cover.is_complete()))
	return found


## Over the same land again and again: does anything grow?
func _cross_often() -> void:
	var on: Vector2 = way.normalized()
	await _go(from)
	_tell_memory("begin")
	for i: int in crossings:
		var begins: Vector2 = from if i % 2 == 0 else from + way.normalized() * crossing_metres
		way = on if i % 2 == 0 else -on
		await _fly_quietly(begins)
		_tell_memory("after crossing %d" % (i + 1))


func _fly_quietly(begins: Vector2) -> void:
	var gone: float = 0.0
	var flight := _player.other_way as Flying
	while gone < crossing_metres:
		await get_tree().process_frame
		gone += 600.0 * minf(get_process_delta_time(), 0.1)
		var shape := TerrainShape.shared() as TrueShape
		var to: Vector2 = shape.from_swiss(begins + way.normalized() * gone)
		_player.global_position = Vector3(to.x, shape.compute_height(to.x, to.y) + over_ground, to.y)
		flight._flight = Vector3(way.x, 0.0, -way.y).normalized() * 600.0
		_player.velocity = flight._flight


static func memory_line() -> String:
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)
	var rss: float = 0.0
	while file != null and not file.eof_reached():
		var line: String = file.get_line()
		if line.begins_with("VmRSS"):
			rss = line.to_int() / 1024.0
	return "resident %.0f MB, engine %.0f MB, graphics %.0f MB, objects %d, nodes %d, orphans %d, resources %d" % [rss, OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)]


func _tell_memory(when: String) -> void:
	print("MEMORY %-18s %s" % [when, memory_line()])
