class_name PlacePaint
extends RefCounted
## The land of the present place as a painted map, for the small one while playing
## (Minimap) and the large one (PlacePage). It only reads the textures the place
## already has; new places need nothing.

const SHADER: Shader = preload("res://shaders/place_map.gdshader")

static var _plan: GroundPlan
## Only the number of the land: whoever keeps hold of a land keeps it in memory.
static var _planned: int = 0

var material := ShaderMaterial.new()
## Signs: [&"bench" or &"landmark", place].
var signs: Array[Array] = []
var _taken: int = 0


func _init(is_round: bool) -> void:
	material.shader = SHADER
	material.set_shader_parameter(&"is_round", is_round)


## The land a map shows to who stands there. The game goes over to the simple land between the places long before
## their border (WorldStream): as long as the place still stands around oneself, its own map counts.
static func land_at(at: Vector3) -> TerrainShape:
	var between := TerrainShape.between as StreamShape
	if between != null and between.inner != null and between.inner == TerrainShape.built() and maxf(absf(at.x), absf(at.z)) < between.inner.half:
		return between.inner
	return TerrainShape.shared()


## Every frame while the map is seen. True when the land is a new one, with new signs.
func use(shape: TerrainShape) -> bool:
	var id: int = shape.get_instance_id()
	if id != _planned:
		if _plan != null:
			_plan.finish()
		_planned = id
		_plan = GroundPlan.new()
		_plan.begin(shape)
	_plan.is_done()
	if id == _taken:
		return false
	_taken = id
	for part: Array in [[&"height_tex", shape.height_texture], [&"water_tex", shape.water_texture], [&"forest_tex", shape.forest_texture],
			[&"trodden_tex", shape.trodden_texture], [&"plan_tex", _plan.texture], [&"land_size", TerrainShape.SIZE], [&"sea", shape.sea_height(0.0)]]:
		material.set_shader_parameter(part[0], part[1])
	signs.clear()
	for rest: Array in shape.rests:
		signs.append([&"bench", rest[0]])
	var land := shape as TrueShape
	if land != null:
		for one: Dictionary in Regions.find(TerrainShape.place).get("landmarks", []):
			signs.append([&"landmark", land.from_swiss(Vector2(one.at[0], one.at[1]))])
	return true


## half: half of the land that is seen, metres. turned: what lies up, radians clockwise from north.
func show(middle: Vector2, half: Vector2, turned: float = 0.0, view: float = 0.0) -> void:
	material.set_shader_parameter(&"middle", middle)
	material.set_shader_parameter(&"half_seen", half)
	material.set_shader_parameter(&"turned", turned)
	material.set_shader_parameter(&"view", view)


# --- Pen ----------------------------------------------------------------------------

static func draw_sign(on: Control, kind: StringName, at: Vector2, by: float = 1.0) -> void:
	match kind:
		&"bench":
			for pen: Array in [[4.0, Ink.DARK], [1.8, Ink.PAPER]]:
				on.draw_line(at + Vector2(-5, 0) * by, at + Vector2(5, 0) * by, pen[1], pen[0] * by, true)
				for side: float in [-3.4, 3.4]:
					on.draw_line(at + Vector2(side, 0) * by, at + Vector2(side, 4) * by, pen[1], pen[0] * by, true)
		&"landmark":
			for pen: Array in [[8.0, Ink.DARK], [5.5, Ink.PAPER]]:
				_shape_of(on, at, [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)], pen[0] * by, 0.0, pen[1])
		&"marker":
			# A small pennant on a staff; its foot is the place.
			for pen: Array in [[5.0, Ink.DARK], [2.0, Ink.PAPER]]:
				on.draw_line(at, at + Vector2(0, -21) * by, pen[1], pen[0] * by, true)
			on.draw_colored_polygon([at + Vector2(-1, -25) * by, at + Vector2(18, -17) * by, at + Vector2(-1, -9) * by], Ink.DARK)
			on.draw_colored_polygon([at + Vector2(1, -21.5) * by, at + Vector2(13, -17) * by, at + Vector2(1, -12) * by], Ink.GOLD)


## turn: where he faces, radians clockwise from up.
static func draw_player(on: Control, at: Vector2, turn: float, by: float = 1.0) -> void:
	var corners: Array[Vector2] = [Vector2(0, -13), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)]
	for i: int in 4:
		var corner: Vector2 = at + (corners[i] * by).rotated(turn)
		on.draw_line(corner, at + (corners[(i + 1) % 4] * by).rotated(turn), Ink.DARK, 6.0 * by, true)
		on.draw_circle(corner, 3.0 * by, Ink.DARK, true, -1.0, true)
	_shape_of(on, at, corners, by, turn, Ink.GOLD)


static func _shape_of(on: Control, at: Vector2, corners: Array, big: float, turn: float, color: Color) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(at + (corner * big).rotated(turn))
	on.draw_colored_polygon(points, color)
	points.append(points[0])
	on.draw_polyline(points, color, 1.0, true)
