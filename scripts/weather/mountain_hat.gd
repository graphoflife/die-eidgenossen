class_name MountainHat
extends MeshInstance3D
## "Hat der Pilatus einen Hut ...": a cap of cloud on one mountain in view.
## Weather.current.hat decides how large it is.

## Where the mountain roughly stands, x and z in metres of each place. From the
## Pilatus itself one sees the Stanserhorn wear it.
const MOUNTAINS: Dictionary = {
	&"rigi": Vector2(-18425, 9400),
	&"pilatus": Vector2(7589, 4800),
	# The Brienzer Rothorn, at the end of the valley.
	&"entlebuch_1478": Vector2(1739, 9227),
	&"ranft_1478": Vector2(-2400, -11570),
}
## The highest point within this many metres is taken, in true size.
@export var search: float = 300.0
## Length downwind, height and width of the box around the cap, metres in true size.
@export var box := Vector3(7600.0, 1700.0, 5600.0)
## The middle of the cap lies this far above the summit, metres in true size.
@export var above_summit: float = -60.0
## Distant land outside the big map is drawn at 1:5.
@export var small_scale: float = 0.2
## Widths of the cap that its folds travel per kilometre of wind.
@export var drift_speed: float = 0.35

const SHADER: Shader = preload("res://shaders/mountain_hat.gdshader")

var _material := ShaderMaterial.new()


func _ready() -> void:
	visible = false
	var shape: TerrainShape = TerrainShape.shared()
	if not MOUNTAINS.has(TerrainShape.place):
		set_process(false)
		return
	var share: float = 1.0 if shape.is_true_size() else small_scale
	mesh = BoxMesh.new()
	(mesh as BoxMesh).size = Vector3.ONE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_material.render_priority = 11  # after the distance fog, which cannot see it
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"haze_share", shape.air().get(&"share", 1.0))
	material_override = _material
	position = _summit(shape, MOUNTAINS[TerrainShape.place], search * share) + Vector3.UP * above_summit * share
	var blow: float = deg_to_rad(Weather.wind_direction_deg)
	basis = Basis(Vector3.UP, atan2(cos(blow), sin(blow))) * Basis.from_scale(box * share)


func _process(_delta: float) -> void:
	visible = Weather.current.hat > 0.01
	if visible:
		_material.set_shader_parameter(&"amount", Weather.current.hat)
		_material.set_shader_parameter(&"drift", Vector2(Weather.wind_travel.length() * 0.001 * drift_speed, 0.0))


## Colours of the clouds, from the sky.
func paint(light: Vector3, shadow: Vector3) -> void:
	_material.set_shader_parameter(&"cloud_light", light)
	_material.set_shader_parameter(&"cloud_shadow", shadow)


func _summit(shape: TerrainShape, near: Vector2, reach: float) -> Vector3:
	const STEPS: int = 24
	var best := Vector3(near.x, -INF, near.y)
	for iz: int in range(-STEPS, STEPS + 1):
		for ix: int in range(-STEPS, STEPS + 1):
			var at: Vector2 = near + Vector2(ix, iz) * reach / STEPS
			var height: float = shape.compute_height(at.x, at.y)
			if height > best.y:
				best = Vector3(at.x, height, at.y)
	return best
