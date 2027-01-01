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
## Behind a cloud a place may go so many times as fast.
@export var hidden_quick: float = 8.0
## The same for somebody in an aeroplane, metres over the ground and seconds.
@export var plane_low: float = 35.0
@export var plane_must_last: float = 1.5
## Farther than this from the player their empty aeroplane is left behind, metres.
@export var brings_within: float = 400.0
## Higher than this over the land it stands on a roof, metres.
@export var roof_from: float = 1.5
## Whoever is on foot gets a place only if it reaches so far beyond them, metres.
@export var inside_on_foot: float = 80.0
## Into a modelled region one goes over right behind its end, metres: there its ground is that of the open land.
@export var into_inside: float = 4.0
## Whoever turns away before is let go once they are so much farther from it, metres.
@export var turns_away: float = 60.0
## On foot, on skis: the next place is laid so far ahead as one gets while it is built. First guess, seconds.
@export var builds_in: float = 20.0
## The middle of the next place at most so far ahead, metres: whoever stops must still be inside.
@export var most_ahead: float = 330.0
## The same for whoever is quicker than this, m/s: they do not stop at once.
@export var quick: float = 12.0
@export var most_ahead_quick: float = 1400.0
## A place that stands ready beside the player is given up once they are so many metres farther from
## it than they have been, or going away so far outside, or after so many seconds.
@export var given_up_after: float = 120.0
@export var far_past: float = 300.0
@export var early_in_water: float = 45.0 ## who dives, swims or drifts goes over so far before the end; from 70 m on the river beds rise, see TrueShape.RIM
@export var waits_most: float = 60.0
## Whoever falls or stands: will the place being built reach them? Looked at so often, and given up after so many seconds without.
@export var looks_every: float = 0.5
@export var misses_most: float = 0.9
## Whoever hangs on a parachute gets the place built from this height on, metres.
@export var falls_from: float = 1500.0
## So long the change waits for a spot where nothing stands, seconds.
@export var waits_for_free: float = 5.0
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
@export_group("Places from afar")
## A finished place that is seen from afar takes over for whoever is lower than `low` and slower than `slow`, or
## lower and slower than this, metres over the land and m/s: they could touch it.
@export var touches: float = 120.0
@export var touches_below: float = 120.0
## A modelled place one flies out of stays in sight so far, metres.
@export var seen_until: float = 3500.0
## In an open place somebody flies towards a modelled one only from this speed and height on, m/s and metres.
@export var sets_out: float = 8.0
@export var sets_out_over: float = 20.0
@export_group("Coming down")
## Feet lower than the simple land by at most this are set right when the place takes over, metres.
@export var most_sunk: float = 10.0
## Whoever flies lower than this over the simple land is as high over the real one after the change, metres.
@export var keeps_over: float = 5.0
## Looks for a free spot so far around, metres.
@export var searches: float = 70.0
@export var from_tree: float = 5.0
@export var from_house: float = 4.0
## Upright part of the normal: not steeper than about 35 degrees.
@export var flattest: float = 0.82

## Room that is looked for around a car, and around a horse or a skier, metres.
const WIDE_CAR: float = 1.7
const WIDE_RIDE: float = 0.7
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
## Found while one waits for the change: to search a whole place takes 10 ms, too long for the change itself.
var _next_lands: Array[Node] = []
var _old_layers: Array[Node] = []
var _shores := ShoresAhead.new()
## Where zero moves to once the shores there are known.
var _zero_to := Vector2.INF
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
var _squares: StreamSquares
## The woods around an open place, and those that travel along.
var woods: StreamSquares
var _ground: StreamGround
var _solids: StreamSolids
## Something that comes along: the aeroplane in which the player sits, or theirs near by.
var _craft: Aircraft
var _is_hidden: bool = false
var _on_roof: bool = false
var _shape: StreamShape
var _slow_for: float = 0.0
var _nearest_next: float = INF
var _next_since: int = 0
## Nothing stood where the player was at the last change.
var _was_free: bool = false
## The far towns of the next place, not built yet.
var _own_towns: Node3D
## What the place being built covers, Swiss coordinates.
var _builds_at := Rect2()
var _misses_for: float = 0.0
var _looked_ago: float = 0.0
var _builds_in: float = 0.0
var _zero_is_due: bool = false
## The next place is seen already, only the last parts wake up and the old one is taken away.
var _is_changed: bool = false
## The end of the country slows the flier down: that is no wish to land.
var _held: bool = false
var _parts: Dictionary[String, float] = {}
var _tick: float = 0.0
var _loader: PlaceLoader
## Into this town or valley, which lies inside this square: the old place goes although one stands in it.
var _into: Dictionary = {}
var _nearest_into: float = INF
## Which modelled place is due for somebody who flies, and the one that is being built or stands for them.
var ahead := RegionAhead.new()
var _from_afar: Dictionary = {}
## It is seen already, though nobody is in it: see _show_from_afar().
var is_shown: bool = false
## Turned back, or away on a journey, while the next place was being built.
var _is_unwanted: bool = false
## So near the end of the place it was left, metres. Further in than that and a little more, one has turned back.
var _left_within: float = 0.0
## On a journey while the next place was still being built: see clear_up().
var _is_left: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_builds_in = builds_in
	# Before everything that moves.
	process_physics_priority = -10
	set_process(false)
	add_child(FirstProbe.new())


func is_away() -> bool:
	return state != State.HOME


## Behind a cloud nobody sees the place go or wants down: it goes quickly, and no new one is begun. See WayGame.
func hide(on: bool) -> void:
	if on == _is_hidden:
		return
	_is_hidden = on
	budget_ms = budget_ms * hidden_quick if on else budget_ms / hidden_quick


## Away, and everything around stands: woods, zero is near.
func is_settled() -> bool:
	return state == State.AWAY and not _zero_is_due and is_instance_valid(_squares) and _squares.is_complete()


## One nears the end of a place, and nothing has been begun yet.
func is_setting_out() -> bool:
	return state == State.LEAVING and doing == ""


func _exit_tree() -> void:
	_shores.forget()


## Somebody begins to fly: what a start from here needs is read ahead.
func prepare() -> void:
	var home := TerrainShape.shared() as TrueShape
	if is_on and home != null and not home.land.is_big_map():
		SwissLand.warm_up()


