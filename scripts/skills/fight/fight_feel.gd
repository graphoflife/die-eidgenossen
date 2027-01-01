class_name FightFeel
extends Node
## What makes a blow felt: both bodies stop for a blink, the camera gives a
## little, wood splinters or dust flies, and it sounds. No blood.

## Seconds the figures stand still, and how far the camera is pushed, metres.
@export var stop_hit: float = 0.085
@export var stop_heavy: float = 0.13
@export var stop_parry: float = 0.11
@export var stop_guard: float = 0.045
## The struck body answers for so long before it stands still, too: one sees at once where it was hit.
@export var answers_first: float = 0.05
@export var dust_size: float = 0.13
@export var shake_hit: float = 0.055
@export var shake_guard: float = 0.022

## How slow the last blow of a fight is shown, and for how many real seconds.
@export var last_slow: float = 0.30
@export var last_seconds: float = 0.32

var camera: Camera3D
var style: FightStyle = FightStyle.before()

var _slow_until: int = -1
var _slow_share: float = 1.0

var _shake: float = 0.0
var _push := Vector2.ZERO
var _time: float = 0.0
var _still: Array[Figure] = []
var _still_for: float = 0.0
## Who is struck and still answers, until _late_for has passed.
var _late: Array = []
var _late_for: float = 0.0


func _exit_tree() -> void:
	_let_go()
	_end_slow()
	if is_instance_valid(camera):
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _process(delta: float) -> void:
	_time += delta
	if _slow_until > 0 and Time.get_ticks_msec() > _slow_until:
		_end_slow()
	if not _late.is_empty():
		_late_for -= delta
		if _late_for <= 0.0:
			_hold_the_struck()
	if _still_for > 0.0:
		_still_for -= delta
		if _still_for <= 0.0:
			_let_go()
	_shake *= exp(-9.0 * delta)
	_push = _push.lerp(Vector2.ZERO, 1.0 - exp(-11.0 * delta))
	if camera != null:
		camera.h_offset = _push.x + sin(_time * 61.0) * _shake * 0.5
		camera.v_offset = _push.y + sin(_time * 47.0 + 1.0) * _shake * 0.5


## The last blow: everything slower, only for a blink.
func slow_end() -> void:
	if style.rows:
		slow(last_slow, last_seconds)


## share of the usual speed for so many real seconds.
func slow(share: float, seconds: float) -> void:
	if _slow_until > 0:
		return
	_slow_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	_slow_share = share
	Engine.time_scale *= share


func is_slow() -> bool:
	return _slow_until > 0


## One's own blow meets something: hand and body stop, the camera gives.
func bump(seconds: float, much: float, side: SwordPlay.Cut, play: SwordPlay, figure: Figure) -> void:
	_let_go()
	play.frozen = seconds
	_still_for = seconds
	_still = [figure]
	figure.set_process(false)
	_kick(much, side)


func _end_slow() -> void:
	if _slow_until > 0:
		_slow_until = -1
		Engine.time_scale /= _slow_share


## outcome: of a blow by one fighter against another, at a point between them.
func blow(outcome: Combatant.Outcome, heavy: bool, side: SwordPlay.Cut, point: Vector3, fighters: Array[Combatant], figures: Array[Figure]) -> void:
	match outcome:
		Combatant.Outcome.HIT:
			var force: float = maxf(fighters[0].play.force, 1.6 if heavy else 1.0)
			_stop(stop_heavy if force > 1.3 else stop_hit, fighters, figures, style.rows)
			_kick(shake_hit * force, side)
			SkillSounds.play(self, &"arms/blunt", point, 3.0 if heavy else 2.0 * (force - 1.0), lerpf(1.0, 0.85, clampf((force - 1.0) / 0.7, 0.0, 1.0)))
			if not style.rows:
				puff(point, Color(0.62, 0.55, 0.43, 0.55), int(10 * force))
			else:
				# Dust out of the cloth and a few chips of the wooden blade.
				puff(point, Color(0.90, 0.85, 0.74, 0.85), int(14 * force), 0.12, dust_size)
				splinters(point, int(7 * force))
				# Over the dull body the clap of the wood, and the air that leaves it.
				SkillSounds.play(self, &"arms/clack", point, -7.0 + 3.0 * force, 0.9)
				if fighters.size() > 1:  # a straw man has no breath
					SkillSounds.play(self, &"breath_out", fighters[1].at() + Vector3.UP * 1.6, 2.0 * force, randf_range(0.85, 1.05))
			Rumble.hit(minf(0.55 * force, 1.0))
		Combatant.Outcome.PARRIED:
			_stop(stop_parry, fighters, figures)
			_kick(shake_guard * 1.6, side)
			SkillSounds.play(self, &"arms/clack", point, 3.0, 1.1)
			splinters(point, 12)
			if style.rows:
				SkillSounds.play(self, &"arms/clash", point, -5.0, 1.0)
				if fighters[0].weapon().covers_all or fighters[1].weapon().covers_all:
					sparks(point)
			# A bright ring in the hand, not a thud.
			Rumble.play(0.6, 0.2, 0.12)
		Combatant.Outcome.GUARDED, Combatant.Outcome.BROKEN:
			var broken: bool = outcome == Combatant.Outcome.BROKEN
			_stop(stop_heavy if broken else stop_guard, fighters, figures)
			_kick(shake_hit if broken else shake_guard, side)
			SkillSounds.play(self, &"arms/shield" if fighters[1].weapon().covers_all else &"arms/clack", point, 2.0 if heavy else -1.0, 0.85 if heavy else 1.0)
			splinters(point, 9 if broken else 5)
			Rumble.hit(0.9 if broken else 0.4)


