class_name QuickFishing
extends Skill
## Fishing that is quick: throw the float to a fish one sees, it bites within two
## seconds, one pull and it is on. Hold to reel in; a big one runs a few times,
## then one lets it go for a moment. At the end it flies out of the water into
## the hands and can be thrown. Nothing here can be lost for good.
## The careful way with bait and fine line: Fishing.

signal landed(kind: FishKind, kilos: float)

enum State {READY, AIM, FLY, WAIT, BITE, REEL, LEAP_OUT}

const WAY: StringName = &"quick"
const FISHING: StringName = &"fishing"

@export var shortest: float = 3.0
@export var longest: float = 14.0
@export var fly_seconds: float = 0.5
## A fish so close to the mark draws it to itself, metres.
@export var draws_mark: float = 1.6
## From the float on the water to the bite, seconds.
@export var bites_after := Vector2(0.9, 1.7)
## It holds on so long, then it comes once more.
@export var holds_on: float = 1.5
@export_group("Reeling in")
## Metres per second: small and big fish, held; and without holding.
@export var reel_small: float = 3.6
@export var reel_big: float = 3.6
@export var reel_idle: float = 0.8
## A big one runs so often, so long, so fast.
@export var runs: int = 3
@export var run_seconds: float = 1.2
@export var rest_seconds: float = 1.3
@export var run_speed: float = 3.2
## Holding against a run: seconds until the line slips.
@export var slips_after: float = 1.0
@export var out_at: float = 2.6

var state: State = State.READY
var fish: PondFish
var distance: float = 0.0
## Pull on the line, 1 = it slips.
var strain: float = 0.0
var running: bool = false

var _pond: FishPond
var _tackle := TackleView.new()
var _marks := WaterMarks.new()
var _spray := SwimSpray.new()
var _ring := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _spot := Vector3.ZERO
var _good_spot: bool = false
var _drawn_by: PondFish
var _flying := Vector3.ZERO
var _way := Vector3.FORWARD
var _aside: float = 0.0
var _side: float = 1.0
var _time: float = 0.0
var _all: float = 0.0
var _bite_at: float = 0.0
var _runs_left: int = 0
var _phase: float = 0.0
var _nod: float = 0.0
var _tell: float = 0.0
var _out: FishModel
var _from := Vector3.ZERO
var _lift := Follower.new(3.4, 0.6)


## The way of fishing that is chosen, for every place where one can take a rod.
static func usual() -> Skill:
	if PlayWays.of(FISHING, WAY) == WAY:
		return QuickFishing.new()
	return Fishing.new()


func sounds() -> Array[StringName]:
	return [&"arms/swish_light", &"arms/swish", &"tools/fish", &"tools/plop", &"tools/rod_bends"]


func _begin() -> void:
	motion.grip_thick = [0.012, 0.0125]
	add_child(_tackle)
	add_child(_marks)
	add_child(_spray)
	_make_ring()
	_tackle.rod_length = 2.7
	_tackle.float_size = 2.6
	_tackle.line_pixels = 2.2
	_tackle.put_float(player.global_position)


func hints() -> Array:
	return [[&"use", "hold: aim, let go: cast"], [&"use", "it bites: pull, then hold"], [&"put_away", "put the rod away"]]


func holds_body() -> bool:
	return state >= State.WAIT


func _work(delta: float) -> void:
	_time += delta
	_all += delta
	hud.bar = -1.0
	hud.warn = Vector3.INF
	_ring.visible = false
	player.speed_limit = INF if state == State.READY else (2.2 if state == State.AIM else 0.0)
	player.facing = NAN if state == State.READY else atan2(-_way.x, -_way.z)
	match state:
		State.READY:
			if pressed():
				_go(State.AIM)
		State.AIM:
			_aim()
		State.FLY:
			_fly(delta)
		State.WAIT:
			_wait_for_it()
		State.BITE:
			_bites()
		State.REEL:
			_reel(delta)
		State.LEAP_OUT:
			_leap_out()
			if player.skill != self:
				return
	_camera(delta)
	_draw(delta)


func _go(next: State) -> void:
	state = next
	_time = 0.0


