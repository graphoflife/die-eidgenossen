class_name NetLines
extends Node3D
## The net of the way-finding game laid over the land, for whoever flies: valleys between the knots, rivers in blue,
## views to mountains thin, a sign on each knot, and lines of equal height over everything. Names come from PlaceNames.

## So far around, metres; laid anew after so many metres.
@export var ways_within: float = 70000.0
@export var rivers_within: float = 32000.0
@export var renews_after: float = 9000.0
## A line follows the ground with a point every so many metres, and lies so high over it.
@export var step: float = 350.0
@export var over: float = 25.0
## Narrower rivers are left out, metres.
@export var river_from: float = 8.0
@export var fade_seconds: float = 0.5

## Colour, half the width in pixels.
const VALLEY: Array = [Color(1.0, 0.72, 0.25), 3.4]
const VIEW: Array = [Color(1.0, 0.94, 0.82, 0.55), 0.9]
const RIVER: Array = [Color(0.25, 0.68, 1.0), 2.4]
const SIGNS: Dictionary[FlightNet.Kind, Color] = {FlightNet.Kind.TOWN: Color(1.0, 0.95, 0.85), FlightNet.Kind.PASS: Color(1.0, 0.55, 0.20),
	FlightNet.Kind.PEAK: Color(1.0, 0.82, 0.55), FlightNet.Kind.MOUTH: Color(0.45, 0.80, 1.0)}

var _paint := ShaderMaterial.new()
var _sign_paint := ShaderMaterial.new()
var _heights := ShaderMaterial.new()
var _drawn: Node3D
## Its middle in Swiss coordinates; zero may move, that does not.
var _middle := Vector2.INF
var _task: int = -1
var _next: Node3D
var _next_middle := Vector2.INF
var _shown: float = 0.0
var _leaves: bool = false


func _ready() -> void:
	top_level = true
	FlightNet.read()
	_paint.shader = preload("res://shaders/net_line.gdshader")
	_paint.render_priority = 21
	_sign_paint.shader = preload("res://shaders/net_sign.gdshader")
	_sign_paint.render_priority = 22
	_heights.shader = preload("res://shaders/height_lines.gdshader")
	_heights.render_priority = 19
	var all := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	all.mesh = quad
	all.material_override = _heights
	all.extra_cull_margin = 16384.0
	all.custom_aabb = AABB(Vector3.ONE * -1.0e6, Vector3.ONE * 2.0e6)
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(all)


## Fades away and is gone.
func leave() -> void:
	_leaves = true


func is_laid() -> bool:
	return _drawn != null


func _process(delta: float) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var eye: Camera3D = get_viewport().get_camera_3d()
	if shape == null or eye == null:
		return
	var here: Vector2 = shape.to_swiss(eye.global_position.x, eye.global_position.z)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _drawn != null:
			_drawn.queue_free()
		_drawn = _next
		_middle = _next_middle
		_next = null
		add_child(_drawn)
	if _task < 0 and not _leaves and (_middle == Vector2.INF or here.distance_to(_middle) > renews_after):
		_next_middle = here
		_next = Node3D.new()
		_task = Ahead.add(_lay.bind(_next, here, shape.land), true, "net of the ways")
	if _drawn != null:
		var at: Vector2 = shape.from_swiss(_middle)
		_drawn.position = Vector3(at.x, -TrueShape.SEA_LEVEL_OF_ZERO, at.y)
	_shown = move_toward(_shown, 0.0 if _leaves else 1.0, delta / fade_seconds)
	for paint: ShaderMaterial in [_paint, _sign_paint, _heights]:
		paint.set_shader_parameter(&"strength", _shown)
	if _leaves and _shown <= 0.0 and _task < 0:
		queue_free()


# --- On another core -------------------------------------------------------------------

func _lay(into: Node3D, middle: Vector2, land: SwissLand) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := Rect2(middle - Vector2.ONE * rivers_within, Vector2.ONE * rivers_within * 2.0)
	for piece: StreamNet.Piece in StreamNet.pieces_in(around, 0):
		if piece.width >= river_from:
			_ribbon(tool, piece.points, RIVER, middle, land)
	for views: bool in [true, false]:
		for way: FlightNet.Way in FlightNet.ways:
			if way.is_view == views and minf(way.points[0].distance_to(middle), way.points[-1].distance_to(middle)) < ways_within:
				_ribbon(tool, way.points if way.is_view else _rounded(way.points), VIEW if views else VALLEY, middle, land)
	var ribbons := MeshInstance3D.new()
	ribbons.mesh = tool.commit()
	ribbons.material_override = _paint
	ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbons.extra_cull_margin = 2000.0
	into.add_child(ribbons)
	var signs := MultiMesh.new()
	signs.transform_format = MultiMesh.TRANSFORM_3D
	signs.use_colors = true
	signs.use_custom_data = true
	signs.mesh = QuadMesh.new()
	var near: Array[FlightNet.Knot] = FlightNet.knots.filter(func(knot: FlightNet.Knot) -> bool: return knot.at.distance_to(middle) < ways_within)
	signs.instance_count = near.size()
	for i: int in near.size():
		signs.set_instance_transform(i, Transform3D(Basis.IDENTITY, _at(near[i].at, middle, land)))
		signs.set_instance_color(i, SIGNS[near[i].kind])
		signs.set_instance_custom_data(i, Color(near[i].kind, 0, 0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = signs
	shown.material_override = _sign_paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.extra_cull_margin = 2000.0
	into.add_child(shown)


func _at(swiss: Vector2, middle: Vector2, land: SwissLand) -> Vector3:
	return Vector3(swiss.x - middle.x, land.height_at(swiss.x, swiss.y) + over, middle.y - swiss.y)


## Its corners cut off twice.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	for turn: int in 2:
		var cut := PackedVector2Array([points[0]])
		for i: int in points.size() - 1:
			cut.append(points[i].lerp(points[i + 1], 0.25))
			cut.append(points[i].lerp(points[i + 1], 0.75))
		cut.append(points[-1])
		points = cut
	return points


## NORMAL holds the direction, UV.y the side, UV.x half the width; the shader makes it as wide on the screen.
func _ribbon(tool: SurfaceTool, points: PackedVector2Array, look: Array, middle: Vector2, land: SwissLand) -> void:
	var line := PackedVector3Array()
	for i: int in points.size() - 1:
		var parts: int = maxi(ceili(points[i].distance_to(points[i + 1]) / step), 1)
		for k: int in parts:
			var at: Vector2 = points[i].lerp(points[i + 1], float(k) / parts)
			# The points of a river lie much closer together than is needed here.
			if line.is_empty() or Vector2(line[-1].x, line[-1].z).distance_to(Vector2(at.x - middle.x, middle.y - at.y)) > step * 0.45:
				line.append(_at(at, middle, land))
	line.append(_at(points[-1], middle, land))
	if line.size() < 2:
		return
	tool.set_color(look[0])
	for i: int in line.size() - 1:
		var from: Vector3 = (line[i + 1] - line[maxi(i - 1, 0)]).normalized()
		var to: Vector3 = (line[mini(i + 2, line.size() - 1)] - line[i]).normalized()
		for corner: Array in [[i, from, -1.0], [i, from, 1.0], [i + 1, to, 1.0], [i, from, -1.0], [i + 1, to, 1.0], [i + 1, to, -1.0]]:
			tool.set_normal(corner[1])
			tool.set_uv(Vector2(look[1], corner[2]))
			tool.add_vertex(line[corner[0]])


## Not in _exit_tree(): see StreamTowns.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		Ahead.wait_for(_task)
		_next.free()