## The big map, null while it is still being read.
func _big_map(home: TrueShape) -> SwissLand:
	if home.land.is_big_map():
		return home.land
	prepare()
	return SwissLand.big_now()


## So long it takes until a place stands, as far as known, seconds.
func takes() -> float:
	return _builds_in * 1.3


## Who flies towards the end of all heights is held back softly.
func hold_back(at: Vector3, flight: Vector3) -> Vector3:
	var shape := TerrainShape.shared() as TrueShape
	_held = false
	if state == State.HOME or shape == null:
		return flight
	var asked: Vector3 = flight
	var here: Vector2 = shape.to_swiss(at.x, at.z)
	var all: Rect2 = AlpsLand.area()
	var room := Vector4(here.x - all.position.x, all.end.x - here.x, all.end.y - here.y, here.y - all.position.y)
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
## into: this region begins here or just ahead, inside this place.
func leave(into: Dictionary = {}) -> bool:
	if is_setting_out() and _into.is_empty() and not into.is_empty():
		_into = into
		_nearest_into = INF
		return true
	# A journey has its own way out of here.
	if state != State.HOME or Journey.is_busy():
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
	# Near a lake its shores take a moment: one asks again until then.
	var shores: ShoreMap = home.shores if home is OpenShape and big == home.land else _shores.ask(big, home.zero)
	if shores == null:
		return true
	_player = get_tree().get_first_node_in_group(&"player")
	_into = into
	_nearest_into = INF
	_left_within = maxf(SettingOut.to_end(_player.global_position, home.half), SettingOut.SURROUND)
	_far_land = _place.find_children("*", "FarLand", true, false)[0]
	_shape = StreamShape.around(home.zero, big, shores)
	_shape.inner = home
	TerrainShape.stands_in = TerrainShape.place
	TerrainShape.between = _shape
	_far_land.reparent(_place)
	_far_land.close_hole()
	_far_land.fit_everywhere()
	_far_land.material().set_shader_parameter(&"smooth_wide", 1.0)
	_fill_night(night_fill)
	if big != home.land:
		_far_land.change_land(big, melt_seconds)
	_towns = _place.get_node_or_null(^"World/FarTowns")
	if _towns != null:
		_towns.reparent(_place)
	var late := _place.get_node_or_null(^"World/LateTowns") as LateTowns
	if late != null:
		_wide_towns = late.give_back()
		_wide_towns.reparent(_place)
		late.queue_free()
	_take_woods(home, big)
	# The next place paints its relief too. Whoever walks never needs a new one before that,
	# and in one go it makes the picture stand.
	LandRelief.softly = true
	_relief = StreamRelief.new(_far_land)
	_place.add_child(_relief)
	_ground = StreamGround.new(StreamShape.around(home.zero, big, shores))
	_ground.hole = home.half
	add_child(_ground)
	_wall_in(false)
	_solids = StreamSolids.new()
	add_child(_solids)
	state = State.LEAVING
	set_process(true)
	ComesAlong.tell(_player, Vector3.ZERO)
	return true


## The woods around an open place come along as they are. Around a modelled one stand others: the new
## ones are seen once they are there.
func _take_woods(home: TrueShape, big: SwissLand) -> void:
	_squares = woods if is_instance_valid(woods) and woods.home == _place else null
	if _squares == null:
		_squares = StreamSquares.new(StreamShape.around(home.zero, big, _shape.shores))
		_squares.keep_out(Rect2(-Vector2.ONE * home.half, Vector2.ONE * home.half * 2.0))
		_squares.waits = true
		keep_woods(_squares, _place)
	_squares.led = true


## The woods hang here, below no place: a thousand trees and more take long to hang up again.
func keep_woods(of: StreamSquares, home: Node) -> void:
	if is_instance_valid(woods) and woods != of:
		woods.queue_free()
	woods = of
	woods.home = home
	add_child(woods)


## They go little by little; whoever leaves again meanwhile gets new ones, never those that are going.
func _drop_woods() -> void:
	GentleEnd.let_go(_squares)
	if woods == _squares:
		woods = null


func _show_woods() -> void:
	_squares.waits = false
	_see_outer_forest(false)


func _see_outer_forest(on: bool) -> void:
	for slope: Node in get_tree().get_nodes_in_group(&"outer_forest"):
		if _place.is_ancestor_of(slope):
			(slope as Node3D).visible = on


## The woods stay with the open place that stands now.
func _leave_woods(at: TrueShape) -> void:
	var middle := Vector2(-_squares.position.x, -_squares.position.z)
	_squares.keep_out(Rect2(middle - Vector2.ONE * at.half, Vector2.ONE * at.half * 2.0))
	_squares.led = false
	_squares.waits = false
	_squares.home = _place
	create_tween().tween_method(_squares.fill_night, night_fill * 0.6, 0.0, 2.0)


## A journey begins: nothing may be half done. The old place stays a place with
## Sky, Player and FarLand, which is all a Flight needs.
## at_once: whoever calls sees to clear_up() later.
func settle(at_once: bool = false) -> void:
	if state == State.LEAVING and doing == "":
		# The old place still stands: whoever only hovers over its border would wait for ever.
		_turn_back()
	elif state == State.COMING and not _is_changed:
		if _shape.inner == null and doing in ["read", "build"]:
			# Nothing of it is in the picture: the parts in work are finished on their cores meanwhile.
			_is_left = true
			_loader.call_off()
			doing = ""
			state = State.AWAY
			if not at_once:
				await clear_up()
		else:
			_is_unwanted = true
			if doing in ["read", "build"]:
				_loader.call_off()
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


