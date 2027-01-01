class_name Archery
extends Skill
## Bow and crossbow. On level playful the dot shows where it meets, the arrow
## is fast and forgives a little, and in a jump time slows down. Bow: hold to draw, let go to loose; holding too long makes
## it shake. Crossbow: hold to span with the winch, then aim calmly and shoot.

signal loosed(missile: Missile)

## Where the shoulders go in a full crouch, measured on the figure.
const CROUCHED := Vector3(0.0, -0.36, -0.14)

@export var crossbow: bool = false
@export var draw_seconds: float = 0.95
## So long the full draw stays calm.
@export var calm_seconds: float = 1.6
@export var bow_speed: float = 47.0
@export var span_seconds: float = 2.6
@export var bolt_speed: float = 62.0
## Up to this distance the shot meets the dot; further away one aims higher, metres.
@export var sighted_at: float = 0.0
@export var loosest_spread_deg: float = 3.2
## Share of the usual speed while aiming in the air.
@export var air_slow: float = 0.35
## Longest such moment, real seconds.
@export var air_seconds: float = 2.2

## Bow: how far it is drawn. Crossbow: how far it is spanned, 1 = loaded.
var drawn: float = 0.0
var shots: int = 0

var _weapon := Node3D.new()
var _limbs := Cord.new(Color(0.36, 0.20, 0.08))
var _string := Cord.new(Color(0.78, 0.73, 0.60))
var _nocked: Node3D
var _full_for: float = 0.0
var _wound: bool = false
var _raised: float = 0.0
var _head_at := Vector3.INF
var _far: float = 0.68
## 1 = the string is held, then down to 0 after the loose; and how far it had been drawn.
var _after: float = 0.0
var _full: float = 0.0
var _place := Follower.new(2.8, 0.75)
var _way := Follower.new(3.2, 0.75)
var _kick: float = 0.0
var _sunk := Vector3.ZERO
var _survival: Survival
var _time: float = 0.0
var _easy: bool = false
## Which of the three ways, see BowWay.
var how: BowWay
## Way B: who is meant now.
var _chosen: HitSpot
## A real beginner's bow keeps still, falls hardly and pulls itself a little to whoever is meant.
var _help: float = 0.0
var _in_air: float = 0.0
## The view stays for a moment, so that one sees where it goes.
var _lingers: float = 0.0
var _slowed: bool = false
var _feel := FightFeel.new()


func hints() -> Array:
	return [[&"use", "hold to span, then shoot" if crossbow else "hold to draw, let go to loose"], [&"aim", "aim"], [&"put_away", "put away"]]


func sounds() -> Array[StringName]:
	return [&"arms/bow_draw", &"arms/bow_shot", &"arms/crossbow_click", &"arms/crossbow_shot", &"arms/arrow_body", &"arms/arrow_wood", &"arms/arrow_earth", &"arms/arrow_stone"]


func _begin() -> void:
	_survival = player.get_node("Survival")
	_choose_level()
	_feel.camera = rig.get_node("Arm/Camera")
	add_child(_feel)
	if crossbow:
		_weapon = Tools.crossbow()
	_weapon.top_level = true
	add_child(_weapon)
	add_child(_limbs)
	add_child(_string)
	sound(&"arms/grab", player.global_position + Vector3.UP, -11.0)
	_nocked = Tools.arrow(crossbow)
	_nocked.top_level = true
	add_child(_nocked)
	_place.set_to(Vector3(-0.15, 1.05, -0.35))
	_way.set_to(Vector3(-0.6, 0.6, -0.5))
	if crossbow:
		close_around(_weapon, 0.26, -0.06)
	else:
		motion.grip_thick = [0.0155, 0.004]


