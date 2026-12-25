class_name PisteSlope
extends RefCounted
## The practice piste of 2026 in the test world, west of the hill: 480 metres
## with a steep icy part, three bends, a wave, an edge and a jump. Not a copy
## of any real course. It looks south.

const TOP := Vector2(-368.0, -474.0)
const LONG: float = 500.0
## Metres down the hill from the top and how steep it is from there on (rise over run).
const GRADES: Array[Vector2] = [Vector2(-60, 0.0), Vector2(6, 0.03), Vector2(24, 0.27), Vector2(74, 0.30), Vector2(92, 0.46), Vector2(146, 0.47),
	Vector2(160, 0.06), Vector2(172, -0.05), Vector2(182, 0.10), Vector2(190, 0.43), Vector2(232, 0.40), Vector2(262, 0.24), Vector2(300, 0.24),
	Vector2(308, 0.40), Vector2(352, 0.40), Vector2(384, 0.24), Vector2(424, 0.18), Vector2(446, 0.02), Vector2(520, 0.0)]
## The jump: metres down, half width, metres high.
const JUMP := Vector3(302.0, 9.0, 1.15)
const START: float = 14.0
const FINISH: float = 424.0
## Half width of the groomed snow, of the open snow, and of the whole ridge.
const HALF_WIDE: float = 17.0
const OPEN: float = 24.0
const RIDGE: float = 135.0
## Bends of the middle line: metres aside.
const SWING: float = 15.0

static var _heights: PackedFloat32Array = _add_up()


## Height over the foot, for every metre down.
static func _add_up() -> PackedFloat32Array:
	var drops := PackedFloat32Array()
	drops.resize(int(LONG) + 1)
	var high: float = 0.0
	for i: int in range(int(LONG), -1, -1):
		drops[i] = high
		high += _grade(float(i) - 0.5)
	return drops


static func _grade(down: float) -> float:
	for i: int in GRADES.size() - 1:
		if down < GRADES[i + 1].x:
			var t: float = clampf(inverse_lerp(GRADES[i].x, GRADES[i + 1].x, down), 0.0, 1.0)
			return lerpf(GRADES[i].y, GRADES[i + 1].y, t * t * (3.0 - 2.0 * t))
	return 0.0


static func drop_height(down: float) -> float:
	var d: float = clampf(down, 0.0, LONG - 0.001)
	return lerpf(_heights[int(d)], _heights[int(d) + 1], d - int(d))


## The middle of the piste, so many metres down (as the map sees it).
static func middle(down: float) -> Vector2:
	return TOP + Vector2(SWING * sin((down - 30.0) * TAU / 268.0) * smoothstep(10.0, 90.0, down) * smoothstep(440.0, 380.0, down), down)


static func height(x: float, z: float) -> float:
	var down: float = z - TOP.y
	var aside: float = absf(x - TOP.x)
	if down > LONG or aside > RIDGE + 40.0:
		return 0.0
	var high: float = drop_height(down)
	# Behind the top the hill falls away again, beyond the border.
	high *= smoothstep(-190.0, -20.0, down) * smoothstep(RIDGE, 42.0, aside)
	var off: float = x - middle(down).x
	# Bends lie a little in a bowl; the snow at the edge is pushed up.
	high += 1.5 * smoothstep(8.0, 30.0, absf(off)) * smoothstep(60.0, 40.0, aside) * smoothstep(0.0, 40.0, down) * smoothstep(440.0, 380.0, down)
	var to_edge: float = down - JUMP.x
	high += JUMP.z * smoothstep(-13.0, 0.0, to_edge) * smoothstep(2.0, 0.0, to_edge) * smoothstep(JUMP.y + 3.0, JUMP.y, absf(off))
	return high


## 1 where the run-out lies: level ground, whatever else is around.
static func run_out(x: float, z: float) -> float:
	var down: float = z - TOP.y
	return smoothstep(340.0, 420.0, down) * smoothstep(535.0, 490.0, down) * smoothstep(74.0, 40.0, absf(x - TOP.x))


## 0 on the piste, 1 where the woods may stand.
static func woods(x: float, z: float) -> float:
	var down: float = z - TOP.y
	if down < -40.0 or down > LONG + 40.0:
		return 1.0
	return smoothstep(OPEN, OPEN + 14.0, absf(x - middle(clampf(down, 0.0, LONG)).x))


## Turf under the groomed snow, for DevShape: metres to bare ground, short on the piste.
static func mown(at: Vector2) -> float:
	var down: float = at.y - TOP.y
	return 1.02 + maxf(absf(at.x - middle(down).x) - HALF_WIDE - 1.0, 0.0)


## The snow of the piste: hard and icy on the steep, soft behind the edge, ruts below the jump.
static func snow(x: float, z: float) -> int:
	var down: float = z - TOP.y
	if down < -14.0 or down > LONG or absf(x - middle(down).x) > HALF_WIDE:
		return -1
	if down > 98.0 and down < 140.0:
		return SkiSnow.Kind.ICE
	if down > 206.0 and down < 256.0:
		return SkiSnow.Kind.SOFT
	if down > 352.0 and down < 400.0:
		return SkiSnow.Kind.RUTS
	return SkiSnow.Kind.GROOMED
