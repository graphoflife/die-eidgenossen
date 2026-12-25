class_name BenchFalls
extends MeshInstance3D
## Thin waterfalls on the far walls, as named in the card of the bench. Each
## begins at its point and follows the steepest way down the measured heights.
## One mesh, no shadows: costs next to nothing.

const FALL_SHADER: Shader = preload("res://shaders/far_waterfall.gdshader")
const PART: float = 14.0        ## metres between two bends
const FEEL: float = 14.0        ## so far around a point the slope is measured
const ENDS_AT: float = 0.42     ## where the slope is gentler the water is a brook, and not seen

var _shape: BenchShape
var _tool := SurfaceTool.new()


func _init(shape: BenchShape) -> void:
	_shape = shape
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fall: Array in shape.card.each("falls"):
		_add_thread(_way_down(shape.card.spot(fall[0]), fall[1]), fall[2])
	mesh = _tool.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = FALL_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material_override = material


func _way_down(from: Vector2, longest: float) -> PackedVector3Array:
	var way := PackedVector3Array()
	var at: Vector2 = from
	for part: int in int(longest / PART):
		way.append(Vector3(at.x, _height(at), at.y))
		var fall := Vector2(_height(at - Vector2(FEEL, 0)) - _height(at + Vector2(FEEL, 0)), _height(at - Vector2(0, FEEL)) - _height(at + Vector2(0, FEEL))) / (2.0 * FEEL)
		if fall.length() < ENDS_AT and part > 2:
			break
		at += fall.normalized() * PART
	# Heights 25 metres apart make it wind like a snake: water falls straighter.
	for pass_nr: int in 3:
		for i: int in range(1, way.size() - 1):
			var middle: Vector3 = (way[i - 1] + way[i] * 2.0 + way[i + 1]) * 0.25
			way[i] = Vector3(middle.x, _height(Vector2(middle.x, middle.z)), middle.z)
	return way


func _height(at: Vector2) -> float:
	var zero: Vector2 = _shape.card.middle
	return _shape.land.smooth_height_at(zero.x + at.x, zero.y - at.y) - TrueShape.SEA_LEVEL_OF_ZERO


## Colour red = width, green = how solid; it thins out at both ends.
func _add_thread(way: PackedVector3Array, wide: float) -> void:
	var along: float = 0.0
	for i: int in way.size() - 1:
		var next: float = along + way[i].distance_to(way[i + 1])
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var point: int = i + corner.y
			_tool.set_color(Color(wide, 0.0 if point == 0 or point == way.size() - 1 else 1.0, 0.0))
			_tool.set_uv(Vector2(corner.x, next if corner.y == 1 else along))
			_tool.add_vertex(way[point])
		along = next
