class_name Lantern
extends Carried
## A lantern with panes of horn and a candle. It swings with every step. Set
## down gently it goes on burning; falling puts it out.

@export var reach_of_light: float = 11.0
@export var strength: float = 2.6
@export var goes_out_at: float = 1.2

var lit: bool = true
var _light := OmniLight3D.new()
var _panes := StandardMaterial3D.new()
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO
var _speed_before := Vector3.ZERO
var _unrest: float = 0.0
var _clock: float = randf() * 10.0


func _init() -> void:
	title = "lantern"
	weight = 0.35


func _ready() -> void:
	super()
	_draw()
	_light.position.y = 0.13
	_light.light_color = Color(1.0, 0.66, 0.33)
	_light.omni_range = reach_of_light
	_light.omni_attenuation = 1.3
	add_child(_light)
	light_up()


func light_up() -> void:
	lit = true
	_light.visible = true


func put_out() -> void:
	if lit:
		SkillSounds.play(self, &"breath_out", global_position, -14.0, 1.5)
	lit = false
	_light.visible = false
	_panes.emission_energy_multiplier = 0.0


func grip_thick() -> float:
	return 0.006


func grip() -> Transform3D:
	# A bail: the fist closes from above, thumb forward.
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.415, 0))


func place_in_hand(side: float, raised: float) -> Transform3D:
	var place := Transform3D(Basis.IDENTITY, Vector3(side * (0.29 - 0.02 * raised), 0.525 + 0.525 * raised, -0.16 - 0.30 * raised))
	# It hangs and swings around the fist.
	var hook: Vector3 = grip().origin
	var turn := Basis.from_euler(Vector3(_swing.y, 0, _swing.x))
	return place * Transform3D(turn, hook - turn * hook)


func carried(delta: float) -> void:
	var push: Vector3 = (hands.player.velocity - _speed_before) / maxf(delta, 0.001)
	_speed_before = hands.player.velocity
	push = (hands.player.get_node("Body") as Node3D).global_basis.inverse() * push.limit_length(14.0)
	var walking: float = Vector2(_speed_before.x, _speed_before.z).length()
	push.x += 1.1 * minf(walking, 4.0) * sin(_clock * 7.0)
	_swing_speed += (Vector2(-push.x, push.z) * 0.9 - _swing * 26.0 - _swing_speed * 2.6) * minf(delta, 0.05)
	_swing = (_swing + _swing_speed * minf(delta, 0.05)).limit_length(0.75)


func jolt() -> bool:
	_unrest = 1.0
	_swing_speed += Vector2(4.0, 3.0)
	return false


func _process(delta: float) -> void:
	_clock += delta
	if not lit:
		return
	_unrest = maxf(_unrest - delta * 0.8, 0.0)
	var flicker: float = FireFlicker.brightness(_clock, 0.07) - 0.4 * _unrest * (0.5 + 0.5 * sin(_clock * 13.0))
	# In daylight a candle is only a warm spot.
	_light.light_energy = strength * flicker * lerpf(1.0, 0.22, smoothstep(-6.0, 8.0, DayClock.sun_height()))
	_panes.emission_energy_multiplier = 1.5 * flicker


func _land(speed: float, on_water: bool) -> void:
	if on_water or speed > goes_out_at:
		put_out()
	SkillSounds.play(self, &"fight_boss", global_position, -10.0, 1.4)
	if on_water:
		be_gone()
	else:
		rest_here()


func _draw() -> void:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	const WIDE: float = 0.062
	for y: float in [0.012, 0.232]:
		wood.box(Vector3(0, y, 0), Vector3(0.158, 0.024, 0.158), Tools.ASH * 0.62)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			wood.box(Vector3(x * WIDE, 0.12, z * WIDE), Vector3(0.016, 0.20, 0.016), Tools.ASH * 0.62)
	iron.stick(Vector3(0, 0.244, 0), Vector3(0, 0.300, 0), 0.066, 0.020, 8, Tools.IRON)
	iron.stick(Vector3(0, 0.300, 0), Vector3(0, 0.318, 0), 0.026, 0.022, 8, Tools.IRON)
	var bail: Array[Vector3] = [Vector3(0, 0.300, -0.030), Vector3(0, 0.375, -0.060), Vector3(0, 0.415, -0.052), Vector3(0, 0.415, 0.052), Vector3(0, 0.375, 0.060), Vector3(0, 0.300, 0.030)]
	for i: int in bail.size() - 1:
		iron.stick(bail[i], bail[i + 1], 0.006, 0.006, 5, Tools.IRON)
	add_child(Tools.assemble(iron, wood, Tools.IRON, 0.5))
	_panes.albedo_color = Color(0.72, 0.50, 0.24)
	_panes.emission_enabled = true
	_panes.emission = Color(1.0, 0.60, 0.24)
	_panes.roughness = 0.5
	var box := BoxMesh.new()
	box.size = Vector3(0.112, 0.196, 0.112)
	box.material = _panes
	var horn := MeshInstance3D.new()
	horn.mesh = box
	horn.position.y = 0.122
	horn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horn)
