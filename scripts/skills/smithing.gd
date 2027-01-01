class_name Smithing
extends Skill
## Forges a knife. Interact key: iron from the fire to the anvil and back.
## At the fire: hold to work the bellows. At the anvil: hammer in rhythm,
## aim key turns the piece. With the right glow the last way leads to the tub.

signal finished(quality: float)

enum Spot {FIRE, ANVIL, TUB, DONE}

@export var heat_per_second: float = 95.0
@export var bellows_per_second: float = 330.0
@export var cooling_per_second: float = 62.0
## Good for hammering, °C.
@export var forge_from: float = 850.0
@export var forge_to: float = 1150.0
@export var burns_at: float = 1290.0
## Good for hardening: cherry red.
@export var harden_from: float = 740.0
@export var harden_to: float = 850.0
## Seconds between good blows.
@export var beat := Vector2(0.42, 0.85)
@export var blows_needed: int = 22

var spot: Spot = Spot.FIRE
var heat: float = 300.0
## 0 = raw bar, 1 = finished shape.
var shape_done: float = 0.0
## Errors that stay: bent, cracked, burnt; each 0-1.
var bent: float = 0.0
var cracks: float = 0.0
var burnt: float = 0.0
var quality: float = -1.0
var place: SmithyPlace

var _hammer: Node3D
var _tongs: Node3D
var _iron := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _light := OmniLight3D.new()
var _since_blow: float = 9.0
var _swing: float = 9.0
var _turned: bool = false
var _same_side: int = 0
var _drawn: float = -1.0
var _bellows: float = 0.0
var _iron_place := Transform3D.IDENTITY
var _sparks: CPUParticles3D
var _steam: CPUParticles3D
var _warned: float = 0.0


func sounds() -> Array[StringName]:
	return [&"rain_roof", &"tools/anvil", &"tools/bellows", &"tools/iron"]


func _begin() -> void:
	_hammer = Tools.hammer()
	_tongs = Tools.tongs()
	motion.grip_thick = [maxf(FigureFist.measure(_tongs, 0.0), 0.012), maxf(FigureFist.measure(_hammer, 0.0), 0.012)]
	for tool: Node3D in [_hammer, _tongs]:
		tool.top_level = true
		add_child(tool)
	_iron.top_level = true
	_iron.material_override = _paint
	add_child(_iron)
	_light.light_color = Color(1.0, 0.45, 0.15)
	_light.omni_range = 2.2
	_iron.add_child(_light)
	_sparks = _make_particles(Color(1.0, 0.62, 0.20) * 3.0, 0.012, 2.6, 9.0, 26)
	_steam = _make_particles(Color(0.9, 0.92, 0.95, 0.35), 0.16, 0.7, -0.9, 40)
	_iron_place = place.fire


func hints() -> Array:
	return [[&"use", "hold for the bellows, strike at the anvil"], [&"aim", "turn the iron"], [&"put_away", "leave it"]]


func holds_body() -> bool:
	return true


func _work(delta: float) -> void:
	player.rooted = true
	var stand: Transform3D = [place.at_fire, place.at_anvil, place.at_tub, place.at_anvil][spot]
	player.global_position = player.global_position.lerp(Vector3(stand.origin.x, player.global_position.y, stand.origin.z), 1.0 - exp(-5.0 * delta))
	player.facing = stand.basis.get_euler().y
	_since_blow += delta
	_swing += delta
	_warned = maxf(_warned - delta, 0.0)
	match spot:
		Spot.FIRE:
			_at_fire(delta)
		Spot.ANVIL:
			_at_anvil(delta)
		Spot.TUB:
			_at_tub(delta)
	_draw_iron(delta)
	_pose(delta)


func _at_fire(delta: float) -> void:
	_bellows = lerpf(_bellows, 1.0 if held() else 0.0, 1.0 - exp(-4.0 * delta))
	if pressed():
		sound(&"tools/bellows", place.fire.origin, -2.0)
	heat += delta * (heat_per_second + bellows_per_second * _bellows) * smoothstep(1420.0, 900.0, heat)
	place.blow(_bellows)
	if heat > burns_at:
		burnt = minf(burnt + delta * 0.22, 1.0)
		_sparks.emitting = true
		if _warned <= 0.0:
			_warned = 4.0
			Lines.say("smith_burnt")
	Prompt.offer("To the anvil", &"interact", place.anvil.origin)
	if Input.is_action_just_pressed(&"interact"):
		spot = Spot.ANVIL
		_same_side = 0