func _let_go_fish() -> void:
	if is_instance_valid(fish):
		fish.mood = PondFish.Mood.ROAMS
		fish.visible = true
	fish = null


# --- Cast -------------------------------------------------------------------------

func _aim() -> void:
	rig.set("aim", 0.35)
	var here: Vector3 = player.global_position
	var camera: Camera3D = rig.get_node("Arm/Camera")
	var look: Vector3 = look_direction()
	var flat: Vector3 = (look * Vector3(1, 0, 1)).normalized()
	var level: float = _level_ahead(here, flat)
	var goal: Vector3 = here + flat * longest
	if look.y < -0.03:
		goal = camera.global_position + look * (camera.global_position.y - level) / -look.y
	var to: Vector3 = (goal - here) * Vector3(1, 0, 1)
	_way = to.normalized() if to.dot(flat) > 0.5 else flat
	_good_spot = false
	for more: float in [0.0, 1.0, 2.0, 3.0, 4.0, 6.0, -1.0, -2.0, -4.0, -6.0]:
		var at: Vector3 = here + _way * (clampf(to.dot(_way), shortest, longest) + more)
		if TerrainShape.shared().water_depth_at(at.x, at.z) > 0.3:
			_spot = Vector3(at.x, TerrainShape.shared().water_level_at(at.x, at.z), at.z)
			_good_spot = true
			break
	if _good_spot:
		_find_pond()
		_drawn_by = _pond.nearest(_spot, draws_mark)
		if _drawn_by != null:
			_spot = Vector3(_drawn_by.global_position.x, _spot.y, _drawn_by.global_position.z)
			_way = ((_spot - here) * Vector3(1, 0, 1)).normalized()
		_ring.visible = true
		_ring.global_position = _spot + Vector3.UP * 0.04
		_ring.scale = Vector3(1, 0.5, 1) * (1.0 + 0.08 * sin(_all * 9.0)) * (1.35 if _drawn_by != null else 1.0)
		_paint.albedo_color = Color(1.0, 0.36, 0.05) if _drawn_by != null else Color(1.0, 0.97, 0.88)
	if held():
		return
	rig.set("aim", 0.0)
	if not _good_spot:
		_go(State.READY)
		return
	_tackle.put_float(_tackle.tip())
	_flying = (_spot - _tackle.tip()) / fly_seconds + Vector3.UP * 4.9 * fly_seconds
	SwingAir.at(self, &"arms/swish_light", _tackle.tip(), -8.0, 1.05)
	player.hands.felt.emit(0.3, 0.05)
	_go(State.FLY)


func _level_ahead(from: Vector3, way: Vector3) -> float:
	for far: float in [3.0, 5.0, 8.0, 12.0]:
		var at: Vector3 = from + way * far
		if TerrainShape.shared().water_depth_at(at.x, at.z) > 0.3:
			return TerrainShape.shared().water_level_at(at.x, at.z)
	return from.y


## Fish that are there already, or some of its own for this water.
func _find_pond() -> void:
	if _pond != null and _pond.global_position.distance_to(_spot) < _pond.half.length() + 6.0:
		return
	_pond = null
	for one: Node in get_tree().get_nodes_in_group(FishPond.GROUP):
		if (one as FishPond).global_position.distance_to(_spot) < (one as FishPond).half.length() + 6.0:
			_pond = one
			return
	_pond = FishPond.new(Vector2(5, 5), 5, 1)
	add_child(_pond)
	_pond.global_position = _spot
	_pond.build()


func _fly(delta: float) -> void:
	_flying.y -= 9.8 * delta
	_tackle.put_float(_tackle.float_at() + _flying * delta)
	if _time < fly_seconds:
		return
	_tackle.put_float(_spot)
	_splash(_spot, 0.25)
	sound(&"tools/plop", _spot, -5.0, 1.0)
	fish = _drawn_by if is_instance_valid(_drawn_by) and _drawn_by.mood == PondFish.Mood.ROAMS else _pond.call_one(_spot)
	fish.mood = PondFish.Mood.COMES
	_drawn_by = null
	_pond.startle(_spot)
	_comes_in(randf_range(bites_after.x, bites_after.y))