func _choose_level() -> void:
	if how == null:
		how = BowWay.now()
	_easy = Levels.of(&"archery") == Levels.Kind.PLAYFUL or how.chooses
	draw_seconds *= how.draw
	span_seconds *= lerpf(1.0, how.draw, 0.3)
	bow_speed *= how.speed
	bolt_speed *= how.speed
	draw_seconds *= float(Levels.pick(&"archery", 0.40, 0.65, 1.0))
	span_seconds *= float(Levels.pick(&"archery", 0.35, 0.6, 1.0))
	bow_speed *= float(Levels.pick(&"archery", 1.7, 1.25, 1.0))
	bolt_speed *= float(Levels.pick(&"archery", 1.6, 1.2, 1.0))
	_help = Levels.pick(&"archery", 0.35, 0.12, 0.0)
	if Levels.of(&"archery") != Levels.Kind.REAL:
		sighted_at = 70.0
	if how.shows_arc:
		sighted_at = 0.0
		_help = 0.0
	elif how.chooses:
		_help = 0.5


func _end() -> void:
	_let_time_go()


## Aiming in the air: everything slow until the feet touch the ground.
func _slow_in_air(aiming: bool, delta: float) -> void:
	var high: bool = aiming and not player.is_on_floor() and player.other_way == null and Levels.of(&"archery") != Levels.Kind.REAL
	_in_air = _in_air + delta / Engine.time_scale if high else 0.0
	if high and not _slowed and _in_air < air_seconds:
		_slowed = true
		Engine.time_scale *= air_slow
	elif _slowed and (not high or _in_air >= air_seconds):
		_let_time_go()


func _let_time_go() -> void:
	if _slowed:
		_slowed = false
		Engine.time_scale /= air_slow


func _work(delta: float) -> void:
	_time += delta
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	_lingers = 0.45 if held() and not crossbow or _kick > 0.9 else _lingers - delta
	var aiming: bool = Input.is_action_pressed(&"aim") or _easy and _lingers > 0.0 or (held() and not crossbow) or crossbow and _wound
	rig.set("aim", 1.0 if aiming and how.zooms else 0.0)
	_slow_in_air(aiming, delta)
	player.speed_limit = INF if how.chooses else (2.6 if _easy else 1.1) if aiming or held() else (INF if _easy else 2.3)
	if not Gear.listens():
		return
	if aiming or held():
		face_camera()
	else:
		player.facing = NAN
	if crossbow:
		_use_crossbow(delta)
	else:
		_use_bow(delta)
	_look_for_target(aiming)
	hud.arc = _arc() if how.shows_arc and aiming and (drawn > 0.3 or _wound) else PackedVector3Array()
	hud.spread = -1.0 if how.chooses or not hud.arc.is_empty() else maxf(_spread() * 9.0, 20.0 if _easy else 0.0) if aiming else -1.0
	hud.bar = drawn if crossbow and held() and not _wound else -1.0
	hud.good = Vector2.ZERO
	_show(delta, aiming)


func _use_bow(delta: float) -> void:
	if held():
		if drawn == 0.0:
			sound(&"arms/bow_draw", player.global_position + Vector3.UP * 1.4, -12.0)
		drawn = minf(drawn + delta / draw_seconds * lerpf(1.0, 0.6, _survival.strain()), 1.0)
		_full_for = _full_for + delta if drawn >= 1.0 else 0.0
		if _full_for > calm_seconds:
			_survival.spend(delta * 0.05)
	elif drawn > 0.0:
		if drawn > 0.35:
			_shoot(bow_speed * lerpf(0.35, 1.0, drawn))
		drawn = 0.0
		_full_for = 0.0


func _use_crossbow(delta: float) -> void:
	if _wound:
		if pressed():
			_shoot(bolt_speed)
			_wound = false
			drawn = 0.0
	elif held():
		var before: float = drawn
		drawn = minf(drawn + delta / span_seconds, 1.0)
		if floori(drawn * 9.0) != floori(before * 9.0):
			sound(&"arms/crossbow_click", player.global_position + Vector3.UP, -10.0)
	elif drawn >= 1.0:
		_wound = true
	else:
		drawn = maxf(drawn - delta * 1.5, 0.0)


## Degrees by which the shot may miss.
func _spread() -> float:
	if _easy:
		return 0.05 + 1.2 * influence.unsteady() + (0.0 if crossbow else 1.2 * (1.0 - drawn))
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var much: float = 0.12 + 0.35 * speed + 0.9 * _survival.strain() + 2.4 * influence.unsteady()
	if crossbow:
		much *= 0.6
	else:
		much += 1.5 * (1.0 - drawn) + 0.8 * maxf(_full_for - calm_seconds, 0.0)
	return clampf(much, 0.1, loosest_spread_deg)


