class_name LandOccluder
extends OccluderInstance3D
## Tells the engine what lies behind the hills, so that it does not draw it: the
## land once more as a coarse net that never rises above the real ground.

## Metres between the points of the net and between the heights looked at, in the place itself.
const NEAR_STEP: float = 16.0
const NEAR_LOOK: float = 4.0
## The same around the place, up to FAR metres from its middle.
const FAR_STEP: float = 64.0
const FAR_LOOK: float = 32.0
const FAR: float = 4096.0
## The net stays so far below the ground, metres.
const NEAR_BELOW: float = 0.6
const FAR_BELOW: float = 5.0
## Measured heights every 32 m leave more out than the soft coarse ones.
const KNOWN_BELOW: float = 16.0
const KNOWN_LEVEL: int = 4

var _points := PackedVector3Array()
var _corners := PackedInt32Array()


func build(shape: TrueShape) -> void:
	_add_land(TerrainShape.HALF, 0.0, NEAR_STEP, NEAR_LOOK, NEAR_BELOW, shape.height_at)
	var land: SwissLand = shape.land
	var zero: Vector2 = shape.zero
	var modelled: PackedVector3Array = ModelledSquares.around(zero) if shape.known != null else PackedVector3Array()
	_add_land(FAR, TerrainShape.HALF, FAR_STEP, FAR_LOOK, FAR_BELOW if shape.known == null else KNOWN_BELOW, func(x: float, z: float) -> float:
		# Between the two kinds of heights the lower one counts: see ModelledSquares.
		if shape.known != null and ModelledSquares.free_share(modelled, x, z) > 0.0:
			var found: float = shape.known.height_at(zero.x + x, zero.y - z, KNOWN_LEVEL)
			if not is_nan(found):
				return minf(found, land.height_at(zero.x + x, zero.y - z)) - TrueShape.SEA_LEVEL_OF_ZERO
		return land.height_at(zero.x + x, zero.y - z) - TrueShape.SEA_LEVEL_OF_ZERO)
	var net := ArrayOccluder3D.new()
	net.set_arrays(_points, _corners)
	occluder = net


func _enter_tree() -> void:
	Occlusion.begin(self)


func _exit_tree() -> void:
	Occlusion.end(self)


## A square net from -half to half without its middle, up to `hole` metres.
func _add_land(half: float, hole: float, step: float, look: float, below: float, height: Callable) -> void:
	var fine: int = roundi(half * 2.0 / look)
	var share: int = roundi(step / look)
	var cells: int = roundi(half * 2.0 / step)
	var heights := PackedFloat32Array()
	heights.resize((fine + 1) * (fine + 1))
	for z: int in fine + 1:
		for x: int in fine + 1:
			var at := Vector2(x, z) * look - Vector2.ONE * half
			# Where the place itself lies nobody asks.
			if maxf(absf(at.x), absf(at.y)) >= hole:
				heights[z * (fine + 1) + x] = height.call(at.x, at.y)
	# How much each corner has to sink until all squares around it lie below the ground.
	var sinks := PackedFloat32Array()
	sinks.resize((cells + 1) * (cells + 1))
	for row: int in cells:
		for column: int in cells:
			var first: int = (row * (fine + 1) + column) * share
			var a: float = heights[first]
			var b: float = heights[first + share]
			var c: float = heights[first + share * (fine + 1)]
			var d: float = heights[first + share * (fine + 2)]
			var most: float = 0.0
			for j: int in share + 1:
				for i: int in share + 1:
					var u: float = float(i) / share
					var v: float = float(j) / share
					var plane: float = a + (b - a) * u + (c - a) * v if u + v < 1.0 else d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)
					most = maxf(most, plane - heights[first + j * (fine + 1) + i])
			for corner: int in [row * (cells + 1) + column, row * (cells + 1) + column + 1, (row + 1) * (cells + 1) + column, (row + 1) * (cells + 1) + column + 1]:
				sinks[corner] = maxf(sinks[corner], most)
	var start: int = _points.size()
	for row: int in cells + 1:
		for column: int in cells + 1:
			var at := Vector2(column, row) * step - Vector2.ONE * half
			_points.append(Vector3(at.x, heights[(row * (fine + 1) + column) * share] - sinks[row * (cells + 1) + column] - below - at.length_squared() * TrueShape.DROP, at.y))
	for row: int in cells:
		for column: int in cells:
			var middle := Vector2(column + 0.5, row + 0.5) * step - Vector2.ONE * half
			if maxf(absf(middle.x), absf(middle.y)) < hole:
				continue
			var i: int = start + row * (cells + 1) + column
			_corners.append_array([i, i + 1, i + cells + 1, i + 1, i + cells + 2, i + cells + 1])