## Zero moves at the beginning of a physics step: whatever flies is then drawn on between the step before and this
## one, and nobody sees it.
func _physics_process(_delta: float) -> void:
	if not _zero_is_due:
		return
	if state != State.AWAY or doing != "" or not is_instance_valid(_player):
		_zero_is_due = false
		return
	# The shores around the new zero first, on another core; meanwhile one flies on a little.
	if _zero_to == Vector2.INF:
		# In whole cells: the ground that lies there keeps the points of the drawn net.
		var from: Vector2 = _ground.shape.zero if is_instance_valid(_ground) else _shape.zero
		_zero_to = from + (_shape.to_swiss(_player.global_position.x, _player.global_position.z) - from).snappedf(StreamGround.CELL)
	var shores: ShoreMap = _shores.ask(_shape.land, _zero_to)
	if shores == null:
		return
	_zero_is_due = false
	_go_to_zero(_zero_to, shores)
	_zero_to = Vector2.INF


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
	_find_craft(_player)
	_far_land.follow(at)
	_mark("far land")
	_squares.follow(at, _player.velocity, delta)
	if _squares.waits and _squares.is_complete():
		_show_woods()
	_mark("squares")
	_relief.follow(at, _player.velocity)
	_mark("relief")
	_ground.follow(at, _player.velocity)
	if state != State.LEAVING or maxf(absf(at.x), absf(at.z)) >= _shape.half:
		_carry(at)
	if state != State.LEAVING and _solids.is_due(at, at.y - _shape.height_at(at.x, at.z)):
		_solids.follow(at, _shape, _squares, _houses_near(Vector2(at.x, at.z), _solids.houses_within, true))
	_mark("ground")
	if is_instance_valid(_wide_towns):
		_wide_towns.follow(at, _player.velocity, delta)
		_mark("towns")
	if state == State.COMING and _shape.inner != null and not _is_changed and not _into.is_empty():
		var away: float = -_depth_in(_into)
		_nearest_into = minf(_nearest_into, away)
		_is_unwanted = _is_unwanted or away > _nearest_into + turns_away
	if state == State.COMING and _shape.inner != null and not _is_changed:
		# Well inside again: the next place is not needed.
		_is_unwanted = _is_unwanted or _into.is_empty() and maxf(absf(at.x), absf(at.z)) - _shape.inner.half < -_left_within - 60.0
		if _is_unwanted and _loader != null and not _loader.is_called_off:
			_loader.call_off()
	if state == State.COMING and doing == "build" and _shape.inner == null and (_misses(delta) or _is_out_of_reach()) and not _loader.is_called_off:
		# Rather begin again at the right spot than finish a place where nobody will be.
		_loader.call_off()
	if state == State.LEAVING and doing == "":
		if not _flies() and not _builds_early():
			# In a talk or a scene: the old place stays until it is over.
			return
		if not _flies() and maxf(absf(at.x), absf(at.z)) - _shape.inner.half < leaves_after and _builds_early() \
				and (not _into.is_empty() or SettingOut.is_due(at, _player.velocity, _shape.inner.half, takes())):
			_come_down()
			return
		var outside: float = maxf(absf(at.x), absf(at.z)) - _shape.inner.half
		if not _into.is_empty():
			if _squares.is_complete():
				_let_go()
		elif outside > _leaves_from(outside) and _squares.is_complete():
			_let_go()
		elif outside < -_left_within - 60.0:
			_turn_back()
	elif state == State.AWAY and doing == "":
		if maxf(absf(at.x), absf(at.z)) > zero_after:
			if not _zero_is_due:
				_zero_to = Vector2.INF
			_zero_is_due = true
		var over: float = at.y - _shape.height_at(at.x, at.z)
		var pilots: bool = _player.other_way is Piloting and _craft != null and _craft.flying
		# An aeroplane is always slow: only close to the ground it wants to land.
		var is_slow: bool = over < (plane_low if pilots else low) and (_player.velocity.length() < slow and not _held or _wants_down())
		var due: Dictionary = {} if _zero_is_due or _is_hidden else region_for(_player, _shape)
		if not due.is_empty():
			_come_down(due)
			return
		# First the feet on the ground or in the water, then the work for the place.
		if _wants_down() or _is_hidden:
			is_slow = false
		_slow_for = _slow_for + delta if is_slow else 0.0
		# Whoever has jumped out will land here: every second in the air is one for the place.
		if _player.other_way is WingSuit and over < falls_from:
			_come_down()
		elif _slow_for > (plane_must_last if pilots else must_last):
			_come_down()


## Whoever comes down needs ground at once, on a lake its simple bed: one lands and swims before the place is there.
func make_ground(at: Vector3) -> void:
	if state != State.HOME and not _is_changed and is_instance_valid(_ground) and not _ground.is_queued_for_deletion():
		_ground.make_sure(at)


## A place without neighbours of its own ends at walls that nobody sees: not for who has left it.
func _wall_in(on: bool) -> void:
	var walls := _place.get_node_or_null(^"World/Terrain/Walls") as Node
	if walls != null:
		walls.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## The nearest free spot to come down on: dry, not too steep, away from simple trees and houses.
func landing_spot(at: Vector3) -> Vector3:
	var here := Vector2(at.x, at.z)
	if _is_changed:
		return _place.call(&"spot_near", at)
	if state == State.HOME or _squares == null or _shape.is_wet(at.x, at.z):
		return at
	var trees: PackedVector2Array = _squares.trees_near(here, searches + from_tree)
	var houses: Array[Transform3D] = _houses_near(here, searches + from_house)
	var away: float = 0.0
	while away <= searches:
		var steps: int = maxi(ceili(TAU * away / 2.5), 1)
		for i: int in steps:
			var spot: Vector2 = here + Vector2.from_angle(i * TAU / steps) * away
			if _is_free(spot, trees, houses):
				return Vector3(spot.x, _shape.height_at(spot.x, spot.y), spot.y)
		away += 2.0
	return at


func _houses_near(here: Vector2, far: float, ruled: bool = false) -> Array[Transform3D]:
	var houses: Array[Transform3D] = []
	if is_instance_valid(_wide_towns):
		houses = _wide_towns.houses_near(here, far, ruled)
	if is_instance_valid(_towns) and _towns.is_inside_tree() and not (is_instance_valid(_wide_towns) and _wide_towns.visible):
		houses.append_array(StreamTowns.houses_of(_towns, _towns.position, here, far))
	return houses


func _is_free(spot: Vector2, trees: PackedVector2Array, houses: Array[Transform3D]) -> bool:
	for tree: Vector2 in trees:
		if tree.distance_to(spot) < from_tree:
			return false
	for house: Transform3D in houses:
		if StreamTowns.from_wall(house, spot) < from_house:
			return false
	return not _shape.is_wet(spot.x, spot.y) and _shape.normal_at(spot.x, spot.y).y > flattest