func _shoot(speed: float) -> void:
	shots += 1
	_kick = 1.0
	var from: Vector3 = _nocked.global_position
	var goal: Vector3 = _meant(aimed_point(90.0))
	if sighted_at > 0.0:
		# The air slows the arrow, so it is under way a little longer.
		const DRAG: float = 0.0035
		var seconds: float = (exp(DRAG * minf(goal.distance_to(from), sighted_at)) - 1.0) / (DRAG * speed)
		goal.y += 0.5 * 9.8 * seconds * seconds
	var way: Vector3 = (goal - from).normalized()
	var spread: float = deg_to_rad(_spread()) * sqrt(randf())
	var turn: float = randf() * TAU
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	way = (way + (side * cos(turn) + side.cross(way) * sin(turn)) * spread).normalized()
	var missile := Missile.new()
	missile.by = figure
	missile.tool = &"bolt" if crossbow else &"arrow"
	missile.width = _help
	missile.wind_share *= float(Levels.pick(&"archery", 0.0, 0.5, 1.0))
	missile.strength = (2.0 if crossbow else 1.4) * how.strength
	missile.fells = how.fells
	if how.shows_arc:
		missile.wind_share = 0.0
	missile.arrived.connect(_on_arrived)
	player.get_parent().add_child(missile)
	missile.launch(from, way * speed, crossbow, [player.get_rid()])
	Rumble.string()
	loosed.emit(missile)
	sound(&"arms/crossbow_shot" if crossbow else &"arms/bow_shot", from, 1.0)


## Way B: the nearest one in front of the camera, people who fight first.
func _look_for_target(aiming: bool) -> void:
	_chosen = null
	if how.chooses and aiming:
		var least: float = INF
		var view: Vector3 = (look_direction() * Vector3(1, 0, 1)).normalized()
		for spot: HitSpot in HitFinder.spots(player, player.global_position, 32.0):
			var one := spot.thing as Figure
			var to: Vector3 = (spot.foot - player.global_position) * Vector3(1, 0, 1)
			if one != null and (one.blow != null and one.blow.is_down() or one.look.childlike > 0.3) or to.length() < 1.5 or view.dot(to.normalized()) < 0.6:
				continue
			if spot.key is Animal and ((spot.key as Animal).is_dead() or spot.height < 0.45):
				continue
			var fights: bool = one != null and one.blow != null and one.blow.will.is_against()
			var cost: float = to.length() * (1.0 + 4.0 * (1.0 - view.dot(to.normalized()))) - (20.0 if fights else 0.0)
			if cost < least:
				least = cost
				_chosen = spot
	hud.mark = _chosen.foot + Vector3.UP * (_chosen.height + 0.28) if _chosen != null else Vector3.INF
	hud.mark_filled = drawn


## Points of the flight, as Missile will reckon it, up to where it meets something.
func _arc() -> PackedVector3Array:
	var points := PackedVector3Array()
	var at: Vector3 = _nocked.global_position
	var speed: float = bolt_speed if crossbow else bow_speed * lerpf(0.35, 1.0, drawn)
	var now: Vector3 = (aimed_point(90.0) - at).normalized() * speed
	var query := PhysicsRayQueryParameters3D.create(at, at)
	query.exclude = [player.get_rid()]
	# The same small steps as the arrow takes, or the dots would lie a little.
	const EACH: int = 3
	var step: float = get_physics_process_delta_time()
	for i: int in 60:
		query.from = at
		query.to = at
		for k: int in EACH:
			now.y -= 9.8 * step
			now -= now * now.length() * 0.0035 * step
			query.to += now * step
		var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		at = query.to if seen.is_empty() else seen.position
		points.append(at)
		if not seen.is_empty():
			break
	return points


