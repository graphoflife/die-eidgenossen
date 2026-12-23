class_name HorseMuscles
extends RefCounted
## Melts the legs of the horse into its body. Barrel and legs are drawn as
## bodies of their own; here both skins are pulled onto one smooth form, and
## each corner learns how far it follows the leg. So nothing creases where they
## meet, and the skin stretches when a leg swings. Measures in centimetres, x >= 0.

## How softly the forms run into each other.
const SOFT_HIND: float = 11.0
const SOFT_FRONT: float = 9.0
## Skin further away than this from the smooth form stays hidden inside.
const REACH: float = 13.0
## The skin of a leg reaches further: it alone covers the back of the thigh.
const REACH_LEG: float = 28.0
## Where both skins lie on the same form, one of them lies this much deeper.
const UNDER: float = 0.5
## [from, to, thickness there and there, how flat sideways]
const HIND: Array[Array] = [
	[Vector3(12.5, 117, 57), Vector3(14.5, 101, 48), 19.0, 18.5, 0.60],       # thigh
	[Vector3(14.5, 101, 48), Vector3(15.0, 87, 42), 18.5, 13.0, 0.60],        # to the stifle
	[Vector3(15.0, 87, 42), Vector3(14.0, 73, 55), 13.0, 9.6, 0.66],          # gaskin
	[Vector3(14.0, 73, 55), Vector3(12.8, 57, 69), 9.6, 5.6, 0.74],
	[Vector3(12.0, 119, 68), Vector3(13.0, 97, 67), 13.0, 11.5, 0.76],        # buttock
	[Vector3(13.0, 97, 67), Vector3(13.4, 74, 60), 11.5, 6.0, 0.76],
	[Vector3(13.2, 74, 60), Vector3(12.8, 59, 70), 6.0, 4.4, 0.80],
	[Vector3(14.5, 90, 37), Vector3(16.0, 100, 20), 8.0, 4.0, 0.80],          # fold of the flank
]
const FRONT: Array[Array] = [
	[Vector3(11.0, 110, -46), Vector3(13.0, 95, -42), 15.0, 13.5, 0.62],      # shoulder
	[Vector3(13.0, 95, -42), Vector3(13.4, 80, -34.5), 13.5, 9.8, 0.66],      # upper arm
	[Vector3(13.4, 80, -34.5), Vector3(12.6, 62, -36.5), 9.8, 6.6, 0.74],     # forearm
	[Vector3(12.6, 62, -36.5), Vector3(12.0, 45, -38.5), 6.6, 4.8, 0.80],
]

var skin := BodySkin.new()
var bulge := Callable()

var _places: Array[Vector3] = []
var _hip: Array[Vector3] = []
var _knee: Array[Vector3] = []
var _low: Array[Vector3] = []


func _init(plan: BeastPlan) -> void:
	skin.rings = plan.rings
	skin.square = plan.square
	skin.unit = 1.0
	bulge = plan.bulge
	for i: int in 41:
		_places.append(skin.middle(i * 0.25))
	_hip = [plan.front[0], plan.hind[0]]
	_knee = [plan.front[1], plan.hind[1]]
	_low = [plan.front[2], plan.hind[2]]


## ring: place on the barrel, -1 = a corner of a leg.
func melt(c: AnimalSketch.SkinPoint, ring: float, on_front_leg: bool = false) -> void:
	var side: float = -1.0 if c.at.x < 0.0 else 1.0
	var at: Vector3 = c.at * 100.0 * Vector3(side, 1, 1)
	var front: bool = on_front_leg if ring < 0.0 else at.z < 0.0
	var own: float = c.share
	if ring < 0.0 and own > 2.0:
		return
	var out: Vector3
	if ring >= 0.0:
		var middle: Vector3 = skin.middle(ring)
		out = (at - middle).normalized()
	else:
		out = _away_from_bone(at, front)
	var most: float = REACH if ring >= 0.0 else REACH_LEG
	if form(at, front) < 0.0:
		var near: float = 0.0
		var far: float = 0.0
		while far < most and form(at + out * far, front) < 0.0:
			near = far
			far += 0.8
		if form(at + out * far, front) >= 0.0:
			for i: int in 7:
				var half: float = (near + far) * 0.5
				if form(at + out * half, front) < 0.0:
					near = half
				else:
					far = half
			at += out * far * (1.0 if ring >= 0.0 else smoothstep(2.0, 1.3, own))
	# Both skins get the normal of the smooth form.
	var known: float = smoothstep(16.0, 8.0, _legs(at, front)) if ring >= 0.0 else smoothstep(1.9, 1.4, own)
	if known > 0.0:
		var slope := Vector3(form(at + Vector3(0.5, 0, 0), front) - form(at - Vector3(0.5, 0, 0), front), form(at + Vector3(0, 0.5, 0), front) - form(at - Vector3(0, 0.5, 0), front),
				form(at + Vector3(0, 0, 0.5), front) - form(at - Vector3(0, 0, 0.5), front))
		c.normal = slope.normalized() * Vector3(side, 1, 1) * known
	var follows: float = _follows(at, front, 0.0 if ring >= 0.0 else smoothstep(0.8, 1.4, own))
	var lead: float = _legs(at, front) - _barrel(at)
	if ring < 0.0:
		at -= out * UNDER * smoothstep(-1.0, 4.0, lead)
	else:
		at -= out * UNDER * smoothstep(1.0, -4.0, lead)
	c.at = at * Vector3(side, 1, 1) * 0.01
	if ring < 0.0:
		var leg_only: float = smoothstep(1.5, 2.0, own)
		c.share = lerpf(follows, own, leg_only)
		# Hair lies the same way as on the barrel.
		c.uv = Vector2(-at.y, at.z).lerp(c.uv * 100.0, leg_only) * 0.01
	elif follows > 0.001:
		c.part = AnimalSketch.FRONT_LEG if front else AnimalSketch.HIND_LEG
		c.share = follows


