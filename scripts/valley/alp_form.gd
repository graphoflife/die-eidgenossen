class_name AlpForm
extends RefCounted
## The form of the mountains around the valley. A crest runs over a few summits and the gaps
## between them; from every summit ridges come down into the valley and to the outside.
## The land falls away from the nearest of these lines: so there are faces, gullies and
## sharp edges as in the Alps. Below stand meadows and scree that climb up between the ridges.
## Built once, afterwards only arithmetic, for any thread.

## steep = metres down for each metre from a ridge; round = width of the back of a ridge;
## meadow = share of the height that grass and scree climb; taller; bands = how strong the
## ledges in the rock are, band = metres between them; rough = height of the small ribs;
## twigs = side ridges of each ridge; back = how much further behind than the plain walls the crest
## runs; cone = the foot rises like this from the level ground, by the distance and by its square.
const LOOKS: Dictionary[StringName, Dictionary] = {
	# Pale limestone over alps: broad walls with green bands.
	&"lime": {back = 1.25, cone = Vector2(0.34, 0.0052), steep = 1.40, round = 7.0, meadow = 0.58, taller = 1.05, bands = 0.92, band = 33.0, rough = 3.5, twigs = 1, air = 0.5, turf = 0.20,
			rock = {rock_tint = Vector3(0.76, 0.86, 1.02), rock_layers = 0.35, alpine = 1.0, alps = Vector4(215.0, 0.6, 0.45, 0.45), snow_reach = 105.0}},
	# Green mountains to the top, rock only where the ridges break off.
	&"green": {back = 1.4, cone = Vector2(0.33, 0.0026), steep = 0.80, round = 15.0, meadow = 0.62, taller = 0.90, bands = 0.30, band = 40.0, rough = 2.5, twigs = 0, air = 0.5, turf = 0.33,
			rock = {rock_tint = Vector3(0.86, 0.93, 1.0), rock_layers = 0.4, alpine = 1.0, alps = Vector4(260.0, 0.4, 0.10, 0.35), snow_reach = 105.0}},
	# High mountains: dark gneiss, gullies and fields full of snow.
	&"high": {back = 1.2, cone = Vector2(0.38, 0.0085), steep = 1.55, round = 1.0, meadow = 0.30, taller = 1.22, bands = 0.15, band = 38.0, rough = 13.0, twigs = 3, air = 0.55, turf = 0.0,
			rock = {rock_tint = Vector3(0.40, 0.49, 0.65), rock_layers = 0.0, alpine = 1.0, alps = Vector4(78.0, 2.0, 0.8, 0.45)}},
}
## The crest from the west over the north to the east: [direction from the middle in degrees, height, is it a
## summit]. Lower gaps lie between. At -80 the saddle, which has its own form.
const CREST: Array[Array] = [[-163.0, 40.0, false], [-150.0, 122.0, true], [-141.0, 104.0, false], [-125.0, 214.0, true], [-116.0, 158.0, false], [-104.0, 252.0, true], [-93.0, 168.0, false], [-86.0, 134.0, false],
	[-80.0, 126.0, false], [-69.0, 126.0, false], [-54.0, 238.0, true], [-46.0, 164.0, false], [-38.0, 204.0, true], [-30.0, 128.0, false], [-18.0, 152.0, true], [-4.0, 92.0, false], [9.0, 112.0, true], [22.0, 70.0, false], [34.0, 74.0, true], [47.0, 40.0, false]]
## Shares of the way down a ridge, and of the height left there.
const DOWN: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.16, 0.83), Vector2(0.38, 0.60), Vector2(0.66, 0.30), Vector2(1.0, 0.03)]
## The ridges to the outside end so low.
const OUTER_FOOT: float = -150.0
const OUTER_LONG: float = 240.0
## Lines are looked up by direction, in sectors of so many degrees.
const SECTOR: float = 4.0

var look: Dictionary
var _ridges: FastNoiseLite
var _soft: FastNoiseLite
var _middle: Vector2
## For each sector the lines that matter there: from, to (x, height, z).
var _lines: Array[PackedVector3Array] = []


