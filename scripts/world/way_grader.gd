class_name WayGrader
extends RefCounted
## Cuts ways into the land: level from side to side, with a cut bank on the
## uphill side and a heaped-up shoulder below, both as wide as the difference
## in height needs. Works on the stored height grid, row by row on all cores.

const REACH: float = 11.0             ## banks end at the latest here
const DITCH: float = 0.24             ## depth of the ditch above a cart lane
const DITCH_WIDTH: float = 1.3
const REST_REACH: float = 3.1
const BORDER: float = 10.0            ## no digging at the edge of the playable land
const SOFT: float = 0.35              ## roundness of the edges, metres

var _shape: TerrainShape
## How firmly earlier ways hold a grid point, so that junctions fit.
var _taken := PackedFloat32Array()
var _way: GradedWay
var _pieces: Array[PackedInt32Array] = []
var _first_row: int = 0
var _found: Array[PackedFloat32Array] = []


func _init(shape: TerrainShape) -> void:
	_shape = shape
	_taken.resize(TerrainShape.RES * TerrainShape.RES)


func grade(way: GradedWay) -> void:
	way.survey(_shape)
	_cut(way)


## A small level place beside a way, with a bench that looks along `out`.
func add_rest(beside: GradedWay, i: int, out: Vector2) -> void:
	var bay := GradedWay.new(PackedVector2Array([beside.line[i], beside.line[i] + out * REST_REACH]), GradedWay.Kind.FOOT, 1.5)
	bay.survey(_shape)
	bay.heights.fill(beside.heights[i])
	_cut(bay)
	_shape.ways.append(bay)
	_shape.rests.append([beside.line[i] + out * (REST_REACH - 0.6), out])


func _cut(way: GradedWay) -> void:
	_way = way
	var low: int = TerrainShape.RES
	var high: int = 0
	var ranges: Array[Vector2i] = []
	for i: int in way.line.size() - 1:
		var from: int = clampi(floori(minf(way.line[i].y, way.line[i + 1].y) - REACH + TerrainShape.HALF), 0, TerrainShape.RES - 1)
		var to: int = clampi(ceili(maxf(way.line[i].y, way.line[i + 1].y) + REACH + TerrainShape.HALF), 0, TerrainShape.RES - 1)
		ranges.append(Vector2i(from, to))
		low = mini(low, from)
		high = maxi(high, to)
	_first_row = low
	_pieces.clear()
	for row: int in high - low + 1:
		_pieces.append(PackedInt32Array())
	for i: int in ranges.size():
		for row: int in range(ranges[i].x, ranges[i].y + 1):
			_pieces[row - low].append(i)
	_found.clear()
	_found.resize(_pieces.size())
	var task: int = WorkerThreadPool.add_group_task(_grade_row, _pieces.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for row: int in _found.size():
		var values: PackedFloat32Array = _found[row]
		var start: int = (row + low) * TerrainShape.RES
		for k: int in range(0, values.size(), 4):
			var index: int = start + int(values[k])
			_shape.heights[index] = values[k + 1]
			_taken[index] = maxf(_taken[index], values[k + 2])
			_shape.banks[index] = maxi(_shape.banks[index], int(values[k + 3] * 255.0))


## Runs on worker threads. For each grid point: the lowest bank and the highest
## shoulder that any piece of the way allows here, and the nearest piece.
func _grade_row(row: int) -> void:
	var z: float = float(row + _first_row) - TerrainShape.HALF
	var line: PackedVector2Array = _way.line
	var nearest := PackedFloat32Array()
	var level := PackedFloat32Array()
	var bank := PackedFloat32Array()
	var shoulder := PackedFloat32Array()
	nearest.resize(TerrainShape.RES)
	nearest.fill(REACH)
	level.resize(TerrainShape.RES)
	bank.resize(TerrainShape.RES)
	bank.fill(INF)
	shoulder.resize(TerrainShape.RES)
	shoulder.fill(-INF)
	var left: int = TerrainShape.RES
	var right: int = -1
	var edge: float = _way.half
	var ditch: bool = _way.kind == GradedWay.Kind.CART
	for i: int in _pieces[row]:
		var a: Vector2 = line[i]
		var along: Vector2 = line[i + 1] - a
		var inverse: float = 1.0 / maxf(along.length_squared(), 0.0001)
		var from: int = clampi(floori(minf(a.x, line[i + 1].x) - REACH + TerrainShape.HALF), 0, TerrainShape.RES - 1)
		var to: int = clampi(ceili(maxf(a.x, line[i + 1].x) + REACH + TerrainShape.HALF), 0, TerrainShape.RES - 1)
		left = mini(left, from)
		right = maxi(right, to)
		var dz: float = z - a.y
		for column: int in range(from, to + 1):
			var dx: float = float(column) - TerrainShape.HALF - a.x
			var part: float = clampf((dx * along.x + dz * along.y) * inverse, 0.0, 1.0)
			var ox: float = dx - along.x * part
			var oz: float = dz - along.y * part
			var away: float = sqrt(ox * ox + oz * oz)
			if away >= REACH:
				continue
			var high: float = lerpf(_way.heights[i], _way.heights[i + 1], part)
			var slope: float = lerpf(_way.steepness[i], _way.steepness[i + 1], part)
			if away < nearest[column]:
				nearest[column] = away
				level[column] = high
			bank[column] = minf(bank[column], high + maxf(away - edge - (DITCH_WIDTH if ditch else 0.0), 0.0) * maxf(GradedWay.BANK, slope))
			shoulder[column] = maxf(shoulder[column], high - maxf(away - edge, 0.0) * maxf(GradedWay.FILL, slope))
	var result := PackedFloat32Array()
	var start: int = (row + _first_row) * TerrainShape.RES
	for column: int in range(left, right + 1):
		var away: float = nearest[column]
		if away >= REACH:
			continue
		var before: float = _shape.heights[start + column]
		var after: float = -_soft_min(-_soft_min(before, bank[column]), -shoulder[column]) if bank[column] >= shoulder[column] else (bank[column] + shoulder[column]) * 0.5
		if ditch and away > edge and before > level[column] + 0.25:
			after -= DITCH * smoothstep(0.25, 0.7, before - level[column]) * sin(clampf((away - edge) / DITCH_WIDTH, 0.0, 1.0) * PI)
		after = lerpf(level[column], after, smoothstep(edge, edge + 0.7, away))
		after = lerpf(after, before, smoothstep(REACH * 0.6, REACH, away))
		var free: float = (1.0 - _taken[start + column]) * _shape.may_dig(float(column) - TerrainShape.HALF, z, before)
		# The mountains outside continue the untouched land.
		free *= smoothstep(0.0, BORDER, TerrainShape.HALF - maxf(absf(float(column) - TerrainShape.HALF), absf(z)))
		after = lerpf(before, after, free)
		result.append_array([float(column), after, 1.0 - smoothstep(edge, edge + 1.6, away),
				clampf(absf(after - before) * 1.8 - 0.12, 0.0, 1.0) * smoothstep(edge - 0.3, edge + 0.5, away)])
	_found[row] = result


func _soft_min(a: float, b: float) -> float:
	var apart: float = clampf((b - a) / SOFT * 0.5 + 0.5, 0.0, 1.0)
	return lerpf(b, a, apart) - SOFT * apart * (1.0 - apart)
