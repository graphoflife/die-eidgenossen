class_name SparseGrid
extends RefCounted
## Fills the coarse grid of a big place quickly: works out every point only where
## it matters, elsewhere every fourth, and follows a smooth curve between them.

const EACH: int = 4

var _side: int
var _step: float
var _half: float
## func(x, z) -> value; func(x, z) -> 0 = smooth between, 1 = every point exactly.
var _exact: Callable
var _share: Callable
var _wide: int
var _knots: Array[PackedFloat32Array] = []
var _rows: Array[PackedFloat32Array] = []


## side: points along one side of the grid; its first point lies at -half.
static func fill(side: int, step: float, half: float, exact: Callable, share: Callable) -> PackedFloat32Array:
	var grid := SparseGrid.new()
	grid._side = side
	grid._step = step
	grid._half = half
	grid._exact = exact
	grid._share = share
	# One knot more at each side, for the curve.
	grid._wide = ceili((side - 1.0) / EACH) + 3
	grid._knots.resize(grid._wide)
	grid._rows.resize(side)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(grid._knot_row, grid._wide))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(grid._row, side))
	var values := PackedFloat32Array()
	for row: PackedFloat32Array in grid._rows:
		values.append_array(row)
	return values


func _knot_row(row: int) -> void:
	var line := PackedFloat32Array()
	line.resize(_wide)
	var z: float = clampf((row - 1) * EACH * _step - _half, -_half, _half)
	for i: int in _wide:
		line[i] = _exact.call(clampf((i - 1) * EACH * _step - _half, -_half, _half), z)
	_knots[row] = line


func _row(row: int) -> void:
	@warning_ignore("integer_division")
	var k: int = row / EACH
	var w: PackedFloat32Array = _weights(float(row % EACH) / EACH)
	var across := PackedFloat32Array()
	across.resize(_wide)
	for i: int in _wide:
		across[i] = _knots[k][i] * w[0] + _knots[k + 1][i] * w[1] + _knots[mini(k + 2, _wide - 1)][i] * w[2] + _knots[mini(k + 3, _wide - 1)][i] * w[3]
	var ways: Array[PackedFloat32Array] = []
	for i: int in EACH:
		ways.append(_weights(float(i) / EACH))
	var line := PackedFloat32Array()
	line.resize(_side)
	var z: float = row * _step - _half
	for i: int in _side:
		@warning_ignore("integer_division")
		var c: int = i / EACH
		var x: float = i * _step - _half
		var share: float = _share.call(x, z)
		if share < 1.0:
			w = ways[i % EACH]
			line[i] = across[c] * w[0] + across[c + 1] * w[1] + across[mini(c + 2, _wide - 1)] * w[2] + across[mini(c + 3, _wide - 1)] * w[3]
		if share > 0.0:
			line[i] = lerpf(line[i], _exact.call(x, z), share)
	_rows[row] = line


## Catmull-Rom.
static func _weights(t: float) -> PackedFloat32Array:
	return PackedFloat32Array([((2.0 - t) * t - 1.0) * t * 0.5, ((3.0 * t - 5.0) * t * t + 2.0) * 0.5, ((4.0 - 3.0 * t) * t + 1.0) * t * 0.5, (t - 1.0) * t * t * 0.5])