## Never through the ground: if a square of it is late, its height carries whoever walks.
func _carry(at: Vector3) -> void:
	if not _comes_in():
		for one: Node3D in ComesAlong.rides(_player):
			if one is CharacterBody3D and not one.get(&"flying"):
				_ground.make_sure(one.global_position)
	if _player.other_way != null or _ground.is_there(at):
		return
	_ground.late += 1
	_ground.make_sure(at)
	var floor_here: float = _shape.height_at(at.x, at.z)
	if at.y < floor_here:
		_player.global_position.y = floor_here
		_player.velocity.y = maxf(_player.velocity.y, 0.0)


func _comes_in() -> bool:
	return OwnCraft.all(_player).any(func(one: OwnCraft) -> bool: return one.is_coming())


## Whoever flies or simply walks can go over to the next place; in the middle of a jump, a blow
## or a ride it waits.
func _can_change() -> bool:
	if _player.other_way != null and not _player.other_way.is_steady():
		return false
	if _player.other_way != null:
		return _player.other_way.goes_far()
	return _player.is_physics_processing() and _player.is_on_floor() and not _player.moves.busy()


func _wants_down() -> bool:
	return _player.other_way is Flying and (_player.other_way as Flying).sinks


func _flies() -> bool:
	return _player.other_way is Flying or _player.other_way is Piloting


## Came back before the place was gone.
func _turn_back() -> void:
	TerrainShape.between = null
	state = State.HOME
	ComesAlong.tell(_player, Vector3.ZERO)
	var home := TerrainShape.shared() as TrueShape
	if home is OpenShape:
		_leave_woods(home)
	else:
		_see_outer_forest(true)
		_drop_woods()
	_relief.queue_free()
	_wall_in(true)
	_ground.go(_player.global_position)
	_solids.queue_free()
	_far_land.follow(Vector3.ZERO)
	_far_land.material().set_shader_parameter(&"smooth_wide", 0.0)
	_far_land.leave_true()
	_fill_night(0.0)
	if home.land != _far_land.land():
		_far_land.change_land(home.land, melt_seconds)
	var world: Node = _place.get_node(^"World")
	_far_land.reparent(world.get_node(^"Terrain"))
	if _towns != null:
		_towns.reparent(world)
	elif is_instance_valid(_wide_towns):
		var late := LateTowns.new(preload("res://scripts/land/far_towns.gd").new())
		world.add_child(late)
		late.begin(_wide_towns, home)
	_wide_towns = null
	state = State.HOME
	set_process(false)


## The old place goes, a few parts per frame.
func _let_go() -> void:
	doing = "let go"
	# A mission of the old place ends with it.
	Journey.card = {}
	var along: Array[Node] = ComesAlong.of(_player)
	for one: Node in along:
		if one.get_parent() != _place:
			one.reparent(_place)
	var world: Node3D = _place.get_node(^"World")
	world.visible = false
	_far_land.fill_middle()
	_far_land.leave_water()
	_far_land.forget_place()
	_squares.waits = false
	_squares.fill_hole()
	_ground.hole = 0.0
	_shape.inner = null
	TerrainShape.stands_in = &"open"
	var parts: Array[Node] = []
	for child: Node in _place.get_children():
		if not String(child.name) in KEPT and child != _far_land and child != _towns and child != _wide_towns and child != _squares and child != _relief and child != _craft and not child is OtherWay and not child in along:
			parts.append(child)
	for child: Node in world.get_children():
		parts.append(child)
	# All bodies of a place at once would make one long picture.
	var began: int = Time.get_ticks_usec()
	for i: int in parts.size():
		if is_instance_valid(parts[i]):
			parts[i].process_mode = Node.PROCESS_MODE_DISABLED
		if Time.get_ticks_usec() - began > budget_ms * 1000.0:
			await get_tree().process_frame
			began = Time.get_ticks_usec()
	# Dust and sounds end by themselves meanwhile: one that is gone must not stop the rest.
	for i: int in parts.size():
		if is_instance_valid(parts[i]):
			await _take_away(parts[i])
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
	if is_instance_valid(_wide_towns):
		_wide_towns.leave_out(0.0)
		return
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


## Zero comes along, and with it everything that flies.
func _go_to_zero(zero: Vector2, shores: ShoreMap) -> void:
	var by := Vector3(_shape.zero.x - zero.x, 0.0, zero.y - _shape.zero.y)
	_move_zero(zero, shores)
	ComesAlong.tell(_player, by)


## On foot the next place is begun before one is outside; the old one stays until it is there.
func _builds_early() -> bool:
	return _player.other_way != null or _player.is_physics_processing()


## The modelled place that has to be begun now for whoever flies; empty = none.
func region_for(who: Player, land: TrueShape, besides: String = "") -> Dictionary:
	if not _in_air(who) or who.other_way is Flying and (who.other_way as Flying).sinks:
		return {}
	var at: Vector3 = who.global_position
	return ahead.due(land.to_swiss(at.x, at.z), _over_the_map(who), at.y - land.height_at(at.x, at.z), besides)


## The same out of an open place where somebody has taken off.
func region_to_set_out_for(who: Player, land: TrueShape) -> Dictionary:
	var at: Vector3 = who.global_position
	if not is_on or _over_the_map(who).length() < sets_out or at.y - land.height_at(at.x, at.z) < sets_out_over:
		return {}
	return region_for(who, land)


## East and north, metres per second.
static func _over_the_map(who: Player) -> Vector2:
	return Vector2(who.velocity.x, -who.velocity.z)


static func _in_air(who: Player) -> bool:
	return who.other_way is Flying or who.other_way is Piloting and (who.other_way as Piloting).craft.flying


## An open place goes soon, a modelled one is seen for a while yet, unless the next one is due.
func _leaves_from(outside: float) -> float:
	if _wants_down() or not _flies():
		return 0.0
	if _shape.inner is OpenShape or not _in_air(_player) or outside > leaves_after and not region_for(_player, _shape, TerrainShape.place).is_empty():
		return leaves_after
	return seen_until


## The place that is built from afar: one has flown past it, or comes down somewhere else.
func _is_out_of_reach() -> bool:
	if _from_afar.is_empty():
		return false
	var at: Vector2 = _shape.to_swiss(_player.global_position.x, _player.global_position.z)
	if ahead.is_gone(_from_afar, at, _over_the_map(_player)):
		return true
	return (_wants_down() or not _in_air(_player) and not _player.other_way is WingSuit) and _depth_in(_from_afar) < 0.0


