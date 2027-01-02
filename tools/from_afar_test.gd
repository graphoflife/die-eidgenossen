extends Node
## Flies straight over a modelled place at several speeds and heights: how far from its end is it begun, and seen?
## Is it built once, kept while one is over it, and gone when nobody sees it any more?
## Without a window a place is built between two pictures: what the building would have cost of the way is worked out
## from the time it took by the clock, printed as "stands".

@export var region: StringName = &"lauberhorn_2026"
@export var year: int = 2025
@export var season: StringName = &"winter"
## [metres per second, metres over the land].
@export var cases: Array[Vector2] = [Vector2(250, 1500), Vector2(250, 150)]
@export var limit: float = 265.0
## East, north.
@export var way := Vector2(0.0, -1.0)
## A plain part of the way after the place, metres; beyond RegionAhead.stays. Negative = ends over the place, for slow ones.
@export var goes_past: float = 4600.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _stream: WorldStream


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(12.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_stream = Journey.stream
	var is_first: bool = true
	for one: Vector2 in cases:
		await _begin(_start_of(one), is_first)
		is_first = false
		await _fly(one)
	_check("no errors", _errors.take().is_empty(), "")
	print("from afar test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _place() -> Dictionary:
	return Regions.find(region)


## So far before the place that it cannot be due yet.
func _start_of(one: Vector2) -> Vector2:
	var ahead := RegionAhead.new()
	var far: float = Regions.side_of(_place()) * 0.5 + ahead.stands_from + one.x * ahead.first_takes * ahead.spare + 600.0
	return (_place().middle as Vector2) - way.normalized() * far


func _begin(at: Vector2, is_first: bool) -> void:
	if is_first:
		OpenShape.choose(at)
		get_tree().change_scene_to_file(Journey.scene_of(&"open"))
		await get_tree().create_timer(3.0).timeout
	else:
		await Journey.go_to(at, year, 12.0, true)
		await get_tree().create_timer(1.0).timeout
	Weather.jump_to(&"clear")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _fly(one: Vector2) -> void:
	var name_of: String = "%.0f m/s, %.0f m over the land" % [one.x, one.y]
	_stream.ahead = RegionAhead.new()
	Flying.toggle(_player())
	var on: Vector2 = way.normalized()
	var at: Vector2 = _swiss()
	var half: float = Regions.side_of(_place()) * 0.5
	var begun: Array[float] = []
	var seen: Array[float] = []
	var taken_over: float = NAN
	var hidden: float = NAN
	var was: Dictionary = {}
	var was_shown: bool = false
	var seen_over: bool = true
	var clock: int = 0
	var took: float = 0.0
	var others: Dictionary[String, bool] = {}
	while true:
		await get_tree().process_frame
		var who: Player = _player()
		if who == null or not who.other_way is Flying:
			_check(name_of, false, "no longer in flight")
			return
		at += on * one.x * get_process_delta_time()
		var land: TrueShape = _stream.land_now()
		var to: Vector2 = land.from_swiss(at)
		who.global_position = Vector3(to.x, land.height_at(to.x, to.y) + one.y, to.y)
		(who.other_way as Flying)._flight = Vector3(on.x, 0.0, -on.y) * one.x
		who.velocity = Vector3(on.x, 0.0, -on.y) * one.x
		# Before the square positive, behind it negative.
		var before: float = -(at - (_place().middle as Vector2)).dot(on) - half
		if not _stream.from_afar().is_empty() and was.is_empty():
			if _stream.from_afar().id == String(region):
				begun.append(before)
				clock = Time.get_ticks_msec()
			else:
				others[_stream.from_afar().id] = true
		was = _stream.from_afar()
		var stands: bool = _stream.is_shown() and _stream.from_afar().get("id", "") == String(region) or TerrainShape.place == region
		if stands and not was_shown:
			seen.append(before)
			took = (Time.get_ticks_msec() - clock) / 1000.0
		if was_shown and not stands:
			hidden = before
		was_shown = stands
		if TerrainShape.place == region and is_nan(taken_over):
			taken_over = before
		if before < 0.0 and before > -2.0 * half and not stands:
			seen_over = false
		if before < -2.0 * half - goes_past:
			break
		if Time.get_ticks_msec() > limit * 1000.0:
			_check(name_of, false, "not in time, %.0f m before the place" % before)
			break
	var first: float = seen[0] if not seen.is_empty() else NAN
	# While it was built the picture stood still here; in the game one flies on.
	print("FROM AFAR %s: begun %s m before its end, took %.1f s by the clock; stands %.0f m before it (with %.0f s to build: %.0f m); takes over at %.0f m; gone again at %.0f m behind it; other places begun: %s" % [name_of,
			begun.map(func(far: float) -> int: return roundi(far)), took, first - one.x * took, RegionAhead.new().first_takes, first - one.x * RegionAhead.new().first_takes, taken_over, -hidden - 2.0 * half, ", ".join(others.keys())])
	_check("built once", begun.size() == 1 and seen.size() == 1, "begun %d times, seen %d times" % [begun.size(), seen.size()])
	_check("early enough", not is_nan(first) and first - one.x * RegionAhead.new().first_takes >= RegionAhead.new().near, "%.0f m" % (first - one.x * RegionAhead.new().first_takes))
	_check("there all the time while one is over it", seen_over, "")
	if goes_past > 0.0:
		_check("gone when nobody sees it", not was_shown, "")
	if one.x < _stream.slow and one.y < _stream.low:
		_check("takes over for whoever is low and slow", not is_nan(taken_over), "")
	_check("always one player", get_tree().get_nodes_in_group(&"player").size() == 1, "")


func _swiss() -> Vector2:
	var at: Vector3 = _player().global_position
	return _stream.land_now().to_swiss(at.x, at.z)


func _check(what: String, good: bool, how: String) -> void:
	_failures += int(not good)
	print("%s  %s  (%s)" % ["ok  " if good else "FAIL", what, how])