## crest_at(direction in degrees) = [where the level ground ends there, where the crest runs], metres from the middle.
func _init(id: StringName, ridges: FastNoiseLite, soft: FastNoiseLite, middle: Vector2, crest_at: Callable) -> void:
	look = LOOKS[id]
	_ridges = ridges
	_soft = soft
	_middle = middle
	for i: int in int(360.0 / SECTOR):
		_lines.append(PackedVector3Array())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1291
	var before := Vector3.INF
	for node: Array in CREST:
		var ends: Vector2 = crest_at.call(node[0])
		var tall: float = float(node[1]) * lerpf(1.0, look.taller, smoothstep(80.0, 140.0, node[1]))
		var top: Vector3 = _spot(node[0], ends.y + rng.randf_range(-10.0, 10.0), tall)
		if before != Vector3.INF:
			# A crest never runs straight: one more point between, a little lower and aside.
			var half: Vector3 = before.lerp(top, rng.randf_range(0.42, 0.58))
			half += Vector3(rng.randf_range(-9.0, 9.0), -absf(before.y - top.y) * rng.randf_range(0.0, 0.14), rng.randf_range(-9.0, 9.0))
			_add(before, half)
			_add(half, top)
		before = top
		if node[2]:
			_ridge(top, node[0], ends.y, ends.x + 22.0, 0.0, rng, look.twigs)
			_ridge(top, node[0], ends.y, ends.y + OUTER_LONG, OUTER_FOOT, rng, 1)
		else:
			# From the gaps only short ribs, to the outside.
			_ridge(top, node[0], ends.y, ends.y + OUTER_LONG * 0.8, OUTER_FOOT, rng, 0)


func _spot(degrees: float, far: float, high: float) -> Vector3:
	var at: Vector2 = _middle + Vector2.from_angle(deg_to_rad(degrees)) * far
	return Vector3(at.x, high, at.y)


## From a summit down to `to` metres from the middle, with side ridges.
func _ridge(top: Vector3, degrees: float, from: float, to: float, foot: float, rng: RandomNumberGenerator, twigs: int) -> void:
	var turn: float = rng.randf_range(-7.0, 7.0)
	var last: Vector3 = top
	for i: int in range(1, DOWN.size()):
		var share: Vector2 = DOWN[i]
		var next: Vector3 = _spot(degrees + turn * share.x + rng.randf_range(-1.6, 1.6), lerpf(from, to, share.x), lerpf(foot, top.y, share.y))
		_add(last, next)
		if i <= twigs + 1 and i > 1:
			for side: float in [-1.0, 1.0]:
				var out: float = side * rng.randf_range(7.0, 11.0)
				var end: Vector3 = _spot(degrees + turn * share.x + out, lerpf(from, to, minf(share.x + 0.42, 1.0)), last.y * 0.34 + foot * 0.5)
				var knee: Vector3 = last.lerp(end, 0.5) + Vector3(0, (last.y - end.y) * 0.07, 0)
				_add(last, knee)
				_add(knee, end)
		last = next


func _add(a: Vector3, b: Vector3) -> void:
	# Seen from the middle, and as far to both sides as the slopes of the line reach.
	const ASIDE: float = 26.0
	var from: float = rad_to_deg((Vector2(a.x, a.z) - _middle).angle())
	var turn: float = wrapf(rad_to_deg((Vector2(b.x, b.z) - _middle).angle()) - from, -180.0, 180.0)
	var low: int = floori((from + minf(turn, 0.0) - ASIDE) / SECTOR)
	var high: int = floori((from + maxf(turn, 0.0) + ASIDE) / SECTOR)
	for sector: int in range(low, high + 1):
		var there: int = posmod(sector, _lines.size())
		_lines[there].append(a)
		_lines[there].append(b)


