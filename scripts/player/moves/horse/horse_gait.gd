class_name HorseGait
extends RefCounted
## The four gaits as numbers for the legs: how long a stride is, which share
## of it a hoof stands on the ground, when each hoof lands, how the back moves.

enum Kind {WALK, TROT, CANTER, GALLOP}

## Speeds, m/s: usual one, and where the next gait begins.
const SPEED: Array[float] = [1.6, 3.6, 6.4, 10.5]
const UP_FROM: Array[float] = [2.3, 4.7, 8.2, INF]
const STRIDE: Array[float] = [1.60, 2.35, 3.40, 5.00]
const STANCE: Array[float] = [0.62, 0.44, 0.33, 0.24]
const HIGH: Array[float] = [0.13, 0.19, 0.20, 0.22]
## Share of the stride at which each hoof lands: front left, front right, hind
## left, hind right. Canter and gallop on the right hand; mirrored to the left.
const LANDS: Array[Vector4] = [Vector4(0.25, 0.75, 0.0, 0.5), Vector4(0.5, 0.0, 0.0, 0.5), Vector4(0.30, 0.58, 0.0, 0.30), Vector4(0.42, 0.53, 0.0, 0.10)]
## Up and down of the back in metres, how often per stride; rocking in radians.
const BOB: Array[float] = [0.012, 0.042, 0.050, 0.062]
const BOBS: Array[float] = [2.0, 2.0, 1.0, 1.0]
const ROCK: Array[float] = [0.008, 0.008, 0.062, 0.085]
const NOD: Array[float] = [0.055, 0.015, 0.075, 0.110]

var kind: Kind = Kind.WALK
var lead: float = 1.0
var stride: float = STRIDE[0]
var stance: float = STANCE[0]
var high: float = HIGH[0]
var bob: float = BOB[0]
var rock: float = 0.0
var nod: float = 0.0
## As the shader wants it: 1 minus the landing.
var order := Vector4(0.75, 0.25, 0.0, 0.5)


func choose(speed: float) -> void:
	while kind < Kind.GALLOP and speed > UP_FROM[kind]:
		kind = (kind + 1) as Kind
	while kind > Kind.WALK and speed < UP_FROM[kind - 1] * 0.86:
		kind = (kind - 1) as Kind


func advance(delta: float, speed: float, turning: float) -> void:
	choose(speed)
	if absf(turning) > 0.25:
		lead = -signf(turning)
	var blend: float = 1.0 - exp(-5.0 * delta)
	stride = lerpf(stride, STRIDE[kind] * clampf(lerpf(1.0, speed / SPEED[kind], 0.45), 0.62, 1.25), blend)
	stance = lerpf(stance, STANCE[kind], blend)
	high = lerpf(high, HIGH[kind], blend)
	bob = lerpf(bob, BOB[kind], blend)
	rock = lerpf(rock, ROCK[kind], blend)
	nod = lerpf(nod, NOD[kind], blend)
	var lands: Vector4 = LANDS[kind]
	if lead < 0.0 and kind >= Kind.CANTER:
		lands = Vector4(lands.y, lands.x, lands.w, lands.z)
	for i: int in 4:
		var goal: float = fposmod(1.0 - lands[i], 1.0)
		var way: float = fposmod(goal - order[i] + 0.5, 1.0) - 0.5
		order[i] = fposmod(order[i] + way * blend, 1.0)