## Whoever flies high or fast over a place from afar only looks at it: to take over would cost two long pictures for nothing.
func _wants_change() -> bool:
	if _from_afar.is_empty() or not _in_air(_player) or _wants_down():
		return true
	var over: float = _player.global_position.y - _shape.height_at(_player.global_position.x, _player.global_position.z)
	var speed: float = _player.velocity.length()
	return over < low and speed < slow or over < touches and speed < touches_below


## The finished place is seen where it belongs, asleep, while one still flies over the simple land. Its own far land and
## the woods around it wait until it takes over: those of the flight are there.
func _show_from_afar(next: TrueShape, shores: ShoreMap) -> void:
	_go_to_zero(next.zero, shores)
	PictureMelt.begin(get_viewport(), picture_seconds)
	_of_the_flight(true)
	_loader.place.visible = true
	_far_land.material().set_shader_parameter(&"half_place", next.half)
	_squares.keep_out(Rect2(Vector2(-_squares.position.x, -_squares.position.z) - Vector2.ONE * next.half, Vector2.ONE * next.half * 2.0))
	if is_instance_valid(_wide_towns):
		_wide_towns.leave_out(next.half)
	is_shown = true


## The land closes again over a place that goes.
func _hide_again() -> void:
	is_shown = false
	PictureMelt.begin(get_viewport(), picture_seconds)
	_loader.place.visible = false
	_far_land.material().set_shader_parameter(&"half_place", 0.0)
	_squares.fill_hole()
	if is_instance_valid(_wide_towns):
		_wide_towns.leave_out(0.0)


## The far land and the outer woods of the next place: hidden as long as those of the flight are seen.
func _of_the_flight(on: bool) -> void:
	for land: Node in _next_lands:
		(land as Node3D).visible = not on
	for slope: Node in get_tree().get_nodes_in_group(&"outer_forest"):
		if _loader.place.is_ancestor_of(slope):
			(slope as Node3D).visible = not on


## Just outside of the place that still stands, straight on, in Swiss coordinates.
func _way_out() -> Vector2:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var flat := Vector2(_player.velocity.x, _player.velocity.z)
	var way: Vector2 = flat.normalized() if flat.length() > 0.5 else _outwards()
	var far: float = INF
	for axis: int in 2:
		if absf(way[axis]) > 0.001:
			far = minf(far, (signf(way[axis]) * _shape.inner.half - at[axis]) / way[axis])
	var end: Vector2 = at + way * (maxf(far, 0.0) + into_inside * 2.0 + 2.0)
	return _shape.to_swiss(end.x, end.y)


## The place below is built while one flies or walks on. from_afar: this one, for somebody who comes flying.
func _come_down(from_afar: Dictionary = {}) -> void:
	state = State.COMING
	_from_afar = from_afar
	_slow_for = 0.0
	_misses_for = 0.0
	_is_unwanted = false
	var old_place: Node3D = _place
	var old_id: StringName = TerrainShape.place
	var old_middle: Vector2 = OpenShape.middle
	# Whoever falls: where they will touch down, not where they would be when it stands.
	var soon: Vector3 = (_player.other_way as WingSuit).lands_about() if _player.other_way is WingSuit else _player.global_position + _player.velocity * ahead_seconds
	var point: Vector2 = _shape.to_swiss(soon.x, soon.z)
	var region: Dictionary = Regions.at(point, inside_on_foot + 10.0 if _is_down() else 30.0)
	if not _into.is_empty():
		region = _into
	if not _from_afar.is_empty():
		region = _from_afar
	if _shape.inner != null and region.get("id", "") == String(old_id):
		region = {}
	if region.is_empty() and _shape.inner != null and not _flies() and not _player.other_way is WingSuit:
		# Where the old place ends a modelled one begins: no open place between the two for some steps.
		region = Regions.at(_way_out(), into_inside)
		if region.get("id", "") == String(old_id):
			region = {}
		_into = region
		_nearest_into = INF
	var id: StringName = StringName(region.get("id", &"open"))
	if id == &"open" and not _flies() and not _player.other_way is WingSuit:
		# Whoever is quick is further on when it stands.
		var flat := Vector2(_player.velocity.x, _player.velocity.z)
		var way: Vector2 = flat * _builds_in * 1.2
		if _shape.inner != null and way.length() < most_ahead:
			# At least so far that one does not leave it again at once.
			way = (flat.normalized() if flat.length() > 0.5 else _outwards()) * most_ahead
		way = way.limit_length(most_ahead if flat.length() < quick else most_ahead_quick)
		point = _shape.to_swiss(_player.global_position.x + way.x, _player.global_position.z + way.y)
	var began: int = Time.get_ticks_msec()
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
	StandingTrees.begin_next()
	if id == &"open":
		OpenShape.choose(point)
	doing = "build"
	_own_towns = null
	if is_instance_valid(_wide_towns) and _wide_towns.visible:
		_loader.prepare = _put_off_towns
	_builds_at = Rect2(region.middle, Vector2.ZERO).grow(Regions.side_of(region) * 0.5) if not region.is_empty() else Rect2(OpenShape.middle, Vector2.ZERO).grow(TerrainShape.USUAL_SIZE * 0.5)
	await _loader.build(id)
	if _is_left:
		StandingTrees.end_next(false)
		await _throw_away(_loader)
		_loader = null
		_is_left = false
		return
	if _loader.is_called_off:
		_give_up(old_id, old_middle)
		return
	var seconds: float = (Time.get_ticks_msec() - began) / 1000.0
	_builds_in = lerpf(_builds_in, seconds, 0.7)
	var next: TrueShape = TerrainShape.built()
	_nearest_next = INF
	_next_since = Time.get_ticks_msec()
	if _is_unwanted or _is_past(next):
		# One is long gone: this one comes too late. The next one need not wait until it is away.
		_give_up(old_id, old_middle)
		return
	_loader.leave_out(&"Player")
	# It comes in asleep and unseen, with its own numbers, while everybody still goes by the old land.
	_loader.around_each = func(begins: bool) -> void:
		TerrainShape.between = null if begins else _shape
		var scene: Node = _loader.place if begins else old_place
		if scene.is_inside_tree():
			get_tree().current_scene = scene
	doing = "put up"
	Ahead.old_is_seen = true
	await _loader.put_up(_before)
	Ahead.old_is_seen = false
	doing = "wait"
	_squares.expect(Rect2(_squares.shape.from_swiss(next.zero), Vector2.ZERO).grow(next.half))
	_zero_to = Vector2.INF
	var shores: ShoreMap = _shores.ask(_shape.land, next.zero)
	_next_lands = _loader.place.find_children("*", "FarLand", true, false)
	await get_tree().process_frame
	_old_layers = old_place.find_children("*", "CanvasLayer", true, false)
	get_tree().node_added.connect(_note_layer)
	# At the beginning of a physics step: then nobody sees that zero moves.
	if not _from_afar.is_empty():
		ahead.note(String(id), (Time.get_ticks_msec() - began) / 1000.0)
	var tries: int = 0
	_was_free = false
	while not _is_past(next) and not _is_unwanted:
		await get_tree().physics_frame
		if shores == null:
			shores = _shores.ask(_shape.land, next.zero)
		if not _from_afar.is_empty() and not is_shown and shores != null and not _is_past(next) and not _is_unwanted:
			_show_from_afar(next, shores)
		if shores != null and _can_change() and _wants_change() and _is_inside(next) and (_shape.inner == null or not _into.is_empty() or _is_outside() or _goes_over_early(next)):
			tries += 1
			_was_free = _is_down() and _is_free_in(next)
			if not _is_down() or _was_free or tries > waits_for_free * Engine.physics_ticks_per_second:
				break
	get_tree().node_added.disconnect(_note_layer)
	if _is_unwanted or _is_past(next):
		_give_up(old_id, old_middle)
		return
	get_tree().current_scene = _loader.place
	if is_shown:
		_of_the_flight(false)
	is_shown = false
	_from_afar = {}
	_go_to_zero(next.zero, shores)
	TerrainShape.between = null
	StandingTrees.end_next(true)
	doing = "swap"
	Journey.card = {}
	_swap(old_place)
	await _loader.wake(&"Player")
	for one: Node in ComesAlong.of(_player) + [_player]:
		one.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_craft) and not _craft.flying:
		await _clear_craft()
	_craft = null
	if is_instance_valid(_ground):
		_ground.go(_player.global_position)
	var walks: bool = _player.other_way == null
	# Who moves is not stuck in anything.
	var is_stuck: bool = not (_was_free and Vector2(_player.velocity.x, _player.velocity.z).length() > 0.5)
	if is_stuck and not walks and _is_down() and not _player.other_way is Piloting and not _player.other_way.in_water():
		await _clear_ride()
	if walks and is_stuck:
		_place.call(&"step_free", _player)
	doing = "clear up"
	await get_tree().process_frame
	Ahead.next_stands = true
	await _take_away(old_place)
	Ahead.next_stands = false
	StandingTrees.drop_left()
	slow_parts = _loader.slow_parts
	_loader.queue_free()
	if not walks and _player.other_way == null:
		_place.call(&"step_free", _player)
	doing = ""
	arrived += 1
	_is_changed = false
	_into = {}
	state = State.HOME
	set_process(false)


