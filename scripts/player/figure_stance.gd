class_name FigureStance
extends RefCounted
## How this person stands when nothing happens: the weight on one leg, the other knee
## loose, the hands somewhere. Everybody has a favourite way, and it ends at once when
## the person moves. FigureMotion shifts the pelvis, FigureFeet asks where the feet stand.

enum Hands {LOOSE, ON_HILT, ON_HIP, FOLDED}

## Seconds until the hands have found their place, and until they are free again.
const ARRIVES: float = 0.9
const LEAVES: float = 0.28
## In a storm nobody stands about like that, m/s.
const STORM := Vector2(6.0, 9.0)
## The free foot: this much further ahead and to the side than the other, metres; its toes point out, radians.
const FREE_FOOT := Vector2(0.080, 0.028)
const TOES_OUT := Vector2(0.17, 0.40)

## The leg that carries: -1 left, 1 right.
var carrying: float = 1.0
var hands: Hands = Hands.LOOSE

## Under a skirt the feet stay together.
var _aside: float = FREE_FOOT.y
var _own: float = 0.0
var _set_in: float = 0.0


func _init(random_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed * 7919 + 13
	carrying = 1.0 if rng.randf() < 0.6 else -1.0
	_own = rng.randf()


## Chosen by what the person wears and by chance.
func choose(armed: bool, long_skirt: bool, free_hands: bool) -> void:
	_aside = 0.0 if long_skirt else FREE_FOOT.y
	hands = Hands.LOOSE
	if not free_hands:
		return
	if armed:
		hands = Hands.ON_HILT
		carrying = 1.0
	elif long_skirt:
		hands = Hands.FOLDED if _own < 0.45 else (Hands.ON_HIP if _own < 0.65 else Hands.LOOSE)
	else:
		hands = Hands.ON_HIP if _own < 0.35 else Hands.LOOSE


## Which leg carries now and how much, -1 to 1. Now and then both do for a while.
func weight(time: float) -> float:
	return carrying * lerpf(0.30, 1.0, smoothstep(-0.92, -0.55, sin(time * 0.21 + _own * 6.0)))


func foot(side: float, wide: float) -> Vector3:
	return Vector3(side * wide, 0.0, 0.045) if side == carrying else Vector3(side * (wide + _aside), 0.0, 0.045 - FREE_FOOT.x)


func toes(side: float) -> float:
	return -side * (TOES_OUT.x if side == carrying else TOES_OUT.y)


## Lays the hands where they rest. calm: 0-1, how much the person only stands.
func rest_hands(m: FigureMotion, by: FigureHands, calm: float, delta: float) -> void:
	calm *= 1.0 - smoothstep(STORM.x, STORM.y, m.wind.length())
	_set_in = move_toward(_set_in, 1.0 if calm > 0.8 else 0.0, delta / (ARRIVES if calm > 0.8 else LEAVES))
	if _set_in <= 0.0 or hands == Hands.LOOSE:
		return
	var share: float = smoothstep(0.0, 1.0, _set_in)
	var hips: Transform3D = m.pelvis
	var breath: float = 0.004 * sin(m.time * 1.45)
	match hands:
		Hands.ON_HILT:
			by.lay(0, hips * Vector3(-0.200, 0.185 + breath, -0.135), Vector3(-0.80, -0.60, 0.85), share, Vector3(0.10, -0.45, -1.0), Vector3(0.35, -1.0, 0.20), 0.95)
		Hands.ON_HIP:
			var i: int = 0 if carrying < 0.0 else 1
			var side: float = signf(carrying)
			by.lay(i, hips * Vector3(side * 0.146, 0.040 + breath, -0.050), Vector3(side, -0.35, 0.70), share, Vector3(-side * 0.20, -0.60, -1.0), Vector3(-side, -0.25, 0.1), 0.55)
		Hands.FOLDED:
			for i: int in 2:
				var side: float = -1.0 if i == 0 else 1.0
				by.lay(i, hips * Vector3(side * 0.030, 0.050 + 0.018 * side + breath, -0.185 - 0.012 * side), Vector3(side, -0.75, 0.55), share, Vector3(-side, -0.38, -0.25), Vector3(0.0, -0.25, 1.0), 0.50)
