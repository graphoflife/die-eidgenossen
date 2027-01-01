class_name ModelledSquares
extends RefCounted
## The squares of all places somebody has modelled by hand. They stand on the coarser heights, so the
## land every 2 m (TrueHeights) begins around them and melts in, for the same everywhere: in the air,
## on the ground of open land and in shaders/include/true_land.gdshaderinc.

## Metres from the border of a square to the land that is wholly as measured.
const RING: float = 240.0
## Only the nearest ones are asked, as many as the shader knows.
const MOST: int = 8
const FAR: float = 12000.0


## Middle (x, z in metres from zero) and half a side of each, those that stand in the current year.
static func around(zero: Vector2) -> PackedVector3Array:
	var found: Array[Vector3] = []
	for region: Dictionary in Regions.standing():
		var off: Vector2 = (region.middle as Vector2) - zero
		if off.length() < FAR:
			found.append(Vector3(off.x, -off.y, Regions.side_of(region) * 0.5))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).length_squared() < Vector2(b.x, b.y).length_squared())
	return PackedVector3Array(found.slice(0, MOST))


## 0 = the coarser heights of a modelled place, 1 = as measured.
static func free_share(squares: PackedVector3Array, x: float, z: float) -> float:
	var share: float = 1.0
	for square: Vector3 in squares:
		share *= smoothstep(square.z, square.z + RING, maxf(absf(x - square.x), absf(z - square.y)))
	return share