## On another core: towns kilometres away do not hold up what is near, see LateTowns.
func _put_off_towns(made: Node3D) -> void:
	var towns := made.get_node_or_null(^"World/FarTowns") as Node3D
	if towns != null:
		towns.owner = null
		towns.get_parent().remove_child(towns)
		_own_towns = towns


## How deep the player is in this region, metres; below 0 = outside.
func _depth_in(region: Dictionary) -> float:
	var off: Vector2 = (_shape.to_swiss(_player.global_position.x, _player.global_position.z) - region.middle).abs()
	return Regions.side_of(region) * 0.5 - maxf(off.x, off.y)


## How far inside of what has been built, metres; below 0 = outside.
func _inside(next: TrueShape) -> float:
	var here: Vector2 = next.from_swiss(_shape.to_swiss(_player.global_position.x, _player.global_position.z))
	return next.half - maxf(absf(here.x), absf(here.y))


func _is_inside(next: TrueShape) -> bool:
	if _player.other_way is WingSuit:
		# Soon they touch the ground, and outside of the place there would be none.
		return _inside(next) > 0.0
	return _inside(next) > (into_inside if not _into.is_empty() and _is_down() else inside_on_foot if _is_down() else -150.0)


## Nothing of the next place will stand where the player is and will be in a moment: then
## nobody has to be put aside.
func _is_free_in(next: TrueShape) -> bool:
	var room: float = WIDE_CAR if _player.other_way is Driving else WIDE_RIDE if _player.other_way != null else 0.45
	var at: Vector3 = _player.global_position
	for later: float in [0.0, 0.15, 0.3]:
		var there := Vector2(at.x + _player.velocity.x * later, at.z + _player.velocity.z * later)
		var spot: Vector2 = next.from_swiss(_shape.to_swiss(there.x, there.y))
		if next.building_distance(spot.x, spot.y) < room + 0.6 or next.is_wet(spot.x, spot.y) != _shape.is_wet(there.x, there.y) \
				or StandingTrees.next_stands_at(spot, room + 0.6) or RockField.of(next).stands_at(spot.x, spot.y, room):
			return false
	return true


## Outside of what has been built and going away from it. A bend round a wood or a knock is not
## going away yet: a place takes long to build.
func _is_past(next: TrueShape) -> bool:
	if not _from_afar.is_empty() and not _player.other_way is WingSuit:
		return _is_out_of_reach()
	if _is_inside(next):
		return false
	if _shape.inner == null and _misses(get_physics_process_delta_time()):
		return true
	if _shape.inner != null and not _is_outside():
		# Whoever stays near the end of the old place keeps the next one ready: thrown away, it would be built again at once.
		_next_since = Time.get_ticks_msec()
	var off: float = -_inside(next)
	_nearest_next = minf(_nearest_next, off)
	if off > _nearest_next + given_up_after or Time.get_ticks_msec() - _next_since > waits_most * 1000.0:
		return true
	var to: Vector2 = next.from_swiss(_shape.to_swiss(_player.global_position.x, _player.global_position.z))
	return off > far_past and Vector2(_player.velocity.x, _player.velocity.z).dot(-to.normalized()) < -2.0


