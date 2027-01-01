class_name QuickSmithing
extends Skill
## Forging that cannot fail: the iron glows on the anvil already. Six blows, or
## hold the button; each throws sparks and changes the shape. Then it hisses in
## the tub, flies into the hand, and is a weapon like any other, see Gear.
## The careful way with fire, beat and heat: Smithing.

signal finished(what: StringName)

enum State {FORGE, QUENCH, FLY}

const SMITHING: StringName = &"smithing"
const WAY: StringName = &"quick"
## One after the other.
const ORDER: Array[StringName] = [&"sword", &"axe", &"halberd", &"dagger"]

@export var blows_needed: int = 6
## From the button to the blow, and to the next one, seconds.
@export var falls_in: float = 0.09
@export var again_after: float = 0.30
@export var quench_seconds: float = 1.0
@export var fly_seconds: float = 0.75

static var _next: int = 0

var place: SmithyPlace
var what: StringName = &"sword"
var blows: int = 0
var state: State = State.FORGE

var _hammer: Node3D
var _tongs: Node3D
var _iron := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _glow := OmniLight3D.new()
var _sparks := ForgeSparks.new()
var _steam := GPUParticles3D.new()
var _swing: float = 9.0
var _struck: bool = true
var _asked: bool = false
## The shape follows each blow with a little spring.
var _shape := Follower.new(5.0, 0.38)
var _drawn: float = -1.0
var _bright: float = 1.0
var _time: float = 0.0
var _turned: float = 0.0
var _iron_place := Transform3D.IDENTITY
var _model: Node3D
var _yaw: float = NAN


func sounds() -> Array[StringName]:
	return [&"arms/swish_heavy", &"rain_roof", &"tools/anvil", &"tools/fish", &"tools/gear", &"tools/bellows"]


func _begin() -> void:
	what = ORDER[_next % ORDER.size()]
	_next += 1
	_hammer = Tools.hammer()
	_tongs = Tools.tongs()
	motion.grip_thick = [maxf(FigureFist.measure(_tongs, 0.0), 0.012), maxf(FigureFist.measure(_hammer, 0.0), 0.012)]
	for tool: Node3D in [_hammer, _tongs]:
		tool.top_level = true
		add_child(tool)
	_hammer.scale = Vector3.ONE * 1.25
	_iron.top_level = true
	_iron.material_override = _paint
	add_child(_iron)
	_paint.metallic = 0.6
	_paint.roughness = 0.5
	_paint.emission_enabled = true
	_glow.light_color = Color(1.0, 0.45, 0.15)
	_glow.omni_range = 2.6
	_iron.add_child(_glow)
	add_child(_sparks)
	_make_steam()
	_iron_place = _on_anvil()
	_yaw = wrapf(place.at_anvil.basis.get_euler().y + 0.95, -PI, PI)


func hints() -> Array:
	return [[&"use", "strike, or hold"], [&"put_away", "leave it"]]


func holds_body() -> bool:
	return true


func _on_anvil() -> Transform3D:
	return place.anvil.translated_local(Vector3(0, -0.06, 0.0)).translated(Vector3.UP * 0.012)


func _work(delta: float) -> void:
	_time += delta
	_swing += delta
	player.rooted = true
	var stand: Transform3D = place.at_anvil if state == State.FORGE else place.at_tub
	player.global_position = player.global_position.lerp(Vector3(stand.origin.x, player.global_position.y, stand.origin.z), 1.0 - exp(-(12.0 if state == State.FORGE else 9.0) * delta))
	player.facing = stand.basis.get_euler().y
	_look(delta)
	match state:
		State.FORGE:
			_forge()
		State.QUENCH:
			_quench()
		State.FLY:
			_fly()
			if player.skill != self:
				return
	_draw_iron(delta)
	_pose()


# --- Forging ------------------------------------------------------------------------