func _at_anvil(delta: float) -> void:
	_cool(delta, 1.0)
	place.blow(0.0)
	if Input.is_action_just_pressed(&"aim"):
		_turned = not _turned
		_same_side = 0
		sound(&"tools/iron", place.anvil.origin, -12.0, 1.2)
	if pressed() and _swing > 0.26:
		_blow()
	var finished_shape: bool = shape_done >= 1.0
	Prompt.offer("Quench it in the tub" if finished_shape else "Back into the fire")
	if Input.is_action_just_pressed(&"interact"):
		spot = Spot.TUB if finished_shape else Spot.FIRE
		_swing = 9.0
		if spot == Spot.TUB:
			_since_blow = 0.0


func _blow() -> void:
	_swing = 0.0
	var good_beat: float = 1.0 if _since_blow >= beat.x and _since_blow <= beat.y else (0.75 if _since_blow > 2.0 else 0.45)
	_since_blow = 0.0
	_same_side += 1
	var warmth: float = smoothstep(forge_from - 130.0, forge_from, heat)
	var worth: float = good_beat * warmth * (1.0 - 0.45 * influence.unsteady() * randf())
	shape_done = minf(shape_done + worth / blows_needed, 1.0)
	if warmth < 0.35:
		cracks = minf(cracks + 0.07, 1.0)
		if _warned <= 0.0:
			_warned = 3.5
			Lines.say("smith_cold")
	elif _same_side > 6:
		bent = minf(bent + 0.05, 1.0)
	elif good_beat > 0.9:
		bent = maxf(bent - 0.03, 0.0)
	heat -= 9.0
	get_tree().create_timer(0.10).timeout.connect(_strike_sound.bind(warmth))


func _strike_sound(warmth: float) -> void:
	if not is_inside_tree():
		return
	sound(&"tools/anvil", place.anvil.origin, 0.0, lerpf(1.12, 0.94, warmth))
	_sparks.global_position = _iron_place.origin
	_sparks.restart()
	_sparks.emitting = warmth > 0.4


func _at_tub(delta: float) -> void:
	if quality >= 0.0:
		return
	_cool(delta, 0.8)
	if _since_blow > 0.75:
		_judge()


func _judge() -> void:
	var right: float = smoothstep(harden_from - 90.0, harden_from, heat) * smoothstep(harden_to + 170.0, harden_to, heat)
	if heat > harden_to + 60.0:
		cracks = minf(cracks + 0.25, 1.0)
	quality = clampf(0.30 + 0.70 * right - 0.8 * cracks - 0.6 * bent - 0.9 * burnt, 0.0, 1.0)
	SkillSounds.play(self, &"rain_roof", place.tub.origin, 6.0, 1.5, 1.8)
	_steam.global_position = place.tub.origin
	_steam.restart()
	_steam.emitting = true
	heat = 60.0
	Lines.say("smith_done_great" if quality > 0.82 else ("smith_done_ok" if quality > 0.42 else "smith_done_bad"), 5.0)
	finished.emit(quality)
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		if is_instance_valid(player) and player.skill == self:
			player.put_away())


func _cool(delta: float, share: float) -> void:
	heat = maxf(heat - delta * cooling_per_second * share * lerpf(0.25, 1.25, smoothstep(300.0, 1200.0, heat)), 20.0)


## Black, dark red, cherry, orange, yellow, nearly white.
static func glow(celsius: float) -> Color:
	var steps: Array[Array] = [[480.0, Color(0, 0, 0)], [650.0, Color(0.16, 0.012, 0.004)], [800.0, Color(0.62, 0.05, 0.012)], [950.0, Color(1.5, 0.26, 0.03)], [1120.0, Color(2.9, 0.95, 0.14)], [1300.0, Color(4.6, 2.9, 1.2)]]
	for i: int in range(1, steps.size()):
		if celsius < steps[i][0]:
			return (steps[i - 1][1] as Color).lerp(steps[i][1], clampf(inverse_lerp(steps[i - 1][0], steps[i][0], celsius), 0.0, 1.0))
	return steps[-1][1]


