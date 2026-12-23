class_name TownGround
extends RefCounted
## Shapes the land of Lucerne for what people have built on it: straight river
## banks, the level churchyard, garden terraces below the north wall. Works on
## the stored height grid, row by row on all cores, before the ways are cut.

const BANK_ROOM: float = 6.0          ## the bank meets the old land this far inland
## Rise of the churchyard wall over and under the yard, then a slope.
const YARD_WALL_UP: float = 1.5
const YARD_WALL_DOWN: float = 4.2
## Share of the slope that stays between two terrace walls.
const LEFT_OVER: float = 0.42
const RISER: float = 1.1              ## width of the step between two terraces, metres
const RES: int = int(TerrainShape.USUAL_SIZE) + 1
const MIDDLE: int = int(TerrainShape.USUAL_SIZE * 0.5)

## Metres to bare ground for every grid point, in twentieths plus one; 0 = no
## garden, yard or field here.
var bare := PackedByteArray()
var _marked := PackedInt32Array()

var _shape: LucerneShape
var _slips: Array[PackedVector2Array] = []
var _gardens: Array[Garden] = []
var _rows: Array[PackedFloat32Array] = []


class Garden:
	var x0: float
	var x1: float
	var low: PackedVector2Array
	var high: PackedVector2Array
	var terraces: int


func _init(shape: LucerneShape) -> void:
	_shape = shape
	bare.resize(RES * RES)


func work() -> void:
	for front: ShoreLine in [_shape.shore(false), _shape.shore(true)]:
		for stretch: ShoreLine.Stretch in front.stretches:
			if stretch.edge == GroundsPlan.Edge.SLIP:
				_slips.append(front.points.slice(stretch.from, stretch.to + 1))
	for upper: bool in [false, true]:
		for row: Array in (GroundsPlan.UPPER_ROW if upper else GroundsPlan.LOWER_ROW):
			var garden := Garden.new()
			garden.x0 = row[0]
			garden.x1 = row[1]
			garden.low = GroundsPlan.lane(2 if upper else 1)
			garden.high = GroundsPlan.lane(0 if upper else 2)
			garden.terraces = row[2]
			_gardens.append(garden)
			mark(GroundsPlan.row_corners(upper, row), GroundsPlan.YARD_BARE[row[3]])
	for yard: Array in GroundsPlan.YARDS:
		mark(PackedVector2Array(yard[0]), GroundsPlan.YARD_BARE[yard[1]])
	_run(_bank_row, Rect2i(-301, -118, 406, 192))
	_dig_clay_pit()
	_run(_yard_row, Rect2i(212, -226, 88, 66))
	_run(_terrace_row, Rect2i(-273, -226, 330, 90))


## Behind the brick kiln people have dug clay for generations.
func _dig_clay_pit() -> void:
	const PIT := Vector2(-352.0, 34.0)
	const REACH: float = 9.0
	const DEEP: float = 1.5
	for z: int in range(int(PIT.y - REACH), int(PIT.y + REACH) + 1):
		for x: int in range(int(PIT.x - REACH), int(PIT.x + REACH) + 1):
			var away: float = Vector2((x - PIT.x) / REACH, (z - PIT.y) / (REACH * 0.7)).length() + 0.12 * sin(x * 0.9 + z * 0.4)
			if away < 1.0:
				_shape.heights[_index(x, z)] -= DEEP * (1.0 - smoothstep(0.45, 1.0, away))
				bare[_index(x, z)] = 1
				_marked.append(_index(x, z))


func _run(work_on: Callable, area: Rect2i) -> void:
	var before: PackedFloat32Array = _shape.heights
	_rows.clear()
	_rows.resize(area.size.y)
	var task: int = WorkerThreadPool.add_group_task(work_on.bind(area, before), area.size.y)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for row: int in _rows.size():
		var start: int = _index(area.position.x, area.position.y + row)
		var line: PackedFloat32Array = _rows[row]
		for i: int in area.size.x:
			_shape.heights[start + i] = line[i]


func _index(x: int, z: int) -> int:
	return (z + MIDDLE) * RES + x + MIDDLE


