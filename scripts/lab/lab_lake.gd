class_name LabLake
extends Node3D
## Open water let into the floor of the lab. The near edge is an upright quay, on
## the other three sides a white shore rises softly to the floor, so whoever comes
## fast slides out instead of hitting a wall. The hall cuts its floor open for it,
## because its ground is `sunk`. Put it at its middle of the quay: position.z = -near.

## Of the large one for boats: water from the quay on, metres.
const WIDE: float = 80.0
const LONG: float = 220.0
## Height of the water and of the bottom, the floor of the hall is 0.
const LEVEL: float = -0.4
const DEEP: float = 3.0
## From the quay to the way.
const NEAR: float = 14.0
## The shore: metres from the floor down to the bottom, and how much of it is dry.
const SHORE: float = 14.0
const DRY_SHORE: float = 3.1
const STEP: float = 2.0
## A quay of stone would be too thin to hold a quick boat.
const QUAY_THICK: float = 1.0

## Water: x wide, y long.
var size: Vector2


func _init(water := Vector2(WIDE, LONG)) -> void:
	size = water


## The opening in the floor, middle of the quay = 0.
static func opening(water: Vector2) -> Rect2:
	return Rect2(-water.x * 0.5 - DRY_SHORE, -water.y - DRY_SHORE, water.x + 2.0 * DRY_SHORE, water.y + DRY_SHORE)


## For land(). near: metres from the way to the quay.
static func ground(near: float = NEAR, water := Vector2(WIDE, LONG)) -> LabGround:
	var made := LabGround.new()
	made.area = opening(water)
	made.area.position.y -= near
	made.water = LEVEL
	made.sunk = true
	made.height = func(x: float, z: float) -> float: return height(x, z + near, water)
	return made


## x, z from the middle of the quay.
static func height(x: float, z: float, water: Vector2) -> float:
	var side: float = water.x * 0.5 + DRY_SHORE - absf(x)
	var far: float = z + water.y + DRY_SHORE
	var from_floor: float = minf(side, far)
	if side < SHORE and far < SHORE:
		from_floor = SHORE - Vector2(SHORE - side, SHORE - far).length()
	return (LEVEL - DEEP) * smoothstep(0.0, SHORE, from_floor)


## May run on another core.
func build() -> void:
	var hole: Rect2 = opening(size)
	var across: int = ceili(hole.size.x / STEP)
	var along: int = ceili(hole.size.y / STEP)
	var points := PackedVector3Array()
	for iz: int in along + 1:
		for ix: int in across + 1:
			var x: float = hole.position.x + hole.size.x * ix / across
			var z: float = -hole.size.y * iz / along
			points.append(Vector3(x, height(x, z, size), z))
	var bottom := SurfaceTool.new()
	bottom.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in points:
		bottom.set_normal(Vector3(height(p.x - 0.5, p.z, size) - height(p.x + 0.5, p.z, size), 1.0, height(p.x, p.z - 0.5, size) - height(p.x, p.z + 0.5, size)).normalized())
		bottom.add_vertex(p)
		water.set_normal(Vector3.UP)
		water.set_uv(Vector2(p.x, p.z))
		water.set_uv2(Vector2(LEVEL - p.y, 0.0))
		water.set_color(Color(0.5, 0.5, 1.0, 0.0))
		water.add_vertex(Vector3(p.x, LEVEL, p.z))
	var faces := PackedVector3Array()
	for iz: int in along:
		for ix: int in across:
			var i: int = iz * (across + 1) + ix
			var corners: Array[int] = [i, i + across + 1, i + across + 2, i, i + across + 2, i + 1]
			var wet: bool = corners.any(func(one: int) -> bool: return points[one].y < LEVEL)
			for corner: int in corners:
				bottom.add_index(corner)
				faces.append(points[corner])
				if wet:
					water.add_index(corner)
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.add_child(shape)
	add_child(body)
	_show(bottom.commit(), LabParts.material(LabParts.WHITE))
	LabParts.box(self, Vector3(0, LEVEL - DEEP, QUAY_THICK * 0.5), Vector3(hole.size.x, DEEP - LEVEL, QUAY_THICK), LabParts.PLAIN)
	# Where the floor ends one sees it from afar.
	add_child(LabParts.slab(Vector3(0, 0.0, 0.15), Vector3(hole.size.x, 0.05, 0.3), LabParts.ACCENT))
	var paint := WaterMaterial.new()
	_show(water.commit(), paint)
	var ripples := WaterRipples.new()
	ripples.material = paint
	add_child(ripples)


func _show(mesh: ArrayMesh, paint: Material) -> void:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = paint
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