# --- The bite ---------------------------------------------------------------------

func _comes_in(seconds: float) -> void:
	_go(State.WAIT)
	_bite_at = seconds


## It turns in a small round first, so that one sees it coming.
func _wait_for_it() -> void:
	if not is_instance_valid(fish):
		_go(State.READY)
		return
	var left: float = maxf(_bite_at - _time, 0.0)
	var under: Vector3 = _spot + Vector3.DOWN * 0.30
	var far: float = fish.mouth().distance_to(under)
	fish.goal = under + (fish.global_position - under).normalized() * fish.size() * 0.42
	fish.speed = clampf(far / maxf(left, 0.12), 0.6, 14.0)
	if _tell < _all and far < 1.6:
		_tell = _all + 0.45
		_nod = 0.5
		_marks.ring(_spot, 0.35, 1.0)
		sound(&"tools/plop", _spot, -16.0, 1.2)
	if _time >= _bite_at:
		_go(State.BITE)
		Rumble.bite()
		player.hands.felt.emit(0.7, 0.10)
		_nod = 1.0
		_splash(_spot, 0.45)
		_marks.ring(_spot, 0.9, 1.6)
		sound(&"tools/plop", _spot, 1.0, 0.8)
	elif pressed() and left > 0.45:
		# In again and out to another place.
		_let_go_fish()
		_go(State.AIM)


func _bites() -> void:
	fish.goal = _spot + Vector3.DOWN * 0.55
	fish.speed = 1.0
	hud.warn = _spot + Vector3.UP * 0.75
	hud.warn_near = 1.0
	if pressed():
		_hook()
	elif _time > holds_on:
		_marks.ring(_spot, 0.6, 1.0)
		fish.velocity = -_way * -2.5
		_comes_in(1.1)


func _hook() -> void:
	var to: Vector3 = (_spot - player.global_position) * Vector3(1, 0, 1)
	_way = to.normalized()
	distance = to.length()
	_aside = 0.0
	_side = 1.0 if randf() < 0.5 else -1.0
	strain = 0.35
	_runs_left = runs if fish.is_big() else 0
	running = false
	_phase = 0.7
	_nod = 1.0
	fish.mood = PondFish.Mood.HOOKED
	_splash(_spot, 0.6)
	sound(&"tools/fish", _spot, 0.0, 1.1)
	sound(&"tools/rod_bends", _tackle.tip(), -6.0, 1.1)
	player.hands.felt.emit(0.8, 0.15)
	_go(State.REEL)


# --- Reeling in -------------------------------------------------------------------

func _reel(delta: float) -> void:
	var big: bool = fish.is_big()
	_phase -= delta
	if _phase <= 0.0:
		_side = -_side
		if big and not running and _runs_left > 0:
			_runs_left -= 1
			running = true
			_phase = run_seconds
			_jump()
		else:
			running = false
			_phase = rest_seconds if big else randf_range(0.35, 0.6)
	var goal: float = 0.30
	if running:
		distance += run_speed * delta * (0.35 if held() else 1.0)
		if held():
			strain += delta / slips_after
		goal = 1.0 if held() else 0.35
		if strain >= 1.0:
			# The line slips through the fingers. Never more than that.
			strain = 0.3
			running = false
			_phase = rest_seconds
			distance += 2.0
			_nod = 1.0
			sound(&"tools/fish", _spot, -2.0, 0.9)
			player.hands.felt.emit(1.0, 0.25)
	else:
		distance -= (reel_idle if not held() else (reel_big if big else reel_small)) * delta
		goal = 0.62 if held() else 0.2
	if not running or not held():
		strain = lerpf(strain, goal, 1.0 - exp(-6.0 * delta))
	if big:
		hud.bar = strain
		hud.good = Vector2(0.0, 0.8)
	# A big one does not come in before it has run its runs.
	distance = clampf(distance, out_at + 2.2 if running or _runs_left > 0 else 0.0, longest + 3.0)
	_aside = lerpf(_aside, _side * (0.30 if running else 0.16) * (1.0 + 0.4 * float(big)), 1.0 - exp(-3.0 * delta))
	_place_fish(delta)
	if _tell < _all:
		_tell = _all + (0.12 if running else 0.24)
		_marks.ring(_spot, 0.45 + 0.35 * float(big), 1.1)
		WaterRipples.touch(_spot, 0.20, 0.03)
		if held() or running:
			_splash(_spot, 0.30 + 0.25 * float(big))
			sound(&"tools/plop", _spot, -8.0, randf_range(0.8, 1.2))
			player.hands.felt.emit(0.15 + 0.5 * strain, 0.06)
	if distance <= out_at:
		_fly_out()