## Where one wants to hit: the chest of the living, the middle of a thing.
static func _heart(spot: HitSpot) -> Vector3:
	return spot.foot + Vector3.UP * spot.height * (0.68 if spot.living else 0.5)


## Whoever moves very close to the dot is meant, and a moving one is led.
func _meant(goal: Vector3) -> Vector3:
	if _help <= 0.0:
		return goal
	if _chosen != null:
		return _heart(_chosen)
	var eye: Vector3 = (rig.get_node("Arm/Camera") as Camera3D).global_position
	var way: Vector3 = look_direction()
	var least: float = 0.030 * _help / 0.35
	for spot: HitSpot in HitFinder.spots(player, eye + way * 35.0, 40.0):
		var one := spot.thing as Figure
		if one != null and one.blow != null and one.blow.is_down():
			continue
		var middle: Vector3 = _heart(spot)
		var far: float = (middle - eye).dot(way)
		if far < 2.0 or far > eye.distance_to(goal) + 1.0:
			continue
		var beside: float = maxf((middle - eye - way * far).length() - spot.radius, 0.0) / far
		if beside < least:
			least = beside
			goal = middle
	return goal


func _on_arrived(what: Object, point: Vector3) -> void:
	var living: bool = Hit.answers(what) is Figure or Hit.answers(what) is LifeKind
	if living or Hit.answers(what) != null:
		# Heard from afar, too: that one was a hit.
		var ear: Vector3 = player.global_position + Vector3.UP * 1.6
		SkillSounds.play(self, &"arms/arrow_body" if living else &"arms/arrow_wood", ear + (point - ear).limit_length(6.0), -1.0)
		hud.hit_flash = 1.0
		Rumble.hit(0.5)


func _show(delta: float, aiming: bool) -> void:
	_sunk = _sunk.lerp(CROUCHED * (1.0 if player.sneaking else 0.0), 1.0 - exp(-9.0 * delta))
	var pitch: float = asin(clampf(look_direction().y, -1.0, 1.0))
	var shake: Vector2 = influence.tremble() + Vector2(sin(_time * 7.0), cos(_time * 8.3)) * 0.006 * maxf(_full_for - calm_seconds, 0.0)
	var ahead := Vector3(shake.x, sin(pitch) + shake.y, -cos(pitch)).normalized()
	motion.grips_lean = not aiming
	if crossbow:
		_show_crossbow(delta, aiming, ahead)
	else:
		_show_bow(delta, aiming, ahead)


## Carried in the left hand: beside the thigh, lying level, the upper end a little higher.
const BOW_LOW := Vector3(-0.285, 0.875, -0.06)
const BOW_LIES := Vector3(-0.06, 0.24, -0.97)
## The arrow lies beside the head, on the side of the string hand: from the joint of the head to the right, down to
## the corner of the jaw, and a little ahead, metres for a head of the usual size (bow_test_head measures it).
const JAW := Vector3(0.145, -0.040, -0.030)
## So far ahead of there is the bow hand before drawing; drawn, it is as far as the stretched arm reaches.
const BOW_AHEAD: float = 0.56
const ARM_STRAIGHT: float = 0.993
const MOST_AHEAD: float = 0.78
const BRACED: float = 0.17
## On its way up the bow goes round in front, so that the string does not touch the hat.
const RAISED_OUT := Vector3(-0.10, 0.0, -0.35)
## The bow leans over to the right, or the string would cut the brim of the hat.
const TILT := Vector3(0.34, 1.0, 0.0)
## The elbow of the arm at the bow is turned outwards, not down.
const BOW_ELBOW := Vector3(-1.4, 0.7, 0.0)
## The elbow of the string arm: outwards, straight back, at the height of the shoulder.
const STRING_ELBOW := Vector3(3.0, 0.6, 1.4)
## The body stands nearly side on, radians; the hips take their share of it.
const SIDE_ON: float = -1.32
## Crossbow: the stock lies along the cheek, measured as JAW; the elbow of the hand at the trigger.
const CHEEK := Vector3(0.150, -0.075, -0.030)
const TRIGGER_ELBOW := Vector3(1.6, -0.6, 0.2)
## At the winch the stock stands upright: the hand is so high, and at least so far below the joint of the head, metres.
const WOUND_AT: float = 0.80
const BELOW_CHIN: float = 0.52
## A place at the head follows it so quickly, per second.
const WITH_HEAD: float = 14.0
## After the loose the hand glides back a little and the body stays, seconds.
const HIPS: float = 0.45
const FOLLOWS: float = 0.42
const GLIDES: float = 0.09


