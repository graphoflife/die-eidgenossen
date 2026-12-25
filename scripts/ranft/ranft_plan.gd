class_name RanftPlan
extends HamletPlan
## Flueeli and the Ranft in 1478. Only data. The cell, the family house, the
## house of birth, the rock and the Moesli stand at their published coordinates;
## everything else is guessed, see docs/RANFT_1478.md. x = east, z = south.

## Choir to the east, so the cell stands against its back wall, down the slope.
const CHAPEL := {at = Vector2(-21.0, -9.0), size = Vector2(5.0, 6.6), facing = -90.0}
const HERMITAGE := {at = Vector2(-16.05, -8.4), size = Vector2(3.0, 3.2), facing = 0.0}
## Where Brother Ulrich lives: a wooden hut in front of a hollow rock.
const MOESLI := {at = Vector2(145.0, 342.0), size = Vector2(4.8, 4.4), facing = -70.0, like = &"hut"}
const MOESLI_ROCK := Vector2(151.6, 346.4)
const SPRING := Vector2(138.6, 346.0)
## The open yard before the chapel (Waldheim saw one), cut into the slope: room
## for eight to twelve waiting people. A dry wall holds its hill side.
const YARD := Rect2(-29.2, -18.0, 5.6, 15.5)
const WALL_HIGH: float = 1.55
const BANK: float = 0.72
const CUT_REACH: float = 17.0
## From the ground of the lower room to the floor of the upper one.
const CELL_HIGH: float = 2.36
## Nobody has built here yet: the lower chapel comes in 1501.
const EMPTY_MEADOW := Vector2(60.0, 101.0)
## Bare rock above Flueeli; its chapel comes much later.
const ROCK := Vector2(-250.0, -309.0)

## Bridge ends, west and east of the water.
const BRIDGE: Array[Vector2] = [Vector2(39.0, 14.0), Vector2(56.5, 14.0)]
const UPPER_BRIDGE: Array[Vector2] = [Vector2(79.0, 128.0), Vector2(96.0, 128.0)]
## Half the bare ground of a trail, less the metres over which it frays.
const TRAIL: float = -0.10
const SMALL_TRAIL: float = -0.45

## All ways follow a search for gentle slopes on the real heights.
## From Sachseln over the terrace of Flueeli to the last farm.
const ROAD: Array[Vector2] = [Vector2(-511, -118), Vector2(-476, -136), Vector2(-420, -135), Vector2(-360, -166), Vector2(-332, -166), Vector2(-240, -212), Vector2(-192, -116), Vector2(-192, 58), Vector2(-200, 74), Vector2(-200, 146)]
const TO_FAMILY: Array[Vector2] = [Vector2(-240, -212), Vector2(-212, -238), Vector2(-188, -246), Vector2(-168, -244), Vector2(-150, -238)]
## The way he took: down into the gorge.
const DOWN: Array[Vector2] = [Vector2(-150, -238), Vector2(-136, -252), Vector2(-116, -262), Vector2(-108, -272), Vector2(-80, -286), Vector2(-70, -294), Vector2(-66, -292), Vector2(-72, -286), Vector2(-84, -262), Vector2(-84, -240), Vector2(-80, -232), Vector2(-80, -218), Vector2(-36, -130), Vector2(-26, -120), Vector2(-10, -112), Vector2(-4, -104), Vector2(-4, -98), Vector2(-20, -66), Vector2(-20, -36), Vector2(-26, -24), Vector2(-26, -18)]
const TO_CELL: Array[Vector2] = [Vector2(-26.5, -5), Vector2(-23.6, -5.2)]
const TO_BRIDGE: Array[Vector2] = [Vector2(-22, -24), Vector2(-12, -12), Vector2(12, 36), Vector2(16, 40), Vector2(22, 42), Vector2(28, 38), Vector2(39, 14)]
## Down the stream, up the other side, on to Kerns.
const TO_KERNS: Array[Vector2] = [Vector2(56.5, 14), Vector2(60.5, 13.4), Vector2(62.5, 9), Vector2(61, 2), Vector2(66, -10), Vector2(69.5, -22), Vector2(70, -32), Vector2(78, -54), Vector2(78, -138), Vector2(84, -152), Vector2(84, -190), Vector2(104, -152), Vector2(104, -144), Vector2(106, -140), Vector2(112, -134), Vector2(122, -132), Vector2(124, -130), Vector2(116, -114), Vector2(122, -102), Vector2(120, -96), Vector2(124, -88), Vector2(122, -84), Vector2(124, -76), Vector2(120, -68), Vector2(122, -62), Vector2(170, -38), Vector2(180, -44), Vector2(192, -56), Vector2(220, -70), Vector2(270, -120), Vector2(290, -130), Vector2(296, -136), Vector2(298, -140), Vector2(298, -166), Vector2(300, -170), Vector2(316, -184), Vector2(324, -188), Vector2(336, -188), Vector2(340, -186), Vector2(342, -182), Vector2(342, -168), Vector2(350, -166), Vector2(418, -200), Vector2(422, -200), Vector2(426, -202), Vector2(428, -206), Vector2(454, -232), Vector2(462, -248), Vector2(466, -252), Vector2(486, -262), Vector2(498, -274), Vector2(511, -280)]
## Up the stream to Brother Ulrich.
const UPSTREAM: Array[Vector2] = [Vector2(12, 42), Vector2(68, 98), Vector2(78, 118), Vector2(76, 126), Vector2(79, 128)]
const TO_MOESLI: Array[Vector2] = [Vector2(96, 128), Vector2(104, 138), Vector2(106, 148), Vector2(114, 166), Vector2(112, 170), Vector2(122, 186), Vector2(122, 200), Vector2(118, 208), Vector2(118, 226), Vector2(114, 234), Vector2(114, 250), Vector2(116, 256), Vector2(110, 266), Vector2(108, 274), Vector2(100, 284), Vector2(100, 300), Vector2(106, 312), Vector2(104, 320), Vector2(104, 328), Vector2(106, 332), Vector2(104, 346), Vector2(114, 366), Vector2(120, 372), Vector2(126, 384), Vector2(130, 386), Vector2(130, 348), Vector2(136, 338)]
const TO_ROCK: Array[Vector2] = [Vector2(-240, -212), Vector2(-268, -240), Vector2(-294, -290), Vector2(-292, -296), Vector2(-294, -302), Vector2(-292, -306), Vector2(-286, -310), Vector2(-270, -318), Vector2(-266, -318), Vector2(-254, -311)]


