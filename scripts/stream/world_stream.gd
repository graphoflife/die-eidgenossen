class_name WorldStream
extends Node
## Flying, driving and walking without a stop, see docs/STREAMING.md. Whoever leaves a place takes sky and simple
## land along (TravellingLand); the place goes, and where one gets slow and low the next one is built on other
## cores (NextPlace) and takes over (Arriving). Only the order of things is decided here. Hangs below Journey; the
## place asks it first when somebody goes over the end of its square.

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
## So long a place takes that has not been built yet, seconds. First guess.
@export var builds_in: float = 20.0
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
## The land seen while flying melts into the real place in this time.
@export var picture_seconds: float = 0.8
@export_group("Places from afar")
## A finished place that is seen from afar takes over for whoever is lower than `low` and slower than `slow`, or
## lower and slower than this, metres over the land and m/s: they could touch it.
@export var touches: float = 120.0
@export var touches_below: float = 120.0
## A modelled place one flies out of stays in sight so far, metres.
@export var seen_until: float = 3500.0

## Whoever is so much farther inside again than where they set out from does not want to leave any more, metres.
const TURNED_BACK: float = 60.0
## Into a modelled region one goes over right behind its end, metres: there its ground is that of the open land.
const INTO_INSIDE: float = 4.0
const DOING: Dictionary[NextPlace.Phase, String] = {NextPlace.Phase.READ: "read", NextPlace.Phase.BUILD: "build", NextPlace.Phase.PUT_UP: "put up",
		NextPlace.Phase.WAIT: "wait", NextPlace.Phase.SWAP: "swap", NextPlace.Phase.CLEAR_UP: "clear up"}

## Off, flying goes on from square to square with a pause each time. Box in the F1 menu.
var is_on: bool = true

var state: State = State.HOME
## The simple land that travels along.
var land := TravellingLand.new()
## The place that is being built, stands ready or is just taking over; null = none.
var next: NextPlace
## Which modelled place is due for somebody who flies.
var ahead := RegionAhead.new()
## So often a place has come in, for tests.
var arrived: int = 0
## What happens just now, in a word, for tests.
var doing: String:
	get:
		return "let go" if _lets_go else DOING[next.phase] if next != null else ""
## Parts of the last place that took more than budget_ms on the main thread: [name, ms, of them own work].
var slow_parts: Array = []
## Measures its own work, for tests.
var work := OwnWork.new()

var _place: Node3D
var _player: Player
var _lets_go: bool = false
var _is_hidden: bool = false
var _slow_for: float = 0.0
var _builds_in: float = 0.0
## This town or valley lies inside the square one leaves, or is the one somebody has set out for: the old place goes
## although one stands in it. Empty = none.
var _into: Dictionary = {}
## So near the end of the place it was left, metres. Further in than that and a little more, one has turned back.
var _left_within: float = 0.0
var _zero := MovingZero.new()
var _last_heights := LastHeights.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_builds_in = builds_in
	# Before everything that moves.
	process_physics_priority = -10
	set_process(false)
	add_child(land)
	add_child(FirstProbe.new())
	Breath.begin(get_tree())


func _exit_tree() -> void:
	_zero.shores.forget()


# --- Questions ------------------------------------------------------------------------

func is_away() -> bool:
	return state != State.HOME


## The next place is seen and stood on already; only its last parts wake up and the old one is taken away.
func is_changed() -> bool:
	return next != null and next.phase >= NextPlace.Phase.SWAP


## A place that somebody comes flying to is seen, though they are not in it yet.
func is_shown() -> bool:
	return next != null and next.is_shown


## The modelled place somebody comes flying to and that is being built for them; empty = none.
func from_afar() -> Dictionary:
	return next.region if next != null and next.kind == NextPlace.Kind.FROM_AFAR else {}


## The land that is seen and stood on now. While the next place is put up, TerrainShape.shared()
## is its land already, but everybody still stands on the simple one.
func land_now() -> TerrainShape:
	return TerrainShape.shared() if state == State.HOME or is_changed() or land.shape == null else land.shape


