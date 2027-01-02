class_name NextPlace
extends Node
## One attempt to build a place while somebody moves over the land, from the first file that is read until it lives.
## Given up, it takes itself away and is gone: nobody else keeps anything of it. Hangs below WorldStream, which
## says when it is begun and does the change itself.

enum Phase {
	READ,      ## its scene file is read
	BUILD,     ## land and parts are worked out on other cores
	PUT_UP,    ## they enter the scene, asleep and unseen
	WAIT,      ## it stands ready
	SWAP,      ## it has taken over, its parts wake up
	CLEAR_UP,  ## the old place is taken away
}

enum Kind {
	BELOW,     ## where somebody gets slow and low, or walks towards the end of the old place
	INSIDE,    ## a modelled place that begins inside the old one or right behind its end
	FROM_AFAR, ## a modelled place for somebody who comes flying
}

## Main thread per frame for putting up and taking away, milliseconds.
@export var budget_ms: float = 3.0
## Into a place from INSIDE one goes over right behind its end, metres: there its ground is that of the open land.
@export var into_inside: float = 4.0
## On foot a place takes over only so far from its end, metres; in the air already so far outside.
@export var inside_on_foot: float = 80.0
@export var outside_in_air: float = 150.0
## Its grass and bushes are laid out for whoever is so near to its end, metres.
@export var lays_green: float = 120.0
## Outside already, but the woods around are not ready to fill the old place: waits at most so long, seconds.
@export var waits_for_woods: float = 6.0
@export_group("Given up")
## A place that stands ready beside the player is given up once they are so many metres farther from
## it than they have been, or going away so far outside, or after so many seconds.
@export var given_up_after: float = 120.0
@export var far_past: float = 300.0
@export var waits_most: float = 60.0
## Whoever falls or stands: will the place being built reach them? Looked at so often, and given up after so many seconds without.
@export var looks_every: float = 0.5
@export var misses_most: float = 0.9
## Whoever turns away from a place INSIDE is let go once they are so much farther from it, metres.
@export var turns_away: float = 60.0

var id: StringName
## Empty = open land.
var region: Dictionary
var kind: Kind
var phase: Phase = Phase.READ
var loader := PlaceLoader.new()
## Its land, once it has been built.
var land: TrueShape
## It is seen already, though nobody is in it.
var is_shown: bool = false
## False: as soon as it can be left off it goes.
var is_wanted: bool = true
## What it covers, Swiss coordinates.
var covers := Rect2()
## Found while one waits for the change: to search a whole place takes 10 ms, too long for the change itself.
var far_lands: Array[Node] = []
## Its far towns, not built yet: see LateTowns.
var own_towns: Node3D

var _player: Player
var _simple: TravellingLand
var _ahead: RegionAhead
var _grows: Array[Node] = []
var _began: int = Time.get_ticks_msec()
var _stands_since: int = 0
var _nearest: float = INF
var _nearest_edge: float = INF
var _misses_for: float = 0.0
var _looked_ago: float = 0.0
var _outside_for: float = 0.0


func _init(what: Dictionary, how: Kind, who: Player, simple: TravellingLand, ahead: RegionAhead) -> void:
	_ahead = ahead
	region = what
	kind = how
	id = StringName(region.get("id", &"open"))
	_player = who
	_simple = simple


# --- Building -------------------------------------------------------------------------

## point: the middle of an open place, Swiss coordinates. True = its parts are ready to be put up.
func build(point: Vector2, puts_off_towns: bool) -> bool:
	loader.budget_ms = budget_ms
	loader.gently = true
	add_child(loader)
	loader.fetch(Journey.scene_of(id))
	while not loader.is_fetched():
		await get_tree().process_frame
	StandingTrees.begin_next()
	if id == &"open":
		OpenShape.choose(point)
	phase = Phase.BUILD
	if puts_off_towns:
		loader.prepare = _put_off_towns
	covers = Rect2(region.middle, Vector2.ZERO).grow(Regions.side_of(region) * 0.5) if not region.is_empty() else Rect2(OpenShape.middle, Vector2.ZERO).grow(TerrainShape.USUAL_SIZE * 0.5)
	await loader.build(id)
	if loader.is_called_off:
		return false
	land = TerrainShape.built()
	_stands_since = Time.get_ticks_msec()
	return is_wanted and not is_past()


