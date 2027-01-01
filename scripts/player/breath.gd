extends Node3D
## Visible breath in cold air and audible breath under strain.

## For tests.
signal breathed(what: String)

@export var calm_pause: float = 3.6
@export var gasping_pause: float = 1.15
## Breath shows below this temperature, °C.
@export var visible_below: float = 6.0
@export var loudest: float = 0.36

@export_group("After running")
## Nobody gets tired from running, but one hears it: seconds until fully out of breath, and
## until it is calm again.
@export var tires_seconds: float = 20.0
@export var calms_seconds: float = 20.0
## Running begins at this speed, m/s.
@export var runs_from: float = 4.5
## From this share on it is heard.
@export var heard_from: float = 0.4
## Share of the full loudness that running alone reaches.
@export var run_share: float = 0.9
@export_group("")

@export var survival: Survival

## 0-1: somebody stands and listens, see Listening.
var hush: float = 0.0

## 0 = calm, 1 = out of breath from running.
var puffed: float = 0.0

var _wait: float = 2.0
## Half of a breath: air goes in, then out with the puff.
var _inhaled: bool = false
var _puff := GPUParticles3D.new()
var _sound: AudioStreamPlayer
var _haze := StandardMaterial3D.new()


@onready var _player: Player = get_node(^"../..")
@onready var _figure: Figure = get_parent()


func _ready() -> void:
	Sounds.make_buses()
	_sound = Sounds.player(self, &"feet/breath_in_1", Sounds.STEPS)
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.12, -1)
	process.spread = 9.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 0.9
	process.damping_min = 0.5
	process.damping_max = 0.8
	process.gravity = Vector3(0, 0.12, 0)
	process.scale_min = 0.6
	process.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.085))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	_haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_haze.vertex_color_use_as_albedo = true
	_haze.albedo_texture = dot
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	quad.material = _haze
	_puff.draw_pass_1 = quad
	_puff.process_material = process
	_puff.amount = 9
	_puff.lifetime = 1.5
	_puff.explosiveness = 0.75
	_puff.one_shot = true
	_puff.emitting = false
	_puff.local_coords = false
	add_child(_puff)


func _process(delta: float) -> void:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var runs: bool = _player.other_way == null and _player.is_physics_processing() and speed > runs_from
	puffed = move_toward(puffed, 1.0 if runs else 0.0, delta / (tires_seconds if runs else calms_seconds))
	_wait -= delta
	if _wait > 0.0:
		return
	var strain: float = maxf(survival.strain(), 0.75 * puffed)
	var cold: float = smoothstep(0.6, 0.1, survival.warmth)
	var loud: float = maxf(maxf(smoothstep(0.35, 1.0, survival.strain()), cold * 0.7), run_share * smoothstep(heard_from, 1.0, puffed))
	var whole: float = lerpf(calm_pause, gasping_pause, maxf(strain, cold * 0.5)) * randf_range(0.9, 1.1)
	_inhaled = not _inhaled
	# Breathing in is quicker than breathing out and the rest after it.
	_wait = whole * (0.42 if _inhaled else 0.58)
	_blow(&"feet/breath_in" if _inhaled else &"feet/breath_out", loud, strain)
	if _inhaled:
		return
	var environment: Environment = get_world_3d().environment
	if Weather.temperature_at(global_position.y) < visible_below and survival.inside < 0.5:
		if environment != null:
			_haze.albedo_color = environment.ambient_light_color * 1.15
		_puff.restart()


func _blow(id: StringName, loud: float, strain: float) -> void:
	var stream: AudioStream = Sounds.pick_ready(id) if loud > 0.02 else null
	if stream != null:
		_sound.stream = stream
		_sound.volume_linear = loudest * loud * (1.0 - 0.8 * hush)
		_sound.pitch_scale = randf_range(0.92, 1.08) * lerpf(0.95, 1.12, strain) * (1.12 if _figure.look.woman else 1.0)
		_sound.play()
		breathed.emit(id.get_file())
