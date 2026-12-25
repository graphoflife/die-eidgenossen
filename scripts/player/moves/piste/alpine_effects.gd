class_name AlpineEffects
extends Node3D
## Snow and sound of modern skis: two thin grooves, a fan of snow from the
## outer edge, a cloud when they drift; hiss, edge, ice, roar and the wind.
## The ear hears the grip limit before the skis break out: the edge grows
## louder and sharper with its load.

@export var glide_volume: float = 0.34
@export var edge_volume: float = 0.80
@export var ice_volume: float = 0.70
@export var skid_volume: float = 0.95
@export var wind_volume: float = 1.0
## Wind in the ears is full at this speed, m/s.
@export var wind_full: float = 36.0
@export var most_flakes: int = 900

var way: AlpineSkiing

var _tracks: SnowTracks
var _fan: Array[GPUParticles3D] = []
var _cloud := GPUParticles3D.new()
var _puff := GPUParticles3D.new()
var _loops: Dictionary = {}
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _step: float = 0.0

static var _paint: ShaderMaterial


func _ready() -> void:
	Sounds.make_buses()
	SkillSounds.prepare([&"piste_click", &"land_snow", &"step_snow"] as Array[StringName])
	_tracks = SnowTracks.of(self)
	for id: StringName in [&"piste_glide", &"piste_edge", &"piste_ice", &"piste_skid", &"piste_wind"]:
		var player: AudioStreamPlayer = Sounds.player(self, id, Sounds.STEPS, true)
		player.volume_linear = 0.0
		player.play(randf_range(0.0, 3.0))
		_loops[id] = player
	for i: int in 2:
		var fan := GPUParticles3D.new()
		_set_up(fan, most_flakes >> 1, 0.60, 0.34, 17.0)
		_fan.append(fan)
	_set_up(_cloud, most_flakes, 0.95, 0.42, 26.0)
	_set_up(_puff, 170, 1.4, 0.65, 75.0)
	_puff.one_shot = true
	_puff.explosiveness = 0.93


