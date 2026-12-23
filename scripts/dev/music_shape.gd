class_name MusicShape
extends RefCounted
## The land of the music corner in the test world: a small alp with two rock
## faces at different distances, so that one hears two echoes.

const MIDDLE := Vector2(-105.0, 66.0)
## [middle of the foot of the rock, direction it faces, half length, height].
const ROCKS: Array[Array] = [[Vector2(-232, 72), Vector2(1, 0), 58.0, 46.0], [Vector2(-92, 306), Vector2(0, -1), 74.0, 60.0]]
## How far the slope behind a rock runs out, metres.
const BEHIND := Vector2(40.0, 130.0)
## Horizontal depth of the face: small = steep.
const FACE: float = 17.0


static func height(x: float, z: float) -> float:
	var high: float = 0.0
	for rock: Array in ROCKS:
		var from: Vector2 = Vector2(x, z) - (rock[0] as Vector2)
		var ahead: float = from.dot(rock[1])
		var aside: float = from.dot((rock[1] as Vector2).orthogonal())
		if ahead > 20.0 or ahead < -BEHIND.y or absf(aside) > float(rock[2]) + 30.0:
			continue
		# Buttresses and gullies.
		ahead += 3.2 * sin(aside * 0.16 + 1.0) + 1.7 * sin(aside * 0.41)
		var ledges: float = 0.06 * sin(clampf(-ahead / FACE, 0.0, 1.0) * TAU * 2.0)
		var face: float = clampf(-ahead / FACE + ledges, 0.0, 1.0)
		var share: float = smoothstep(0.0, 1.0, face) * smoothstep(-BEHIND.y, -BEHIND.x, ahead) * smoothstep(float(rock[2]) + 28.0, float(rock[2]), absf(aside))
		high = maxf(high, float(rock[3]) * share * (0.88 + 0.12 * sin(aside * 0.07 + 2.0)))
	return high


## 0 where no trees may stand: on the alp, in front of the rocks and on them.
static func woods(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var clear: float = smoothstep(48.0, 66.0, at.distance_to(MIDDLE))
	for rock: Array in ROCKS:
		var foot: Vector2 = rock[0]
		var across: float = absf((at - foot).dot((rock[1] as Vector2).orthogonal()))
		var ahead: float = (at - foot).dot(rock[1])
		clear = minf(clear, maxf(smoothstep(float(rock[2]) - 14.0, float(rock[2]) + 4.0, across), maxf(smoothstep(16.0, 44.0, ahead), smoothstep(-22.0, -34.0, ahead))))
		# A view from the alp to the rock.
		var way: Vector2 = foot - MIDDLE
		var along: float = clampf((at - MIDDLE).dot(way) / way.length_squared(), 0.0, 1.0)
		clear = minf(clear, smoothstep(24.0, 40.0, at.distance_to(MIDDLE + way * along)))
	return clear