## Land right up to the wall of the quay, except at the slips.
func _bank_row(row: int, area: Rect2i, before: PackedFloat32Array) -> void:
	var z: int = area.position.y + row
	var start: int = _index(area.position.x, z)
	var line: PackedFloat32Array = before.slice(start, start + area.size.x)
	for i: int in area.size.x:
		# Too high or too low for the bank: no need to measure.
		if line[i] < LucerneShape.LEVEL - 0.7 or line[i] > LucerneShape.LEVEL + 3.6:
			continue
		var x: float = area.position.x + i
		var d: float = _shape.lake_distance(x, z)
		if d < 0.0 or d > BANK_ROOM or (x > 84.0 and z > -60.0):
			continue
		var at := Vector2(x, z)
		var share: float = smoothstep(0.8, BANK_ROOM, d)
		for slip: PackedVector2Array in _slips:
			for point: Vector2 in slip:
				if at.distance_squared_to(point) < d * d + 0.7:
					share = 1.0
					break
		line[i] = lerpf(LucerneShape.LEVEL + GroundsPlan.quay_top(x, z) - 0.05, line[i], share)
	_rows[row] = line


## The churchyard: level, with a wall's height of difference at its edge.
func _yard_row(row: int, area: Rect2i, before: PackedFloat32Array) -> void:
	const LEVEL: float = GroundsPlan.CHURCHYARD_LEVEL
	var z: int = area.position.y + row
	var start: int = _index(area.position.x, z)
	var line: PackedFloat32Array = before.slice(start, start + area.size.x)
	for i: int in area.size.x:
		var away: float = GroundsPlan.edge_distance(Vector2(area.position.x + i, z), GroundsPlan.CHURCHYARD)
		if away <= 0.0:
			line[i] = LEVEL
		elif away < 14.0:
			line[i] = lerpf(clampf(line[i], LEVEL - YARD_WALL_DOWN - away * 0.5, LEVEL + YARD_WALL_UP + away * 0.55), line[i], smoothstep(8.0, 14.0, away))
	_rows[row] = line


func _terrace_row(row: int, area: Rect2i, before: PackedFloat32Array) -> void:
	var z: int = area.position.y + row
	var start: int = _index(area.position.x, z)
	var line: PackedFloat32Array = before.slice(start, start + area.size.x)
	for garden: Garden in _gardens:
		for i: int in range(maxi(ceili(garden.x0) - area.position.x, 0), mini(ceili(garden.x1) - area.position.x, area.size.x)):
			var x: float = area.position.x + i
			var low: float = GroundsPlan.line_z(garden.low, x)
			var high: float = GroundsPlan.line_z(garden.high, x)
			if z < low and z > high:
				line[i] = _between(before, x, lerpf(low, high, terrace_share((low - z) / (low - high), garden.terraces, low - high)))
	_rows[row] = line


## Turns a steady climb into terraces: where on the old slope the height is
## taken from. The walls stand at 1 / n, 2 / n and so on.
static func terrace_share(share: float, terraces: int, long: float) -> float:
	var number: float = floorf(share * terraces)
	var within: float = share * terraces - number
	var riser: float = RISER / long * terraces * 0.5
	var step: float = 0.0
	if number < terraces - 1:
		step += 0.5 * smoothstep(1.0 - riser, 1.0 + riser, within) * 2.0
	if number > 0:
		step -= 1.0 - smoothstep(-riser, riser, within)
	return (number + 0.5 + step * (1.0 - LEFT_OVER) + (within - 0.5) * LEFT_OVER) / terraces


func _between(heights: PackedFloat32Array, x: float, z: float) -> float:
	var row: float = z + MIDDLE
	var i: int = int(row) * RES + int(x) + MIDDLE
	return lerpf(heights[i], heights[i + RES], row - floorf(row))


