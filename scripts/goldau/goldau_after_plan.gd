class_name GoldauAfterPlan
extends HamletPlan
## Goldau from 1807 on: the field of debris. Only data. That there were mounds,
## plains of clay, trunks in the mud, three ponds, a footpath and a stone cross
## where the chapel had been is told by Zay in 1807; where exactly each lay is
## guessed. See docs/GOLDAU.md. x = east, y of Vector2 = south.

## The place of the chapel of 1478, now far below.
const CROSS := Vector2(33.0, 48.0)
const BRIDGE: PackedVector2Array = [Vector2(-114.5, -45.5), Vector2(-96.0, -54.0)]
## x, z, radius. The heights come from the ground.
const PONDS: Array[Vector3] = [Vector3(66, 152, 13), Vector3(252, -176, 17), Vector3(300, 62, 11)]

const WAYS: Array[Array] = [
	# From Arth over the untouched meadows to the edge of the debris.
	[CART, [Vector2(-438, -510), Vector2(-392, -450), Vector2(-334, -382), Vector2(-278, -312), Vector2(-228, -238), Vector2(-184, -164), Vector2(-152, -98), Vector2(-132, -58), Vector2(-114.5, -45.5)]],
	# The road that a hundred men from Bern built in November 1806.
	[CART, [Vector2(-96, -54), Vector2(-62, -66), Vector2(-14, -52), Vector2(26, -16), Vector2(62, 18), Vector2(108, 48), Vector2(158, 90), Vector2(216, 116), Vector2(268, 146), Vector2(330, 170), Vector2(392, 216), Vector2(440, 272), Vector2(478, 340), Vector2(510, 402)]],
	# To the cross.
	[FOOT, [Vector2(56, 13), Vector2(48, 26), Vector2(40, 40)]],
	# Where people searched: across to the foot of the Rossberg, and to the meadows of the Rigi.
	[FOOT, [Vector2(108, 48), Vector2(130, 4), Vector2(112, -58), Vector2(140, -132), Vector2(118, -222), Vector2(168, -312), Vector2(198, -404), Vector2(232, -510)]],
	[FOOT, [Vector2(158, 90), Vector2(150, 144), Vector2(112, 204), Vector2(64, 236), Vector2(20, 252), Vector2(-20, 300), Vector2(-40, 380), Vector2(-30, 450), Vector2(-20, 510)]],
]

## A hut of boards for travellers beside the new road, and what was left in the west.
const HUT := {at = Vector2(84.0, 14.0), size = Vector2(4.8, 4.6), facing = -28.0}
const LEFT_OVER: Array[Dictionary] = [
	{at = Vector2(-190.0, -128.0), size = Vector2(7.4, 7.6), facing = 62.0},
	{at = Vector2(-214.0, -150.0), size = Vector2(6.6, 8.6), facing = 80.0},
]
## Roof for those who dug, open to the road.
const LEAN_TO := {at = Vector2(-34.0, -44.0), size = Vector2(5.0, 3.0), facing = 162.0}
## The largest block of all: middle, turn in degrees, half its size.
const GIANT := {at = Vector2(372.0, 52.0), turn = 24.0, half = Vector3(27.0, 5.0, 19.0)}
const FIRE := Vector2(-28.0, -37.5)



## Nobody farms here now; only the barn in the west still has its cow bells.
func _init() -> void:
	center = Vector2(-60.0, -70.0)
	reach = 260.0
	farmed = false
	sites = {&"hut": HUT, &"lean_to": LEAN_TO, &"left_farm": LEFT_OVER[0], &"left_barn": LEFT_OVER[1]}
	lanes = WAYS.duplicate()
	add_up()