## Below zero inside of barrel and legs together.
func form(at: Vector3, front: bool) -> float:
	var a: float = _barrel(at)
	var b: float = _legs(at, front)
	var soft: float = SOFT_FRONT if front else SOFT_HIND
	var h: float = maxf(soft - absf(a - b), 0.0) / soft
	return minf(a, b) - h * h * soft * 0.25


func _barrel(at: Vector3) -> float:
	var ring: float = 0.0
	for i: int in _places.size() - 1:
		var way: Vector3 = _places[i + 1] - _places[i]
		var t: float = (at - _places[i]).dot(way) / way.length_squared()
		ring = (i + clampf(t, 0.0, 1.0)) * 0.25
		if t < 1.0:
			break
	var middle: Vector3 = skin.middle(ring)
	var axis: Vector3 = (skin.middle(ring + 0.05) - skin.middle(maxf(ring - 0.05, 0.0))).normalized()
	var off: Vector3 = at - middle
	var up: float = off.dot(Vector3(0, -axis.z, axis.y))
	var behind: float = absf(off.dot(axis))
	var flat: float = Vector2(off.x, up).length()
	if flat < 0.01:
		return -skin._value(ring, 2)
	var c: float = up / flat
	var wide: float = maxf(skin._value(ring, 3), 0.5) * (1.0 + skin._value(ring, 5) * c * 0.5)
	var share: float = pow(pow(absf(off.x) / wide, skin.square) + pow(absf(up) / maxf(skin._value(ring, 2), 0.5), skin.square), 1.0 / skin.square)
	var far: float = flat * (1.0 - 1.0 / share) - float(bulge.call(at, ring))
	return far if behind < 0.05 else Vector2(maxf(far, 0.0), behind).length()


func _legs(at: Vector3, front: bool) -> float:
	const SOFT: float = 5.0
	var sum: float = INF
	for muscle: Array in (FRONT if front else HIND):
		var from: Vector3 = muscle[0]
		var way: Vector3 = (muscle[1] as Vector3) - from
		var t: float = clampf((at - from).dot(way) / way.length_squared(), 0.0, 1.0)
		var off: Vector3 = at - from - way * t
		var flat: float = muscle[4]
		var long: float = off.length()
		off.x /= flat
		var thick: float = lerpf(muscle[2], muscle[3], t)
		# Stretched to a ball and measured back.
		var stretched: float = off.length()
		var far: float = (stretched - thick) * (long / stretched if stretched > 0.01 else flat)
		var h: float = maxf(SOFT - absf(sum - far), 0.0) / SOFT if sum < INF else 0.0
		sum = minf(sum, far) - h * h * SOFT * 0.25
	return sum


## Position along the bones, by the place alone, so that both skins move as
## one: 0 = stays with the barrel, 1 = knee or elbow, 2 = the joint below.
## leg: 1 = surely skin of the leg, so it goes along wherever it lies.
func _follows(at: Vector3, front: bool, leg: float) -> float:
	var i: int = 0 if front else 1
	var top: float = _hip[i].y + (6.0 if front else 9.0)
	var knee: float = _knee[i].y
	var down: float = clampf((top - at.y) / (top - knee), 0.0, 1.0) + clampf((knee - at.y) / (knee - _low[i].y), 0.0, 1.0)
	# Fades out towards belly and breast, and towards the middle of the body.
	var near: float = smoothstep(24.0, 8.0, absf(at.z + 41.0)) if front else smoothstep(17.0, 40.0, at.z)
	return lerpf(minf(down, 1.0) * near * smoothstep(1.0, 9.0, at.x), down, leg)


func _away_from_bone(at: Vector3, front: bool) -> Vector3:
	var best := Vector3.RIGHT
	var least: float = INF
	var muscles: Array[Array] = FRONT if front else HIND
	for i: int in 4:
		var from: Vector3 = muscles[i][0]
		var way: Vector3 = (muscles[i][1] as Vector3) - from
		var off: Vector3 = at - from - way * clampf((at - from).dot(way) / way.length_squared(), 0.0, 1.0)
		if off.length() < least:
			least = off.length()
			best = off
	# Level, or the lines cross behind the bent stifle.
	best.y *= 0.15
	return best.normalized() if best.length() > 0.01 else Vector3.RIGHT
