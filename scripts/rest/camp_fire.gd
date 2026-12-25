class_name CampFire
extends Node3D
## A fireplace under the open sky: cold, lit with steel and flint, fed with
## wood, and in the end only embers. Warmth and drying come from Survival,
## which feels every burning HearthFire.

signal lit
signal went_out

const GROUP: StringName = &"campfires"

## Seconds one piece of wood burns, and how many the fire bears.
@export var log_seconds: float = 170.0
@export var most_logs: float = 4.0
@export var ember_seconds: float = 50.0
@export var smoke_strength: float = 0.13

## Stones around it; off where the place already has some.
var ring: bool = true
## Pieces of wood that lie ready beside it.
var wood: int = 7
var wood_at := Vector3(-1.0, 0, -0.75)
var burning_at_start: bool = false
## Wood in the fire, in pieces.
var fuel: float = 0.0
## Set by whoever lets time run.
var pace: float = 1.0

var _fire: HearthFire
var _flames: Array[Node3D] = []
var _embers := MeshInstance3D.new()
var _glow := StandardMaterial3D.new()
var _heat: float = 0.0
var _smoke: RoofSmoke
var _sparks := GPUParticles3D.new()
var _pile: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = 11
	var sketch := MeshSketch.new()
	if ring:
		for i: int in 10:
			var turn: float = TAU * i / 10.0 + _rng.randf_range(-0.12, 0.12)
			StoneWork.boulder(sketch, Transform3D(Basis(Vector3.UP, turn), Vector3(cos(turn), 0.05, sin(turn)) * Vector3(0.52, 1, 0.52)),
					Vector3(0.24, 0.22, 0.28) * _rng.randf_range(0.8, 1.15), _rng, StoneWork.tone(BuildingParts.STONE, _rng, 0.2))
	# Ash and black ends of old fires.
	sketch.disc(Vector3(0, 0.012, 0), Vector3.UP, 0.42, 14, Color(0.055, 0.052, 0.050, 0.3))
	for i: int in 6:
		var turn: float = _rng.randf() * TAU
		sketch.stick(Vector3(cos(turn) * 0.32, 0.03, sin(turn) * 0.32), Vector3(-cos(turn) * 0.05, 0.10, -sin(turn) * 0.05), 0.030, 0.018, 6, Color(0.022, 0.020, 0.019, 0.0))
	BuildingParts.add_mesh(self, sketch)
	_make_embers()
	_make_pile()
	_make_sparks()
	if burning_at_start:
		fuel = 2.6
		catch_fire()


func burns() -> bool:
	return _fire != null


func catch_fire() -> void:
	if _fire != null:
		return
	fuel = maxf(fuel, 1.6)
	_heat = 1.0
	_fire = HearthFire.new()
	_fire.light_range = 9.0
	_fire.light_energy = 2.8
	_fire.flame_size = Vector2(1.0, 1.25)
	add_child(_fire)
	_flames.clear()
	for part: Node in _fire.get_children():
		if part is MeshInstance3D and (part as MeshInstance3D).mesh is QuadMesh:
			_flames.append(part)
	_smoke = RoofSmoke.new()
	_smoke.position.y = 0.7
	add_child(_smoke)
	(_smoke.material_override as ShaderMaterial).set_shader_parameter(&"strength", smoke_strength)
	(_smoke.material_override as ShaderMaterial).set_shader_parameter(&"rise", 6.5)
	_sparks.emitting = true
	lit.emit()


## One piece from the pile. False = there is none, or the fire is full.
func feed() -> bool:
	if wood <= 0 or fuel > most_logs - 0.6:
		return false
	wood -= 1
	_pile[wood].visible = false
	fuel += 1.0
	var piece: Node3D = _pile[wood].duplicate()
	add_child(piece)
	piece.visible = true
	var turn: float = _rng.randf() * TAU
	var goal := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.16, 0))
	var from: Transform3D = piece.transform
	var way: Tween = piece.create_tween()
	way.tween_method(func(t: float) -> void:
		piece.transform = from.interpolate_with(goal, t)
		piece.position.y += 0.75 * sin(PI * t), 0.0, 1.0, 0.7)
	way.tween_callback(func() -> void:
		SkillSounds.play(self, &"chop", global_position, -10.0, 0.75)
		_sparks.amount_ratio = 1.0)
	way.tween_interval(log_seconds * 0.8)
	way.tween_callback(piece.queue_free)
	return true


