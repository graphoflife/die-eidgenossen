class_name BirdPlan
extends RefCounted
## Measures and plumage of one bird, standing. All in centimetres; it looks
## towards -z, its toes are at z = 0.

## Side view from the root of the tail to the root of the bill, see BodySkin.
var rings: Array = []
var feathers: float = 26.0
var feather_body: float = 0.52
var feather_head: float = 0.22
## How far the body rises towards the breast, radians.
var posture: float = 0.5
## Joints as ring positions.
var neck_ring: float = 4.0
var skull_ring: float = 7.0
## Part of a nod that bends the neck; the skull does the rest.
var neck_bends: float = 0.5

var eye_ring: float = 8.5
var eye_angle: float = 1.2
var eye_size: float = 0.27
var iris := Color(0.03, 0.018, 0.01)
var pupil: float = 0.55

## Pieces from the face forwards: forwards, up, half width, half height.
var bill_above: Array = []
var bill_below: Array = []
var bill_color := Color(0.1, 0.08, 0.07)
var bill_tip := Color(0.03, 0.025, 0.025)

## Joints of the right leg.
var hip := Vector3(0.7, 4.0, 0.2)
var knee := Vector3(0.9, 3.2, -0.7)
var heel := Vector3(0.75, 1.9, 0.75)
var foot := Vector3(0.75, 0.12, 0.0)
var thigh: float = 0.6
var shank: float = 0.13
var toe: float = 1.3
var webbed: bool = false
## Feathers down to the toes, as on an eagle.
var boots: bool = false
var leg_color := Color(0.35, 0.2, 0.13)
var claw_color := Color(0.08, 0.06, 0.05)
var trousers := Color(0.4, 0.33, 0.25)
## Where the feet are in flight, from the hip: up, back.
var air_foot := Vector2(-0.8, 1.2)
var air_toes: float = 1.2
## Way of one full stride while walking.
var stride: float = 6.0

var tail_at := Vector2(3.4, 3.95)           ## z, y
var tail_length: float = 5.5
var tail_wide: float = 1.0                  ## of one feather
var tail_pairs: int = 6
var tail_fork: float = 0.03                 ## outer feathers longer, negative = shorter
var tail_closed: float = 0.035              ## angle between two feathers
var tail_open: float = 0.16
var tail_lift: float = 0.0                  ## above the line of the body
var tail_fan: float = 0.25                  ## how open it is while flying
var tail_upright: bool = false              ## like a hen
var sickles: float = 0.0                    ## long curved feathers of a cock

var shoulder := Vector3(1.4, 6.2, -1.6)
var arm: float = 4.0
var hand: float = 7.5                       ## to the tip of the wing
var chord: float = 4.8
var wrist_forward: float = 0.9
var tip_angle: float = 0.45                 ## of the outermost feather: 0 = straight out
var tip_round: float = 0.05                 ## how much shorter the outermost feathers are
var primaries: int = 9
var secondaries: int = 9
var fingers: float = 0.0                    ## gaps between the outer feathers
## Folded wing: bend and tip (z, y), and how high it is.
var wrist_at := Vector2(-2.0, 5.4)
var tip_at := Vector2(5.0, 3.9)
var wing_high: float = 2.6
## Upper edge of the folded wing, angle from the middle of the back.
var wing_top: float = 0.30
## Half distance of the two wing tips over the tail.
var tips_apart: float = 0.5
var rise: float = 0.1

## More uniforms of animal.gdshader: sheen, underside of the wings.
var look: Dictionary = {}

## (corner, place with x >= 0, ring position, angle from the top)
var coat: Callable
## (corner, 0-1 from the shoulder outwards, 0-1 from the front edge backwards)
var coverts: Callable
## (corner, is it a primary, 0-1 from the body outwards, 0-1 along, -1 to 1 across)
var quills: Callable
## (corner, 0 = middle to 1 = outermost, 0-1 along, -1 to 1 across)
var tail: Callable
## (sketch, skin, simple): combs, crests and the like.
var extras: Callable


