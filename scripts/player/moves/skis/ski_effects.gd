class_name SkiEffects
extends Node3D
## What the skis do to the snow and to the ear: tracks, flying snow, the hiss
## of the wood and the wind of the ride.

@export var most_flakes: int = 260
@export var glide_volume: float = 0.42
@export var carve_volume: float = 0.75
@export var wind_volume: float = 0.75
## Wind in the ears is full at this speed, m/s.
@export var wind_full: float = 20.0

var skis: Skiing

var _tracks: SnowTracks
var _spray := GPUParticles3D.new()
var _puff := GPUParticles3D.new()
var _glide: AudioStreamPlayer
var _carve: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _step: float = 0.0
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]

static var _flake_mesh: QuadMesh


func _ready() -> void:
	Sounds.make_buses()
	_tracks = SnowTracks.of(self)
	_glide = _loop(&"ski_glide")
	_carve = _loop(&"ski_carve")
	_wind = _loop(&"wind_low")
	_set_up(_spray, most_flakes, 0.75, false)
	_set_up(_puff, 170, 1.15, true)


func _loop(id: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = Sounds.player(self, id, Sounds.STEPS, true)
	player.volume_linear = 0.0
	player.play(randf_range(0.0, 3.0))
	return player


func _set_up(cloud: GPUParticles3D, count: int, life: float, once: bool) -> void:
	if _flake_mesh == null:
		_flake_mesh = QuadMesh.new()
		_flake_mesh.size = Vector2(0.16, 0.16)
		var paint := StandardMaterial3D.new()
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paint.billboard_keep_scale = true
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.vertex_color_use_as_albedo = true
		paint.albedo_texture = _round()
		paint.roughness = 1.0
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_flake_mesh.material = paint
	cloud.amount = count
	cloud.lifetime = life
	cloud.one_shot = once
	cloud.explosiveness = 0.92 if once else 0.0
	cloud.emitting = false
	cloud.local_coords = false
	cloud.draw_pass_1 = _flake_mesh
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.visibility_aabb = AABB(Vector3(-9, -5, -9), Vector3(18, 10, 18))
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(0.5, 0.05, 0.5) if once else Vector3(0.22, 0.02, 0.75)
	way.direction = Vector3.UP
	way.spread = 70.0 if once else 24.0
	way.initial_velocity_min = 0.8
	way.initial_velocity_max = 3.4 if once else 2.6
	way.gravity = Vector3(0, -5.0, 0)
	way.damping_min = 0.6
	way.damping_max = 2.2
	way.scale_min = 0.25
	way.scale_max = 1.5
	var fading := Gradient.new()
	fading.set_color(0, Color(0.90, 0.94, 1.0, 0.62))
	fading.set_color(1, Color(0.90, 0.94, 1.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fading
	way.color_ramp = ramp
	var growing := Curve.new()
	growing.add_point(Vector2(0.0, 0.45))
	growing.add_point(Vector2(1.0, 1.0))
	var curve := CurveTexture.new()
	curve.curve = growing
	way.scale_curve = curve
	cloud.process_material = way
	add_child(cloud)


static func _round() -> GradientTexture2D:
	var fading := Gradient.new()
	fading.set_color(0, Color(1, 1, 1, 1))
	fading.set_color(1, Color(1, 1, 1, 0))
	var dot := GradientTexture2D.new()
	dot.gradient = fading
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	return dot


func live(delta: float) -> void:
	_leave_tracks()
	_throw_snow()
	var on_snow: float = 1.0 if skis.state != Skiing.State.AIR else 0.0
	var fast: float = absf(skis.speed)
	var quick: float = 1.0 - exp(-10.0 * delta)
	_glide.volume_linear = lerpf(_glide.volume_linear, glide_volume * smoothstep(0.2, 9.0, fast) * on_snow, quick)
	_glide.pitch_scale = lerpf(0.72, 1.30, clampf(fast / 18.0, 0.0, 1.0))
	_carve.volume_linear = lerpf(_carve.volume_linear, carve_volume * clampf(skis.spray * 1.2, 0.0, 1.0) * on_snow, quick)
	_carve.pitch_scale = lerpf(0.80, 1.15, clampf(fast / 15.0, 0.0, 1.0))
	_wind.volume_linear = lerpf(_wind.volume_linear, wind_volume * pow(clampf(fast / wind_full, 0.0, 1.0), 1.7), 1.0 - exp(-3.0 * delta))
	_wind.pitch_scale = lerpf(1.0, 1.55, clampf(fast / wind_full, 0.0, 1.0))
	_creak(delta)


## Steps and pushes of the pole press the snow.
func _creak(_delta: float) -> void:
	var works: float = maxf(skis.pushing, maxf(skis.herringbone * absf(skis.stick().y), skis.sidestep))
	var now: float = floorf(skis.beat / PI)
	if now != _step and works > 0.3:
		SkillSounds.play(self, &"step_snow", skis.player.global_position, -5.0, 1.1)
	_step = now


## Landing or falling.
func thud(hard: float) -> void:
	SkillSounds.play(self, &"land_snow", skis.player.global_position, lerpf(-6.0, 3.0, clampf(hard / 8.0, 0.0, 1.0)), 0.85)
	burst(clampf(hard / 9.0, 0.1, 1.0))


func burst(share: float) -> void:
	_puff.global_position = skis.player.global_position + Vector3.UP * 0.08
	_puff.amount_ratio = share * skis.snow
	if skis.snow > 0.2:
		_puff.restart()
		_puff.emitting = true


func _throw_snow() -> void:
	var much: float = clampf(skis.spray, 0.0, 1.0)
	_spray.emitting = much > 0.03 and skis.state != Skiing.State.AIR
	_spray.amount_ratio = maxf(much, 0.02)
	if not _spray.emitting:
		return
	var places: Array[Transform3D] = skis.ski_places()
	# From the outer ski in a turn, away from the bend, carried along by the ride.
	var out: float = -signf(skis.lean) if skis.plough < 0.4 and absf(skis.lean) > 0.05 else 0.0
	var from: Transform3D = places[1 if out > 0.0 else 0] if out != 0.0 else Transform3D(places[0].basis, (places[0].origin + places[1].origin) * 0.5)
	_spray.global_transform = Transform3D(from.basis.orthonormalized(), from.origin + Vector3.UP * 0.04)
	var way: ParticleProcessMaterial = _spray.process_material
	var fling: Vector3 = Vector3(out * 0.75, 0.75, -0.35)
	way.direction = fling.normalized()
	way.initial_velocity_max = 1.2 + absf(skis.speed) * 0.30



## Zero has moved: no groove across the gap.
func land_changed(_by: Vector3) -> void:
	_last = [Vector3.INF, Vector3.INF]


func _leave_tracks() -> void:
	if skis.state == Skiing.State.AIR or skis.snow < 0.2:
		_last = [Vector3.INF, Vector3.INF]
		return
	var places: Array[Transform3D] = skis.ski_places()
	for i: int in 2:
		var now: Vector3 = places[i] * Vector3(0, 0, SkiGear.BEHIND * 0.8)
		if _last[i] == Vector3.INF:
			_last[i] = now
			continue
		var gone: Vector3 = now - _last[i]
		if gone.length() < SnowTracks.PIECE:
			continue
		if gone.length() < 3.0:
			# Skis that slide sideways press a wide band.
			var ahead: Vector3 = -places[i].basis.z.normalized()
			var across: float = absf(gone.normalized().cross(ahead).y)
			_tracks.add(_last[i], now, SkiGear.WIDE * 1.7 + maxf(across - 0.08, 0.0) * 0.7, clampf(1.0 - across * 0.4, 0.4, 1.0))
		_last[i] = now
