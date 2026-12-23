class_name BeastPlan
extends RefCounted
## Measures and coat of one four-legged animal, standing. All in centimetres;
## it looks towards -z.

var rings: Array = []                       ## see BodySkin, from the rump to the nose
var square: float = 2.0
var neck_ring: float = 5.0
var skull_ring: float = 9.0
var neck_bends: float = 0.7

## Joints of the right legs: shoulder, elbow, wrist, foot; hip, knee, heel, foot.
var front: Array[Vector3] = []
var hind: Array[Vector3] = []
## Half thickness fore and aft at the joints and halfway between them.
var front_thick: Array = []
var hind_thick: Array = []
## Sideways, as a share of that, at the top and at the bottom.
var leg_flat: Vector2 = Vector2(0.55, 0.9)
var hoof: bool = false
var solid_hoof: bool = false                ## one piece, as the horse has it
var paw: float = 1.5                        ## half width of a paw, or height of a hoof
var paw_long: float = 1.4                   ## of the hind paw, times its width
var claws: float = 0.0
var stride: float = 34.0
var stride_run: float = 90.0

var eye_ring: float = 11.0
var eye_angle: float = 1.0
var eye_size: float = 0.7
var eye_out := Vector3(1.0, 0.15, -0.5)
var iris := Color(0.10, 0.05, 0.02)
var pupil: float = 0.6
var slit: float = 0.0                       ## 1 = upright, -1 = level
var lid := Color(0.03, 0.025, 0.02)

var ear_ring: float = 9.5
var ear_angle: float = 0.6
var ear_way := Vector3(0.4, 1.0, 0.1)       ## to its tip
var ear_long: float = 5.0
var ear_wide: float = 2.6
var ear_round: float = 0.0                  ## 0 = pointed, 1 = round
var ear_front := Vector3(0.45, 0.0, -1.0)   ## where its opening looks
var ear_color := Color.BLACK                ## black = like the coat
var ear_inside := Color(0.42, 0.24, 0.18)
var ear_tip := Color(0, 0, 0, 0)

## From the root backwards: z, y, half thickness.
var tail_points: Array = []
var tail_colors: Array[Color] = []
## Fur or skin of the tail.
var tail_kind: int = AnimalSketch.FUR
var tail_bush: float = 0.0

var nose_color := Color(0.03, 0.025, 0.025)
var nose_size := Vector3(0.9, 0.7, 0.6)
var hoof_color := Color(0.05, 0.042, 0.038)
var fur_long: float = 2.0
var look: Dictionary = {}

## (corner, place with x >= 0, ring position, angle from the top)
var coat: Callable
## (corner, is it a front leg, share 0-4, place)
var leg_coat: Callable
## (place with x >= 0, ring position) -> centimetres outwards
var bulge: Callable
## (sketch, skin, simple)
var extras: Callable


func scale_by(factor: float) -> void:
	for ring: Array in rings:
		for i: int in 4:
			ring[i] *= factor
	for point: Array in tail_points:
		for i: int in 3:
			point[i] *= factor
	for legs: Array in [front, hind]:
		for i: int in legs.size():
			legs[i] *= factor
	for thick: Array in [front_thick, hind_thick]:
		for i: int in thick.size():
			thick[i] *= factor
	for key: StringName in [&"paw", &"claws", &"stride", &"stride_run", &"eye_size", &"ear_long", &"ear_wide", &"nose_size", &"fur_long", &"tail_bush"]:
		set(key, get(key) * factor)