## Away, and everything around stands: woods, zero is near.
func is_settled() -> bool:
	return state == State.AWAY and not _zero.is_due and is_instance_valid(land.squares) and land.squares.is_complete()


## One nears the end of a place, and nothing has been begun yet.
func is_setting_out() -> bool:
	return state == State.LEAVING and doing == ""


## So long it takes until a place stands, as far as known, seconds.
func takes() -> float:
	return _builds_in * 1.3


## A modelled place that somebody in an open one flies towards; empty = none.
func region_to_set_out_for(who: Player, over: TrueShape) -> Dictionary:
	return ahead.to_set_out_for(who, over) if is_on else {}


# --- For whoever moves ----------------------------------------------------------------

## Behind a cloud nobody sees the place go or wants down: it goes quickly, and no new one is begun. See WayGame.
func hide(on: bool) -> void:
	if on == _is_hidden:
		return
	_is_hidden = on
	budget_ms = budget_ms * hidden_quick if on else budget_ms / hidden_quick


## Somebody begins to fly: what a start from here needs is read ahead.
func prepare() -> void:
	var home := TerrainShape.shared() as TrueShape
	if is_on and home != null and not home.land.is_big_map():
		SwissLand.warm_up()


## Who flies towards the end of all heights is held back softly.
func hold_back(at: Vector3, flight: Vector3) -> Vector3:
	var shape := TerrainShape.shared() as TrueShape
	_last_heights.holds = false
	return flight if state == State.HOME or shape == null else _last_heights.hold_back(shape.to_swiss(at.x, at.z), flight)


## Whoever comes down needs ground at once, on a lake its simple bed: one lands and swims before the place is there.
func make_ground(at: Vector3) -> void:
	if state != State.HOME and not is_changed() and is_instance_valid(land.ground) and not land.ground.is_queued_for_deletion():
		land.ground.make_sure(at)


## The nearest free spot to come down on.
func landing_spot(at: Vector3) -> Vector3:
	if is_changed():
		return (_place as PlaceRoot).spot_near(at)
	return at if state == State.HOME else land.free_spot(at)


# --- Leaving --------------------------------------------------------------------------

## The big map, null while it is still being read.
func _big_map(home: TrueShape) -> SwissLand:
	if home.land.is_big_map():
		return home.land
	prepare()
	return SwissLand.big_now()


## False if this cannot be done here, then the old way has to serve.
## into: this region begins here or just ahead, inside this place.
func leave(into: Dictionary = {}) -> bool:
	if is_setting_out() and _into.is_empty() and not into.is_empty():
		_into = into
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
	var shores: ShoreMap = home.shores if home is OpenShape and big == home.land else _zero.shores.ask(big, home.zero)
	if shores == null:
		return true
	_player = get_tree().get_first_node_in_group(&"player")
	_into = into
	_left_within = maxf(SettingOut.to_end(_player.global_position, home.half), SettingOut.SURROUND)
	land.begin(_place, home, big, shores)
	state = State.LEAVING
	set_process(true)
	ComesAlong.tell(_player, Vector3.ZERO)
	return true


## Came back before the place was gone.
func _turn_back() -> void:
	TerrainShape.between = null
	state = State.HOME
	ComesAlong.tell(_player, Vector3.ZERO)
	land.end_at(TerrainShape.shared() as TrueShape, _player.global_position)
	set_process(false)


## The old place goes, a few parts per frame.
func _let_go() -> void:
	_lets_go = true
	# A mission of the old place ends with it.
	Journey.card = {}
	TerrainShape.stands_in = &"open"
	await OldPlace.new(_place).empty(_player, land, budget_ms)
	land.renew_towns()
	_lets_go = false
	state = State.AWAY


## An open place goes soon, a modelled one is seen for a while yet, unless the next one is due.
func _leaves_from(outside: float) -> float:
	if Going.is_landing(_player) or not Going.is_flying(_player):
		return 0.0
	if land.shape.inner is OpenShape or outside > leaves_after and not ahead.for_flier(_player, land.shape, TerrainShape.place).is_empty():
		return leaves_after
	return seen_until


