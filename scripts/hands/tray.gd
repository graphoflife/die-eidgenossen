class_name Tray
extends Carried
## A round board on the left hand, with things on it that want to slide. It
## knows no inn and no people: put one anywhere, and everything that is Carried
## and stands near can be loaded onto it.
##
##   interact       take something onto it or set something down, in passing; hold = go on
##   aim, held      steady it with both hands: then mouse or right stick lean it
##   use            the right hand catches what is about to go
##   roll           spin round somebody, with the tray over the heads
##   sneak          duck, without getting slower
##
## Who wants what is on it joins the group &"wants" and has wants(thing) -> bool,
## place_for(thing) -> Vector3 and given(thing). Who fills things joins &"fills"
## and has fills(thing) -> bool and fill(thing).

signal took_on(thing: Carried)
signal gave(thing: Carried)
signal fell(thing: Carried)
## The right hand caught it, or the lean was corrected at the last moment.
signal saved(thing: Carried)

const WANTS: StringName = &"wants"
const FILLS: StringName = &"fills"
const THICK: float = 0.018

@export var most: int = 6
## The free hand reaches so far while walking past, metres.
@export var reach_past: float = 1.55
## Seconds between two things while the key is held.
@export var next_after: float = 0.24
@export_group("Lean")
## How far the board leans for each m/s² the body speeds up or turns, radians.
@export var gives: float = 0.027
## The same change pushes the things themselves so much.
@export var pushes: float = 0.17
## How quickly it answers, swings per second; steadied in both hands.
@export var quick: float = 2.1
@export var quick_steady: float = 3.4
## Farthest lean by the player's own hand, radians.
@export var hand_leans: float = 0.24
## Both hands on it: the body disturbs it so much less.
@export var steady_calms: float = 0.55
@export var steady_pace: float = 0.80
## Leans towards where the weight lies.
@export var weight_leans: float = 0.10
@export var step_wobble: float = 0.010
@export_subgroup("Mouse")
@export var mouse_leans: float = 0.010
@export var mouse_lets_go: float = 1.6
@export_group("Catching")
## From this much tipping on the hand finds it, 0-1.
@export var catches_from: float = 0.10
## So long after it fell it can still be snatched, seconds.
@export var last_chance: float = 0.28
@export var catch_pause: float = 0.42

var board := TrayLoad.new()
var lean := Vector2.ZERO
var steady: bool = false

var _swing := Vector2.ZERO
var _wish := Vector2.ZERO
var _push := Vector2.ZERO
var _speed_before := Vector3.ZERO
var _place_before := Vector3.INF
var _wait: float = 0.0
var _pause: float = 0.0
var _buzz: float = 0.0
var _reach_to := Vector3.INF
var _reach_left: float = 0.0
var _last_fallen: Carried
var _fallen_for: float = 10.0
## Things on their way onto the board: where they came from, and how much of the way is left.
var _coming: Dictionary[Carried, Array] = {}
var _slide_sound: AudioStreamPlayer3D
var _clink_pause: float = 0.0


func _init() -> void:
	title = "tray"


func _ready() -> void:
	super()
	add_child(_draw())
	SkillSounds.prepare([&"clay_clink", &"clay_slide", &"pour"])
	_slide_sound = Sounds.player_3d(self, &"clay_slide", -60.0, 3.0, Sounds.NEAR, true)
	board.clinked.connect(func(speed: float) -> void: _clink(speed, 1.0))
	board.knocked_rim.connect(_on_rim)
	board.fell.connect(_on_fell)
	board.teetered.connect(func(piece: TrayLoad.Piece) -> void:
		SkillSounds.play(self, &"clay_clink", piece.thing.global_position, -5.0, 0.72))
	board.saved.connect(func(piece: TrayLoad.Piece) -> void:
		if hands != null:
			hands.felt.emit(0.35, 0.06)
		saved.emit(piece.thing))


func things() -> Array[Carried]:
	var all: Array[Carried] = []
	for one: TrayLoad.Piece in board.pieces:
		all.append(one.thing)
	return all


## A shove from outside, m/s in the world.
func nudge(way: Vector3) -> void:
	if hands == null:
		return
	var into: Vector3 = hands.player.get_node("Body").global_basis.inverse() * way
	_swing += Vector2(into.x, into.z) * 1.6
	for one: TrayLoad.Piece in board.pieces:
		one.speed += Vector2(into.x, into.z) * 0.22
	_clink(0.35, 0.9)


