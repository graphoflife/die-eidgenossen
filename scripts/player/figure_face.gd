class_name FigureFace
extends Resource
## One face: a mesh with the expressions of FigureParts.SHAPES, a plain one for
## a distance and the skull the hair is laid on. Made by tools/make_people.gd.

## Surface 0: skin, eyes, teeth. Surface 1: brows and lashes.
@export var near: ArrayMesh
@export var far: ArrayMesh
## Beards in the simple manner by name: moustache, goatee, short, full, long.
@export var beards: Dictionary[StringName, ArrayMesh] = {}
@export var skull := PackedVector3Array()
## How much wider, higher and deeper than usual this skull is.
@export var hair_scale := Vector3.ONE
## Size of eyes, nose and mouth within the head, against the drawn one: see tools/people/face_size.gd.
@export var face_size: float = 1.0
