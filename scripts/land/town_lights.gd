class_name TownLights
extends MultiMeshInstance3D
## Lit windows in far towns of our time, from dusk until late. One point per
## house; they go on and off one after the other.

const WARM := Color(1.0, 0.62, 0.28)
const WHITE := Color(1.0, 0.80, 0.52)

## Height of the sun in degrees between which people switch on their lamps.
@export var first_lamp: float = 1.0
@export var last_lamp: float = -8.0
## Hours after which they go to bed, and the share that burns all night.
@export var bed_time := Vector2(22.0, 24.0)
@export var all_night: float = 0.35

var _lit: float = 0.0


## sinks: behind the round earth as seen from the eye, see FarTowns. fades_in: from so many metres to so many, for houses
## whose windows are lit themselves near by.
func _init(houses: Array[Transform3D], sinks: bool = false, fades_in: Vector2 = Vector2.ZERO) -> void:
	var point := QuadMesh.new()
	point.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/town_lights.gdshader")
	paint.set_shader_parameter(&"round_earth", 1.0 if sinks else 0.0)
	paint.set_shader_parameter(&"fades_in", fades_in)
	if sinks:
		# A flier sees whole towns at once: smaller and dimmer, or they melt into one white field.
		paint.set_shader_parameter(&"strength", 0.45 if fades_in == Vector2.ZERO else 1.3)
		paint.set_shader_parameter(&"least_pixels", 2.2)
	# After the haze, or it would cover them.
	paint.render_priority = 20
	point.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = point
	multimesh.instance_count = houses.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1950
	var places: Array[Transform3D] = []
	var tints := PackedColorArray()
	var times := PackedColorArray()
	for i: int in houses.size():
		places.append(Transform3D(Basis.IDENTITY, houses[i].origin + Vector3.UP * (3.0 + houses[i].basis.get_scale().y * 0.3)))
		tints.append(WARM.lerp(WHITE, rng.randf()) * rng.randf_range(0.5, 1.4))
		var size: Vector3 = houses[i].basis.get_scale()
		times.append(Color(rng.randf_range(0.02, 1.0), maxf(6.0, Vector2(size.x, size.z).length() * 0.5), 0))
	multimesh.buffer = preload("res://scripts/land/far_towns.gd").as_buffer(places, tints, times)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(_delta: float) -> void:
	var dark: float = 1.0 - smoothstep(last_lamp, first_lamp, DayClock.sun_height())
	var late: float = smoothstep(bed_time.x, bed_time.y, DayClock.hours) if DayClock.hours > 12.0 else 1.0 - 0.6 * smoothstep(4.5, 6.5, DayClock.hours)
	var lit: float = dark * lerpf(1.0, all_night, late)
	if is_equal_approx(lit, _lit):
		return
	_lit = lit
	visible = lit > 0.0
	((multimesh.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter(&"lit", lit)


## None within so many metres of zero to each side, see far_house.gdshader.
func leave_out(half: float) -> void:
	((multimesh.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter(&"left_out", half)


## Colour and strength of all windows, on top of their own.
func modulate_all(light: Color) -> void:
	for i: int in multimesh.instance_count:
		multimesh.set_instance_color(i, multimesh.get_instance_color(i) * light)
