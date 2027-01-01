class_name WieldWeapon
extends RefCounted
## How each weapon of Gear moves and what it does. One table, so that they can
## be compared at a glance.

## pole: led with both hands on a shaft. beat: seconds of lifting, falling, coming back.
## reach: metres from the body. wide: half angle of a swing. left: place of the left hand.
## row: the three cuts (0 above, 1 right, 2 left, 3 thrust). stop: how long the hit holds the hand.
## carried_at: where the right hand holds it while it is only carried.
## The one strong point some have. The last blow of a row and a held one: fells = throws to
## the ground, shoves = pushes so much further, deep = bites so much more. through = a
## thrust goes through so many who stand behind each other. narrow: the half angle
## of a thrust, else as wide. closes: the step ends at this share of the reach. stabs, chops, thrusts, bashes,
## whirls: see FightWeapon.
const TABLE: Dictionary = {
	&"fist": {"pole": false, "beat": Vector3(0.15, 0.13, 0.22), "reach": 1.35, "closes": 0.70, "wide": 0.5, "strength": 0.8, "left": 0.0, "both": false, "row": [3, 3, 1], "stop": 0.05, "shoves": 5.0},
	&"sword": {"pole": false, "beat": Vector3(0.24, 0.17, 0.32), "reach": 2.05, "closes": 0.49, "wide": 0.95, "strength": 1.0, "left": -0.13, "both": false, "row": [1, 2, 0], "stop": 0.07},
	&"two_hander": {"carried_at": -0.10, "pole": false, "beat": Vector3(0.44, 0.22, 0.48), "reach": 2.45, "closes": 0.43, "wide": 1.35, "strength": 1.6, "left": -0.22, "both": true, "row": [1, 1, 1], "stop": 0.10, "whirls": true},
	&"halberd": {"carried_at": 0.40, "pole": true, "beat": Vector3(0.52, 0.22, 0.56), "reach": 2.9, "closes": 0.51, "wide": 0.9, "strength": 1.8, "left": 0.52, "both": true, "row": [0, 1, 0], "stop": 0.12, "fells": true, "chops": true},
	&"spear": {"carried_at": 0.40, "pole": true, "beat": Vector3(0.26, 0.15, 0.30), "reach": 2.9, "closes": 0.51, "wide": 1.05, "narrow": 0.32, "strength": 1.0, "left": 0.52, "both": true, "row": [3, 3, 1], "stop": 0.06, "through": 2, "thrusts": true},
	&"dagger": {"pole": false, "beat": Vector3(0.12, 0.11, 0.18), "reach": 1.5, "closes": 0.60, "wide": 0.6, "strength": 0.9, "left": 0.0, "both": false, "row": [3, 3, 3], "stop": 0.045, "deep": 2.2, "stabs": true},
	&"axe": {"carried_at": -0.12, "pole": false, "beat": Vector3(0.40, 0.18, 0.44), "reach": 1.95, "closes": 0.40, "wide": 0.75, "strength": 1.4, "left": -0.15, "both": true, "row": [1, 2, 0], "stop": 0.11},
	&"pickaxe": {"carried_at": -0.12, "pole": false, "beat": Vector3(0.46, 0.18, 0.48), "reach": 1.9, "wide": 0.55, "strength": 1.5, "left": -0.15, "both": true, "row": [0, 0, 0], "stop": 0.12},
	&"cudgel": {"pole": false, "beat": Vector3(0.28, 0.17, 0.34), "reach": 1.85, "closes": 0.45, "wide": 0.85, "strength": 1.2, "left": 0.0, "both": false, "row": [1, 2, 0], "stop": 0.085, "fells": true, "bashes": true},
}


static func make(id: StringName) -> FightWeapon:
	var row: Dictionary = TABLE[id]
	var it := FightWeapon.new()
	it.kind = FightWeapon.Kind.HALBERD if row.pole else FightWeapon.Kind.LONG_SWORD
	it.reach = row.reach
	# Lifted a little longer than one fences: the eye needs it.
	it.light = row.beat * Vector3(lerpf(1.55, 1.2, clampf((row.beat.x - 0.24) / 0.2, 0.0, 1.0)), 1.0, 1.25)
	it.heavy = row.beat * Vector3(1.3, 1.1, 1.3)
	it.left_hand = row.left
	it.two_handed = row.both
	it.stabs = row.get("stabs", false)
	it.chops = row.get("chops", false)
	it.thrusts = row.get("thrusts", false)
	it.bashes = row.get("bashes", false)
	it.whirls = row.get("whirls", false)
	return it