# --- As a thing in the hand --------------------------------------------------------

func best_hand() -> int:
	return 0


func works_itself() -> bool:
	return true


func spins() -> bool:
	return true


func pace() -> float:
	return steady_pace if steady else 1.0


func footprint() -> float:
	return board.radius


## The hand is under the board, near its middle.
func grip() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0.02, -0.030, 0.0))


func place_in_hand(side: float, raised: float) -> Transform3D:
	var both: float = 1.0 if steady else 0.0
	var spin: float = _spin_share()
	# Beside the shoulder: over the heads of those who sit, and the bearer sees it.
	var at := Vector3(side * lerpf(lerpf(0.43, 0.36, both), 0.16, spin), lerpf(lerpf(1.38, 1.36, both), 1.76, spin) + 0.05 * raised, lerpf(lerpf(-0.20, -0.30, both), -0.10, spin))
	return Transform3D(Basis(Vector3.RIGHT, lean.y) * Basis(Vector3.BACK, -lean.x), at)


## Over the heads in the middle of a spin.
func _spin_share() -> float:
	if hands == null or hands.player.moves.kind != Moves.Kind.SPIN:
		return 0.0
	return smoothstep(0.0, 0.28, hands.player.moves.time) * smoothstep(1.0, 0.72, hands.player.moves.time)


func jolt() -> bool:
	_swing += Vector2.from_angle(randf() * TAU) * 3.2
	return false


func _taken() -> void:
	_speed_before = hands.player.velocity
	_place_before = Vector3.INF
	_push = Vector2.ZERO
	_wait = 0.25


func _put_down() -> void:
	_let_be()
	for one: TrayLoad.Piece in board.pieces:
		one.speed = Vector2.ZERO
		one.over = 0.0
	_show(1.0)


func _let_go() -> void:
	for one: TrayLoad.Piece in board.pieces:
		one.thing.fall(velocity + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 0.8), randf_range(-0.8, 0.8)))
		fell.emit(one.thing)
	board.pieces.clear()
	_coming.clear()
	_let_be()


func _land(speed: float, on_water: bool) -> void:
	if not on_water and speed > 0.8:
		SkillSounds.play(self, &"step_wood", global_position, 2.0, 0.7)
	rotation = Vector3(0, rotation.y, 0)
	rest_here()


## Nothing of it stays in camera, hands or ears.
func _let_be() -> void:
	steady = false
	lean = Vector2.ZERO
	_swing = Vector2.ZERO
	_wish = Vector2.ZERO
	_reach_to = Vector3.INF
	_slide_sound.stop()


# --- What the player does with it ----------------------------------------------------

func _input(event: InputEvent) -> void:
	if steady and event is InputEventMouseMotion:
		_wish = (_wish + (event as InputEventMouseMotion).screen_relative * mouse_leans).limit_length(1.0)


func work(delta: float) -> void:
	var right_free: bool = hands.is_free(1)
	steady = Input.is_action_pressed(&"aim")
	_wait = maxf(_wait - delta, 0.0)
	_pause = maxf(_pause - delta, 0.0)
	if right_free and Input.is_action_just_pressed(&"use") and _pause <= 0.0:
		_catch()
	if right_free:
		_serve()


## Next thing the free hand can do here: a Callable, and the words for it.
func _next() -> Array:
	var from: Vector3 = hands.player.global_position
	for filler: Node3D in get_tree().get_nodes_in_group(FILLS):
		if _near(filler.global_position, from, reach_past + 0.3):
			for one: Carried in things():
				if filler.call("fills", one):
					return ["Fill the " + one.title, _fill.bind(filler, one)]
	for one: Carried in things():
		var best := Vector3.INF
		var who: Node3D = null
		for wanting: Node3D in get_tree().get_nodes_in_group(WANTS):
			if not _near(wanting.global_position, from, 4.0) or not wanting.call("wants", one):
				continue
			var place: Vector3 = wanting.call("place_for", one)
			if place != Vector3.INF and _near(place, from, reach_past) and (who == null or place.distance_to(from) < best.distance_to(from)):
				best = place
				who = wanting
		if who != null:
			return ["Set the %s down" % one.title, _give.bind(one, best, who)]
	if board.pieces.size() < most:
		var nearest: Carried = null
		for one: Carried in get_tree().get_nodes_in_group(GROUP):
			if one != self and not one is Tray and one.can_ride() and one.can_be_taken() and one.state == State.STANDS and _near(one.global_position, from, reach_past):
				if nearest == null or one.global_position.distance_to(from) < nearest.global_position.distance_to(from):
					nearest = one
		if nearest != null and board.free_spot(nearest.footprint()) != Vector2.INF:
			return ["Take the " + nearest.title, _take.bind(nearest)]
	return []


