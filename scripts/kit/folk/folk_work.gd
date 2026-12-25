class_name FolkWork
extends RefCounted
## Movements of people at work, as given poses: kneading, hammering, washing, hanging up,
## weeding, standing about. All feet stand still; time in seconds.

const HAMMER_BEAT: float = 1.15
const HAMMERED_HEIGHT: float = 0.86


static func moves(act: String) -> bool:
	return act in ["knead", "hammer", "wash", "hang", "weed"]


static func pose(act: String, it: GivenPose, time: float) -> void:
	it.plain()
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		it.ankles[i] = Vector3(side * 0.12, FigureFeet.ANKLE, 0.05 * side)
		it.elbows[i] = Vector3(side, -0.6, 0.4)
	match act:
		"knead":
			var push: float = sin(time * 3.1)
			_lean(it, 12.0 + 4.0 * push, 14.0)
			for i: int in 2:
				var side: float = -1.0 if i == 0 else 1.0
				it.hands[i] = Vector3(side * 0.11, 0.93 - 0.02 * push, -0.46 - 0.07 * push - 0.03 * side * sin(time * 1.55))
			it.closed = 0.5
			it.head = 18.0
		"hammer":
			_hammer(it, time)
		"wash":
			var rub: float = sin(time * 4.2)
			_lean(it, 30.0, 26.0)
			for i: int in 2:
				var side: float = -1.0 if i == 0 else 1.0
				it.hands[i] = Vector3(side * 0.10, 0.66 + 0.03 * side * rub, -0.52 + 0.08 * side * rub)
			it.closed = 0.7
			it.head = 10.0
		"hang":
			# Both hands along the line, one after the other.
			var share: float = fposmod(time * 0.16, 1.0)
			var aside: float = 0.20 * sin(TAU * share)
			_lean(it, 1.0, 2.0)
			it.twist = -aside * 0.6
			for i: int in 2:
				var side: float = -1.0 if i == 0 else 1.0
				it.hands[i] = Vector3(side * 0.13 + aside, 1.34 + 0.05 * sin(time * 2.3 + i * 1.7), -0.38 - 0.02 * sin(time * 3.1 + i))
			it.closed = 0.75
			it.head = -2.0
		"weed":
			var pull: float = smoothstep(0.55, 0.75, fposmod(time * 0.42, 1.0)) * (1.0 - smoothstep(0.85, 1.0, fposmod(time * 0.42, 1.0)))
			_lean(it, 44.0 - 8.0 * pull, 32.0)
			it.hips.y -= 0.10
			it.hands[0] = Vector3(-0.16, 0.42, -0.42)
			it.hands[1] = Vector3(0.14, 0.24 + 0.26 * pull, -0.56 + 0.10 * pull)
			it.closed = 0.6
			it.head = 4.0


## Slowly up, quickly down.
static func _hammer(it: GivenPose, time: float) -> void:
	var beat: float = fposmod(time / HAMMER_BEAT, 1.0)
	# After some blows a short look at the work.
	var rests: bool = int(time / HAMMER_BEAT) % 7 > 4
	var up: float = 0.12 if rests else smoothstep(0.10, 0.62, beat) * (1.0 - smoothstep(0.66, 0.80, beat))
	_lean(it, 13.0 - 5.0 * up, 12.0)
	it.twist = -0.18 * up
	it.hands[0] = Vector3(-0.14, HAMMERED_HEIGHT + 0.06, -0.46)
	it.hands[1] = Vector3(0.20 + 0.06 * up, HAMMERED_HEIGHT + 0.12 + 0.52 * up, -0.38 + 0.20 * up)
	it.closed = 0.95
	it.head = 17.0


static func _lean(it: GivenPose, hips: float, back: float) -> void:
	it.hips = Vector3(0.0, 0.90 - hips * 0.0012, 0.03 + hips * 0.004)
	it.turn = Quaternion(Vector3.RIGHT, -deg_to_rad(hips))
	it.curl = back


## Hammer in the right fist: its place for a pose, in the figure's space.
static func hammer_place(it: GivenPose) -> Transform3D:
	var lift: float = clampf((it.hands[1].y - HAMMERED_HEIGHT - 0.12) / 0.52, 0.0, 1.0)
	return Transform3D(Basis(Vector3.RIGHT, lerpf(-0.12, 1.25, lift)), it.hands[1])
