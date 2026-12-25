class_name ValleyWater
extends MeshInstance3D
## The lake of the valley and its brook, from the fall down to the shore.

@export var lake_cell: float = 2.0
@export var brook_step: float = 2.5
## The brook's surface reaches so far to each side of its middle; the banks hide the rest.
@export var brook_half: float = 5.2
@export var fall_wide: float = 8.0
## So far the water shoots out over the lip, metres.
@export var fall_shoots: float = 4.6
@export var fall_loud: float = 0.8

const BEHIND: float = 2.4

var _shape: ValleyShape
var _tool := SurfaceTool.new()
var _count: int = 0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lake()
	_add_brook()
	mesh = _tool.commit()
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(Swell.GROUP)
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)
	_add_fall()


## At its beginning the brook falls over a wall as a curtain.
func _add_fall() -> void:
	var line: PackedVector2Array = _shape.brook()
	var levels: PackedFloat32Array = _shape.brook_levels()
	var fall := CurtainFall.new(Vector3(line[0].x, ValleyShape.LEVEL + levels[0], line[0].y), Vector3(line[1].x, ValleyShape.LEVEL + levels[1], line[1].y), fall_wide, fall_shoots)
	fall.loud = fall_loud
	add_child(fall)


## 1 = no sun gets there, because rock lies above.
func _is_under_rock(at: Vector2) -> float:
	var way: CoveredWay = _shape.covered[0]
	var here: Vector4 = way.at(at)
	return smoothstep(here.w + 2.0, here.w, here.x) if way.is_inside(at) and _shape.ground_before(at) > ValleyShape.LEVEL + here.z + 0.5 else 0.0


func _add_lake() -> void:
	var level: float = ValleyShape.LEVEL + ValleyShape.LAKE_LEVEL
	var middle: Vector2 = ValleyPlan.point("lake")
	var known: Dictionary[Vector2i, int] = {}
	for iz: int in range(-40, 41):
		for ix: int in range(-60, 100):
			var spot: Vector2 = middle + (Vector2(ix, iz) + Vector2(0.5, 0.5)) * lake_cell
			if _shape.lake_ratio(spot) > 1.14 and _shape.water_level_at(spot.x, spot.y) < level - 0.1:
				continue
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key: Vector2i = Vector2i(ix, iz) + corner
				if not known.has(key):
					var at: Vector2 = middle + Vector2(key) * lake_cell
					known[key] = _add(Vector3(at.x, level, at.y), at, level - _shape.height_at(at.x, at.y), Color(0.5, 0.5, 1.0, 0.0), _is_under_rock(at))
				_tool.add_index(known[key])


func _add_brook() -> void:
	var line: PackedVector2Array = _shape.brook()
	var levels: PackedFloat32Array = _shape.brook_levels()
	# A little still water behind the lip; between lip and foot hangs the curtain.
	var first: Vector2 = line[0].direction_to(line[1])
	_join(_add_row(line[0] - first * BEHIND, first, levels[0], 0.0, 0.3), _add_row(line[0] + first * 0.2, first, levels[0], BEHIND, 0.6))
	# The pool reaches back under the curtain, up to the wall.
	var before: int = _add_row(line[1] - first * BEHIND, first, levels[1], -BEHIND, 0.85)
	var along: float = 0.0
	for i: int in range(1, line.size() - 1):
		var length: float = line[i].distance_to(line[i + 1])
		var fall: float = (levels[i] - levels[i + 1]) / length
		var steps: int = maxi(ceili(length / brook_step), 1)
		var here: Vector2 = (line[i + 1] - line[i]) / length
		var next: Vector2 = here if i + 2 >= line.size() else line[i + 1].direction_to(line[i + 2])
		for k: int in steps:
			var t: float = float(k) / steps
			# Where the curtain strikes the water boils, and calms down after some metres.
			var boils: float = 0.85 * smoothstep(16.0, 3.0, along + t * length)
			var row: int = _add_row(line[i].lerp(line[i + 1], t), here.lerp(next, t).normalized(), lerpf(levels[i], levels[i + 1], t), along + t * length, maxf(0.85 * smoothstep(0.03, 0.4, fall), boils))
			_join(before, row)
			before = row
		along += length


## Five points across the water. Upstream UV.y counts up, as in the other rivers.
func _add_row(at: Vector2, flow: Vector2, level: float, along: float, rapid: float) -> int:
	var first: int = _count
	var height: float = ValleyShape.LEVEL + level + 0.02
	for side: int in 5:
		var across: float = (side - 2) * 0.5 * brook_half
		var spot: Vector2 = at + Vector2(-flow.y, flow.x) * across
		_add(Vector3(spot.x, height, spot.y), Vector2(-across, -along), height - _shape.height_at(spot.x, spot.y), Color(flow.x * 0.5 + 0.5, flow.y * 0.5 + 0.5, 0.0, rapid))
	return first


func _join(before: int, row: int) -> void:
	for side: int in 4:
		var a: int = before + side
		var b: int = row + side
		for index: int in [a, a + 1, b + 1, a, b + 1, b]:
			_tool.add_index(index)


func _add(at: Vector3, uv: Vector2, depth: float, color: Color, under_rock: float = 0.0) -> int:
	_tool.set_normal(Vector3.UP)
	_tool.set_uv(uv)
	_tool.set_uv2(Vector2(depth, under_rock))
	_tool.set_color(color)
	_tool.add_vertex(at)
	_count += 1
	return _count - 1
