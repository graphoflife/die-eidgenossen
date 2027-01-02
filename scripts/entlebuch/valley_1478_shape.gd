class_name Valley1478Shape
extends SettledShape
## The valley south of Fluehli in 1478, on its real heights: the Waldemme with
## its gravel, a terrace with the invented hamlet, the mouth of the Rotbach and
## the way up to the Sattel.

const MIDDLE := Vector2(644390, 191230)
## The gravel plain beside the Waldemme is so wide, metres east of its middle;
## there the terrace begins, so much higher than the land is today.
const PLAIN: float = 72.0
const PLAIN_WAVES: float = 11.0
const SCARP: float = 5.5            ## half the width of the slope up to the terrace
const TERRACE: float = 3.4
const TERRACE_ENDS := Vector2(100.0, 330.0)
const SWELL: float = 3.2
const SWELL_LENGTH: float = 1.3
## The Rotbach has cut through the terrace.
const ROTBACH_CUT := Vector2(14.0, 62.0)

## Most strips run this way, along the foot of the slope.
const STRIPS_ALONG := Vector2(0.16, 0.987)

const RIVER_SPOT := Vector2(-304.0, 108.0)
const LOOKOUT := Vector2(126.0, 432.0)
## From there towards the hamlet, and so many metres.
const VIEW_DOWN := Vector2(-0.680, -0.733)
const VIEW_LONG: float = 390.0

## Metres to the middle of the river: x of the Waldemme for each z, and z of
## the Rotbach for each x.
var _waldemme := PackedFloat32Array()
var _rotbach := PackedFloat32Array()
## Height of the water of the Waldemme for each z.
var _levels := PackedFloat32Array()
var _groves := FastNoiseLite.new()


func detail_at(x: float, z: float, height: float) -> float:
	var detail: float = super(x, z, height)
	var east: float = x - _waldemme[clampi(roundi(z + HALF), 0, RES - 1)]
	if east < 0.0 or absf(z) > HALF or absf(x) > HALF:
		return detail
	var plain: float = PLAIN + PLAIN_WAVES * (sin(z * 0.031) + 0.6 * sin(z * 0.083 + 1.0))
	# Far from the river only the swells are left.
	if east > TERRACE_ENDS.y:
		return detail + _groves.get_noise_2d(x * SWELL_LENGTH + 700.0, z * SWELL_LENGTH) * SWELL * smoothstep(ROTBACH_CUT.x, ROTBACH_CUT.y, absf(z - _rotbach[clampi(roundi(x + HALF), 0, RES - 1)]))
	var on_top: float = smoothstep(plain - SCARP, plain + SCARP, east)
	var by_rotbach: float = smoothstep(ROTBACH_CUT.x, ROTBACH_CUT.y, absf(z - _rotbach[clampi(roundi(x + HALF), 0, RES - 1)]))
	var raised: float = TERRACE * (1.0 - smoothstep(TERRACE_ENDS.x, TERRACE_ENDS.y, east)) * by_rotbach
	# Old landslides and streams have left swells and hollows in the meadows.
	raised += _groves.get_noise_2d(x * SWELL_LENGTH + 700.0, z * SWELL_LENGTH) * SWELL * by_rotbach
	# The plain lies hardly above the water, with old arms in it.
	var level: float = _levels[clampi(roundi(z + HALF), 0, RES - 1)]
	var flat: float = level + 1.0 + 0.55 * sin(east * 0.11 + sin(z * 0.02) * 2.0) + east * 0.008
	return lerpf(minf(flat - height, 0.0) + detail * 0.4, raised + detail, on_top)