func _place_fish(delta: float) -> void:
	var at: Vector3 = player.global_position + _way.rotated(Vector3.UP, _aside) * distance
	var shape: TerrainShape = TerrainShape.shared()
	if shape.water_depth_at(at.x, at.z) > 0.15:
		_spot = Vector3(at.x, shape.water_level_at(at.x, at.z), at.z)
	elif distance < 7.0:
		# The bank: from here on through the air.
		distance = out_at
	else:
		distance -= 2.0 * delta
	var high: float = 0.0
	if _time < 0.7 and running:
		high = 1.1 * sin(PI * _time / 0.7)
	var goal: Vector3 = _spot + Vector3.DOWN * 0.18 + Vector3.UP * high
	fish.velocity = (goal - fish.global_position) / maxf(delta, 0.001)
	fish.global_position = fish.global_position.lerp(goal, 1.0 - exp(-14.0 * delta))
	fish.look_along(_way.rotated(Vector3.UP, _aside + _side * 0.9) * (1.0 if running else -1.0) + Vector3.UP * (0.8 * cos(PI * _time / 0.7) if high > 0.0 else 0.0), 1.0 - exp(-10.0 * delta))
	fish.alive = 1.0


## A big one shows itself when it starts to run.
func _jump() -> void:
	_time = 0.0
	_splash(_spot, 0.9)
	sound(&"tools/fish", _spot, 3.0, 0.88)
	player.hands.felt.emit(0.8, 0.2)


# --- Out of the water ---------------------------------------------------------------

func _fly_out() -> void:
	_out = FishModel.new(fish.kind_of(), fish.kilos)
	_out.scale = Vector3.ONE * PondFish.LARGER
	_out.top_level = true
	add_child(_out)
	_out.global_transform = fish.global_transform
	fish.visible = false
	_from = _spot
	_splash(_spot, 1.0)
	_marks.ring(_spot, 1.4, 2.0)
	WaterRipples.touch(_spot, 0.5, -0.08)
	sound(&"tools/fish", _spot, 4.0, 0.9 if fish.is_big() else 1.15)
	sound(&"arms/swish", _spot, -10.0, 0.9)
	player.hands.felt.emit(1.0, 0.2)
	if fish.is_big():
		rig.call(&"quake", 0.5)
	_go(State.LEAP_OUT)


func _leap_out() -> void:
	var big: bool = fish.is_big()
	var seconds: float = 1.15 if big else 0.8
	var t: float = minf(_time / seconds, 1.0)
	# It hangs at the top for a moment, that is what one wants to see.
	var share: float = t + 0.10 * sin(TAU * t)
	var hand: Vector3 = Smooth.seen(figure) * (Vector3(0.15, 1.35, -0.45))
	_out.global_position = _from.lerp(hand, share) + Vector3.UP * (2.6 if big else 1.8) * sin(PI * share)
	_out.alive = 1.0
	var turn := Basis.looking_at(-_way) * Basis(Vector3.RIGHT, 1.1 * cos(PI * share)) * Basis(Vector3.UP, (TAU if big else TAU * 2.0) * share)
	_out.global_basis = turn.scaled(Vector3.ONE * PondFish.LARGER)
	motion.look_at = Vector2(0, 0.5 * sin(PI * share))
	motion.look_weight = 1.0
	if t >= 1.0:
		_into_hands()