## For tests: what of the weapon could touch the head in the last picture, seen from the figure: name, from, to, radius.
var _lines: Array = []


func lines() -> Array:
	return _lines


func _note_line(what: String, from: Vector3, to: Vector3, thick: float) -> void:
	var into: Transform3D = Smooth.seen(figure).affine_inverse()
	_lines.append([what, into * from, into * to, thick])


## The head itself says where, also while it sways, ducks or bends; softly, without its small trembling.
func _beside_head(off: Vector3, delta: float) -> Vector3:
	var now: Vector3 = motion.beside_head(Vector3.ZERO)
	_head_at = now if _head_at == Vector3.INF else _head_at.lerp(now, 1.0 - exp(-WITH_HEAD * delta))
	return _head_at + motion.beside_head(off) - now


func _show_bow(delta: float, aiming: bool, ahead: Vector3) -> void:
	_after = 1.0 if held() and drawn > 0.35 else move_toward(_after, 0.0, delta / FOLLOWS)
	if held():
		_full = drawn
	var soft: float = smoothstep(0.0, 1.0, drawn)
	# How far the body is in the shot: with the string, and still a moment after it.
	var body: float = maxf(soft, smoothstep(0.0, 1.0, _full) * smoothstep(0.0, 0.8, _after))
	var line: Vector3 = _beside_head(JAW, delta)
	if aiming:
		var far: float = clampf(motion.farthest(0, line, ahead, ARM_STRAIGHT), BOW_AHEAD, MOST_AHEAD)
		_far = lerpf(_far, far, 1.0 - exp(-WITH_HEAD * delta))
	# So far the hand draws the string: to the jaw.
	var draw: float = _far - BRACED
	var hand_goal: Vector3 = line + ahead * lerpf(BOW_AHEAD, _far, body) if aiming else carried_beside(BOW_LOW, 0) + _sunk * 0.8
	if aiming:
		hand_goal += RAISED_OUT * (1.0 - smoothstep(0.0, 1.0, _raised))
	var upright: Vector3 = TILT if aiming else BOW_LIES
	var hand: Vector3 = _place.follow(hand_goal, delta)
	var stave: Vector3 = _way.follow(upright, delta).normalized()
	# Beside the leg the string looks up, at the shoulder towards the archer.
	_raised = move_toward(_raised, 1.0 if aiming else 0.0, delta * 5.0)
	var looks: Vector3 = Vector3.DOWN.slerp(ahead, smoothstep(0.0, 1.0, _raised)) if absf(ahead.y) < 0.95 else ahead
	var bow: Transform3D = Skill.pointing(hand, stave, looks)
	var pull: float = BRACED + draw * drawn
	var nock: Vector3 = hand - ahead * pull if aiming else bow * Vector3(0, 0, 0.16)
	# Loosed, the hand goes on backwards along the arrow and stays a moment beside the neck.
	var string_hand: Vector3 = nock if held() else hand - ahead * (BRACED + draw * _full + GLIDES * _gone()) + Vector3.RIGHT * GLIDES * 0.3 * _gone()
	motion.grips = [bow, Skill.pointing(string_hand + ahead * -0.02, TILT, ahead) if aiming else Transform3D.IDENTITY]
	motion.grip_weight = Vector2(1.0, 1.0 if held() or aiming and _after > 0.35 else 0.0)
	motion.grip_stretch.x = lerpf(FigureGrips.LONGEST, 0.998, body if aiming else 0.0)
	motion.grip_elbows = [BOW_ELBOW * body if aiming else Vector3.ZERO, STRING_ELBOW * smoothstep(0.0, 1.0, _raised) if aiming else Vector3.ZERO]
	motion.twist = SIDE_ON * body if aiming else motion.twist * exp(-9.0 * delta)
	motion.twist_hips = HIPS * body
	var world: Transform3D = out(bow)
	var to_nock: Vector3 = out(Transform3D(Basis.IDENTITY, nock)).origin
	var back: Vector3 = (world.basis.z).normalized()
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	const HALF: float = 0.86
	for i: int in range(-7, 8):
		var t: float = i / 7.0
		var bend: float = (0.17 + 0.24 * drawn) * t * t - 0.0
		points.append(world * Vector3(0, HALF * t * (1.0 - 0.10 * drawn * absf(t)), 0) + back * bend)
		radii.append(lerpf(0.0155, 0.0065, absf(t)))
	_limbs.draw(points, radii)
	var middle: Vector3 = to_nock if held() else (points[0] + points[14]) * 0.5
	_string.draw(PackedVector3Array([points[0], middle, points[14]]), PackedFloat32Array([0.0018]))
	_lines = []
	_note_line("string", points[0], middle, 0.002)
	_note_line("string", middle, points[14], 0.002)
	if held() or drawn > 0.0:
		_note_line("arrow", to_nock, world.origin, 0.004)
	_nocked.visible = held() or drawn > 0.0
	_nocked.global_transform = Skill.pointing(to_nock, world.origin + world.basis.y * 0.02 - to_nock, Vector3.DOWN)