## It comes in asleep and unseen, with its own numbers, while everybody still goes by the old land.
func put_up(old_place: Node3D) -> void:
	phase = Phase.PUT_UP
	loader.leave_out(&"Player")
	loader.around_each = func(begins: bool) -> void:
		TerrainShape.between = null if begins else _simple.shape
		var scene: Node = loader.place if begins else old_place
		if scene.is_inside_tree():
			get_tree().current_scene = scene
	Ahead.old_is_seen = true
	await loader.put_up(_remember_layers)
	Ahead.old_is_seen = false
	phase = Phase.WAIT
	far_lands = loader.place.find_children("*", "FarLand", true, false)
	_grows = NewGrowth.of(loader.place)


func seconds() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0


## On another core: towns kilometres away do not hold up what is near, see LateTowns.
func _put_off_towns(made: Node3D) -> void:
	var towns := made.get_node_or_null(^"World/FarTowns") as Node3D
	if towns != null:
		towns.owner = null
		towns.get_parent().remove_child(towns)
		own_towns = towns


func _remember_layers(part: Node) -> void:
	for layer: Node in part.find_children("*", "CanvasLayer", true, false):
		layer.set_meta(&"was_seen", (layer as CanvasLayer).visible)


func _process(_delta: float) -> void:
	if phase == Phase.WAIT:
		_lay_green()


## Grass and bushes of the place that waits, as soon as somebody gets near it.
func _lay_green() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or inside() < -lays_green or Passing.is_on(get_tree()):
		return
	var eye: Vector3 = camera.global_position
	var there: Vector2 = _point_in(Vector2(eye.x, eye.z))
	NewGrowth.lay(_grows, Vector3(there.x, eye.y, there.y))


## What was not there before comes up out of the ground. Before zero moves.
func grow_up() -> void:
	var at: Vector3 = _player.global_position
	var old: TrueShape = _simple.shape.inner
	var was_inside: bool = old != null and maxf(absf(at.x), absf(at.z)) < old.half
	var was_seen: bool = is_shown and at.y - _simple.shape.height_at(at.x, at.z) < lays_green
	NewGrowth.begin(loader.place, old != null or StreamGrass.stands_in(get_tree()), was_inside or was_seen)


# --- Seen from afar -------------------------------------------------------------------

## The finished place is seen where it belongs, asleep, while one still flies over the simple land: zero is its own
## already. Its own far land and the woods around it wait until it takes over: those of the flight are there.
func show_from_afar() -> void:
	_see_own_surroundings(false)
	loader.place.visible = true
	_simple.open_for(land.half)
	is_shown = true


func hide_again() -> void:
	is_shown = false
	loader.place.visible = false
	_simple.close_again()


func _see_own_surroundings(on: bool) -> void:
	for one: Node in far_lands:
		(one as Node3D).visible = on
	for slope: Node in get_tree().get_nodes_in_group(&"outer_forest"):
		if loader.place.is_ancestor_of(slope):
			(slope as Node3D).visible = on


## It takes over: from now on it has a picture of its own.
func take_over() -> void:
	if is_shown:
		_see_own_surroundings(true)
	is_shown = false


# --- Where is the player? -------------------------------------------------------------

func _point_in(at: Vector2) -> Vector2:
	return land.from_swiss(_simple.shape.to_swiss(at.x, at.y))


## How far inside of it, metres; below 0 = outside.
func inside() -> float:
	var here: Vector2 = _point_in(Vector2(_player.global_position.x, _player.global_position.z))
	return land.half - maxf(absf(here.x), absf(here.y))


## The same for a region that has not been built yet.
func depth() -> float:
	var off: Vector2 = (_simple.shape.to_swiss(_player.global_position.x, _player.global_position.z) - region.middle).abs()
	return Regions.side_of(region) * 0.5 - maxf(off.x, off.y)


func holds_player() -> bool:
	if Going.is_falling(_player):
		# Soon they touch the ground, and outside of the place there would be none.
		return inside() > 0.0
	if not Going.is_down(_player):
		return inside() > -outside_in_air
	return inside() > (into_inside if kind != Kind.BELOW else inside_on_foot)


## Has the player come far enough out of the old place? From one open place into the next: the same land with the same
## trees, so one need not be outside.
func may_take_over() -> bool:
	var old: TrueShape = _simple.shape.inner
	if old == null or kind == Kind.INSIDE:
		return true
	if _simple.is_outside(_player):
		if not (old is OpenShape and land is OpenShape) or _simple.squares.is_ready_for_next():
			return true
		# The wood behind them belongs to the old place: first the one outside has to have it.
		_outside_for += get_physics_process_delta_time()
		return _outside_for > waits_for_woods
	return old is OpenShape and land is OpenShape and Going.is_down(_player) and _simple.squares.is_ready_for_next() \
			and inside() > SettingOut.CHANGES_WITHIN and SettingOut.may_change(_player.global_position, _player.velocity, old.half)