func _process(delta: float) -> void:
	delta *= pace
	if _fire != null:
		var rain: float = Weather.rainfall_at(global_position.y)
		fuel = maxf(fuel - delta / log_seconds * (1.0 + 2.0 * rain), 0.0)
		var size: float = smoothstep(0.0, 0.5, fuel) * lerpf(0.62, 1.18, clampf(fuel / most_logs, 0.0, 1.0))
		for flame: Node3D in _flames:
			flame.scale = Vector3(lerpf(size, 1.0, 0.4), size, 1.0)
		_fire.light_energy = 2.8 * lerpf(0.35, 1.1, size)
		_sparks.amount_ratio = lerpf(_sparks.amount_ratio, 0.25 * size, 1.0 - exp(-0.8 * delta))
		if fuel <= 0.0:
			_burn_out()
	else:
		_heat = maxf(_heat - delta / ember_seconds, 0.0)
	_glow.emission_energy_multiplier = 1.8 * _heat * (1.0 + 0.2 * sin(Time.get_ticks_msec() * 0.004))
	_embers.visible = _heat > 0.01


## Cold and ready to be lit, with wood beside it.
func clear_away() -> void:
	if _fire != null:
		_burn_out()
	fuel = 0.0
	wood = _pile.size()
	for piece: Node3D in _pile:
		piece.visible = true


func _burn_out() -> void:
	_fire.queue_free()
	_fire = null
	_smoke.queue_free()
	_flames.clear()
	_sparks.emitting = false
	went_out.emit()


func _make_embers() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.17
	disc.bottom_radius = 0.27
	disc.height = 0.05
	disc.radial_segments = 11
	_embers.mesh = disc
	_embers.position.y = 0.03
	_glow.albedo_color = Color(0.05, 0.02, 0.01)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.24, 0.05)
	_embers.material_override = _glow
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_embers)


## Split logs beside the fire, the last one on top.
func _make_pile() -> void:
	for i: int in wood:
		var sketch := MeshSketch.new()
		var long: float = _rng.randf_range(0.46, 0.60)
		sketch.cut_log(Vector3(-long * 0.5, 0, 0), Vector3(long * 0.5, 0, 0), _rng.randf_range(0.045, 0.062), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), BuildingParts.CUT_WOOD, 7)
		var piece := Node3D.new()
		var row: int = 0 if i < 4 else (1 if i < 6 else 2)
		var place: float = i - (0 if row == 0 else (4 if row == 1 else 6)) + row * 0.5
		piece.position = wood_at + Vector3(_rng.randf_range(-0.03, 0.03), 0.05 + row * 0.095, place * 0.118)
		piece.rotation.y = _rng.randf_range(-0.07, 0.07)
		BuildingParts.add_mesh(piece, sketch)
		add_child(piece)
		_pile.append(piece)


func _make_sparks() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.16
	process.direction = Vector3.UP
	process.spread = 16.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.1
	process.gravity = Vector3(0, 0.35, 0)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.1
	process.turbulence_noise_scale = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.62, 0.22, 1.0))
	fade.set_color(1, Color(1.0, 0.18, 0.04, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	var spark := QuadMesh.new()
	spark.size = Vector2(0.014, 0.014)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(3.0, 3.0, 3.0)
	spark.material = paint
	_sparks.draw_pass_1 = spark
	_sparks.process_material = process
	_sparks.amount = 34
	_sparks.amount_ratio = 0.2
	_sparks.lifetime = 1.9
	_sparks.position.y = 0.2
	_sparks.emitting = false
	_sparks.visibility_range_end = 40.0
	add_child(_sparks)