## How far the string hand has glided on after the loose, 0-1.
func _gone() -> float:
	return sin(minf((1.0 - _after) * 2.5, 1.0) * PI * 0.5)


func _show_crossbow(delta: float, aiming: bool, ahead: Vector3) -> void:
	_raised = move_toward(_raised, 1.0 if aiming else 0.0, delta * 4.0)
	var goal: Vector3 = _beside_head(CHEEK, delta) - _sunk + ahead * 0.22 if aiming else Vector3(0.14, 1.06, -0.30)
	var way: Vector3 = ahead if aiming else Vector3(-0.45, 0.35, -0.80)
	goal += _sunk
	if held() and not _wound:
		# Foot in the stirrup, both hands at the winch.
		goal = Vector3(0.03, minf(WOUND_AT, motion.beside_head(Vector3.ZERO).y - BELOW_CHIN) + 0.03 * sin(_time * 14.0), -0.38)
		way = Vector3(0, -1.0, -0.18)
	var hand: Vector3 = _place.follow(goal + Vector3(0, 0.03, 0.06) * _kick, delta)
	var stock: Vector3 = _way.follow(way, delta).normalized()
	var place: Transform3D = Skill.pointing(hand, stock, Vector3.UP if absf(stock.y) < 0.8 else Vector3.FORWARD)
	# At the shoulder the hand in front comes nearer: the body stays upright.
	hold(place, lerpf(0.26, 0.19, _raised), -0.06)
	motion.twist = -0.42 * smoothstep(0.0, 1.0, _raised)
	motion.grip_elbows = [Vector3.ZERO, TRIGGER_ELBOW * _raised]
	motion.crouch = maxf(motion.crouch, 0.45 if held() and not _wound else 0.0)
	var world: Transform3D = out(place)
	_weapon.global_transform = world
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i: int in range(-6, 7):
		var t: float = i / 6.0
		points.append(world * Vector3(0.36 * t * (1.0 - 0.08 * drawn), 0.46 - (0.07 + 0.10 * drawn) * t * t, 0))
		radii.append(lerpf(0.013, 0.008, absf(t)))
	_limbs.draw(points, radii)
	var nut: Vector3 = world * Vector3(0, lerpf(0.37, 0.16, drawn), 0.0) - world.basis.z * 0.03
	_string.draw(PackedVector3Array([points[0], nut, points[12]]), PackedFloat32Array([0.0025]))
	_lines = []
	_note_line("stock", world * Vector3(0, -0.28, 0), world * Vector3(0, 0.40, 0), 0.026)
	_nocked.visible = _wound
	_nocked.global_transform = Skill.pointing(nut, stock_way(world), Vector3.DOWN)


func stock_way(world: Transform3D) -> Vector3:
	return world.basis.y
