class_name LabStream
extends Node3D
## Running water let into the floor of the lab: a white channel with bends, rocks
## and a small fall, that ends in a still pool. Soft banks everywhere, so whoever
## falls in walks out again. Its ground says height, water and current like any
## stream of the game. Put it at the middle of its quay: position.z = -near.
## `down` = metres away from the quay, straight on.

const LONG: float = 192.0
## Half of the opening in the floor.
const HALF: float = 21.0
## The surface at the quay, and how much it falls every metre.
const LEVEL: float = -0.35
const FALLS: float = 0.014
## The small fall: where, over how many metres, how high.
const FALL_AT := Vector3(108.0, 3.0, 1.2)
## Here the stream ends in the pool, and the pool at its far bank.
const POOL: float = 152.0
const POOL_ENDS: float = 176.0
const DEEP: float = 0.95
## Half the width of the flat bed, and of the bed with its steep edges.
const BED: float = 2.4
const EDGE: float = 4.1
const POOL_WIDER: float = 5.0
## The banks: metres outwards for one metre up.
const BANK: float = 1.5
const BENDS := Vector2(6.5, 60.0)
const STEP: float = 1.0
## Rocks: metres down, metres right of the middle, radius.
const ROCKS: Array[Vector3] = [Vector3(27, 1.3, 0.75), Vector3(44, -1.2, 0.8), Vector3(61, 0.1, 0.8), Vector3(77, 1.5, 0.7), Vector3(80, -1.6, 0.7),
		Vector3(96, -0.9, 0.85), Vector3(124, 0.0, 0.9), Vector3(138, 1.4, 0.75)]


static func middle(down: float) -> float:
	return BENDS.x * sin(TAU * down / BENDS.y) * smoothstep(8.0, 30.0, down) * smoothstep(POOL + 2.0, POOL - 28.0, down)


## Which way the water runs, x and z.
static func flow(down: float) -> Vector2:
	return Vector2(middle(down + 0.5) - middle(down - 0.5), -1.0).normalized()


static func level(down: float) -> float:
	var fall: float = smoothstep(FALL_AT.x, FALL_AT.x + FALL_AT.y, down) * FALL_AT.z
	return LEVEL - FALLS * clampf(down, 0.0, POOL) - fall


## So much wider is the channel along x where it runs at a slant.
static func _slant(down: float) -> float:
	return 1.0 / absf(flow(down).y)


static func _wider(down: float) -> float:
	return POOL_WIDER * smoothstep(POOL - 6.0, POOL + 8.0, down)


## Bed and banks without the rocks. x, down from the middle of the quay.
static func bed(x: float, down: float) -> float:
	var top: float = level(down)
	var out: float = absf(x - middle(down)) / _slant(down) - _wider(down)
	out = maxf(out, down - POOL_ENDS)
	return minf(_profile(out, top), 0.0)


static func _profile(out: float, top: float) -> float:
	if out < EDGE:
		return top - DEEP + (DEEP + 0.25) * clampf((out - BED) / (EDGE - BED), 0.0, 1.0)
	return top + 0.25 + (out - EDGE) / BANK


## With the rocks, which stand out of the water.
static func height(x: float, down: float) -> float:
	var found: float = bed(x, down)
	for rock: Vector3 in ROCKS:
		var away: float = Vector2(x - middle(rock.x) - rock.y, down - rock.x).length()
		if away < rock.z:
			found = maxf(found, level(rock.x) + 0.45)
	return found


## For land(). near: metres from the way to the quay.
static func ground(near: float) -> LabGround:
	var made := LabGround.new()
	made.area = Rect2(-HALF, -near - LONG, HALF * 2.0, LONG)
	made.sunk = true
	made.height = func(x: float, z: float) -> float: return height(x, -z - near)
	made.level = func(_x: float, z: float) -> float: return level(-z - near)
	made.flow = func(_x: float, z: float) -> Vector2: return flow(-z - near)
	return made


## May run on another core.
func build() -> void:
	_land()
	_water()
	for rock: Vector3 in ROCKS:
		_rock(rock)
	LabParts.box(self, Vector3(0, LEVEL - DEEP - 0.5, 0.5), Vector3(HALF * 2.0, DEEP - LEVEL + 0.5, 1.0), LabParts.PLAIN)
	add_child(LabParts.slab(Vector3(0, 0.0, 0.15), Vector3(EDGE * 2.0 + 1.0, 0.05, 0.3), LabParts.ACCENT))


