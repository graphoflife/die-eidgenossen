class_name RoomDaylight
extends Node3D
## Light of the sky that falls through the windows of a room by day: one broad
## soft beam for each wall with windows.

var strength: float = 8.0
var reach: float = 7.0

var _lamps: Array[SpotLight3D] = []


## holes as seen from outside, turn = direction of the wall, out = its distance.
func add_wall(holes: Array, turn: Basis, out: float) -> void:
	var glass: float = 0.0
	var middle: float = 0.0
	var high: float = 0.0
	for hole: WallHole in holes:
		if hole.y < 0.5:
			continue
		glass += hole.w * hole.h
		middle += hole.w * hole.h * hole.x
		high = hole.y + hole.h * 0.75
	if glass <= 0.0:
		return
	var lamp := SpotLight3D.new()
	lamp.position = turn * Vector3(middle / glass, high, out - 0.1)
	lamp.basis = Basis.looking_at(turn * Vector3(0, -0.36, -1))
	lamp.spot_range = reach
	lamp.spot_angle = 64.0
	lamp.spot_angle_attenuation = 0.6
	lamp.spot_attenuation = 0.9
	lamp.light_specular = 0.3
	lamp.light_volumetric_fog_energy = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 14.0
	lamp.distance_fade_length = 5.0
	lamp.set_meta(&"share", minf(glass / 0.6, 1.7))
	add_child(lamp)
	_lamps.append(lamp)


## A softer beam from one window on to one thing, so that it can be seen from outside.
func fall_on(from: Vector3, goal: Vector3, share: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = from
	lamp.basis = Basis.looking_at(goal - from)
	lamp.spot_range = 4.5
	lamp.spot_angle = 46.0
	lamp.spot_angle_attenuation = 1.4
	lamp.spot_attenuation = 0.8
	lamp.light_specular = 0.2
	lamp.light_volumetric_fog_energy = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20.0
	lamp.distance_fade_length = 6.0
	lamp.set_meta(&"share", share)
	add_child(lamp)
	_lamps.append(lamp)


func _process(_delta: float) -> void:
	var environment: Environment = get_world_3d().environment
	if environment == null:
		return
	var sky: Color = environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy
	var bright: float = maxf(sky.r, maxf(sky.g, sky.b))
	for lamp: SpotLight3D in _lamps:
		lamp.visible = bright > 0.01
		lamp.light_energy = strength * bright * float(lamp.get_meta(&"share"))
		lamp.light_color = (sky / maxf(bright, 0.001)).lerp(Color.WHITE, 0.65).linear_to_srgb()