func _forge() -> void:
	if pressed():
		_asked = true
	if (_asked or held()) and _swing > again_after and blows < blows_needed:
		_asked = false
		_swing = 0.0
		_struck = false
		SwingAir.at(self, &"arms/swish_heavy", place.anvil.origin + Vector3.UP * 0.4, -14.0, 1.2, falls_in - SwingAir.BEFORE_HIT)
	if not _struck and _swing >= falls_in:
		_struck = true
		_blow()
	if blows >= blows_needed and _swing > 0.55:
		state = State.QUENCH
		_time = 0.0


func _blow() -> void:
	blows += 1
	var share: float = float(blows) / blows_needed
	var last: bool = blows == blows_needed
	var at: Vector3 = _iron_place * Vector3(0, HotShape.length(what, share) * 0.45, 0)
	_sparks.fly(at, 1.5 if last else 0.75 + 0.4 * share)
	# Every blow sounds a little higher: one hears that it goes on.
	sound(&"tools/anvil", at, 3.0 if last else 0.0, lerpf(0.86, 1.12, share))
	_bright = 1.6
	_turned += PI
	player.hands.felt.emit(1.0 if last else 0.6, 0.18 if last else 0.09)
	rig.call(&"quake", 0.9 if last else 0.35 + 0.2 * share)


func done() -> float:
	return float(blows) / blows_needed


# --- Water, and into the hand ----------------------------------------------------------

func _quench() -> void:
	const IN: float = 0.30
	if _time >= IN and _time - get_process_delta_time() < IN:
		sound(&"tools/fish", place.tub.origin, -2.0, 1.15)
		SkillSounds.play(self, &"rain_roof", place.tub.origin, 10.0, 1.6, 1.4)
		_steam.global_position = place.tub.origin + Vector3.UP * 0.05
		_steam.restart()
		player.hands.felt.emit(0.4, 0.3)
	if _time > IN:
		_bright = maxf(1.0 - (_time - IN) * 3.0, 0.0)
	if _time >= quench_seconds:
		_iron.visible = false
		_model = Gear.model(what)
		_model.top_level = true
		add_child(_model)
		sound(&"tools/fish", place.tub.origin, 0.0, 1.0)
		sound(&"arms/swish_heavy", place.tub.origin, -4.0, 0.95)
		state = State.FLY
		_time = 0.0


func _fly() -> void:
	var t: float = minf(_time / fly_seconds, 1.0)
	var hand: Vector3 = Smooth.seen(figure) * (Vector3(0.28, 1.45, -0.35))
	_model.global_position = place.tub.origin.lerp(hand, t) + Vector3.UP * 1.5 * sin(PI * t)
	var ahead: Vector3 = -figure.global_basis.z
	_model.global_basis = Basis(ahead.cross(Vector3.UP).normalized(), TAU * 2.0 * (1.0 - t))
	motion.look_at = Vector2(0, 0.4 * sin(PI * t))
	motion.look_weight = 1.0
	if t >= 1.0:
		_give()


func _give() -> void:
	var who: Player = player
	var name_of: String = tr(Gear.info(what).name)
	sound(&"tools/gear", who.global_position + Vector3.UP * 1.4, -4.0, 1.0)
	finished.emit(what)
	who.hands.felt.emit(0.7, 0.12)
	who.put_away()
	if what not in who.gear.owned:
		who.gear.owned.append(what)
	who.gear.choose(what)
	who.gear.draw()
	Prompt.tell(name_of, 2.5)


func _end() -> void:
	motion.look_weight = 0.0
	rig.set("extra_distance", 0.0)


# --- What one sees ----------------------------------------------------------------------

## Once to the side, so that one sees the iron; the hand can turn on from there.
func _look(delta: float) -> void:
	rig.set("extra_distance", lerpf(rig.get("extra_distance"), -1.1 if state == State.FORGE else 0.0, 1.0 - exp(-4.0 * delta)))
	if is_nan(_yaw):
		return
	rig.set("yaw", lerp_angle(rig.get("yaw"), _yaw, 1.0 - exp(-7.0 * delta)))
	rig.set("pitch", lerpf(rig.get("pitch"), -0.38, 1.0 - exp(-7.0 * delta)))
	if absf(angle_difference(rig.get("yaw"), _yaw)) < 0.02 or _time > 0.4 and float(rig.get("idle")) < 0.1:
		_yaw = NAN


