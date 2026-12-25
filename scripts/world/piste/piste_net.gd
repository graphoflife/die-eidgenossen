class_name PisteNet
extends Node3D
## A row of safety nets on poles along a line. AlpineSkiing falls softly into
## them (group ski_net) instead of crashing.

const HIGH: float = 1.80
const PIECE: float = 2.5

static var _paint: ShaderMaterial


static func along(line: PackedVector2Array) -> PisteNet:
	var net := PisteNet.new()
	net._draw_net(line)
	return net


func _draw_net(line: PackedVector2Array) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var poles := MeshSketch.new()
	var body := StaticBody3D.new()
	body.add_to_group(&"ski_net")
	add_child(body)
	var points := PackedVector2Array()
	for i: int in line.size() - 1:
		var pieces: int = maxi(roundi(line[i].distance_to(line[i + 1]) / PIECE), 1)
		for k: int in pieces:
			points.append(line[i].lerp(line[i + 1], float(k) / pieces))
	points.append(line[-1])
	for i: int in points.size():
		var foot: Vector3 = shape.on_ground(points[i])
		poles.stick(foot - Vector3(0, 0.4, 0), foot + Vector3(0, HIGH + 0.06, 0), 0.020, 0.017, 6, Color(0.62, 0.55, 0.12, 0.0), true)
		if i == points.size() - 1:
			break
		var next: Vector3 = shape.on_ground(points[i + 1])
		var n: Vector3 = (next - foot).cross(Vector3.UP).normalized()
		var x: float = i * PIECE
		var corners: Array[Array] = [[foot, Vector2(x, 0)], [next, Vector2(x + PIECE, 0)], [next + Vector3.UP * HIGH, Vector2(x + PIECE, HIGH)], [foot + Vector3.UP * HIGH, Vector2(x, HIGH)]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			s.set_normal(n)
			s.set_uv(corners[k][1])
			s.add_vertex(corners[k][0])
		var way: Vector3 = next - foot
		var across: Vector3 = Vector3(way.x, 0, way.z).normalized()
		BuildingParts.add_box(body, (foot + next) * 0.5 + Vector3.UP * HIGH * 0.5, Vector3(way.length() + 0.1, HIGH + 0.8, 0.16), Basis(across, Vector3.UP, across.cross(Vector3.UP)))
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/net.gdshader")
	var cloth := MeshInstance3D.new()
	cloth.mesh = s.commit()
	cloth.material_override = _paint
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloth)
	BuildingParts.add_mesh(self, poles)