func _into_hands() -> void:
	var who: Player = player
	var caught := CaughtFish.new(fish.kind_of(), fish.kilos, PondFish.LARGER)
	who.get_parent().add_child(caught)
	caught.global_transform = Transform3D(Basis.looking_at(-_way), _out.global_position)
	var words: String = "%s, %.1f kg" % [tr(fish.kind_of().english).capitalize(), fish.kilos]
	landed.emit(fish.kind_of(), fish.kilos)
	get_tree().call_group(&"anglers", &"fish_landed", fish.kind_of(), fish.kilos)
	_pond.take_out(fish)
	fish = null
	sound(&"arms/grab", caught.global_position, -6.0, 1.1)
	who.put_away()
	who.hands.take(caught)
	caught.rod_waits(who)
	Prompt.tell(words, 2.5)
	Prompt.hints([[&"use", "hold: aim, let go: throw"]], 4.0)


# --- What one sees -----------------------------------------------------------------

func _splash(at: Vector3, much: float) -> void:
	_spray.splash(at, much)


func _camera(delta: float) -> void:
	var goal: float = 0.0
	if state == State.REEL:
		goal = -0.4
	elif state == State.LEAP_OUT:
		goal = 0.9
	rig.set("extra_distance", lerpf(rig.get("extra_distance"), goal, 1.0 - exp(-4.0 * delta)))


func _end() -> void:
	rig.set("extra_distance", 0.0)
	motion.look_weight = 0.0
	_let_go_fish()


func _rod_place(delta: float) -> Transform3D:
	var up: float = 0.75
	var aside: float = 0.0
	match state:
		State.AIM:
			up = 1.8
		State.FLY:
			up = lerpf(1.8, 0.15, smoothstep(0.0, 0.18, _time))
		State.WAIT:
			up = 0.32
		State.BITE:
			up = 0.12
		State.REEL:
			up = 1.25 if held() else 0.7
			aside = -_aside * 1.6
		State.LEAP_OUT:
			up = 2.0
	var now: Vector3 = _lift.follow(Vector3(up, aside, 0), delta)
	_nod = maxf(_nod - delta * 2.2, 0.0)
	var way := Vector3(sin(now.y), sin(now.x + 0.10 * sin(_nod * 16.0) * _nod), -cos(now.x)).normalized()
	return Skill.pointing(Vector3(0.12, 1.04, -0.30), way, Vector3.FORWARD)


func _draw(delta: float) -> void:
	var rod: Transform3D = _rod_place(delta)
	var world: Transform3D = out(rod)
	var line_end: Vector3 = _tackle.tip() + Vector3.DOWN * 0.9
	var shown: bool = true
	var lies: float = 0.0
	_tackle.sag = 0.0
	_tackle.bend = 0.06
	match state:
		State.AIM:
			# Short, or it would swing before the eye.
			line_end = _tackle.tip() + Vector3.DOWN * 0.35
			_tackle.bend = -0.3
		State.FLY:
			line_end = _tackle.float_at()
			_tackle.sag = -0.3
		State.WAIT:
			line_end = _spot + Vector3.UP * (0.012 * sin(_all * 2.6) - 0.05 * _nod * absf(sin(_nod * 9.0)))
			_tackle.sag = 0.18
			lies = 0.06 * sin(_all * 1.7)
		State.BITE:
			line_end = _spot + Vector3.DOWN * (0.22 + 0.12 * absf(sin(_time * 11.0)))
			_tackle.bend = 0.35 + 0.25 * sin(_time * 22.0)
		State.REEL:
			line_end = fish.mouth()
			shown = false
			_tackle.bend = 0.35 + 0.9 * strain
		State.LEAP_OUT:
			line_end = _out.global_position
			shown = false
			_tackle.bend = 0.4
	if state != State.FLY:
		_tackle.put_float(line_end, lies, shown)
	_tackle.pull = (line_end - world * Vector3(0, _tackle.rod_length, 0)).normalized() if state >= State.WAIT else Vector3.DOWN
	hold(rod, 0.30, 0.0)
	_tackle.draw(world, line_end, delta)


func _make_ring() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.38
	mesh.outer_radius = 0.48
	mesh.rings = 36
	mesh.ring_segments = 6
	_ring.mesh = mesh
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.render_priority = 105
	_ring.material_override = _paint
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)