func _draw_iron(delta: float) -> void:
	if state == State.FORGE:
		_bright = lerpf(_bright, 0.92 + 0.08 * sin(_time * 3.0), 1.0 - exp(-5.0 * delta))
	var light: Color = Smithing.glow(lerpf(420.0, 1080.0, minf(_bright, 1.0))) * maxf(_bright, 1.0)
	_paint.albedo_color = Color(0.13, 0.125, 0.12).lerp(Tools.STEEL, 0.6 if state != State.FORGE else 0.0)
	_paint.emission = Color(light, 1.0)
	_glow.light_energy = 0.55 * _bright
	var now: float = _shape.follow(Vector3(done(), 0, 0), delta).x
	if absf(now - _drawn) > 0.004:
		_drawn = now
		_iron.mesh = HotShape.mesh(what, clampf(now, 0.0, 1.12))
	var goal: Transform3D = _on_anvil()
	if state != State.FORGE:
		goal = place.tub.translated(Vector3.UP * lerpf(0.75, -0.10, smoothstep(0.15, 0.32, _time)))
	_iron_place = _iron_place.interpolate_with(goal, 1.0 - exp(-14.0 * delta))
	var hop: float = 0.05 * sin(PI * clampf((_swing - falls_in) / 0.16, 0.0, 1.0)) if _struck and state == State.FORGE else 0.0
	_iron.global_transform = _iron_place.translated(Vector3.UP * hop)


func _pose() -> void:
	var inside: Transform3D = Smooth.seen(figure).affine_inverse()
	var iron: Transform3D = inside * _iron_place
	var tongs: Transform3D = Skill.pointing(iron * Vector3(0, -0.52, 0), iron.basis.y, Vector3.UP)
	_tongs.global_transform = out(tongs)
	_tongs.visible = state != State.FLY
	# Up high at once after a blow, and down much quicker.
	var up: float = 1.0
	if state == State.FORGE:
		up = smoothstep(falls_in, 0.0, _swing) if _swing < falls_in else smoothstep(falls_in + 0.03, falls_in + 0.24, _swing)
	var strike: Vector3 = iron * Vector3(0, HotShape.length(what, done()) * 0.4, 0)
	var hand: Vector3 = strike + Vector3(0.10, lerpf(Tools.HAMMER_FACE * _hammer.scale.x + Tools.HOT_IRON, 0.66, up), 0.30 + 0.06 * up)
	var way := Vector3(-0.12, lerpf(-0.02, 1.0, up), lerpf(-1.0, 0.25, up))
	if state != State.FORGE:
		hand = Vector3(0.30, 0.95, -0.15)
		way = Vector3(0.1, -0.7, -0.5)
	var hammer: Transform3D = Skill.pointing(hand, way, Vector3.DOWN if absf(way.normalized().y) < 0.7 else Vector3.FORWARD)
	_hammer.visible = state != State.FLY
	_hammer.global_transform = out(hammer)
	motion.grips = [tongs, hammer]
	motion.grip_weight = Vector2(0.0, 1.0) if state == State.FLY else Vector2.ONE
	motion.twist = 0.26 * (1.0 - up)


func _make_steam() -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 0.55
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = SkiEffects._round()
	puff.material = paint
	_steam.draw_pass_1 = puff
	_steam.amount = 60
	_steam.lifetime = 1.8
	_steam.one_shot = true
	_steam.explosiveness = 0.55
	_steam.emitting = false
	_steam.top_level = true
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 28.0
	way.initial_velocity_min = 0.8
	way.initial_velocity_max = 2.4
	way.gravity = Vector3.UP * 0.4
	way.damping_min = 0.8
	way.damping_max = 1.4
	way.scale_min = 0.6
	way.scale_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.86, 0.89, 0.92, 0.55))
	ramp.set_color(1, Color(0.95, 0.96, 0.97, 0.0))
	var colours := GradientTexture1D.new()
	colours.gradient = ramp
	way.color_ramp = colours
	_steam.process_material = way
	add_child(_steam)