## Will the player come down, or do they stand, where the place that is being built does not reach? True after a moment.
func _misses(delta: float) -> bool:
	var falls: bool = _player.other_way is WingSuit
	# Whoever moves may still get into it.
	if not falls and (not _is_down() or _player.velocity.length() > 2.0):
		_misses_for = 0.0
		return false
	_looked_ago += delta
	if _looked_ago < looks_every:
		return false
	var there: Vector3 = (_player.other_way as WingSuit).lands_about() if falls else _player.global_position
	var at: Vector2 = _shape.to_swiss(there.x, there.z)
	_misses_for = 0.0 if _builds_at.grow(-(inside_on_foot if not falls else 0.0)).has_point(at) else _misses_for + _looked_ago
	_looked_ago = 0.0
	return _misses_for > misses_most


func _is_outside() -> bool:
	return maxf(absf(_player.global_position.x), absf(_player.global_position.z)) > _shape.inner.half - (early_in_water if _needs_depth() else 0.0)


## From one open place into the next: the same land with the same trees, so one need not be outside.
func _goes_over_early(next: TrueShape) -> bool:
	return _shape.inner is OpenShape and next is OpenShape and _is_down() and _squares.is_ready_for_next() and _inside(next) > SettingOut.CHANGES_WITHIN \
			and SettingOut.may_change(_player.global_position, _player.velocity, _shape.inner.half)


## The simple land has lakes 1.6 m deep and no rivers: whoever dives or drifts goes over just before it.
func _needs_depth() -> bool:
	return _player.other_way != null and _player.other_way.in_water() or _player.other_way is LogRide


## From the middle of the old place towards the end that is nearest.
func _outwards() -> Vector2:
	var at: Vector3 = _player.global_position
	return Vector2(signf(at.x), 0.0) if absf(at.x) > absf(at.z) else Vector2(0.0, signf(at.z))


## What was built for the next place goes, and the land is again the one that stands.
func _give_up(old_id: StringName, old_middle: Vector2) -> void:
	_squares.expect(Rect2())
	StandingTrees.end_next(false)
	if is_shown:
		_hide_again()
	if not _from_afar.is_empty():
		_into = {}
	_from_afar = {}
	if _shape.inner != null:
		OpenShape.middle = old_middle
		TerrainShape.take_back(_shape.inner, old_id)
	_throw_away(_loader)
	_loader = null
	doing = ""
	state = State.AWAY if _shape.inner == null else State.LEAVING
	if _is_unwanted and state == State.LEAVING:
		_turn_back()


## Before another place is built nobody may still be working at the last one.
func clear_up() -> void:
	while _is_left:
		await get_tree().process_frame


## The craft that comes along: the one flown, else the nearest of one's own.
func _find_craft(who: Player) -> void:
	_craft = null
	if who.other_way is Piloting:
		_craft = (who.other_way as Piloting).craft
		return
	var most: float = brings_within
	for one: OwnCraft in OwnCraft.all(who):
		if is_instance_valid(one.craft) and one.craft.global_position.distance_to(who.global_position) < most:
			_craft = one.craft
			most = _craft.global_position.distance_to(who.global_position)


## It stands in the next place too, but not in a wall. A roof is only there when all is awake:
## until then it neither falls nor moves.
func _settle_craft() -> void:
	_craft.room = FlightRoom.here()
	if not _craft.flying and not _on_roof and not _player.other_way is Piloting:
		var stands: Vector3 = _craft.global_position
		var spot: Vector3 = _place.call(&"spot_near", stands, _craft.stands_on)
		_craft.global_position = Vector3(spot.x, maxf(spot.y - 0.05, stands.y) if spot.distance_to(stands) < 0.5 else spot.y, spot.z)
		Smooth.jump(_craft)
	_craft.set_physics_process(not _on_roof)
	_craft.home = _craft.global_transform


## Horse, car, sledge or the skier with room around them; simple trees and real ones stand elsewhere.
func _clear_ride() -> void:
	var rides: Array[Node3D] = _player.other_way.carries()
	var body: CharacterBody3D = _player
	if not rides.is_empty() and rides[0] is CharacterBody3D:
		body = rides[0]
	if body.get(&"floats") or not rides.is_empty() and rides[0] is FloatLog:
		return
	var by: Vector3 = await _place.call(&"step_free", body, WIDE_CAR if body is Vehicle else WIDE_RIDE)
	if by != Vector3.ZERO and is_instance_valid(body):
		body.global_position -= by
		_put_aside(by)


## Player, camera and all that comes along, a little further.
func _put_aside(by: Vector3) -> void:
	_player.global_position += by
	_player.get_node(^"CameraRig").call(&"shift", by)
	ComesAlong.tell(_player, by)


## The real trees stand elsewhere than the simple ones: not in the wings. The real roof may be
## a little higher or lower, or stand beside.
func _clear_craft() -> void:
	var stood: Vector3 = _craft.global_position
	if _on_roof:
		_on_roof = false
		var top: Vector3 = _roof_below(stood)
		_craft.global_position = top if top != Vector3.INF else _place.call(&"spot_near", stood, _craft.stands_on)
		_craft.set_physics_process(true)
		if top == Vector3.INF:
			await _place.call(&"step_free", _craft, _craft.stands_on)
	else:
		await _place.call(&"step_free", _craft, _craft.stands_on)
	if not is_instance_valid(_craft):
		return
	Smooth.jump(_craft)
	_craft.home = _craft.global_transform
	if _player.other_way is Piloting and _craft.global_position.distance_to(stood) > 2.0:
		# The camera comes along at once; the picture melts over it.
		var by: Vector3 = _craft.global_position - stood
		_player.global_position += by
		Smooth.jump(_player)
		_player.get_node(^"CameraRig").call(&"shift", by)


## Flat enough to stand on, and no ground; INF = no such roof.
func _roof_below(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.DOWN * 20.0)
	ray.exclude = [_craft.get_rid(), _player.get_rid()]
	var hit: Dictionary = _craft.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < flattest or (hit.position as Vector3).y - TerrainShape.shared().height_at(at.x, at.z) < roof_from:
		return Vector3.INF
	return hit.position


## On foot, in the water or rolling: a place must reach well beyond them, or the next one would open at once.
func _is_down() -> bool:
	if _player.other_way is Piloting:
		return not (_player.other_way as Piloting).craft.flying
	return not _player.other_way is Flying and not _player.other_way is WingSuit