## Height at `out` metres from the foot of the wall. wall = [height, metres to the crest, level metres
## on top, how rough]; ground = height of the land there without mountains, low = of the land outside.
func height(at: Vector2, out: float, ground: float, wall: Array, low: float) -> float:
	var shoulder: float = _shoulder(at, out, ground, wall, low)
	# The lines are drawn straight: two sizes of noise bend them.
	var bent := at + Vector2(_soft.get_noise_2d(at.x * 3.2, at.y * 3.2), _soft.get_noise_2d(at.x * 3.2 + 900.0, at.y * 3.2)) * 26.0
	bent += Vector2(_soft.get_noise_2d(at.x * 11.0, at.y * 11.0), _soft.get_noise_2d(at.x * 11.0, at.y * 11.0 + 700.0)) * 4.0
	var mass: float = -INF
	var lines: PackedVector3Array = _lines[posmod(floori(rad_to_deg((at - _middle).angle()) / SECTOR), _lines.size())]
	var soft: float = look.round
	for i: int in range(0, lines.size(), 2):
		var a: Vector3 = lines[i]
		var b: Vector3 = lines[i + 1]
		var way := Vector2(b.x - a.x, b.z - a.z)
		var off := Vector2(bent.x - a.x, bent.y - a.z)
		var t: float = clampf(off.dot(way) / way.length_squared(), 0.0, 1.0)
		var away: float = (off - way * t).length()
		mass = maxf(mass, lerpf(a.y, b.y, t) - (sqrt(away * away + soft * soft) - soft) * look.steep)
	# In a hollow curve out of the meadows, never like a wall out of the ground.
	var cone: float = ground + (out * float(look.cone.x) + out * out * float(look.cone.y)) * (1.0 + 0.5 * _soft.get_noise_2d(at.x * 4.0 + 80.0, at.y * 4.0))
	mass = -_most(-mass, -cone, 16.0)
	if mass < shoulder - 30.0:
		return shoulder
	var steep: float = smoothstep(-12.0, 26.0, mass - shoulder)
	# Small ribs down the faces, and ledges across them.
	var along: float = (at - _middle).angle() * 330.0
	mass += (_ridges.get_noise_2d(along * 14.0 + bent.x, (at - _middle).length() * 7.0) - 0.15) * look.rough * 0.45 * steep
	mass += (_ridges.get_noise_2d(bent.x * 8.0 + 300.0, bent.y * 8.0) - 0.15) * look.rough * 0.9 * steep
	mass += _bands(mass, along) * steep
	# Where rock stands on grass, scree fills the corner.
	return _most(mass, shoulder, 14.0)


## The larger of two heights, rounded where they meet.
static func _most(a: float, b: float, soft: float) -> float:
	var near: float = maxf(soft - absf(a - b), 0.0)
	return maxf(a, b) + near * near / (soft * 4.0)


## Meadows and fans between the ridges; low walls are nothing else.
func _shoulder(at: Vector2, out: float, ground: float, wall: Array, low: float) -> float:
	var tall: float = minf(wall[0], lerpf(wall[0], float(wall[0]) * look.meadow, smoothstep(62.0, 110.0, wall[0])))
	var way: float = out / float(wall[1])
	var swell: float = _soft.get_noise_2d(at.x * 6.0, at.y * 6.0)
	var up: float = clampf(way + swell * 0.16 * smoothstep(0.0, 0.25, way), 0.0, 1.0)
	var high: float = lerpf(ground, tall * (1.0 + swell * 0.25), lerpf(pow(up, 1.5), smoothstep(0.0, 1.0, up), 0.45))
	var beyond: float = out - float(wall[1]) - float(wall[2])
	if beyond > 0.0:
		var along: float = (at - _middle).angle() * 330.0
		var rib: float = _ridges.get_noise_2d(along * 12.0, beyond * 2.4)
		var fall: float = clampf(beyond / 150.0 - rib * 0.16 * smoothstep(0.0, 30.0, beyond), 0.0, 1.0)
		var down: float = lerpf(high, low, lerpf(smoothstep(0.0, 1.0, fall), pow(fall, 0.7), 0.55))
		high = down + _bands(down, along) * smoothstep(0.04, 0.2, fall) * smoothstep(1.0, 0.8, fall)
	return high


## Steps in the rock that dip a little along the wall: level where grass or snow can lie.
func _bands(high: float, along: float) -> float:
	var step: float = look.band
	var at: float = (high + along * 0.09 + _soft.get_noise_2d(along * 1.3, high * 0.6) * 34.0) / step
	var within: float = at - floorf(at)
	# Here a band runs on, there the wall is one piece.
	var here: float = smoothstep(-0.30, 0.25, _soft.get_noise_2d(along * 2.6 + 50.0, high * 1.4))
	return (smoothstep(0.24, 0.84, within) - within) * step * float(look.bands) * here
