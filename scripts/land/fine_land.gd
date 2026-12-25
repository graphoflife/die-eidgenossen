class_name FineLand
extends RefCounted
## Measured heights every few metres for one small piece of the map, from a file
## in data/land/fine/. Metres above the sea; the corner is the middle of the
## first value in the north-west. TrueShape uses it where a place sets `fine`.

var step: float
var _corner: Vector2
var _across: int
var _down: int
var _base: float
var _unit: float
## Two bytes for each value.
var _values: PackedByteArray


func _init(file: String) -> void:
	var about: Dictionary = (load(file) as JSON).data
	var picture: Image = (load(file.get_base_dir().path_join(about.picture)) as Image).duplicate()
	picture.convert(Image.FORMAT_RG8)
	_values = picture.get_data()
	_across = picture.get_width()
	_down = picture.get_height()
	_corner = Vector2(about.corner[0], about.corner[1])
	step = about.step
	_base = about.base
	_unit = about.unit


func covers(east: float, north: float) -> bool:
	return east >= _corner.x + step and north <= _corner.y - step and east < _corner.x + (_across - 2) * step and north > _corner.y - (_down - 2) * step


## Rounded between the stored values. Only where covers() is true.
func height_at(east: float, north: float) -> float:
	var column: float = (east - _corner.x) / step
	var row: float = (_corner.y - north) / step
	var right: float = column - int(column)
	var lines := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k: int in 4:
		var i: int = ((int(row) + k - 1) * _across + int(column) - 1) * 2
		lines[k] = cubic_interpolate(_values.decode_u16(i + 2), _values.decode_u16(i + 4), _values.decode_u16(i), _values.decode_u16(i + 6), right)
	return _base + cubic_interpolate(lines[1], lines[2], lines[0], lines[3], row - int(row)) * _unit
