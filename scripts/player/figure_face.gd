class_name FigureFace
extends Resource
## One face: a mesh with the expressions of FigureParts.SHAPES, a plain one for
## a distance and the skull the hair is laid on. Made by tools/make_people.gd.

## Surface 0: skin, eyes, teeth. Surface 1: brows and lashes.
@export var near: ArrayMesh
@export var far: ArrayMesh
## Locks of a trimmed and of a full beard; only men have them.
@export var beard: ArrayMesh
@export var long_beard: ArrayMesh
@export var moustache: ArrayMesh
@export var skull := PackedVector3Array()
## How much wider, higher and deeper than usual this skull is.
@export var hair_scale := Vector3.ONE