func _throw_away(of: PlaceLoader) -> void:
	if _own_towns != null:
		_own_towns.free()
		_own_towns = null
	if of.place != null and of.place.is_inside_tree():
		Ahead.next_stands = true
		await of.take_down(of.place)
		Ahead.next_stands = false
	elif of.place != null:
		await of.throw_away()
	of.queue_free()


## The land that is seen and stood on now. While the next place is put up, TerrainShape.shared()
## is its land already, but everybody still stands on the simple one.
func land_now() -> TrueShape:
	return TerrainShape.shared() if state == State.HOME or _is_changed or _shape == null else _shape


## Everything that flies along gets the numbers of the next place.
func _move_zero(zero: Vector2, shores: ShoreMap) -> void:
	var by := Vector3(_shape.zero.x - zero.x, 0.0, zero.y - _shape.zero.y)
	moved_zero += 1
	_shape = StreamShape.around(zero, _shape.land, shores)
	if TerrainShape.between != null:
		TerrainShape.between = _shape
	_far_land.move_zero(zero, true)
	_relief.shift(Vector2(by.x, by.z))
	_place.get_node(^"Sky").call(&"move_zero", _shape, by, shadows_reach)
	_squares.position += by
	_ground.position += by
	_solids.clear()
	if is_instance_valid(_wide_towns):
		_wide_towns.position += by
	if is_instance_valid(_towns):
		_towns.position += by
	_player.global_position += by
	Smooth.jump(_player)
	for one: OwnCraft in OwnCraft.all(_player):
		one.shift(by)
	if _player.other_way != null:
		_player.other_way.shape = _shape
	_player.get_node(^"CameraRig").call(&"shift", by)


func _before(part: Node) -> void:
	for layer: Node in part.find_children("*", "CanvasLayer", true, false):
		layer.set_meta(&"was_seen", (layer as CanvasLayer).visible)


## In one frame: the new place is seen, and the same player goes on in it.
func _swap(old_place: Node3D) -> void:
	var at: Vector3 = _player.global_position
	var stood_over: float = _surface(_shape, at)
	_place = _loader.place
	_is_changed = true
	var next: TrueShape = TerrainShape.shared()
	var is_wet: bool = next.is_wet(at.x, at.z)
	if is_wet:
		_ground.go(_player.global_position)
	_solids.queue_free()
	PictureMelt.begin(get_viewport(), picture_seconds)
	if next is OpenShape:
		_leave_woods(next)
	NewGrowth.begin(_place)
	if _own_towns != null:
		var late := LateTowns.new(_own_towns)
		_own_towns = null
		_place.get_node(^"World").add_child(late)
		late.begin(_wide_towns, next)
	_loader.show_up()
	_place.propagate_call(&"take_over_light")
	var along: Array[Node] = ComesAlong.move(_player, _place)
	# The land of the place is finer than the simple one, and a house may stand there.
	_find_craft(_player)
	_on_roof = _craft != null and not _craft.flying and _craft.global_position.y - _shape.height_at(_craft.global_position.x, _craft.global_position.z) > roof_from
	var by := Vector3.ZERO
	if _is_down() and not (_on_roof and _player.other_way is Piloting):
		var room: float = _craft.stands_on if _player.other_way is Piloting else WIDE_CAR if _player.other_way is Driving else WIDE_RIDE
		var spot: Vector3 = _place.call(&"spot_near", at, room)
		by = Vector3(spot.x - at.x, 0.0, spot.z - at.z)
		by.y = _surface(next, at + by) - stood_over
		if not is_wet and not _floats():
			# Whoever had sunk in a little does not take that along: the ground of the place would hold them in it.
			by.y += clampf(stood_over - at.y, 0.0, most_sunk)
	elif not _is_down() and not next.is_wet(at.x, at.z):
		# Low in the air one keeps the height over the ground: the real land may lie some metres higher.
		by.y = maxf(clampf(at.y - stood_over, 0.0, keeps_over) - (at.y - next.height_at(at.x, at.z)), 0.0)
	_put_aside(by)
	for one: Node3D in ComesAlong.rides(_player):
		if one is CharacterBody3D and not one is Aircraft and (_player.other_way == null or not one in _player.other_way.carries()):
			# Horse and car that stand near by, each on its own ground.
			var stands: Vector3 = one.global_position
			if not is_wet:
				_ground.stand_on(next, stands)
			one.call(&"shift", Vector3.UP * (next.height_at(stands.x, stands.z) - _shape.height_at(stands.x - by.x, stands.z - by.z) - by.y))
	if not is_wet:
		_ground.stand_on(next, _player.global_position)
	if _craft != null:
		_settle_craft()
	var rig: Node3D = _player.get_node(^"CameraRig")
	for one: Node in along:
		one.propagate_call(&"place_changed")
	var eye := rig.get_node(^"Arm/Camera") as Camera3D
	eye.far = next.view_distance()
	eye.make_current()
	var way := _player.other_way as Flying
	if way != null and way.sinks:
		way.aim(_place.call(&"spot_near", _player.global_position))
	if not next is OpenShape:
		_drop_woods()
	_forget_old(old_place)


func _floats() -> bool:
	return _needs_depth() or _player.other_way is Helm or _player.other_way is Driving and (_player.other_way as Driving).what.floats


## What feet, wheels or a swimmer's body go by.
func _surface(land: TrueShape, at: Vector3) -> float:
	return maxf(land.height_at(at.x, at.z), land.water_level_at(at.x, at.z)) if _floats() else land.height_at(at.x, at.z)


func _note_layer(node: Node) -> void:
	if node is CanvasLayer:
		_old_layers.append(node)


func _forget_old(old_place: Node3D) -> void:
	for land: FarLand in _next_lands:
		land.take_relief(_far_land)
	old_place.visible = false
	old_place.process_mode = Node.PROCESS_MODE_DISABLED
	old_place.set(&"forgets", false)
	for layer: Variant in _old_layers:
		if is_instance_valid(layer) and old_place.is_ancestor_of(layer):
			(layer as CanvasLayer).visible = false
	_next_lands.clear()
	_old_layers.clear()
	_far_land = null
	_squares = null
	_relief = null
	_towns = null
	_wide_towns = null
	set_process(false)
