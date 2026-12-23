class_name RealLand
extends RefCounted
## Real heights around a place from swisstopo's height model, usually at 1:5.
## Written by tools/make_mountains.py. x = east, z = south, as everywhere.

const SCALE: float = 5.0            ## real metres per metre in the game
const UNIT: float = 0.25            ## metres above the sea per stored step
const SHORE: float = 0.7            ## land never lies lower than this above the ground level
const LAKE_BED: float = 6.0

## The same heights as pictures for shaders, 0-1 = 0-65535 steps.
var texture: ImageTexture
## Half the side of the wide cut and of the finer one of the near mountains,
## metres in the game, and the metres between two heights.
var reach: float
var step: float
var near_reach: float
var near_step: float
var near_texture: ImageTexture
var ground: float
var zero: float
var lift: float

var _wide := PackedByteArray()
var _near := PackedByteArray()
var _wide_row: int = 0
var _near_row: int = 0


## ground = height in the game that stands for `sea_height` metres above the
## sea. exaggeration raises the mountains, 1 = true to nature.
## The last three belong to the cut: real metres per game metre and both reaches.
func _init(wide: Image, near: Image, sea_height: float, ground_height: float, exaggeration: float,
		scale: float = SCALE, wide_metres: float = 36000.0, near_metres: float = 16000.0) -> void:
	zero = sea_height
	ground = ground_height
	lift = exaggeration / scale
	reach = wide_metres / scale
	near_reach = near_metres / scale
	var wide_image: Image = _to_heights(wide)
	var near_image: Image = _to_heights(near)
	_wide = wide_image.get_data()
	_near = near_image.get_data()
	_wide_row = wide_image.get_width()
	_near_row = near_image.get_width()
	step = 2.0 * reach / (_wide_row - 1)
	near_step = 2.0 * near_reach / (_near_row - 1)
	texture = ImageTexture.create_from_image(wide_image)
	near_texture = ImageTexture.create_from_image(near_image)


func height_at(x: float, z: float) -> float:
	var is_near: bool = absf(x) < near_reach and absf(z) < near_reach
	var data: PackedByteArray = _near if is_near else _wide
	var row_length: int = _near_row if is_near else _wide_row
	var half: float = near_reach if is_near else reach
	var gap: float = near_step if is_near else step
	var column: float = clampf((x + half) / gap, 0.0, row_length - 1.001)
	var row: float = clampf((z + half) / gap, 0.0, row_length - 1.001)
	var i: int = (int(row) * row_length + int(column)) * 2
	var below: int = i + row_length * 2
	var a: int = data.decode_u16(i)
	var b: int = data.decode_u16(i + 2)
	var c: int = data.decode_u16(below)
	var d: int = data.decode_u16(below + 2)
	var right: float = column - int(column)
	var down: float = row - int(row)
	if a == 0 or b == 0 or c == 0 or d == 0:
		return lerpf(lerpf(_to_game(a), _to_game(b), right), lerpf(_to_game(c), _to_game(d), right), down)
	# The same without a lake, much faster.
	var steps: float = lerpf(a + (b - a) * right, c + (d - c) * right, down)
	return ground + maxf((steps * UNIT - zero) * lift, SHORE)


## Rounded between the stored heights of the near cut, for land one walks on.
func smooth_height_at(x: float, z: float) -> float:
	var column: float = clampf((x + near_reach) / near_step, 1.0, _near_row - 2.001)
	var row: float = clampf((z + near_reach) / near_step, 1.0, _near_row - 2.001)
	var right: float = column - int(column)
	var down: float = row - int(row)
	var lines := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k: int in 4:
		var i: int = ((int(row) + k - 1) * _near_row + int(column) - 1) * 2
		lines[k] = cubic_interpolate(_near.decode_u16(i + 2), _near.decode_u16(i + 4), _near.decode_u16(i), _near.decode_u16(i + 6), right)
	return ground + (cubic_interpolate(lines[1], lines[2], lines[0], lines[3], down) * UNIT - zero) * lift


func _to_game(steps: int) -> float:
	return ground - LAKE_BED if steps == 0 else ground + maxf((steps * UNIT - zero) * lift, SHORE)


## Red and green of the picture are the low and the high byte of one number.
func _to_heights(source: Image) -> Image:
	var image: Image = source.duplicate()
	image.convert(Image.FORMAT_RG8)
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_R16, image.get_data())