func woods_at(x: float, z: float, height: float) -> float:
	var at := Vector2(x, z)
	var east: float = x - _waldemme[clampi(roundi(z + HALF), 0, RES - 1)]
	var patches: float = _groves.get_noise_2d(x, z)
	# The steep bank in the west and the foot of the cliff are never cleared.
	var wood: float = maxf(wood_at(x, z, height), smoothstep(-22.0, -40.0, east))
	# The people of the hamlet have cleared the terrace.
	# Tongues of wood and bays of meadow, large and small.
	var ragged: float = patches * 62.0 + _groves.get_noise_2d(x * 3.1 + 200.0, z * 3.1) * 34.0
	var cleared: float = smoothstep(158.0, 206.0, at.distance_to(Vector2(-130, 90)) + ragged)
	wood *= maxf(cleared, smoothstep(0.0, -20.0, east))
	# Alders and willows along the water, in groups.
	var by_water: float = smoothstep(26.0, 14.0, absf(z - _rotbach[clampi(roundi(x + HALF), 0, RES - 1)])) * smoothstep(-0.05, 0.12, patches)
	by_water = maxf(by_water, smoothstep(66.0, 52.0, east) * smoothstep(20.0, 34.0, east) * smoothstep(0.06, 0.2, patches))
	# The path goes through a spruce wood before it leaves the valley.
	var spruces: float = smoothstep(150.0, 205.0, x + patches * 70.0) * smoothstep(30.0, 52.0, z) * smoothstep(330.0, 280.0, z + patches * 60.0) \
			* smoothstep(-0.42, -0.30, patches)
	# From the lookout one sees down to the hamlet: a strip that storms and axes have opened, wider further down.
	var on_strip: float = (at - LOOKOUT).dot(VIEW_DOWN)
	var beside: float = absf((at - LOOKOUT).cross(VIEW_DOWN))
	var view: float = smoothstep(16.0, 34.0, at.distance_to(LOOKOUT))
	if on_strip > 0.0 and on_strip < VIEW_LONG:
		view = minf(view, smoothstep(12.0 + on_strip * 0.22, 26.0 + on_strip * 0.34, beside))
	# The path behind the inn ends at open water.
	view *= smoothstep(16.0, 34.0, at.distance_to(RIVER_SPOT))
	return clampf(maxf(maxf(wood, by_water), spruces) * view, 0.0, 1.0)


## At more than 900 metres spruce and fir stand among the beeches, in groups.
func leaf_wood_at(x: float, z: float, height: float) -> float:
	return super(x, z, height) * lerpf(0.22, 1.0, smoothstep(-0.22, 0.26, _groves.get_noise_2d(x * 1.7 - 300.0, z * 1.7)))


## Along the river single alders and willows. In the meadows hardly a tree that nobody has planted.
func lone_tree_chance(x: float, z: float) -> float:
	return 0.012 if x - _waldemme[clampi(roundi(z + HALF), 0, RES - 1)] < 70.0 else 0.0012


func planted_trees() -> Array[Array]:
	return hamlet.trees


func has_reeds() -> bool:
	return false


func places() -> Dictionary:
	var trail: PackedVector2Array = trails.trail
	return {"Arrival": Vector2(-324, -424), "Rotbach bridge": trails.bridges[0][0] - trails.bridges[0][1] * 12.0 if not trails.bridges.is_empty() else Vector2.ZERO,
		"Hamlet": Vector2(-206, 40), "Forest path": trail[int(trail.size() * 0.66)], "Gold washer": Vector2(180, 80), "Lookout": Vector2(120, 420), "Way to the pass": trail[-30]}


func air() -> Dictionary:
	# Here the floor of the valley lies at 920 metres, and fog lies on it.
	var values: Dictionary = super()
	values.fog_lift = 520.0
	return values


func _prepare() -> void:
	zero = MIDDLE
	_groves.seed = 1478
	_groves.frequency = 0.011
	super()
	_waldemme = _along("Waldemme", 1)
	_rotbach = _along("Rotbach", 0)
	for k: int in RES:
		_levels.append(shores.level_near(_waldemme[k], k - HALF))
	hamlet = WaldemmePlan.new()
	hamlet.level_plots(_wild_height)


func _lay_farmland(grader: WayGrader) -> void:
	FarmRule.new(self).lay(STRIPS_ALONG, grader)


## For each metre along one axis: where the river is on the other one.
func _along(river_name: String, axis: int) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	found.resize(RES)
	for river: Rivers in shores.rivers:
		if river.name != river_name:
			continue
		for i: int in river.points.size() - 1:
			var a: Vector2 = from_swiss(river.points[i])
			var b: Vector2 = from_swiss(river.points[i + 1])
			var from: int = clampi(ceili(minf(a[axis], b[axis]) + HALF), 0, RES)
			for k: int in range(from, clampi(floori(maxf(a[axis], b[axis]) + HALF) + 1, 0, RES)):
				found[k] = lerpf(a[1 - axis], b[1 - axis], clampf((k - HALF - a[axis]) / (b[axis] - a[axis] + 0.0001), 0.0, 1.0))
	# Beyond its mouth or source the last value goes on.
	var last: float = 0.0
	for k: int in RES:
		last = found[k] if found[k] != 0.0 else last
		found[k] = last
	for k: int in range(RES - 1, -1, -1):
		last = found[k] if found[k] != 0.0 else last
		found[k] = last
	return found
