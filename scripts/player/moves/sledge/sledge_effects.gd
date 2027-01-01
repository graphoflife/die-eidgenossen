class_name SledgeEffects
extends SkiEffects
## Snow and sounds of the sledge: broad grooves, snow from the heels, the
## grinding of the runners and the creaking of the load.

@export var creak_every: float = 0.55

var ride: Sledging
var _next_creak: float = 1.0


func live(delta: float) -> void:
	_press_grooves()
	_dig()
	var on_snow: float = 0.0 if ride.state == Sledging.State.AIR else 1.0
	var fast: float = absf(ride.speed)
	var quick: float = 1.0 - exp(-10.0 * delta)
	_glide.volume_linear = lerpf(_glide.volume_linear, glide_volume * 1.25 * smoothstep(0.2, 8.0, fast) * on_snow, quick)
	_glide.pitch_scale = lerpf(0.52, 0.95, clampf(fast / 14.0, 0.0, 1.0))
	_carve.volume_linear = lerpf(_carve.volume_linear, carve_volume * clampf(ride.spray * 1.3, 0.0, 1.0) * on_snow, quick)
	_carve.pitch_scale = lerpf(0.62, 0.95, clampf(fast / 12.0, 0.0, 1.0))
	_wind.volume_linear = lerpf(_wind.volume_linear, wind_volume * 0.8 * pow(clampf(fast / wind_full, 0.0, 1.0), 1.7), 1.0 - exp(-3.0 * delta))
	# Pegs and ropes complain more the more they bear.
	_next_creak -= delta * (0.25 + absf(ride.push_over) / maxf(ride.bears, 1.0) + 3.0 * absf(ride.tilt)) * smoothstep(0.4, 3.0, fast)
	if _next_creak <= 0.0:
		_next_creak = creak_every * randf_range(0.7, 1.5)
		SkillSounds.play(self, &"creak", ride.sledge.global_position + Vector3.UP * 0.5, lerpf(-16.0, -4.0, clampf(absf(ride.push_over) / 5.0, 0.0, 1.0)), randf_range(1.1, 1.5), 0.5)


func thud(hard: float) -> void:
	SkillSounds.play(self, &"land_snow", ride.player.global_position, lerpf(-5.0, 4.0, clampf(hard / 7.0, 0.0, 1.0)), 0.72)
	SkillSounds.play(self, &"land_wood", ride.sledge.global_position, lerpf(-14.0, 0.0, clampf(hard / 7.0, 0.0, 1.0)), 0.85)


func burst(share: float) -> void:
	_puff.global_position = ride.player.global_position + Vector3.UP * 0.1
	_puff.amount_ratio = share * ride.snow
	if ride.snow > 0.2:
		_puff.restart()
		_puff.emitting = true


func _dig() -> void:
	var much: float = clampf(ride.spray, 0.0, 1.0)
	_spray.emitting = much > 0.03 and ride.state != Sledging.State.AIR
	_spray.amount_ratio = maxf(much, 0.02)
	if not _spray.emitting:
		return
	var at: Transform3D = ride.sledge.global_transform
	_spray.global_transform = Transform3D(at.basis.orthonormalized(), at * Vector3(0, 0.05, -1.15 if ride.heels > 0.3 else 0.0))
	var way: ParticleProcessMaterial = _spray.process_material
	way.direction = Vector3(clampf(ride.slip * 0.4, -0.8, 0.8), 0.8, -0.5).normalized()
	way.initial_velocity_max = 1.4 + absf(ride.speed) * 0.34


## Zero has moved: no groove across the gap.
func land_changed(_by: Vector3) -> void:
	_last = [Vector3.INF, Vector3.INF]


func _press_grooves() -> void:
	if ride.state in [Sledging.State.AIR, Sledging.State.TIPPED, Sledging.State.RIGHTING] or ride.snow < 0.2:
		_last = [Vector3.INF, Vector3.INF]
		return
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# The lifted runner writes nothing.
		if ride.tilt * side < -0.03:
			_last[i] = Vector3.INF
			continue
		var now: Vector3 = ride.sledge.global_transform * Vector3(side * HornSledge.HALF_TRACK, 0, HornSledge.BACK * 0.9)
		if _last[i] == Vector3.INF:
			_last[i] = now
			continue
		var gone: float = now.distance_to(_last[i])
		if gone < SnowTracks.PIECE:
			continue
		if gone < 3.0:
			_tracks.add(_last[i], now, HornSledge.RUNNER_WIDE * 1.7 + clampf(absf(ride.slip) * 0.05, 0.0, 0.25), 1.0)
		_last[i] = now
