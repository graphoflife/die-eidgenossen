extends CollectionGroup
## What grows on the fields: a strip of each. They are part of the land, see
## CollectionShape, so their places are fixed.

const FIELDS: GDScript = preload("res://scripts/lucerne/fields.gd")
const LONG: float = 7.5
const HALF_WIDE: float = 1.6
const APART: float = 5.0
## Near end of the strips.
const FRONT: float = -7.0


func _init() -> void:
	word = "collection.crops"


## Every crop there is.
static func kinds() -> Array[String]:
	var found: Array[String] = []
	found.assign(FieldsPlan.Crop.keys())
	found.erase("NONE")
	return found


## Middle of a strip, x and z in the field.
static func spot(index: int) -> Vector2:
	return Vector2((index - (kinds().size() - 1) * 0.5) * APART, FRONT - LONG * 0.5)


func fill() -> void:
	line("collection.crops")
	for i: int in kinds().size():
		var at: Vector2 = spot(i)
		var size := Vector2(HALF_WIDE * 2.0 + 0.3, LONG + 0.3)
		add("crop." + kinds()[i].to_lower(), func() -> Node3D: return Node3D.new(),
				{"area": Rect2(at - size * 0.5, size), "own_body": true})


func extra() -> Node3D:
	var made := Node3D.new()
	made.set_script(FIELDS)
	return made