# --- Journeys -------------------------------------------------------------------------

## A journey begins: nothing may be half done. The old place stays a place with
## Sky, Player and FarLand, which is all a Flight needs.
## at_once: whoever calls sees to clear_up() later.
func settle(at_once: bool = false) -> void:
	if is_setting_out():
		# The old place still stands: whoever only hovers over its border would wait for ever.
		_turn_back()
	elif state == State.COMING and not is_changed():
		next.is_wanted = false
		if next.phase <= NextPlace.Phase.BUILD:
			next.loader.call_off()
			if land.shape.inner == null:
				# Nothing of it is in the picture: the parts in work are finished on their cores meanwhile.
				next = null
				state = State.AWAY
				if not at_once:
					await clear_up()
	while state == State.COMING or state == State.LEAVING:
		await get_tree().process_frame
	if state == State.AWAY:
		state = State.HOME
		set_process(false)


## Before another place is built nobody may still be working at the last one.
func clear_up() -> void:
	while get_children().any(func(one: Node) -> bool: return one is NextPlace and one != next):
		await get_tree().process_frame


# --- Every frame ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_instance_valid(_player):
		work.of(_go_along.bind(delta))


func _go_along(delta: float) -> void:
	work.mark("")
	var at: Vector3 = _player.global_position
	land.follow(at, _player.velocity, delta, work.mark)
	if state != State.LEAVING or maxf(absf(at.x), absf(at.z)) >= land.shape.half:
		land.carry(_player, at)
	if state != State.LEAVING:
		land.follow_solids(at)
	work.mark("ground")
	land.follow_towns(at, _player.velocity, delta)
	work.mark("towns")
	match state:
		State.COMING:
			next.look_after(delta, _has_turned_back(at))
		State.LEAVING when not _lets_go:
			_look_at_the_end(at)
		State.AWAY:
			_look_below(at, delta)


## Well inside the old place again: the next one is not needed.
func _has_turned_back(at: Vector3) -> bool:
	return land.shape.inner != null and SettingOut.to_end(at, land.shape.inner.half) > _left_within + TURNED_BACK


func _look_at_the_end(at: Vector3) -> void:
	var outside: float = -SettingOut.to_end(at, land.shape.inner.half)
	if not Going.is_flying(_player):
		if _player.other_way == null and not _player.is_physics_processing():
			# In a talk or a scene: the old place stays until it is over.
			return
		# On foot the next place is begun before one is outside; the old one stays until it is there.
		if outside < leaves_after and (not _into.is_empty() or SettingOut.is_due(at, _player.velocity, land.shape.inner.half, takes())):
			_come_down()
			return
	if not _into.is_empty():
		if land.squares.is_complete():
			_let_go()
	elif outside > _leaves_from(outside) and land.squares.is_complete():
		_let_go()
	elif _has_turned_back(at):
		_turn_back()


func _look_below(at: Vector3, delta: float) -> void:
	if maxf(absf(at.x), absf(at.z)) > zero_after:
		_zero.is_due = true
	if _is_hidden:
		_slow_for = 0.0
		return
	var due: Dictionary = {} if _zero.is_due else ahead.for_flier(_player, land.shape)
	if not due.is_empty():
		_come_down(due)
		return
	var over: float = at.y - land.shape.height_at(at.x, at.z)
	if Going.is_falling(_player) and over < falls_from:
		# Whoever has jumped out will land here: every second in the air is one for the place.
		_come_down()
		return
	# An aeroplane is always slow: only close to the ground it wants to land.
	var pilots: bool = Going.is_flying(_player) and Going.craft(_player) != null
	# Who comes down: first the feet on the ground or in the water, then the work for the place.
	var is_slow: bool = over < (plane_low if pilots else low) and _player.velocity.length() < slow and not _last_heights.holds and not Going.is_landing(_player)
	_slow_for = _slow_for + delta if is_slow else 0.0
	if _slow_for > (plane_must_last if pilots else must_last):
		_come_down()


