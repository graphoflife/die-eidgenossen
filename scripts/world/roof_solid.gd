class_name RoofSolid
extends RefCounted
## What one can stand on up there: the large faces of a drawn building as one
## solid shape, exactly where they are drawn. Walls stay simple boxes that end
## at the eaves. May run on a worker thread.

## Smaller faces are tiles, stones and laths, square metres.
const LEAST: float = 0.3
## Whatever lies lower belongs to the streets and has its own boxes, metres over the ground.
const ABOVE: float = 1.8


## Adds the roof of `sketch` to `body`. `inside` = place of the drawing in the body,
## `world` = place of the body. with_walls = also gables and what stands
## out of the walls; `lowest` gives the height at a spot from which faces count.
static func add(body: CollisionObject3D, sketch: MeshSketch, inside := Transform3D.IDENTITY, world := Transform3D.IDENTITY, with_walls: bool = true, lowest := Callable()) -> void:
	add_faces(body, sketch.solid_faces(world * inside, LEAST, lowest if lowest.is_valid() else _ground(), with_walls), inside)


static func add_faces(body: CollisionObject3D, faces: PackedVector3Array, inside := Transform3D.IDENTITY) -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(holder, inside)
	body.shape_owner_add_shape(holder, shape)


## Height from which a face counts, at a spot in the world.
static func _ground() -> Callable:
	var land: TerrainShape = TerrainShape.shared()
	return func(at: Vector3) -> float: return maxf(land.height_at(at.x, at.z), land.water_level_at(at.x, at.z)) + ABOVE


static func faces_of(sketch: MeshSketch, world: Transform3D, with_walls: bool = true) -> PackedVector3Array:
	return sketch.solid_faces(world, LEAST, _ground(), with_walls)