func _near(place: Vector3, from: Vector3, far: float) -> bool:
	return absf(place.y - from.y) < 1.9 and Vector2(place.x - from.x, place.z - from.z).length() < far


func _serve() -> void:
	var next: Array = _next()
	if next.is_empty():
		if Input.is_action_just_pressed(&"interact") and not board.pieces.is_empty():
			var place: Vector3 = hands.level_place(1)
			if place != Vector3.INF and place.y > hands.player.global_position.y + 0.3:
				_give(board.pieces[-1].thing, place, null)
		return
	Prompt.offer(next[0])
	if Input.is_action_just_pressed(&"interact") or Input.is_action_pressed(&"interact") and _wait <= 0.0:
		_wait = next_after
		(next[1] as Callable).call()


func _take(thing: Carried) -> void:
	var spot: Vector2 = board.free_spot(thing.footprint())
	var from: Transform3D = thing.global_transform
	thing.ride(hands)
	board.add(thing, spot)
	_coming[thing] = [from, 1.0]
	_reach(from.origin)
	# A thing put on aside pulls that side down.
	_swing += spot * 1.5
	hands.felt.emit(0.12 + 0.1 * thing.weight, 0.04)
	took_on.emit(thing)


func _give(thing: Carried, place: Vector3, who: Node3D) -> void:
	_forget(thing)
	_reach(place)
	var from: Transform3D = thing.global_transform
	thing.stand_at(Transform3D(Basis(Vector3.UP, from.basis.get_euler().y), place))
	if who != null:
		who.call("given", thing)
	thing.glide_from(from)
	SkillSounds.play(self, &"step_wood", place, -9.0, 1.5)
	hands.felt.emit(0.18, 0.04)
	gave.emit(thing)


func _fill(filler: Node3D, thing: Carried) -> void:
	filler.call("fill", thing)
	_wait = next_after * 1.35
	_reach(filler.global_position + Vector3.UP * 0.7)
	SkillSounds.play(self, &"pour", filler.global_position + Vector3.UP * 0.6, -5.0, 1.0)
	hands.felt.emit(0.08, 0.2)


func _forget(thing: Carried) -> void:
	_coming.erase(thing)
	for one: TrayLoad.Piece in board.pieces:
		if one.thing == thing:
			board.pieces.erase(one)
			return


## The free hand goes for whatever is nearest to falling, or has just begun to.
func _catch() -> void:
	_pause = catch_pause
	if is_instance_valid(_last_fallen) and _fallen_for < last_chance and _last_fallen.state == State.FALLS:
		var thing: Carried = _last_fallen
		_last_fallen = null
		var from: Transform3D = thing.global_transform
		thing.ride(hands)
		board.add(thing, board.free_spot(thing.footprint()) if board.free_spot(thing.footprint()) != Vector2.INF else Vector2.ZERO)
		_coming[thing] = [from, 1.0]
		_caught(thing, from.origin)
		return
	var worst: TrayLoad.Piece = null
	for one: TrayLoad.Piece in board.pieces:
		if one.over >= catches_from and (worst == null or one.over > worst.over):
			worst = one
	if worst == null:
		# Nothing to catch: the hand only pushes everything a little together.
		_reach(to_global(Vector3(0.16, 0.05, 0)))
		for one: TrayLoad.Piece in board.pieces:
			one.speed = one.speed * 0.5 - one.at * 0.5
		return
	var late: bool = worst.over > 0.4
	worst.over = 0.0
	worst.worst = 0.0
	worst.speed = -worst.at.normalized() * 0.42
	_swing *= 0.35
	if late:
		_caught(worst.thing, worst.thing.global_position)
	else:
		_reach(worst.thing.global_position)
		_clink(0.25, 1.0)