## Zero moves at the beginning of a physics step: whatever flies is then drawn on between the step before and this
## one, and nobody sees it.
func _physics_process(_delta: float) -> void:
	if not _zero.is_due:
		return
	if state != State.AWAY or not is_instance_valid(_player):
		_zero.forget()
		return
	var to: Vector2 = _zero.where(land, _player.global_position)
	if to != Vector2.INF:
		_go_to_zero(to, _zero.shores.ask(land.shape.land, to))


## Zero comes along, and with it everything that flies.
func _go_to_zero(zero: Vector2, shores: ShoreMap) -> void:
	var by := Vector3(land.shape.zero.x - zero.x, 0.0, zero.y - land.shape.zero.y)
	land.move_zero(zero, shores, _player)
	ComesAlong.tell(_player, by)


# --- The next place -------------------------------------------------------------------

## The place below is built while one flies or walks on, and takes over. coming_to: this one, for somebody who comes flying.
func _come_down(coming_to: Dictionary = {}) -> void:
	_slow_for = 0.0
	var old := OldPlace.new(_place)
	var old_id: StringName = TerrainShape.place
	var old_middle: Vector2 = OpenShape.middle
	var where: WhereNext = WhereNext.look(_player, land.shape, old_id, ahead_seconds, _builds_in)
	var kind: NextPlace.Kind = NextPlace.Kind.BELOW
	var region: Dictionary = where.region
	if not coming_to.is_empty():
		kind = NextPlace.Kind.FROM_AFAR
		region = coming_to
	elif not _into.is_empty() or where.is_right_behind:
		kind = NextPlace.Kind.INSIDE
		region = _into if not _into.is_empty() else region
		_into = region
	var one := NextPlace.new(region, kind, _player, land, ahead)
	one.budget_ms = budget_ms
	one.into_inside = INTO_INSIDE
	next = one
	state = State.COMING
	add_child(one)
	Journey.came_from = &""
	Journey.arrive_at = Vector2.INF
	Journey.arrive_turn = INF
	var stands: bool = await one.build(where.middle, is_instance_valid(land.wide_towns) and land.wide_towns.visible)
	if one.land != null:
		_builds_in = lerpf(_builds_in, one.seconds(), 0.7)
	if not stands:
		# This one comes too late. The next one need not wait until it is away.
		_give_up(one, old_id, old_middle)
		return
	await one.put_up(old.node)
	if one.kind == NextPlace.Kind.FROM_AFAR:
		ahead.note(String(one.id), one.seconds())
	var shores: ShoreMap = await _wait_for_change(one, old)
	if shores == null:
		_give_up(one, old_id, old_middle)
		return
	await _wake_up(one, _change_over(one, old, shores), old)


## Until the player is where the finished place may take over. Gives back the shores around its zero; null = nobody
## comes to it any more.
func _wait_for_change(one: NextPlace, old: OldPlace) -> ShoreMap:
	land.squares.expect(Rect2(land.squares.shape.from_swiss(one.land.zero), Vector2.ZERO).grow(one.land.half))
	_zero.forget()
	var shores: ShoreMap = _zero.shores.ask(land.shape.land, one.land.zero)
	await get_tree().process_frame
	old.watch()
	var until: int = -1
	while one.is_wanted and not one.is_past():
		# At the beginning of a physics step: then nobody sees that zero moves.
		await get_tree().physics_frame
		if shores == null:
			shores = _zero.shores.ask(land.shape.land, one.land.zero)
			continue
		if one.kind == NextPlace.Kind.FROM_AFAR and not one.is_shown and one.is_wanted and not one.is_past():
			_go_to_zero(one.land.zero, shores)
			PictureMelt.begin(get_viewport(), picture_seconds)
			one.show_from_afar()
		if Going.can_change(_player) and one.holds_player() and _wants_change(one) and one.may_take_over():
			until = Engine.get_physics_frames() + int(waits_for_free * Engine.physics_ticks_per_second) if until < 0 else until
			if not Going.is_down(_player) or one.is_free() or Engine.get_physics_frames() > until:
				break
	old.unwatch()
	return shores if one.is_wanted and not one.is_past() else null


