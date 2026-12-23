class_name KitchenGarden
extends RefCounted
## Wattle fence, raised beds with cabbage, onions and herbs, beehives of straw.

const SOIL := Color(0.095, 0.058, 0.032, 1.0)
const CABBAGE := Color(0.130, 0.240, 0.080)
const STRAW := Color(0.540, 0.350, 0.100, 0.35)

var _brush := HouseBrush.new()
var _rng: RandomNumberGenerator


## garden: at, size, facing in degrees (see HamletPlan).
func draw(sketch: MeshSketch, green: MeshSketch, garden: Dictionary, rng: RandomNumberGenerator) -> void:
	_rng = rng
	_brush.near = sketch
	_brush.green = green
	_brush.rng = rng
	_brush.at = Transform3D(Basis(Vector3.UP, deg_to_rad(garden.facing)), TerrainShape.shared().on_ground(garden.at))
	var size: Vector2 = garden.size
	var half: Vector2 = size * 0.5
	_fence(Vector2(-half.x, -half.y), Vector2(half.x, -half.y))
	_fence(Vector2(half.x, -half.y), Vector2(half.x, half.y))
	_fence(Vector2(-half.x, half.y), Vector2(-half.x, -half.y))
	_fence(Vector2(half.x, half.y), Vector2(0.6, half.y))
	_fence(Vector2(-0.6, half.y), Vector2(-half.x, half.y))
	var beds: int = int(size.x / 1.7)
	for i: int in beds:
		_bed(((i + 0.5) / beds - 0.5) * (size.x - 0.5), size.y - 1.2, i)
	for i: int in 2:
		_hive(Vector2(-half.x + 0.5 + i * 0.7, half.y + 0.55))


func _ground(x: float, z: float) -> Vector3:
	var world: Vector3 = _brush.at * Vector3(x, 0, z)
	return Vector3(x, TerrainShape.shared().height_at(world.x, world.z) - _brush.at.origin.y, z)


## Rods woven around stakes.
func _fence(from: Vector2, to: Vector2) -> void:
	var count: int = maxi(roundi(from.distance_to(to) / 0.55), 1)
	for i: int in count + 1:
		var p: Vector2 = from.lerp(to, float(i) / count)
		var foot: Vector3 = _ground(p.x, p.y)
		_brush.stick(foot - Vector3.UP * 0.2, foot + Vector3.UP * _rng.randf_range(0.78, 0.98), 0.032, BuildingParts.shade(BuildingParts.OLD_LOG, _rng), 5)
		if i == count:
			break
		var q: Vector2 = from.lerp(to, float(i + 1) / count)
		var next: Vector3 = _ground(q.x, q.y)
		var side := Vector3(to.y - from.y, 0, from.x - to.x).normalized() * 0.035
		for row: int in 6:
			var way: float = 1.0 if (row + i) % 2 == 0 else -1.0
			var up: Vector3 = Vector3.UP * (0.10 + row * 0.12)
			_brush.stick(foot + up + side * way, next + up - side * way, 0.024, BuildingParts.shade(BuildingParts.PLANK * 0.8, _rng, 0.3), 4)


func _bed(x: float, long: float, kind: int) -> void:
	var middle: Vector3 = _ground(x, 0)
	_brush.thing(middle + Vector3(0, 0.06, 0), Vector3(1.0, 0.34, long), SOIL)
	for side: float in [-1.0, 1.0]:
		_brush.thing(middle + Vector3(side * 0.52, 0.10, 0), Vector3(0.05, 0.36, long + 0.06), BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
	var rows: int = int(long / 0.42)
	for row: int in rows:
		for side: float in [-0.25, 0.25]:
			var p: Vector3 = middle + Vector3(side + _rng.randf_range(-0.04, 0.04), 0.24, ((row + 0.5) / rows - 0.5) * long)
			match kind % 3:
				0:  # cabbages
					for i: int in 6:
						var out: Vector3 = Vector3(1, 0.7, 0).rotated(Vector3.UP, TAU * i / 6.0)
						_brush.leaves(p + out * 0.07 + Vector3.UP * 0.05, out, 0.24, CABBAGE)
				1:  # onions
					for i: int in 5:
						_brush.stick(p, p + Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.26, 0.40), _rng.randf_range(-0.12, 0.12)), 0.012, Color(0.12, 0.24, 0.05, 0.0), 3)
				_:  # herbs in flower
					for i: int in 5:
						var out := Vector3(_rng.randf_range(-1, 1), 1.0, _rng.randf_range(-1, 1))
						_brush.leaves(p + out * 0.09, out, 0.27, TownFacade.HERB)
						_brush.blossom(p + out * Vector3(0.14, 0.30, 0.14), 0.055, TownFacade.BLOSSOMS[(row + i) % TownFacade.BLOSSOMS.size()])


## Straw skep on a board.
func _hive(at: Vector2) -> void:
	var foot: Vector3 = _ground(at.x, at.y)
	_brush.thing(foot + Vector3(0, 0.42, 0), Vector3(0.62, 0.06, 0.55), BuildingParts.PLANK)
	for x: float in [-0.22, 0.22]:
		_brush.stick(foot + Vector3(x, -0.1, 0), foot + Vector3(x, 0.40, 0), 0.04, BuildingParts.OLD_LOG)
	var last := Vector2(0.23, 0.45)
	for ring: Vector2 in [Vector2(0.245, 0.55), Vector2(0.24, 0.66), Vector2(0.21, 0.76), Vector2(0.155, 0.85), Vector2(0.07, 0.91)]:
		_brush.near.stick(_brush.at * (foot + Vector3.UP * last.y), _brush.at * (foot + Vector3.UP * ring.y), last.x + 0.015, ring.x, 10, BuildingParts.shade(STRAW, _rng, 0.08))
		last = ring
	_brush.thing(foot + Vector3(0, 0.50, 0.23), Vector3(0.09, 0.05, 0.05), BuildingParts.DARK)
