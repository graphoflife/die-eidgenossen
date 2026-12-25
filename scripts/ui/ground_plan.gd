class_name GroundPlan
extends RefCounted
## What people have built, seen from above, for the maps of a place: red = under a
## roof, green = a way over water, blue = a way. One pixel per metre, drawn once on another core
## from TerrainShape.footprints(), crossings() and ways.

## Ways narrower than this would not be seen, metres from the middle.
const LEAST: float = 1.1

## Black until it is done.
var texture: ImageTexture
var _task: int = -1
var _side: int
var _pixels: PackedByteArray
var _shape: TerrainShape


func begin(shape: TerrainShape) -> void:
	_shape = shape
	_side = int(TerrainShape.SIZE)
	texture = ImageTexture.create_from_image(Image.create_empty(_side, _side, false, Image.FORMAT_RGB8))
	_task = WorkerThreadPool.add_task(_draw)


## Call now and then; true once the picture stands.
func is_done() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		finish()
	return _task < 0


func finish() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	texture.update(Image.create_from_data(_side, _side, false, Image.FORMAT_RGB8, _pixels))
	_pixels = PackedByteArray()
	# Whoever keeps hold of a land keeps it in memory.
	_shape = null


func _draw() -> void:
	_pixels.resize(_side * _side * 3)
	for block: Array in _shape.footprints():
		_stamp(block[0], (block[1] as Vector2) * 0.5, block[2], 0)
	for crossing: Array in _shape.crossings():
		var line: PackedVector2Array = crossing[0]
		for i: int in line.size() - 1:
			_deck(line[i], line[i + 1], crossing[1], 1)
	for way: GradedWay in _shape.ways:
		for i: int in way.line.size() - 1:
			var middle: Vector2 = (way.line[i] + way.line[i + 1]) * 0.5
			_deck(way.line[i], way.line[i + 1], way.half, 1 if _shape.is_wet(middle.x, middle.y) else 2)


func _deck(from: Vector2, to: Vector2, half: float, channel: int) -> void:
	var way: Vector2 = to - from
	_stamp((from + to) * 0.5, Vector2(way.length() * 0.5 + 0.5, maxf(half, LEAST)), -way.angle(), channel)


## turn as in LucernePlan.corners().
func _stamp(middle: Vector2, half: Vector2, turn: float, channel: int) -> void:
	var at: Vector2 = middle + Vector2.ONE * _side * 0.5
	var far: float = half.length() + 1.0
	var from := Vector2i((at - Vector2.ONE * far).floor()).clampi(0, _side)
	var to := Vector2i((at + Vector2.ONE * far).ceil()).clampi(0, _side)
	for y: int in range(from.y, to.y):
		for x: int in range(from.x, to.x):
			var out: Vector2 = (Vector2(x + 0.5, y + 0.5) - at).rotated(turn).abs() - half
			var value: int = int(clampf(0.5 - maxf(out.x, out.y), 0.0, 1.0) * 255.0)
			var i: int = (y * _side + x) * 3 + channel
			if value > _pixels[i]:
				_pixels[i] = value