## From now on one hears the air of this one's blows.
func hear(who: Combatant) -> void:
	var tool: StringName = {FightWeapon.Kind.HALBERD: &"halberd", FightWeapon.Kind.DAGGER: &"dagger"}.get(who.weapon().kind, &"sword")
	add_child(SwingAir.new(who.play, tool, func() -> Vector3: return who.at() + Vector3.UP * 1.3, -2.0))


func _stop(seconds: float, fighters: Array[Combatant], figures: Array[Figure], answers: bool = false) -> void:
	seconds *= style.stop
	_let_go()
	_still_for = seconds
	if answers and fighters.size() > 1 and seconds > answers_first:
		fighters[0].play.frozen = seconds
		_still = [figures[0]]
		_late = [fighters[1], figures[1]]
		_late_for = answers_first
	else:
		for one: Combatant in fighters:
			one.play.frozen = seconds
		_still = figures
	for figure: Figure in _still:
		figure.set_process(false)


func _hold_the_struck() -> void:
	var one: Combatant = _late[0]
	var figure: Figure = _late[1]
	_late = []
	if not is_instance_valid(figure) or _still_for <= 0.0:
		return
	one.play.frozen = _still_for
	_still.append(figure)
	figure.set_process(false)


func _let_go() -> void:
	_late = []
	for figure: Figure in _still:
		if is_instance_valid(figure):
			figure.set_process(figure.animate_itself)
	_still = []
	_still_for = 0.0


func _kick(much: float, side: SwordPlay.Cut) -> void:
	much *= style.push
	_shake = maxf(_shake, much)
	_push = [Vector2(0, -1), Vector2(-1, -0.3), Vector2(1, -0.3), Vector2(0, 0.6)][side] * much * 1.4


func puff(at: Vector3, color: Color, many: int, wide: float = 0.10, size: float = 0.05) -> void:
	_burst(at, color, many, size, 0.55, Vector2(0.4, 1.3), -0.6, wide)


func splinters(at: Vector3, many: int) -> void:
	_burst(at, Color(0.86, 0.68, 0.40), many, 0.018, 0.50, Vector2(1.2, 3.2), -9.0, 0.03)


## Only where iron meets: the boss of a buckler.
func sparks(at: Vector3) -> void:
	_burst(at, Color(1.0, 0.72, 0.30), 9, 0.010, 0.28, Vector2(1.8, 4.2), -7.0, 0.02)


func _burst(at: Vector3, color: Color, many: int, size: float, seconds: float, speed: Vector2, fall: float, wide: float) -> void:
	var cloud := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * (1.0 if size > 0.03 else 2.4))
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if size > 0.03:
		paint.albedo_texture = _soft_dot()
	quad.material = paint
	cloud.mesh = quad
	cloud.amount = many
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.lifetime = seconds
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = wide
	cloud.direction = Vector3.UP
	cloud.spread = 85.0
	cloud.initial_velocity_min = speed.x
	cloud.initial_velocity_max = speed.y
	cloud.gravity = Vector3(0, fall, 0)
	cloud.angle_max = 360.0
	cloud.damping_min = 1.0
	cloud.damping_max = 2.5
	if size > 0.03:
		var grow := Curve.new()
		grow.max_value = 5.0
		grow.add_point(Vector2(0, 1.2))
		grow.add_point(Vector2(1, 4.6))
		cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)
	cloud.global_position = at
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)


static func _soft_dot() -> GradientTexture2D:
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var way := Gradient.new()
	way.set_color(0, Color(1, 1, 1, 0.7))
	way.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = way
	return dot