## Whoever flies high or fast over a place from afar only looks at it: to take over would cost two long pictures for nothing.
func _wants_change(one: NextPlace) -> bool:
	if one.kind != NextPlace.Kind.FROM_AFAR or not Going.is_flying(_player) or Going.is_landing(_player):
		return true
	var over: float = _player.global_position.y - land.shape.height_at(_player.global_position.x, _player.global_position.z)
	var speed: float = _player.velocity.length()
	return over < low and speed < slow or over < touches and speed < touches_below


## What was built for the next place goes, and the land is again the one that stands.
func _give_up(one: NextPlace, old_id: StringName, old_middle: Vector2) -> void:
	if one != next:
		# A journey has begun meanwhile: nothing here is waiting for it.
		one.give_up()
		return
	next = null
	land.squares.expect(Rect2())
	if one.is_shown:
		PictureMelt.begin(get_viewport(), picture_seconds)
		one.hide_again()
	one.give_up()
	if one.kind == NextPlace.Kind.FROM_AFAR:
		_into = {}
	if land.shape.inner == null:
		state = State.AWAY
		return
	OpenShape.middle = old_middle
	TerrainShape.take_back(land.shape.inner, old_id)
	state = State.LEAVING
	if not one.is_wanted:
		_turn_back()


## In one frame: the new place is seen, and the same player goes on in it.
func _change_over(one: NextPlace, old: OldPlace, shores: ShoreMap) -> Arriving:
	var was_free: bool = Going.is_down(_player) and one.is_free()
	_place = one.loader.place
	get_tree().current_scene = _place
	one.grow_up()
	one.take_over()
	_go_to_zero(one.land.zero, shores)
	var arriving := Arriving.new(_player, was_free, land)
	TerrainShape.between = null
	StandingTrees.end_next(true)
	Journey.card = {}
	one.phase = NextPlace.Phase.SWAP
	var shape: TrueShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	if shape.is_wet(at.x, at.z):
		land.ground.go(at)
	land.solids.queue_free()
	PictureMelt.begin(get_viewport(), picture_seconds)
	if shape is OpenShape:
		land.leave_woods_with(_place, shape)
	if one.own_towns != null:
		var late := LateTowns.new(one.own_towns)
		one.own_towns = null
		_place.get_node(^"World").add_child(late)
		late.begin(land.wide_towns, shape)
	one.loader.show_up()
	# Only the shadow of the mountains takes part, and it hangs in the sky: to ask the whole place took 7 ms.
	_place.get_node(^"Sky").propagate_call(&"take_over_light")
	var along: Array[Node] = ComesAlong.move(_player, _place)
	arriving.stand(_place as PlaceRoot, shape)
	for part: Node in along:
		part.propagate_call(&"place_changed")
	CameraRig.of(_player).look_as_far_as(shape.view_distance())
	if not shape is OpenShape:
		land.drop_woods()
	for part: FarLand in one.far_lands:
		part.take_relief(land.far_land)
	old.hide()
	land.forget()
	set_process(false)
	return arriving


## The parts of the new place begin to live, and the old one is taken away.
func _wake_up(one: NextPlace, arriving: Arriving, old: OldPlace) -> void:
	# The picture of the change is long enough.
	await get_tree().process_frame
	await one.loader.wake(&"Player")
	for part: Node in ComesAlong.of(_player) + [_player]:
		part.process_mode = Node.PROCESS_MODE_INHERIT
	var walks: bool = _player.other_way == null
	await arriving.settle_in()
	one.phase = NextPlace.Phase.CLEAR_UP
	await get_tree().process_frame
	await old.take_away(budget_ms)
	slow_parts = one.loader.slow_parts
	if not walks and _player.other_way == null:
		(_place as PlaceRoot).step_free(_player)
	next = null
	one.queue_free()
	arrived += 1
	_into = {}
	state = State.HOME
	set_process(false)