## No grass on ploughed land; bare earth around the farms.
func note_fields(fields: FieldMap) -> void:
	for paddock: Array in FieldsPlan.PADDOCKS:
		mark(PackedVector2Array(paddock[0]), GroundsPlan.YARD_BARE[paddock[1]])
	# The harbour.
	mark(PackedVector2Array([Vector2(47, 65), Vector2(84, 67), Vector2(83, 77), Vector2(75, 88), Vector2(48, 82)]), 0.4)
	# People walk up and down the rope walk all day.
	mark(LucernePlan.corners(Vector2(-117, 134.0), Vector2(3.4, 62.0), PI * 0.5), 0.45)
	mark(LucernePlan.corners(Vector2(-325, -176.5), Vector2(11.0, 13.0), -PI * 0.5), 0.5)
	mark(LucernePlan.corners(Vector2(220, -159), Vector2(9.5, 8.0), 0.0), 0.5)
	for building: Array in FieldsPlan.BUILDINGS:
		var middle: Vector2 = building[1]
		var reach: float = Vector2(building[3], building[4]).length() * 0.5 + 1.0
		for z: int in range(floori(middle.y - reach), ceili(middle.y + reach) + 1):
			for x: int in range(floori(middle.x - reach), ceili(middle.x + reach) + 1):
				var away: float = middle.distance_to(Vector2(x, z)) - reach + 1.2
				if away < 1.2 and bare[_index(x, z)] == 0:
					bare[_index(x, z)] = int(maxf(away, 0.0) * 20.0) + 10
					_marked.append(_index(x, z))
	# Only the strips themselves are visited, not the whole square.
	var value: int = int(FieldMap.BARE * 20.0) + 1
	for spot: int in fields.sown_pixels:
		@warning_ignore("integer_division")
		var index: int = spot / (RES - 1) * RES + spot % (RES - 1)
		bare[index] = value
		_marked.append(index)


## Copies the bare ground outside the town into the picture of trodden ground.
## Much faster than asking for every pixel.
func paint_outside(picture: Image, town: Rect2i) -> void:
	const SIDE: int = (RES - 1)
	const SCALE: int = Trodden.PER_METRE
	var values := PackedByteArray()
	var mask := PackedByteArray()
	values.resize(SIDE * SIDE * 2)
	mask.resize(SIDE * SIDE * 2)
	for index: int in _marked:
		@warning_ignore("integer_division")
		var pixel: int = (mini(index / RES, SIDE - 1) * SIDE + mini(index % RES, SIDE - 1)) * 2
		values[pixel] = int((1.0 - (bare[index] - 1) / 20.0 / Trodden.REACH) * 255.0)
		mask[pixel + 1] = 255
	var source: Image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RG8, values)
	var where: Image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_LA8, mask)
	source.resize(SIDE * SCALE, SIDE * SCALE, Image.INTERPOLATE_NEAREST)
	where.resize(SIDE * SCALE, SIDE * SCALE, Image.INTERPOLATE_NEAREST)
	var inner := Rect2i((town.position + Vector2i(MIDDLE, MIDDLE)) * SCALE, town.size * SCALE)
	var side: int = SIDE * SCALE
	for part: Rect2i in [Rect2i(0, 0, side, inner.position.y), Rect2i(0, inner.end.y, side, side - inner.end.y),
			Rect2i(0, inner.position.y, inner.position.x, inner.size.y), Rect2i(inner.end.x, inner.position.y, side - inner.end.x, inner.size.y)]:
		picture.blit_rect_mask(source, where, part, part.position)


## Notes for all grid points inside an area how far bare ground is.
func mark(area: PackedVector2Array, away: float) -> void:
	var box := Rect2(area[0], Vector2.ZERO)
	for corner: Vector2 in area:
		box = box.expand(corner)
	for z: int in range(floori(box.position.y), ceili(box.end.y) + 1):
		for x: int in range(floori(box.position.x), ceili(box.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, z), area):
				bare[_index(x, z)] = int(away * 20.0) + 1
				_marked.append(_index(x, z))


## Metres to bare ground, or -1 where there is no garden, yard or field.
func bare_distance(x: float, z: float) -> float:
	var value: int = bare[clampi(roundi(z) + MIDDLE, 0, RES - 1) * RES + clampi(roundi(x) + MIDDLE, 0, RES - 1)]
	return (value - 1) / 20.0 if value > 0 else -1.0
