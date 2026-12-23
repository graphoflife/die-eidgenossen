class_name RuetliPlan
extends HamletPlan
## What people have left on the Ruetli about 1291: a hut for hay and a place by
## a fire. All of it is guessed, see docs/RUETLI.md. x = east, z = south.

const HUT := {at = Vector2(-13.0, 62.0), size = Vector2(5.2, 4.8), facing = 82.0}
## Where one sits and looks: a log, and a fire place in front of it.
const LOOKOUT := Vector2(58.0, 92.0)
const FIRE := Vector2(59.9, 92.3)
## The trodden, level ground there.
const SEAT := {at = Vector2(59.0, 92.4), size = Vector2(1.8, 2.6), facing = 0.0}
const LANDING := Vector2(93.0, -47.0)
## The boat lies here; the reeds are cut around it.
const BOAT_PLACE := {at = Vector2(105.5, -48.5), size = Vector2(13.0, 7.0), facing = 0.0}
## Bare ground of a trail that only feet and hoofs have made: half its width
## less the metres over which it frays.
const TRAIL: float = -0.42
const SMALL_TRAIL: float = -0.62

const WAYS: Array[Array] = [
	# Along the slope through the forest from the south, out onto the meadow, down to the landing place.
	[Vector2(-8, 510), Vector2(-6, 460), Vector2(-3, 410), Vector2(1, 350), Vector2(2, 290), Vector2(4, 240), Vector2(12, 206), Vector2(24, 178), Vector2(36, 140), Vector2(44, 104), Vector2(46, 66), Vector2(48, 34), Vector2(44, 4),
		Vector2(37, -30), Vector2(34, -68), Vector2(38, -98), Vector2(51, -110), Vector2(65, -97), Vector2(78, -74), Vector2(88, -52)],
	# On to the north, high above the shore.
	[Vector2(37, -30), Vector2(26, -58), Vector2(12, -84), Vector2(0, -116), Vector2(-12, -160), Vector2(-36, -206), Vector2(-58, -270), Vector2(-62, -340), Vector2(-62, -410), Vector2(-60, -470), Vector2(-62, -510)],
	# To the hut.
	[Vector2(45, 66), Vector2(24, 60), Vector2(4, 61), Vector2(-8.5, 61.4)],
]


func _init() -> void:
	center = Vector2(46.0, 24.0)
	reach = 125.0
	farmed = false
	sites = {&"hay_hut": HUT, &"seat": SEAT}
	bare_places = [BOAT_PLACE]
	lanes = [[FOOT, WAYS[0], TRAIL], [FOOT, WAYS[1], SMALL_TRAIL], [FOOT, WAYS[2], SMALL_TRAIL]]
	add_up()
