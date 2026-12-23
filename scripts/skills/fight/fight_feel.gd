class_name FightFeel
extends Node
## What makes a blow felt: both bodies stop for a blink, the camera gives a
## little, wood splinters or dust flies, and it sounds. No blood.

## Seconds the figures stand still, and how far the camera is pushed, metres.
@export var stop_hit: float = 0.085
@export var stop_heavy: float = 0.13
@export var stop_parry: float = 0.11
@export var stop_guard: float = 0.045
@export var shake_hit: float = 0.055
@export var shake_guard: float = 0.022

var camera: Camera3D

var _shake: float = 0.0
var _push := Vector2.ZERO
var _time: float = 0.0
var _still: Array[Figure] = []
var _still_for: float = 0.0


func _exit_tree() -> void:
	_let_go()
	if is_instance_valid(camera):
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _process(delta: float) -> void:
	_time += delta
	if _still_for > 0.0:
		_still_for -= delta
		if _still_for <= 0.0:
			_let_go()
	_shake *= exp(-9.0 * delta)
	_push = _push.lerp(Vector2.ZERO, 1.0 - exp(-11.0 * delta))
	if camera != null:
		camera.h_offset = _push.x + sin(_time * 61.0) * _shake * 0.5
		camera.v_offset = _push.y + sin(_time * 47.0 + 1.0) * _shake * 0.5


## outcome: of a blow by one fighter against another, at a point between them.
func blow(outcome: Combatant.Outcome, heavy: bool, side: SwordPlay.Cut, point: Vector3, fighters: Array[Combatant], figures: Array[Figure]) -> void:
	match outcome:
		Combatant.Outcome.HIT:
			_stop(stop_heavy if heavy else stop_hit, fighters, figures)
			_kick(shake_hit * (1.5 if heavy else 1.0), side)
			SkillSounds.play(self, &"fight_thud", point, 3.0 if heavy else 0.0, 0.85 if heavy else 1.0)
			puff(point, Color(0.62, 0.55, 0.43, 0.55), 10)
		Combatant.Outcome.PARRIED:
			_stop(stop_parry, fighters, figures)
			_kick(shake_guard * 1.6, side)
			SkillSounds.play(self, &"fight_clack", point, 4.0, 1.22)
			splinters(point, 12)
		Combatant.Outcome.GUARDED, Combatant.Outcome.BROKEN:
			var broken: bool = outcome == Combatant.Outcome.BROKEN
			_stop(stop_heavy if broken else stop_guard, fighters, figures)
			_kick(shake_hit if broken else shake_guard, side)
			SkillSounds.play(self, &"fight_boss" if fighters[1].weapon().covers_all else &"fight_clack", point, 3.0 if heavy else 0.0, 0.8 if heavy else 1.0)
			splinters(point, 9 if broken else 5)


func swing(from: Vector3, heavy: bool, weapon: FightWeapon) -> void:
	var low: float = {FightWeapon.Kind.HALBERD: 0.72, FightWeapon.Kind.DAGGER: 1.45}.get(weapon.kind, 1.0)
	SkillSounds.play(self, &"fight_whoosh", from, -3.0 if heavy else -8.0, low * (0.85 if heavy else 1.0))


func _stop(seconds: float, fighters: Array[Combatant], figures: Array[Figure]) -> void:
	for one: Combatant in fighters:
		one.play.frozen = seconds
	_let_go()
	_still = figures
	_still_for = seconds
	for figure: Figure in _still:
		figure.set_process(false)


func _let_go() -> void:
	for figure: Figure in _still:
		if is_instance_valid(figure):
			figure.set_process(figure.animate_itself)
	_still = []
	_still_for = 0.0


func _kick(much: float, side: SwordPlay.Cut) -> void:
	_shake = maxf(_shake, much)
	_push = [Vector2(0, -1), Vector2(-1, -0.3), Vector2(1, -0.3), Vector2(0, 0.6)][side] * much * 1.4


func puff(at: Vector3, color: Color, many: int, wide: float = 0.10) -> void:
	_burst(at, color, many, 0.05, 0.55, Vector2(0.4, 1.3), -0.6, wide)


func splinters(at: Vector3, many: int) -> void:
	_burst(at, Color(0.80, 0.62, 0.36), many, 0.012, 0.50, Vector2(1.2, 3.2), -9.0, 0.03)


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