## Nothing of it will stand where the player is and will be in a moment: then nobody has to be put aside.
func is_free() -> bool:
	var room: float = Going.room_needed(_player)
	var at: Vector3 = _player.global_position
	for later: float in [0.0, 0.15, 0.3]:
		var there := Vector2(at.x + _player.velocity.x * later, at.z + _player.velocity.z * later)
		var spot: Vector2 = _point_in(there)
		if land.building_distance(spot.x, spot.y) < room + 0.6 or land.is_wet(spot.x, spot.y) != _simple.shape.is_wet(there.x, there.y) \
				or StandingTrees.next_stands_at(spot, room + 0.6) or RockField.of(land).stands_at(spot.x, spot.y, room):
			return false
	return true


# --- Is it still wanted? --------------------------------------------------------------

## While it is being built, every frame: has the player turned away, or will they be somewhere else? turned_back:
## they are well inside the old place again.
func look_after(delta: float, turned_back: bool) -> void:
	if phase >= Phase.SWAP:
		return
	if _simple.shape.inner != null:
		if kind == Kind.INSIDE:
			_nearest_edge = minf(_nearest_edge, -depth())
			is_wanted = is_wanted and -depth() <= _nearest_edge + turns_away
		elif turned_back:
			is_wanted = false
		if not is_wanted:
			loader.call_off()
	elif phase == Phase.BUILD and (_misses(delta) or _is_out_of_reach()):
		# Rather begin again at the right spot than finish a place where nobody will be.
		loader.call_off()


## Outside of what has been built and going away from it. A bend round a wood or a knock is not
## going away yet: a place takes long to build.
func is_past() -> bool:
	if kind == Kind.FROM_AFAR and not Going.is_falling(_player):
		return _is_out_of_reach()
	if holds_player():
		return false
	var old: TrueShape = _simple.shape.inner
	if old == null and _misses(get_physics_process_delta_time()):
		return true
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	if old != null and not _simple.is_outside(_player):
		# Whoever stays near the end of the old place keeps the next one ready: thrown away, it would be built again at once.
		_stands_since = Time.get_ticks_msec()
	var off: float = -inside()
	_nearest = minf(_nearest, off)
	if off > _nearest + given_up_after or Time.get_ticks_msec() - _stands_since > waits_most * 1000.0:
		return true
	return off > far_past and Vector2(_player.velocity.x, _player.velocity.z).dot(-_point_in(at).normalized()) < -2.0


## One has flown past the place from afar, or comes down somewhere else.
func _is_out_of_reach() -> bool:
	if kind != Kind.FROM_AFAR:
		return false
	var at: Vector2 = _simple.shape.to_swiss(_player.global_position.x, _player.global_position.z)
	if _ahead.is_gone(region, at, Going.over_the_map(_player)):
		return true
	return (Going.is_landing(_player) or Going.is_down(_player)) and depth() < 0.0


## Will the player come down, or do they stand, where it does not reach? True after a moment.
func _misses(delta: float) -> bool:
	var falls: bool = Going.is_falling(_player)
	# Whoever moves may still get into it.
	if not falls and (not Going.is_down(_player) or _player.velocity.length() > 2.0):
		_misses_for = 0.0
		return false
	_looked_ago += delta
	if _looked_ago < looks_every:
		return false
	var there: Vector3 = Going.soon_at(_player, 0.0)
	var at: Vector2 = _simple.shape.to_swiss(there.x, there.z)
	_misses_for = 0.0 if covers.grow(-(inside_on_foot if not falls else 0.0)).has_point(at) else _misses_for + _looked_ago
	_looked_ago = 0.0
	return _misses_for > misses_most


# --- The end --------------------------------------------------------------------------

## Nobody needs it: what there is of it goes, a little in each frame, and then it is gone itself.
func give_up() -> void:
	# Nothing is laid out any more in what is being taken apart.
	set_process(false)
	StandingTrees.end_next(false)
	if own_towns != null:
		own_towns.free()
		own_towns = null
	if loader.place != null and loader.place.is_inside_tree():
		Ahead.next_stands = true
		await loader.take_down(loader.place)
		Ahead.next_stands = false
	elif loader.place != null:
		await loader.throw_away()
	queue_free()
