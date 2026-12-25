class_name LabHill
extends Node3D
## A plain hill for everything that slides. It rises away from the way and comes
## down to a flat end before it. "down" is metres from the top. Steep for speed,
## an edge, a jump, long bends, a hollow, and a flat end to brake.

const WIDE: float = 40.0
const LONG: float = 390.0
## Metres from the way to the foot.
const NEAR: float = 7.0
## Metres down from the top and how steep it is from there on (drop over run).
## Joints are 6 to 10 m long and round; only at the edge the ground breaks away.
const GRADES: Array[Vector2] = [Vector2(0, 0.0), Vector2(15, 0.0), Vector2(22, 0.45), Vector2(76, 0.45), Vector2(84, 0.30), Vector2(150, 0.30), Vector2(158, 0.25),
	Vector2(EDGE, 0.25), Vector2(EDGE + 0.1, 0.50), Vector2(196, 0.50), Vector2(204, 0.30), Vector2(216, 0.30), Vector2(217, 0.40), Vector2(256, 0.40), Vector2(264, 0.25), Vector2(304, 0.25),
	Vector2(314, -0.20), Vector2(320, -0.20), Vector2(330, 0.15), Vector2(340, 0.15), Vector2(350, 0.0), Vector2(LONG, 0.0)]
const EDGE: float = 172.0
## The jump: metres down, half width, metres high.
const JUMP := Vector3(216.0, 7.0, 1.5)
## Where one begins: at the top, and lower down for old skis and sledge.
const START: float = 10.0
const START_LOW: float = 224.0

static var _heights: PackedFloat32Array = _add_up()


## Height over the foot, for every metre down.
static func _add_up() -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(int(LONG) + 2)
	var high: float = 0.0
	for i: int in range(int(LONG), -1, -1):
		all[i] = high
		high += _grade(i - 0.5)
	return all


static func _grade(down: float) -> float:
	for i: int in GRADES.size() - 1:
		if down < GRADES[i + 1].x:
			var t: float = clampf(inverse_lerp(GRADES[i].x, GRADES[i + 1].x, down), 0.0, 1.0)
			return lerpf(GRADES[i].y, GRADES[i + 1].y, t * t * (3.0 - 2.0 * t))
	return 0.0


## x: aside of the middle.
static func height(x: float, down: float) -> float:
	var d: float = clampf(down, 0.0, LONG)
	var high: float = lerpf(_heights[int(d)], _heights[int(d) + 1], d - int(d))
	var on: float = down - JUMP.x
	return high + JUMP.z * smoothstep(-14.0, 0.0, on) * smoothstep(1.2, 0.0, on) * smoothstep(JUMP.y + 3.0, JUMP.y, absf(x))


## z in the lane.
static func z_of(down: float) -> float:
	return down - LONG - NEAR


static func ground() -> LabGround:
	var made := LabGround.new()
	made.area = Rect2(-WIDE * 0.5, z_of(0.0), WIDE, LONG)
	made.height = func(x: float, z: float) -> float: return height(x, z + LONG + NEAR)
	return made


## May run on another core.
func build() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: int = int(WIDE)
	var along: int = int(LONG)
	var points := PackedVector3Array()
	for i: int in along + 1:
		for k: int in across + 1:
			var x: float = k - WIDE * 0.5
			points.append(Vector3(x, height(x, i), z_of(i)))
			tool.set_normal(Vector3(height(x - 0.5, i) - height(x + 0.5, i), 1.0, height(x, i - 0.5) - height(x, i + 0.5)).normalized())
			tool.add_vertex(points[-1])
	var faces := PackedVector3Array()
	for i: int in along:
		for k: int in across:
			var a: int = i * (across + 1) + k
			for corner: int in [a, a + across + 2, a + across + 1, a, a + 1, a + across + 2]:
				tool.add_index(corner)
				faces.append(points[corner])
	_show(tool.commit())
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.add_child(shape)
	add_child(body)
	_sides()


## White walls left, right and behind.
func _sides() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		tool.set_normal(Vector3(side, 0, 0))
		var x: float = side * WIDE * 0.5
		for i: int in int(LONG):
			var p: Array[Vector3] = [Vector3(x, 0, z_of(i)), Vector3(x, height(x, i), z_of(i)), Vector3(x, height(x, i + 1.0), z_of(i + 1.0)), Vector3(x, 0, z_of(i + 1.0))]
			for corner: int in ([0, 1, 2, 0, 2, 3] if side < 0.0 else [0, 2, 1, 0, 3, 2]):
				tool.add_vertex(p[corner])
	_show(tool.commit())
	LabParts.box(self, Vector3(0, 0, z_of(0.0) - 0.1), Vector3(WIDE, height(0.0, 0.0), 0.2))


func _show(mesh: ArrayMesh) -> void:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = LabParts.material(LabParts.WHITE)
	# Its shadow would darken half of the lanes beside it.
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