## 1 inside a soft spot around a place, 0 outside.
static func spot(place: Vector3, middle: Vector3, size: Vector3, soft: float = 0.35) -> float:
	return 1.0 - smoothstep(1.0 - soft, 1.0 + soft, ((place - middle) / size).length())


## Every measure multiplied.
func scale_by(factor: float) -> void:
	for ring: Array in rings:
		for i: int in 4:
			ring[i] *= factor
	for piece: Array in bill_above + bill_below:
		for i: int in 4:
			piece[i] *= factor
	for key: StringName in [&"feather_body", &"feather_head", &"eye_size", &"hip", &"knee", &"heel", &"foot", &"thigh", &"shank", &"toe", &"air_foot", &"stride", &"tail_at",
			&"tail_length", &"tail_wide", &"shoulder", &"arm", &"hand", &"chord", &"wrist_forward", &"wrist_at", &"tip_at", &"wing_high", &"tips_apart"]:
		set(key, get(key) * factor)


## The body turns around the hip, the head goes along but stays level.
func tip_over(angle: float) -> void:
	var around := Vector2(hip.z, hip.y)
	var move := func(at: Vector2) -> Vector2: return around + (at - around).rotated(-angle)
	var neck: Array = rings[int(neck_ring)]
	var before := Vector2(neck[0], neck[1])
	var shift: Vector2 = move.call(before) - before
	for ring: Array in rings:
		var at := Vector2(ring[0], ring[1])
		at = (move.call(at) as Vector2).lerp(at + shift, clampf(ring[4] * 1.5, 0.0, 1.0))
		ring[0] = at.x
		ring[1] = at.y
	wrist_at = move.call(wrist_at)
	tip_at = move.call(tip_at)
	tail_at = move.call(tail_at)
	var joint: Vector2 = move.call(Vector2(shoulder.z, shoulder.y))
	shoulder = Vector3(shoulder.x, joint.y, joint.x)
	posture += angle


## Fuller breast and shorter neck: the head sinks between the shoulders.
func breast_out(fuller: float, neck_down: float, neck_back: float = 0.0) -> void:
	for i: int in rings.size():
		var ring: Array = rings[i]
		var front: float = smoothstep(neck_ring - 2.6, neck_ring - 0.9, i) * smoothstep(neck_ring + 2.0, neck_ring + 0.3, i)
		ring[1] -= ring[2] * (fuller - 1.0) * front * 0.7
		ring[2] *= lerpf(1.0, fuller, front)
		ring[3] *= lerpf(1.0, fuller, front)
		var up: float = clampf(ring[4], 0.0, 1.0)
		ring[1] -= neck_down * up
		ring[0] += neck_back * up


## Thicker or slimmer body and head.
func fill_out(body: float, head: float) -> void:
	for ring: Array in rings:
		var factor: float = lerpf(body, head, clampf(ring[4], 0.0, 1.0))
		ring[2] *= factor
		ring[3] *= factor


## The trunk and head stand higher or lower on their legs.
func raise(high: float) -> void:
	for ring: Array in rings:
		ring[1] += high
	hip.y += high
	knee.y += high * 0.7
	heel.y += high * 0.45
	shoulder.y += high
	wrist_at.y += high
	tip_at.y += high
	tail_at.y += high


func bill(factor: float, thick: float = 1.0) -> void:
	for piece: Array in bill_above + bill_below:
		piece[0] *= factor if piece[0] > 0.0 else 1.0
		for i: int in range(1, 4):
			piece[i] *= thick


static func paint(corner: AnimalSketch.SkinPoint, color: Color, second: Color, amount: float, kind: int, gloss: float = -1.0) -> void:
	corner.base = color
	corner.second = second
	corner.amount = amount
	corner.kind = kind
	if gloss >= 0.0:
		corner.gloss = gloss
