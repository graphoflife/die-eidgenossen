class_name CaveGloom
extends MeshInstance3D
## Darkness in one CoveredWay, see cave_gloom.gdshader. A lamp that shall be seen inside
## belongs to the group "cave_lamps" (OmniLight3D).

const LAMPS: StringName = &"cave_lamps"
const LOOKS_AFTER_LAMPS: float = 0.25
## So many seconds eyes need to get used to the dark.
const GETS_USED: float = 0.8

## Further away a mouth is only a few pixels wide, and stays dark by itself.
var seen_from: float = 420.0
var _paint := ShaderMaterial.new()
var _next: float = 0.0
var _way: CoveredWay
var _level: float
var _inside: float = 0.0


## opens = metres along the passage where the rock begins and ends; reaches = how far the day comes in from there.
func fit(way: CoveredWay, level: float, opens: Vector2, reaches: Vector2, shimmer: Vector3, water: float) -> void:
	_way = way
	_level = level
	var spots := PackedVector4Array()
	var heights := PackedVector2Array()
	var metres: float = 0.0
	var box := AABB()
	for i: int in way.sections.size():
		var row: PackedFloat32Array = way.sections[i]
		var at := Vector2(row[0], row[1])
		if i > 0:
			metres += at.distance_to(Vector2(way.sections[i - 1][0], way.sections[i - 1][1]))
		spots.append(Vector4(at.x, at.y, metres, row[4]))
		heights.append(Vector2(level + row[2], level + row[3]))
		var here := AABB(Vector3(at.x, level + row[2] - 2.0, at.y), Vector3(0.0, row[3] - row[2] + 4.0, 0.0)).grow(row[4] + 2.5)
		box = here if i == 0 else box.merge(here)
	_paint.shader = preload("res://shaders/cave_gloom.gdshader")
	# After the picture under water, which has its own layer over everything.
	_paint.render_priority = 101
	_paint.set_shader_parameter(&"spots", spots)
	_paint.set_shader_parameter(&"heights", heights)
	_paint.set_shader_parameter(&"count", spots.size())
	_paint.set_shader_parameter(&"opens", opens)
	_paint.set_shader_parameter(&"reaches", reaches)
	_paint.set_shader_parameter(&"shimmer", shimmer)
	_paint.set_shader_parameter(&"water_level", water)
	var form := BoxMesh.new()
	form.size = box.size
	mesh = form
	position = box.get_center()
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else Vector3.INF
	visible = get_aabb().get_center().distance_to(to_local(eye)) < seen_from
	if not visible:
		return
	var is_in: bool = _way.is_inside(Vector2(eye.x, eye.z)) and eye.y < _level + _way.at(Vector2(eye.x, eye.z)).z + 0.5
	_inside = move_toward(_inside, 1.0 if is_in else 0.0, delta / GETS_USED)
	_paint.set_shader_parameter(&"inside", smoothstep(0.0, 1.0, _inside))
	_next -= delta
	if _next > 0.0:
		return
	_next = LOOKS_AFTER_LAMPS
	var lamps := PackedVector4Array()
	for lamp: Node in get_tree().get_nodes_in_group(LAMPS):
		var light := lamp as OmniLight3D
		if light != null and light.is_visible_in_tree() and lamps.size() < 4 and get_aabb().grow(4.0).has_point(to_local(light.global_position)):
			lamps.append(Vector4(light.global_position.x, light.global_position.y, light.global_position.z, light.omni_range))
	lamps.resize(4)
	_paint.set_shader_parameter(&"lamps", lamps)
