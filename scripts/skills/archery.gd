class_name Archery
extends Skill
## Bow and crossbow. Bow: hold to draw, let go to loose; holding too long makes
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

## Bow: how far it is drawn. Crossbow: how far it is spanned, 1 = loaded.
var drawn: float = 0.0
var shots: int = 0

var _weapon := Node3D.new()
var _limbs := Cord.new(Color(0.36, 0.20, 0.08))
var _string := Cord.new(Color(0.78, 0.73, 0.60))
var _nocked: Node3D
var _full_for: float = 0.0
var _wound: bool = false
var _place := Follower.new(2.8, 0.75)
var _way := Follower.new(3.2, 0.75)
var _kick: float = 0.0
var _sunk := Vector3.ZERO
var _survival: Survival
var _time: float = 0.0


func _begin() -> void:
	_survival = player.get_node("Survival")
	if crossbow:
		_weapon = Tools.crossbow()
	_weapon.top_level = true
	add_child(_weapon)
	add_child(_limbs)
	add_child(_string)
	_nocked = Tools.arrow(crossbow)
	_nocked.top_level = true
	add_child(_nocked)
	_place.set_to(Vector3(-0.15, 1.05, -0.35))
	_way.set_to(Vector3(-0.6, 0.6, -0.5))
	Prompt.tell("Hold the left button to span, let go, then click to shoot" if crossbow else "Hold the left button to draw, let go to loose", 5.0)


func _work(delta: float) -> void:
	_time += delta
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	var aiming: bool = Input.is_action_pressed(&"aim") or (held() and not crossbow) or crossbow and _wound
	rig.set("aim", 1.0 if aiming else 0.0)
	player.speed_limit = 1.1 if aiming or held() else 2.3
	if aiming or held():
		face_camera()
	else:
		player.facing = NAN
	if crossbow:
		_use_crossbow(delta)
	else:
		_use_bow(delta)
	hud.spread = _spread() * 9.0 if aiming else -1.0
	hud.bar = drawn if crossbow and held() and not _wound else -1.0
	hud.good = Vector2.ZERO
	_show(delta, aiming)


func _use_bow(delta: float) -> void:
	if held():
		if drawn == 0.0:
			sound(&"creak", player.global_position + Vector3.UP * 1.4, -16.0, 1.7)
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
			sound(&"oar_creak", player.global_position + Vector3.UP, -14.0, 1.8)
	elif drawn >= 1.0:
		_wound = true
	else:
		drawn = maxf(drawn - delta * 1.5, 0.0)


## Degrees by which the shot may miss.
func _spread() -> float:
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
	var goal: Vector3 = aimed_point(70.0)
	if sighted_at > 0.0:
		var seconds: float = minf(goal.distance_to(from), sighted_at) / speed
		goal.y += 0.5 * 9.8 * seconds * seconds
	var way: Vector3 = (goal - from).normalized()
	var spread: float = deg_to_rad(_spread()) * sqrt(randf())
	var turn: float = randf() * TAU
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	way = (way + (side * cos(turn) + side.cross(way) * sin(turn)) * spread).normalized()
	var missile := Missile.new()
	player.get_parent().add_child(missile)
	missile.launch(from, way * speed, crossbow, [player.get_rid()])
	loosed.emit(missile)
	sound(&"mallet" if crossbow else &"bow", from, -4.0, 1.3 if crossbow else 1.6)


func _show(delta: float, aiming: bool) -> void:
	_sunk = _sunk.lerp(CROUCHED * (1.0 if player.sneaking else 0.0), 1.0 - exp(-9.0 * delta))
	var pitch: float = asin(clampf(look_direction().y, -1.0, 1.0))
	var shake: Vector2 = influence.tremble() + Vector2(sin(_time * 7.0), cos(_time * 8.3)) * 0.006 * maxf(_full_for - calm_seconds, 0.0)
	var ahead := Vector3(shake.x, sin(pitch) + shake.y, -cos(pitch)).normalized()
	if crossbow:
		_show_crossbow(delta, aiming, ahead)
	else:
		_show_bow(delta, aiming, ahead)


func _show_bow(delta: float, aiming: bool, ahead: Vector3) -> void:
	var shoulder: Vector3 = Vector3(-0.02, 1.46, -0.04) + _sunk
	var hand_goal: Vector3 = shoulder + ahead * 0.60 + Vector3(-0.05, 0, 0) if aiming else Vector3(-0.24, 0.98, -0.26) + _sunk * 0.8
	var upright: Vector3 = Vector3(0.14, 1.0, 0.0) if aiming else Vector3(-0.15, 0.55, -0.75)
	var hand: Vector3 = _place.follow(hand_goal, delta)
	var stave: Vector3 = _way.follow(upright, delta).normalized()
	var bow: Transform3D = Skill.pointing(hand, stave, ahead)
	var pull: float = 0.17 + 0.52 * drawn
	var nock: Vector3 = hand - ahead * pull if aiming else bow * Vector3(0, 0, 0.16)
	motion.grips = [bow, Skill.pointing(nock + Vector3(0.0, 0.0, 0.03), Vector3(0.35, 1.0, 0.0), ahead) if aiming else Transform3D.IDENTITY]
	motion.grip_weight = Vector2(1.0, 1.0 if held() else 0.0)
	motion.twist = -0.75 * drawn if aiming else 0.0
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
	_string.draw(PackedVector3Array([points[0], to_nock if held() else (points[0] + points[14]) * 0.5, points[14]]), PackedFloat32Array([0.0018]))
	_nocked.visible = held() or drawn > 0.0
	_nocked.global_transform = Skill.pointing(to_nock, world.origin + world.basis.y * 0.02 - to_nock, Vector3.DOWN)


func _show_crossbow(delta: float, aiming: bool, ahead: Vector3) -> void:
	var goal: Vector3 = Vector3(0.24, 1.43, -0.36) + ahead * 0.05 if aiming else Vector3(0.14, 1.06, -0.30)
	var way: Vector3 = ahead if aiming else Vector3(-0.45, 0.35, -0.80)
	goal += _sunk
	if held() and not _wound:
		# Foot in the stirrup, both hands at the winch.
		goal = Vector3(0.03, 0.80 + 0.03 * sin(_time * 14.0), -0.34)
		way = Vector3(0, -1.0, -0.18)
	var hand: Vector3 = _place.follow(goal + Vector3(0, 0.03, 0.06) * _kick, delta)
	var stock: Vector3 = _way.follow(way, delta).normalized()
	var place: Transform3D = Skill.pointing(hand, stock, Vector3.UP if absf(stock.y) < 0.8 else Vector3.FORWARD)
	hold(place, 0.26, -0.06)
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
	_nocked.visible = _wound
	_nocked.global_transform = Skill.pointing(nut, stock_way(world), Vector3.DOWN)


func stock_way(world: Transform3D) -> Vector3:
	return world.basis.y