func _set_up(cloud: GPUParticles3D, count: int, life: float, size: float, spread: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/snow_dust.gdshader")
		_paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	quad.material = _paint
	cloud.amount = count
	cloud.lifetime = life
	cloud.emitting = false
	cloud.local_coords = false
	cloud.interpolate = true
	cloud.draw_pass_1 = quad
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.visibility_aabb = AABB(Vector3(-30, -12, -30), Vector3(60, 24, 60))
	var moves := ParticleProcessMaterial.new()
	moves.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	moves.emission_box_extents = Vector3(0.05, 0.02, 0.60)
	moves.spread = spread
	moves.gravity = Vector3(0, -7.0, 0)
	moves.damping_min = 1.0
	moves.damping_max = 4.0
	moves.scale_min = 0.35
	moves.scale_max = 1.5
	var fading := Gradient.new()
	fading.set_color(0, Color(0.93, 0.96, 1.0, 0.62))
	fading.set_color(1, Color(0.93, 0.96, 1.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fading
	moves.color_ramp = ramp
	var growing := Curve.new()
	growing.max_value = 3.0
	growing.add_point(Vector2(0.0, 0.5))
	growing.add_point(Vector2(1.0, 2.4))
	var curve := CurveTexture.new()
	curve.curve = growing
	moves.scale_curve = curve
	cloud.process_material = moves
	add_child(cloud)


func live(delta: float) -> void:
	_leave_tracks()
	_throw_snow()
	_sound(delta)


# --- Ear -----------------------------------------------------------------------------------

func _sound(delta: float) -> void:
	var r: SkiRun = way.run
	var on: float = 0.0 if r.flying else 1.0
	var fast: float = r.speed()
	var quick: float = smoothstep(1.0, 16.0, fast)
	var icy: float = clampf(inverse_lerp(1.45, 1.12, r.snow.hold), 0.0, 1.0) * clampf(inverse_lerp(0.075, 0.03, r.snow.glide), 0.0, 1.0)
	var works: float = clampf(r.strain, 0.0, 1.15) * smoothstep(0.10, 0.45, absf(r.tilt)) * quick
	var falls: float = 1.0 if way.state == AlpineSkiing.State.FALLEN else 0.0
	var drifts: float = clampf(absf(sin(r.slip)) * 1.3 * r.pressure, 0.0, 1.0) * smoothstep(1.0, 10.0, fast)
	_go(&"piste_glide", glide_volume * smoothstep(0.3, 12.0, fast) * on * (1.0 - 0.5 * works), lerpf(0.75, 1.45, clampf(fast / 36.0, 0.0, 1.0)), delta, 10.0)
	_go(&"piste_edge", edge_volume * pow(works, 1.3) * on * (1.0 - 0.6 * icy), lerpf(0.80, 1.18, clampf(fast / 34.0, 0.0, 1.0)) * lerpf(0.94, 1.14, clampf(r.strain, 0.0, 1.0)), delta, 16.0)
	_go(&"piste_ice", ice_volume * clampf(r.chatter * 0.9 + icy * (0.18 * quick + 0.8 * works) + r.snow.rough * 0.25 * quick * (1.0 - icy), 0.0, 1.0) * on, lerpf(0.78, 1.22, clampf(fast / 32.0, 0.0, 1.0)), delta, 18.0)
	_go(&"piste_skid", skid_volume * maxf(drifts * on, falls * smoothstep(0.5, 9.0, fast)), lerpf(0.85, 1.15, clampf(fast / 25.0, 0.0, 1.0)), delta, 14.0)
	# In the tuck the air is quieter around the ears and higher.
	_go(&"piste_wind", wind_volume * pow(clampf(fast / wind_full, 0.0, 1.1), 1.6) * lerpf(1.0, 0.78, r.tuck), lerpf(0.72, 1.35, clampf(fast / wind_full, 0.0, 1.1)) * lerpf(1.0, 1.08, r.tuck), delta, 4.0)
	var now: float = floorf(r.beat / PI)
	if now != _step and r.pushing > 0.3:
		SkillSounds.play(self, &"step_snow", way.player.global_position, -7.0, 1.2)
	_step = now


func _go(id: StringName, volume: float, pitch: float, delta: float, quick: float) -> void:
	var player: AudioStreamPlayer = _loops[id]
	player.volume_linear = lerpf(player.volume_linear, clampf(volume, 0.0, 1.2), 1.0 - exp(-quick * delta))
	player.pitch_scale = maxf(pitch, 0.05)


func click() -> void:
	SkillSounds.play(self, &"piste_click", way.player.global_position, -4.0)


## blow: metres per second into the snow.
func land(blow: float) -> void:
	var share: float = clampf(blow / 9.0, 0.0, 1.0)
	SkillSounds.play(self, &"land_snow", way.player.global_position, lerpf(-9.0, 4.0, share), lerpf(1.0, 0.75, share))
	_burst(clampf(share, 0.15, 1.0))


func tumble() -> void:
	SkillSounds.play(self, &"land_snow", way.player.global_position, 1.0, 0.8)
	SkillSounds.play(self, &"piste_click", way.player.global_position, -6.0, 0.85)
	_burst(1.0)


## After a leap to another place: no line across the whole hill.
func jump() -> void:
	_last = [Vector3.INF, Vector3.INF]


func _burst(share: float) -> void:
	_puff.global_transform = Transform3D(Basis(Vector3.UP, way.run.yaw), way.player.global_position + Vector3.UP * 0.1)
	_puff.amount_ratio = share
	var moves: ParticleProcessMaterial = _puff.process_material
	var along: Vector3 = way.run.velocity * 0.55 + Vector3.UP * 2.2
	_aim(moves, along, _puff.global_basis)
	_puff.restart()
	_puff.emitting = way.run.snow.spray > 0.05


## Particles fly in their own node's space until they are born.
func _aim(moves: ParticleProcessMaterial, flight: Vector3, basis_of: Basis) -> void:
	moves.direction = (basis_of.inverse() * flight).normalized()
	moves.initial_velocity_min = flight.length() * 0.45
	moves.initial_velocity_max = flight.length() * 1.05


# --- Eye --------------------------------------------------------------------------------------

func _throw_snow() -> void:
	var r: SkiRun = way.run
	var fast: float = r.speed()
	var on: bool = not r.flying and way.state == AlpineSkiing.State.RIDE
	var works: float = clampf(absf(r.tilt) * r.pressure * 0.75 + r.chatter * 0.35, 0.0, 1.0) * smoothstep(4.0, 16.0, fast) * r.snow.spray
	var drifts: float = clampf(absf(sin(r.slip)) * 1.2, 0.0, 1.0) * smoothstep(1.5, 9.0, fast) * maxf(r.snow.spray, 0.12)
	var out: float = -signf(r.tilt) if absf(r.tilt) > 0.02 else 1.0
	var along: Vector3 = r.velocity
	var right: Vector3 = OtherWay.heading(r.yaw).cross(r.normal).normalized()
	for i: int in 2:
		var outer: bool = (i == 1) == (out > 0.0)
		var much: float = works * (1.0 if outer else 0.35)
		var fan: GPUParticles3D = _fan[i]
		fan.emitting = on and much > 0.04
		fan.amount_ratio = maxf(much, 0.02)
		if fan.emitting:
			var ski: Transform3D = way.pose.skis[i]
			fan.global_transform = Transform3D(ski.basis.orthonormalized(), ski * Vector3(0, 0.02, 0.35))
			_aim(fan.process_material, along * 0.42 + right * out * (1.2 + fast * 0.13 * absf(r.tilt)) + r.normal * (0.8 + fast * 0.07 * absf(r.tilt)), fan.global_basis)
	var falls: float = smoothstep(1.0, 8.0, fast) if way.state == AlpineSkiing.State.FALLEN else 0.0
	var billows: float = maxf(drifts if on else 0.0, falls * maxf(r.snow.spray, 0.2))
	_cloud.emitting = billows > 0.04
	_cloud.amount_ratio = maxf(billows, 0.02)
	if _cloud.emitting:
		var middle: Vector3 = way.player.global_position + r.normal * 0.06
		_cloud.global_transform = Transform3D(Basis(Vector3.UP, r.yaw), middle)
		_aim(_cloud.process_material, along * 0.62 + right * out * 0.8 + r.normal * (0.9 + fast * 0.075), _cloud.global_basis)


func _leave_tracks() -> void:
	var r: SkiRun = way.run
	if r.flying or way.state != AlpineSkiing.State.RIDE or r.snow.kind == SkiSnow.Kind.BARE:
		_last = [Vector3.INF, Vector3.INF]
		return
	# Longer pieces at speed: enough grooves for the whole run behind.
	var piece: float = clampf(r.speed() * 0.07, SnowTracks.PIECE, 2.2)
	for i: int in 2:
		var ski: Transform3D = way.pose.skis[i]
		var now: Vector3 = ski.origin - ski.basis.x.normalized() * 0.0
		now.y = way._height(now.x, now.z)
		if _last[i] == Vector3.INF:
			_last[i] = now
			continue
		var gone: Vector3 = now - _last[i]
		if gone.length() < piece:
			continue
		if gone.length() < 6.0:
			var across: float = absf(sin(r.slip))
			var edged: float = clampf(absf(r.edge) / 0.7, 0.0, 1.0)
			_tracks.add(_last[i], now, lerpf(0.105, 0.075, edged) + across * 0.75, clampf(0.45 + 0.5 * edged - across * 0.3, 0.3, 1.0))
		_last[i] = now
