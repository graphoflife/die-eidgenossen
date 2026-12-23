class_name LakeBay
extends RefCounted
## The shape of a small lake in the test world: deep under the western shore,
## where the jetty stands, shallow in the east. For diving and for boats.

const MIDDLE := Vector2(300.0, 60.0)
const RADII := Vector2(128.0, 84.0)
const DEPTH: float = 13.0
const LEVEL: float = 9.6


## 0 in the middle, 1 at the shore; the shore line wanders in and out.
static func ratio(x: float, z: float) -> float:
	var p: Vector2 = (Vector2(x, z) - MIDDLE) / RADII
	var a: float = p.angle()
	return p.length() / (1.0 + 0.09 * sin(3.0 * a + 1.0) + 0.05 * sin(5.0 * a + 2.0))


static func shape(x: float, z: float, land: float) -> float:
	var r: float = ratio(x, z)
	if r > 1.7:
		return land
	var height: float = lerpf(land, LEVEL + 0.45 + 1.6 * smoothstep(1.0, 1.6, r), smoothstep(1.68, 1.12, r))
	# A shelf at the shore, then it falls away: early in the west, late in the east.
	var west: float = smoothstep(0.35, -0.75, (x - MIDDLE.x) / RADII.x)
	var deep: float = 0.16 * smoothstep(1.02, 0.94, r) + 0.84 * smoothstep(lerpf(0.88, 0.95, west), lerpf(0.22, 0.60, west), r)
	height -= DEPTH * deep
	height += 0.35 * sin(x * 0.21 + 1.3 * sin(z * 0.13)) * sin(z * 0.17) * smoothstep(1.0, 0.8, r)
	return height


static func level_at(x: float, z: float) -> float:
	return LEVEL - maxf(ratio(x, z) - 1.06, 0.0) * 40.0


## 1 where the woods may stand.
static func woods(x: float, z: float) -> float:
	return smoothstep(1.12, 1.42, ratio(x, z))
