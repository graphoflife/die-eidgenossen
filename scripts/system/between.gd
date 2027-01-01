class_name Between
extends RefCounted
## Numbers that change with the physics steps, for a picture between two of them. Same share as Smooth, so that
## a pose made from them fits the body that is drawn there.
##   step()   at the end of each physics step
##   lend()   puts the values of this picture into the object, back() the true ones

var _of: Object
var _names: Array[StringName]
## These turn round, radians.
var _angles: Array[StringName]
var _before: Array = []
var _now: Array = []


func _init(of: Object, names: Array[StringName], angles: Array[StringName] = []) -> void:
	_of = of
	_names = names + angles
	_angles = angles
	jump()


func jump() -> void:
	_now = _read()
	_before = _now.duplicate()


func step() -> void:
	_before = _now
	_now = _read()


func lend() -> void:
	var share: float = Engine.get_physics_interpolation_fraction()
	for i: int in _names.size():
		_of.set(_names[i], lerp_angle(_before[i], _now[i], share) if _names[i] in _angles else lerp(_before[i], _now[i], share))


func back() -> void:
	for i: int in _names.size():
		_of.set(_names[i], _now[i])


func _read() -> Array:
	return _names.map(func(id: StringName) -> Variant: return _of.get(id))
