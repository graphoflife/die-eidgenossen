class_name BladeTrail
extends MeshInstance3D
## A short bright band behind a blade while it falls, so that the eye can
## follow a blow that is over in a moment.

## Seconds until the band is gone, its colour, and which share of the blade draws it.
@export var lasts: float = 0.12
@export var color := Color(1.0, 0.95, 0.84, 0.95)
@export var from_share: float = 0.74
## Points between two pictures: a blow turns far in one of them.
const BETWEEN: int = 5

var _band := ImmediateMesh.new()
var _tips: Array[Vector3] = []
var _roots: Array[Vector3] = []
var _ages: Array[float] = []
var _last := Transform3D.IDENTITY
var _was_on: bool = false


func _init() -> void:
	mesh = _band
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.disable_receive_shadows = true
	material_override = paint


## place: of the weapon in the world; long: metres from the hand to the tip.
func follow(place: Transform3D, long: float, on: bool, delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	for i: int in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > lasts:
		_ages.pop_front()
		_tips.pop_front()
		_roots.pop_front()
	if on and not _was_on:
		_ages.clear()
		_tips.clear()
		_roots.clear()
	if on:
		for i: int in range(1, BETWEEN + 1):
			var share: float = float(i) / BETWEEN if _was_on else 1.0
			var at: Transform3D = _last.interpolate_with(place, share)
			_tips.append(at * Vector3(0, long, 0))
			_roots.append(at * Vector3(0, long * from_share, 0))
			_ages.append(delta * (1.0 - share))
			if not _was_on:
				break
	_was_on = on
	_last = place
	_band.clear_surfaces()
	if _ages.size() < 3:
		return
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in _ages.size():
		var age: float = _ages[i] / lasts
		var alpha: float = color.a * pow(1.0 - age, 1.2)
		_band.surface_set_color(Color(color, alpha))
		_band.surface_add_vertex(_tips[i])
		_band.surface_set_color(Color(color, 0.0))
		# Narrower with age: a sickle.
		_band.surface_add_vertex(_roots[i].lerp(_tips[i], minf(age * 1.1, 1.0)))
	_band.surface_end()