## Height of the yard, and of the chapel's foot.
var yard_level: float
## Ground of the lower room, cut into the slope as well.
var cell_level: float
var _moesli_level: float


func _init() -> void:
	center = Vector2(-90.0, 0.0)
	reach = 420.0
	sites = {
		&"ranft_chapel": CHAPEL,
		&"ranft_cell": HERMITAGE,
		&"moesli_hut": MOESLI,
		&"family_house": {at = Vector2(-158.0, -269.0), size = Vector2(9.4, 8.4), facing = 36.0, like = &"brook_farm", house = FamilyHouse},
		&"family_barn": {at = Vector2(-184.0, -286.0), size = Vector2(7.0, 9.0), facing = 12.0, like = &"brook_barn"},
		&"birth_house": {at = Vector2(-307.0, -221.0), size = Vector2(6.6, 7.0), facing = 22.0, like = &"hut"},
		&"birth_barn": {at = Vector2(-332.0, -208.0), size = Vector2(6.0, 8.0), facing = -10.0, like = &"hut_barn"},
		&"west_farm": {at = Vector2(-396.0, -118.0), size = Vector2(6.8, 7.0), facing = 14.0, like = &"slope_farm"},
		&"west_barn": {at = Vector2(-418.0, -114.0), size = Vector2(6.0, 7.5), facing = -30.0, like = &"slope_barn"},
		&"south_farm": {at = Vector2(-226.0, -62.0), size = Vector2(7.4, 7.0), facing = 78.0, like = &"slope_farm"},
		&"south_barn": {at = Vector2(-236.0, -38.0), size = Vector2(6.4, 8.5), facing = 96.0, like = &"brook_barn"},
		&"upper_farm": {at = Vector2(-236.0, 152.0), size = Vector2(6.8, 7.0), facing = 70.0, like = &"slope_farm"},
		&"upper_barn": {at = Vector2(-248.0, 176.0), size = Vector2(6.0, 8.0), facing = 60.0, like = &"hut_barn"},
		&"hay_barn_1": {at = Vector2(-184.0, 24.0), size = Vector2(5.0, 5.6), facing = 84.0, like = &"slope_barn"},
		&"hay_barn_2": {at = Vector2(-330.0, -60.0), size = Vector2(5.0, 5.6), facing = 40.0, like = &"slope_barn"},
	}
	trough = Vector2(-176.0, -256.0)
	gardens = [
		{at = Vector2(-146.0, -258.0), size = Vector2(6.4, 4.2), facing = 36.0},
		{at = Vector2(-300.0, -212.6), size = Vector2(4.6, 3.4), facing = 22.0},
		{at = Vector2(-387.0, -112.0), size = Vector2(4.6, 3.4), facing = 14.0},
		{at = Vector2(-217.0, -53.0), size = Vector2(4.6, 3.4), facing = 78.0},
	]
	lanes = [
		[CART, ROAD],
		[CART, TO_FAMILY],
		[FOOT, [Vector2(-160, -241), Vector2(-155, -251), Vector2(-154, -261)]],
		[CART, [Vector2(-188, -246), Vector2(-183, -258), Vector2(-181, -277)]],
		[FOOT, DOWN, TRAIL],
		[FOOT, TO_CELL, SMALL_TRAIL],
		[FOOT, TO_BRIDGE, TRAIL],
		[FOOT, TO_KERNS, TRAIL],
		[FOOT, UPSTREAM, SMALL_TRAIL],
		[FOOT, TO_MOESLI, SMALL_TRAIL],
		[FOOT, TO_ROCK, SMALL_TRAIL],
		[FOOT, [Vector2(-290, -190), Vector2(-298, -204), Vector2(-304, -214)]],
		[CART, [Vector2(-345, -165), Vector2(-342, -184), Vector2(-334, -200)]],
		[FOOT, [Vector2(-398, -146), Vector2(-398, -136), Vector2(-397, -126)]],
		[FOOT, [Vector2(-191, -60), Vector2(-206, -62), Vector2(-219, -62)]],
		[FOOT, [Vector2(-200, 146), Vector2(-214, 150), Vector2(-229, 151)]],
	]
	fences = [
		PackedVector2Array([Vector2(-206, -300), Vector2(-196, -312), Vector2(-172, -312), Vector2(-154, -300)]),
		PackedVector2Array([Vector2(-322, -238), Vector2(-300, -242), Vector2(-282, -232), Vector2(-276, -212)]),
		PackedVector2Array([Vector2(-430, -98), Vector2(-406, -94), Vector2(-382, -102), Vector2(-372, -120)]),
		PackedVector2Array([Vector2(-246, -82), Vector2(-262, -66), Vector2(-262, -40), Vector2(-250, -20)]),
		PackedVector2Array([Vector2(-250, 134), Vector2(-266, 152), Vector2(-268, 182), Vector2(-254, 196)]),
	]
	carts = [Vector3(-174.0, -274.0, 30)]
	hay = [Vector2(-196.0, -270.0), Vector2(-320.0, -196.0), Vector2(-254.0, 162.0)]
	washing = [Vector4(-150.0, -283.0, -144.0, -286.0)]
	meadows = [Vector2(-300, -120), Vector2(-170, -160), Vector2(-150, 80)]
	yards = [Vector2(-26.4, -10), Vector2(-170, -262), Vector2(-316, -210)]
	# People from elsewhere wait beside the chapel; neighbours talk at the trough.
	meeting_points = [Vector2(-26.6, -12.5), Vector2(-180.0, -250.0), Vector2(-218.0, -190.0)]
	add_up()


