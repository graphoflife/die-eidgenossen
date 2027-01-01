class_name AlpsLand
extends RefCounted
## The Alps abroad and a band around them, every 200 m, where the heights of SwissLand end. Made by
## tools/cover/make_alps.py from Copernicus GLO-30, a measurement from space with the forests in it.
## Coordinates are Swiss ones (LV03), metres. Any core may ask.

const HEIGHTS: Image = preload("res://data/land/alps.png")          ## red + 256 * green = height in SwissLand.UNIT
const WATER: Image = preload("res://data/land/alps_water.png")      ## white = lake or sea
const CORNER := Vector2(330100, 433900)                              ## the first value in the north-west
const STEP: float = 200.0
const SHORE: float = 0.43 * 255.0      ## as surface_at() in land_pictures.gdshaderinc

static var heights: ImageTexture
static var lakes: ImageTexture
static var _data := PackedByteArray()
static var _wet := PackedByteArray()
static var _lock := Mutex.new()


## Reads them once; SwissLand does it on another core.
static func read() -> void:
	_lock.lock()
	if _data.is_empty():
		var image: Image = HEIGHTS.duplicate()
		image.convert(Image.FORMAT_RG8)
		var data: PackedByteArray = image.get_data()
		heights = ImageTexture.create_from_image(Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_R16, data))
		var water: Image = WATER.duplicate()
		water.convert(Image.FORMAT_R8)
		_wet = water.get_data()
		water.generate_mipmaps()
		lakes = ImageTexture.create_from_image(water)
		_data = data
	_lock.unlock()


## All land there is, in Swiss metres.
static func area() -> Rect2:
	var size: Vector2 = Vector2(HEIGHTS.get_size()) * STEP
	return Rect2(CORNER.x - STEP * 0.5, CORNER.y + STEP * 0.5 - size.y, size.x, size.y)


## Where the picture lies seen from this zero point, for shaders.
static func frame(zero: Vector2) -> Vector4:
	return SwissLand.frame(HEIGHTS, CORNER, STEP, zero)


## Rounded between the points, metres above the sea. As alps_height() in alps_land.gdshaderinc.
static func height_at(east: float, north: float) -> float:
	var across: int = HEIGHTS.get_width()
	var column: float = clampf((east - CORNER.x) / STEP, 1.0, across - 3.001)
	var row: float = clampf((CORNER.y - north) / STEP, 1.0, HEIGHTS.get_height() - 3.001)
	var right: float = column - int(column)
	var lines := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k: int in 4:
		var i: int = ((int(row) + k - 1) * across + int(column)) * 2
		lines[k] = cubic_interpolate(_data.decode_u16(i), _data.decode_u16(i + 2), _data.decode_u16(i - 2), _data.decode_u16(i + 4), right)
	return cubic_interpolate(lines[1], lines[2], lines[0], lines[3], row - int(row)) * SwissLand.UNIT


## Lake or sea, with the shore where the shaders draw it.
static func is_water(east: float, north: float) -> bool:
	var across: int = HEIGHTS.get_width()
	var column: float = clampf((east - CORNER.x) / STEP, 0.0, across - 1.001)
	var row: float = clampf((CORNER.y - north) / STEP, 0.0, HEIGHTS.get_height() - 1.001)
	var i: int = int(row) * across + int(column)
	var right: float = column - int(column)
	return lerpf(lerpf(_wet[i], _wet[i + 1], right), lerpf(_wet[i + across], _wet[i + across + 1], right), row - int(row)) > SHORE


## The pictures for a material that shows the land.
static func give(material: ShaderMaterial, zero: Vector2) -> void:
	material.set_shader_parameter(&"alps_heights", heights)
	material.set_shader_parameter(&"alps_frame", frame(zero))
