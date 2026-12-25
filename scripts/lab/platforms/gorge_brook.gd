class_name GorgeBrook
extends Node3D
## The brook of the platform "Brook in the gorge": rapids, the pool and the fall.

const STEP: float = 0.6
## The surface reaches so far to each side; the banks hide the rest.
const HALF: float = 2.6
const ACROSS: int = 6
const FALL_WIDE: float = 3.9
## So far the water shoots out over the lip, metres.
const SHOOTS: float = 2.7

var _shape: GorgeShape
var _tool := SurfaceTool.new()
var _count: int = 0


func _init(shape: GorgeShape) -> void:
	_shape = shape
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_pool()
	_add_stretch(0, GorgeShape.LIP)
	_add_stretch(GorgeShape.LIP + 1, GorgeShape.BROOK.size() - 1)
	var water := MeshInstance3D.new()
	water.mesh = _tool.commit()
	water.material_override = WaterMaterial.new()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var ripples := WaterRipples.new()
	ripples.material = water.material_override
	add_child(ripples)
	add_child(CurtainFall.new(GorgeShape.BROOK[GorgeShape.LIP], GorgeShape.BROOK[GorgeShape.LIP + 1], FALL_WIDE, SHOOTS))


## One disc of still water, a hair below the brook that flows through it.
func _add_pool() -> void:
	const ROUND: int = 28
	const RINGS: int = 5
	var level: float = GorgeShape.BROOK[GorgeShape.LIP + 1].y - 0.01
	var middle: int = _add(Vector3(GorgeShape.POOL.x, level, GorgeShape.POOL.y), GorgeShape.POOL, Color(0.5, 0.5, 1.0, 0.0))
	for ring: int in RINGS:
		for i: int in ROUND:
			var at: Vector2 = GorgeShape.POOL + Vector2.from_angle(TAU * i / ROUND) * (GorgeShape.POOL_WIDE + 1.2) * (ring + 1) / RINGS
			# It never reaches through the wall behind the fall.
			at.y = maxf(at.y, GorgeShape.BROOK[GorgeShape.LIP].z + 0.4)
			_add(Vector3(at.x, level, at.y), at, Color(0.5, 0.5, 1.0, 0.0))
		for i: int in ROUND:
			var a: int = middle + 1 + ring * ROUND + i
			var b: int = middle + 1 + ring * ROUND + (i + 1) % ROUND
			if ring == 0:
				_face([middle, a, b])
			else:
				_face([a - ROUND, a, b, a - ROUND, b, b - ROUND])


## UV.x to the right and UV.y up along the way upstream, as in the other rivers.
func _add_stretch(from: int, to: int) -> void:
	var along: float = 0.0
	var before: int = -1
	for i: int in range(from, to):
		var a: Vector3 = GorgeShape.BROOK[i]
		var b: Vector3 = GorgeShape.BROOK[i + 1]
		var length: float = Vector2(b.x - a.x, b.z - a.z).length()
		var here := Vector2(b.x - a.x, b.z - a.z) / length
		var next: Vector2 = here
		if i + 2 <= to:
			var c: Vector3 = GorgeShape.BROOK[i + 2]
			next = Vector2(c.x - b.x, c.z - b.z).normalized()
		var steps: int = ceili(length / STEP)
		for k: int in steps + int(i == to - 1):
			var t: float = float(k) / steps
			var at: Vector3 = a.lerp(b, t)
			var flow: Vector2 = here.lerp(next, smoothstep(0.0, 1.0, t)).normalized()
			var rapid: float = smoothstep(0.03, 0.14, (a.y - b.y) / length) * 0.75
			var first: int = _count
			for side: int in ACROSS + 1:
				var across: float = (float(side) / ACROSS - 0.5) * 2.0 * HALF
				var spot := Vector2(at.x, at.z) + Vector2(-flow.y, flow.x) * across
				_add(Vector3(spot.x, at.y, spot.y), Vector2(-across, -along - t * length), Color(flow.x * 0.5 + 0.5, flow.y * 0.5 + 0.5, 0.0, rapid))
			if before >= 0:
				for side: int in ACROSS:
					_face([before + side, before + side + 1, first + side + 1, before + side, first + side + 1, first + side])
			before = first
		along += length


func _add(at: Vector3, uv: Vector2, color: Color) -> int:
	_tool.set_normal(Vector3.UP)
	_tool.set_uv(uv)
	_tool.set_uv2(Vector2(at.y - _shape.height_at(at.x, at.z), 0.0))
	_tool.set_color(color)
	_tool.add_vertex(at)
	_count += 1
	return _count - 1


func _face(corners: Array[int]) -> void:
	for corner: int in corners:
		_tool.add_index(corner)