func _caught(thing: Carried, at: Vector3) -> void:
	_reach(at)
	SkillSounds.play(self, &"clay_clink", at, 1.0, 0.85)
	SkillSounds.play(self, &"step_wood", at, -6.0, 1.7)
	hands.felt.emit(0.6, 0.08)
	saved.emit(thing)


func _reach(to: Vector3) -> void:
	_reach_to = to
	_reach_left = 0.30


# --- Every frame ---------------------------------------------------------------------

func carried(delta: float) -> void:
	(hands.player.get_node("CameraRig") as Node3D).call("show_left")
	_feel_body(delta)
	var share: float = steady_calms if steady else 1.0
	var filled: float = clampf(board.pieces.size() / 6.0, 0.0, 1.0)
	var stick := Vector2.ZERO
	if steady:
		stick = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		_wish *= exp(-mouse_lets_go * delta)
		(hands.player.get_node("CameraRig") as Node3D).call("lead", delta)
	else:
		_wish = Vector2.ZERO
	var walk: float = Vector2(hands.player.velocity.x, hands.player.velocity.z).length()
	var beat: float = hands.steps()
	var goal: Vector2 = -_push * gives * share * (0.65 + 0.6 * filled)
	goal += board.off_balance() * weight_leans * share
	goal += Vector2(sin(beat), 0.6 * cos(beat * 2.0)) * step_wobble * share * smoothstep(0.5, 5.0, walk) * (1.0 + walk * 0.35)
	goal += (stick + _wish).limit_length(1.0) * hand_leans
	var pace_now: float = TAU * (quick_steady if steady else quick) * (1.0 - 0.18 * filled)
	_swing += ((goal - lean) * pace_now * pace_now - _swing * pace_now * (1.5 if steady else 0.95)) * delta
	lean = (lean + _swing * delta).limit_length(0.42)
	board.step(delta, lean, -_push * pushes * share)
	weight = 0.35
	for one: TrayLoad.Piece in board.pieces:
		weight += one.thing.weight * 0.45
	_fallen_for += delta
	_clink_pause -= delta
	_sound(delta)


func placed(delta: float) -> void:
	_help_hand(delta)
	_show(delta)


## What the legs do to the board: speeding up, braking, turning.
func _feel_body(delta: float) -> void:
	var player: Player = hands.player
	var jumped: bool = _place_before == Vector3.INF or player.global_position.distance_to(_place_before) > 1.5
	_place_before = player.global_position
	var change: Vector3 = (player.velocity - _speed_before) / maxf(delta, 0.001)
	_speed_before = player.velocity
	var local := Vector2.ZERO
	# In a spin the board is carried round over the head and the body looks after it.
	if not jumped and player.moves.kind != Moves.Kind.SPIN:
		var into: Vector3 = (player.get_node("Body") as Node3D).global_basis.inverse() * Vector3(change.x, 0, change.z)
		local = Vector2(into.x, into.z).limit_length(16.0)
		if change.y > 40.0:
			_swing += Vector2.from_angle(randf() * TAU) * 1.2
	_push = _push.lerp(local, 1.0 - exp(-9.0 * delta))


func _physics_process(delta: float) -> void:
	super(delta)
	if state != State.HELD:
		_show(delta)


## Everything on the board goes with it, and leans over the rim before it falls.
func _show(delta: float) -> void:
	for one: TrayLoad.Piece in board.pieces:
		if not is_instance_valid(one.thing):
			continue
		var out := Vector3(one.at.x, 0, one.at.y).normalized()
		var turn := Basis.IDENTITY
		if one.over > 0.0 and out != Vector3.ZERO:
			turn = Basis(Vector3.UP.cross(out).normalized(), 0.95 * one.over)
		var foot: Vector3 = Vector3(one.at.x, THICK, one.at.y) + out * one.over * 0.05
		var goal: Transform3D = global_transform * Transform3D(turn * Basis(Vector3.UP, one.thing.get_instance_id() % 7), foot)
		if _coming.has(one.thing):
			var way: Array = _coming[one.thing]
			way[1] = maxf(way[1] - delta / 0.20, 0.0)
			goal = goal.interpolate_with((way[0] as Transform3D).orthonormalized(), smoothstep(0.0, 1.0, way[1]))
			goal.origin.y += 0.12 * sin(PI * way[1])
			if way[1] <= 0.0:
				_coming.erase(one.thing)
				_clink(0.2, 1.1)
		one.thing.global_transform = goal


