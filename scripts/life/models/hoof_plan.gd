class_name HoofPlan
extends BeastPlan
## Measures of a hoofed animal that is sculpted, see SculptSkin and HoofModel.
## front, hind: top of the shoulder blade, elbow, knee, fetlock; hip, stifle,
## hock, fetlock.

var lumps: Array[SculptSkin.Lump] = []
## Where the head begins: the poll, and how steeply it hangs, degrees below level.
var poll := Vector2(-90.0, 115.0)           ## z, y
var head_hangs: float = 40.0
var head_ring: int = 13                     ## first ring of the head

## Free part of the legs from above the elbow to the hoof, one row each:
## position along the leg (whole number = joint), shifted backwards, half depth, half width.
var front_shape: Array = []
var hind_shape: Array = []
var hoof_long: float = 10.0
var hoof_wide: float = 4.4
var hoof_high: float = 6.0
var hoof_turn: float = 0.05                 ## toes a little outwards
## Joints of the lying animal: z, y. Lengths are kept, only the directions count.
var front_lying: Array[Vector2] = []
var hind_lying: Array[Vector2] = []

var eye_at := Vector3.ZERO                  ## middle of the eyeball
var eye_deep: float = 0.42                  ## how far its middle lies below the skin, in radii
## The neck bends this far above its middle, so that the line of the back stays smooth.
var neck_up: float = 0.0
## Where the neck turns when set: (z, y) at the withers, so that the back stays level.
var withers := Vector2.ZERO
## So much longer the neck gets on the way down, and one front foot stands so far before the other.
var neck_long: float = 0.0
var graze_step: float = 0.0
## Grazing: the head goes down by the first share at least, by the second at most; the body tips by the third.
var graze := Vector3(0.3, 1.08, 0.10)
var lash: float = 1.8
## Ears: root; the rest as in BeastPlan.
var ear_at := Vector3.ZERO
var tuft: float = 0.0                       ## length of the hair at the end of the tail
var jaw_from: float = 14.0                  ## along the head, centimetres from the poll
## Size compared with the measures the coat is painted in.
var grown: float = 1.0
var mouth_up: float = -9.5                  ## line of the mouth, from the brow downwards


## Place on the head: sideways, along from the poll to the nose, up from the brow.
func on_head(x: float, t: float, u: float) -> Vector3:
	var a: float = deg_to_rad(head_hangs)
	return Vector3(x, poll.y - sin(a) * t + cos(a) * u, poll.x - cos(a) * t - sin(a) * u)


## The same backwards: (sideways, along, up).
func from_head(p: Vector3) -> Vector3:
	var a: float = deg_to_rad(head_hangs)
	var y: float = p.y - poll.y
	var z: float = p.z - poll.x
	return Vector3(p.x, -sin(a) * y - cos(a) * z, cos(a) * y - sin(a) * z)


func head_ring_at(t: float, up: float, high: float, wide: float, share: float, tilt: float, above: float = 0.0) -> void:
	var at: Vector3 = on_head(0.0, t, up)
	rings.append([at.z, at.y, high, wide, share, above, tilt])


func lump(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float, leg: int = 0, goes_a: float = 0.0, goes_b: float = 0.0) -> SculptSkin.Lump:
	var result := SculptSkin.Lump.new()
	result.a = a
	result.b = b
	result.thick_a = thick_a
	result.thick_b = thick_b
	result.soft = soft
	result.leg = leg
	result.goes_a = goes_a
	result.goes_b = goes_b
	lumps.append(result)
	return result


func hollow(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
	lump(a, b, thick_a, thick_b, soft).hollow = true


func scale_by(factor: float) -> void:
	super(factor)
	grown *= factor
	for one: SculptSkin.Lump in lumps:
		one.scaled(factor)
	for shape: Array in [front_shape, hind_shape]:
		for row: Array in shape:
			for i: int in range(1, 4):
				row[i] *= factor
	for list: Array in [front_lying, hind_lying]:
		for i: int in list.size():
			list[i] *= factor
	for key: StringName in [&"poll", &"hoof_long", &"hoof_wide", &"hoof_high", &"eye_at", &"lash", &"ear_at", &"tuft", &"neck_up", &"withers", &"neck_long", &"graze_step", &"jaw_from", &"mouth_up"]:
		set(key, get(key) * factor)