## Chapel, cell and Moesli stand on a steep slope: no round plots there, only
## what people cut out of it with spades.
func level_plots(natural: Callable) -> void:
	super(natural)
	var ids: Array = sites.keys()
	for id: StringName in [&"ranft_chapel", &"ranft_cell", &"moesli_hut"]:
		_plot_sizes[ids.find(id)] = -PLOT_RIM
	yard_level = natural.call(YARD.end.x, YARD.get_center().y) - 0.9
	cell_level = yard_level + RanftChapel.BASE - CELL_HIGH
	_moesli_level = natural.call(MOESLI.at.x - 2.0, MOESLI.at.y) - 0.1


func levelled(here: Vector2, height: float) -> float:
	var usual: float = super(here, height)
	if here.distance_squared_to(YARD.get_center()) < 1600.0:
		# The wall holds the hill side; the lower side runs out into the slope as it is.
		var yard: float = _cut(here, usual, YARD.get_center(), YARD.size * 0.5, 0.0, yard_level, WALL_HIGH)
		# Under the cell so wide that no corner of the ground looks into the room.
		return _cut(here, yard, HERMITAGE.at, HERMITAGE.size * 0.5 + Vector2(0.75, 0.75), 0.0, cell_level, CELL_HIGH)
	if here.distance_squared_to(MOESLI.at) < 900.0:
		return _cut(here, usual, MOESLI.at, MOESLI.size * 0.5 + Vector2(1.1, 1.1), deg_to_rad(MOESLI.facing), _moesli_level, 0.0)
	return usual


## A level piece cut into the slope. Its banks rise and fall no steeper than
## BANK; wall = height that a wall on the western side takes at once.
func _cut(here: Vector2, height: float, middle: Vector2, half: Vector2, turn: float, level: float, wall: float) -> float:
	var off: Vector2 = (here - middle).rotated(turn)
	var beside: Vector2 = (off.abs() - half).max(Vector2.ZERO)
	var away: float = beside.length()
	if away >= CUT_REACH:
		return height
	var step: float = wall * smoothstep(0.0, 0.7, beside.x) if off.x < 0.0 else 0.0
	return lerpf(clampf(height, level - away * BANK, level + step + away * BANK), height, smoothstep(CUT_REACH - 5.0, CUT_REACH, away))