## The right hand: on the rim while steadying, or out for something.
func _help_hand(delta: float) -> void:
	if not hands.is_free(1):
		return
	var figure: Node3D = hands.player.get_node("Body")
	_reach_left = maxf(_reach_left - delta, 0.0)
	if hands.player.moves.busy():
		hands.lend(1, Transform3D.IDENTITY, 0.0)
	elif _reach_left > 0.0:
		var near: Vector3 = figure.to_local(_reach_to)
		var shoulder := Vector3(0.2, 1.35, 0.0)
		near = shoulder + (near - shoulder).limit_length(0.62)
		hands.lend(1, Transform3D(Basis.IDENTITY, near), 1.0)
	elif steady:
		var rim: Vector3 = Vector3(board.radius - 0.01, 0.0, 0.05)
		hands.lend(1, figure.global_transform.affine_inverse() * global_transform * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), rim), 1.0)
	else:
		hands.lend(1, Transform3D.IDENTITY, 0.0)


func _sound(delta: float) -> void:
	var slide: float = board.sliding()
	if slide > 0.03 and not _slide_sound.playing:
		_slide_sound.play(randf() * 1.5)
	_slide_sound.volume_db = lerpf(_slide_sound.volume_db, linear_to_db(clampf(slide * 2.2, 0.0005, 1.0)) - 4.0, 1.0 - exp(-22.0 * delta))
	_slide_sound.pitch_scale = 0.85 + 0.6 * minf(slide, 0.8)
	if slide <= 0.0 and _slide_sound.volume_db < -50.0:
		_slide_sound.stop()
	# The controller hums more, the nearer it gets.
	_buzz -= delta
	var danger: float = board.danger()
	if danger > 0.12 and _buzz <= 0.0:
		_buzz = 0.09
		hands.felt.emit(0.10 + 0.30 * danger, 0.10)


func _clink(speed: float, pitch: float) -> void:
	if _clink_pause > 0.0:
		return
	_clink_pause = 0.05
	SkillSounds.play(self, &"clay_clink", global_position, linear_to_db(clampf(speed * 1.8, 0.05, 1.0)) - 3.0, pitch)


func _on_rim(speed: float) -> void:
	SkillSounds.play(self, &"step_wood", global_position, linear_to_db(clampf(speed * 1.6, 0.05, 1.0)) - 4.0, 1.9)
	hands.felt.emit(clampf(0.2 + speed * 0.5, 0.0, 0.7), 0.05)


func _on_fell(piece: TrayLoad.Piece) -> void:
	var out: Vector3 = global_basis * Vector3(piece.at.x, 0, piece.at.y).normalized()
	_last_fallen = piece.thing
	_fallen_for = 0.0
	_coming.erase(piece.thing)
	piece.thing.fall(hands.player.velocity * Vector3(1, 0, 1) * 0.8 + out * 0.7 + Vector3.UP * 0.5)
	hands.felt.emit(0.5, 0.12)
	fell.emit(piece.thing)


# --- Shape ------------------------------------------------------------------------------

## Boards side by side, cut round, with a low rim of bent wood.
func _draw() -> Node3D:
	var wood := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var r: float = board.radius
	const BOARDS: int = 14
	for i: int in BOARDS:
		var x: float = (i + 0.5) / BOARDS * 2.0 - 1.0
		var long: float = 2.0 * r * sqrt(1.0 - x * x)
		wood.box(Vector3(x * r, 0.006, 0), Vector3(2.0 * r / BOARDS + (0.001 if i % 3 else -0.001), 0.012, long), BuildingParts.shade(BuildingParts.PLANK, rng, 0.10 if i % 3 else 0.2) * 1.15)
	for i: int in 40:
		var a: float = TAU * i / 40.0
		wood.box(Vector3(cos(a) * r, 0.014, sin(a) * r), Vector3(0.011, 0.034, TAU * r / 40.0 + 0.003), BuildingParts.OLD_LOG * 1.2, Basis(Vector3.UP, -a))
	var shape := Node3D.new()
	BuildingParts.add_mesh(shape, wood)
	return shape