## From a square bar to a knife with a tang. Drawn anew when it has changed.
func _draw_iron(delta: float) -> void:
	var light: Color = glow(heat)
	_paint.albedo_color = Color(0.13, 0.125, 0.12).lerp(Tools.STEEL, maxf(quality, 0.0) * 0.8)
	_paint.metallic = 0.7
	_paint.roughness = 0.6
	_paint.emission_enabled = true
	_paint.emission = Color(light, 1.0)
	_paint.emission_energy_multiplier = 1.0
	_light.light_energy = clampf(light.get_luminance(), 0.0, 2.0) * 0.7
	if absf(_drawn - shape_done) > 0.012 or _drawn < 0.0:
		_drawn = shape_done
		_iron.mesh = _knife(shape_done, bent)
	var goal: Transform3D
	match spot:
		Spot.FIRE:
			goal = place.fire
		Spot.ANVIL:
			goal = place.anvil
			if _turned:
				goal.basis = goal.basis * Basis(Vector3.UP, PI * 0.5)
		_:
			goal = place.tub.translated(Vector3.UP * lerpf(0.55, -0.12, smoothstep(0.2, 0.7, _since_blow) * (1.0 if _since_blow < 1.6 else smoothstep(2.6, 1.6, _since_blow))))
	_iron_place = _iron_place.interpolate_with(goal, 1.0 - exp(-9.0 * delta))
	_iron.global_transform = _iron_place


static func _knife(done: float, crooked: float) -> ArrayMesh:
	var sketch := MeshSketch.new()
	var long: float = lerpf(0.13, 0.24, done)
	var wide: float = lerpf(0.020, 0.036, done)
	var thick: float = lerpf(0.020, 0.0045, done)
	const PARTS: int = 6
	for i: int in PARTS:
		var a: float = float(i) / PARTS
		var b: float = float(i + 1) / PARTS
		var narrow_a: float = lerpf(1.0, 1.0 - 0.80 * smoothstep(0.55, 1.0, a), done)
		var bow: float = crooked * 0.05 * (a * a - 0.3)
		sketch.box(Vector3(bow, (a + b) * 0.5 * long, (1.0 - narrow_a) * wide * 0.4), Vector3(thick, long / PARTS + 0.001, wide * narrow_a), Color(1, 1, 1))
	sketch.box(Vector3(0, -0.09, 0), Vector3(0.012, 0.18, 0.013), Color(1, 1, 1))
	return sketch.commit()


func _pose(_delta: float) -> void:
	var inside: Transform3D = Smooth.seen(figure).affine_inverse()
	var iron: Transform3D = inside * _iron_place
	# Tongs hold the tang.
	var grip: Vector3 = iron * Vector3(0, -0.52, 0)
	var tongs: Transform3D = Skill.pointing(grip, iron.basis.y, Vector3.UP)
	_tongs.global_transform = out(tongs)
	_tongs.visible = spot != Spot.DONE
	var strike: Vector3 = inside * (_iron_place * Vector3(0, 0.08, 0))
	var up: float = 1.0
	if spot == Spot.ANVIL:
		up = smoothstep(0.10, 0.0, _swing) if _swing < 0.10 else smoothstep(0.12, 0.42, _swing)
	var hand: Vector3 = strike + Vector3(0.10, lerpf(Tools.HAMMER_FACE + Tools.HOT_IRON, 0.44, up), 0.30 - 0.05 * up)
	var way: Vector3 = Vector3(-0.15, lerpf(-0.02, 0.92, up), lerpf(-1.0, -0.35, up))
	if spot == Spot.FIRE:
		var pump: float = 0.13 * sin(Time.get_ticks_msec() * 0.006) * _bellows
		hand = inside * place.lever.origin + Vector3.DOWN * pump
		way = Vector3(0, 0.1, -1)
	elif spot == Spot.TUB:
		hand = Vector3(0.30, 0.90, -0.12)
		way = Vector3(0.1, -0.7, -0.5)
	var hammer: Transform3D = Skill.pointing(hand, way, Vector3.DOWN if absf(way.normalized().y) < 0.7 else Vector3.FORWARD)
	_hammer.visible = spot != Spot.FIRE
	_hammer.global_transform = out(hammer)
	motion.grips = [tongs, hammer]
	motion.grip_weight = Vector2.ONE
	motion.twist = 0.18 * (1.0 - up)


func _make_particles(color: Color, size: float, speed: float, weight: float, count: int) -> CPUParticles3D:
	var it := CPUParticles3D.new()
	it.top_level = true
	it.one_shot = true
	it.emitting = false
	it.amount = count
	it.lifetime = 0.7 if weight > 0.0 else 2.2
	it.explosiveness = 0.95 if weight > 0.0 else 0.4
	it.direction = Vector3.UP
	it.spread = 75.0 if weight > 0.0 else 25.0
	it.initial_velocity_min = speed * 0.4
	it.initial_velocity_max = speed
	it.gravity = Vector3.DOWN * weight
	var ball := QuadMesh.new()
	ball.size = Vector2.ONE * size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	if weight < 0.0:
		var soft := GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		soft.gradient = fade
		paint.albedo_texture = soft
	ball.material = paint
	it.mesh = ball
	add_child(it)
	return it