## One row of points across the channel, with one at every crease.
func _row(down: float) -> PackedVector3Array:
	var top: float = level(down)
	var slant: float = _slant(down)
	var wider: float = _wider(down)
	var row := PackedVector3Array()
	var rim: float = EDGE + BANK * (-top - 0.25)
	for out: float in [-HALF, -rim, -(rim + EDGE) * 0.5, -EDGE, -BED, -BED * 0.4, BED * 0.4, BED, EDGE, (rim + EDGE) * 0.5, rim, HALF]:
		var x: float = out if absf(out) == HALF else middle(down) + (out + signf(out) * wider) * slant
		x = clampf(x, -HALF, HALF)
		row.append(Vector3(x, bed(x, down), -down))
	# The corner between the banks and the far end.
	for side: float in [-1.0, 1.0]:
		var x: float = clampf(middle(down) + side * (maxf(down - POOL_ENDS, 0.5) + wider) * slant, -HALF, HALF)
		row.append(Vector3(x, bed(x, down), -down))
	row.sort()
	return row


func _land() -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in int(LONG / STEP) + 1:
		rows.append(_row(i * STEP))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var faces := PackedVector3Array()
	for i: int in rows.size() - 1:
		for k: int in rows[0].size() - 1:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i + 1][k]
			var c: Vector3 = rows[i + 1][k + 1]
			var d: Vector3 = rows[i][k + 1]
			for p: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(p)
				faces.append(p)
	tool.generate_normals()
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.add_child(shape)
	add_child(body)
	_show(tool.commit(), LabParts.material(LabParts.WHITE))


func _water() -> void:
	const ACROSS: int = 8
	const FINE: float = 0.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many: int = int((POOL_ENDS + EDGE) / FINE)
	for i: int in many + 1:
		var down: float = i * FINE
		var top: float = level(down)
		var way: Vector2 = flow(down)
		var falls: float = (level(down - 1.0) - level(down + 1.0)) * 0.5
		var still: float = smoothstep(POOL - 4.0, POOL + 6.0, down)
		var rough: float = clampf(0.25 + 2.2 * (falls - FALLS), 0.0, 1.0)
		# Below the fall it is white for a while.
		rough = maxf(rough, 0.9 * smoothstep(FALL_AT.x + 12.0, FALL_AT.x + FALL_AT.y, down) * float(down >= FALL_AT.x + FALL_AT.y))
		for k: int in ACROSS + 1:
			var out: float = lerpf(-1.0, 1.0, float(k) / ACROSS) * (EDGE + _wider(down))
			var x: float = middle(down) + out * _slant(down)
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(-out, -down))
			tool.set_uv2(Vector2(maxf(top - bed(x, down), 0.0), 0.0))
			tool.set_color(Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, still, rough))
			tool.add_vertex(Vector3(x, top, -down))
	for i: int in many:
		for k: int in ACROSS:
			var at: int = i * (ACROSS + 1) + k
			for corner: int in [at, at + ACROSS + 1, at + ACROSS + 2, at, at + ACROSS + 2, at + 1]:
				tool.add_index(corner)
	var paint := WaterMaterial.new()
	_show(tool.commit(), paint)
	var ripples := WaterRipples.new()
	ripples.material = paint
	add_child(ripples)


## Artificial like all here: a grey post, rounded off.
func _rock(rock: Vector3) -> void:
	var top: float = level(rock.x) + 0.45
	var foot: float = level(rock.x) - DEEP - 0.3
	var mesh := CylinderMesh.new()
	mesh.top_radius = rock.z * 0.72
	mesh.bottom_radius = rock.z
	mesh.height = top - foot
	mesh.radial_segments = 9
	mesh.rings = 1
	var form := CylinderShape3D.new()
	form.radius = rock.z * 0.9
	form.height = mesh.height
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.position = Vector3(middle(rock.x) + rock.y, (top + foot) * 0.5, -rock.x)
	body.add_child(shape)
	var seen := MeshInstance3D.new()
	seen.mesh = mesh
	seen.material_override = LabParts.material(LabParts.GREY)
	body.add_child(seen)
	add_child(body)


func _show(mesh: ArrayMesh, paint: Material) -> void:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = paint
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
