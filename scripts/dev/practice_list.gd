class_name PracticeList
extends RefCounted
## Everything that can be practised in the test world and where. The boards at
## the start, the ways back and tools/stations_test.gd all read this list.
##
## A new mechanic: put up its station, add it to EXERCISES and, if it lies far
## from the others, its place to PLACES.

## One place: [id, board, what is there, where one arrives, what one looks at].
const PLACES: Array[Array] = [
	[&"moves", "Climbing", "walls, stairs, beams,\nramps, a low way", Vector2(-24, 1), Vector2(-24, -9)],
	[&"hands", "Two hands", "jug, lantern, hen,\nwall, gate, ladder", Vector2(-49, 46), Vector2(-49, 36)],
	[&"tray", "Tray and crowd", "jugs that slide,\npeople who move", Vector2(-50, 18.5), Vector2(-50, 8)],
	[&"fog", "Fog", "finding a boat\nby ear", Vector2(301, 203), Vector2(299, 190)],
	[&"hill", "Hill", "rolling, sliding,\nwhistling", Vector2(-120, -43), Vector2(-120, -53)],
	[&"horse", "Horse", "riding, jumping", Vector2(-43, 87), Vector2(-53, 90)],
	[&"snow", "Snow", "skis, sledges;\nmakes it winter", Vector2(57, -365), Vector2(57, -373)],
	[&"piste", "Piste", "skiing of today:\nrace or just glide", Vector2(-368, -469), Vector2(-368, -459)],
	[&"pond", "Pond", "fishing, swimming", Vector2(54, 24.5), Vector2(56, 10)],
	[&"lake", "Lake", "diving, the Nauen", Vector2(180, 59), Vector2(194, 59)],
	[&"fire", "Fire", "sitting, whittling,\nlighting a fire", Vector2(57, -28.5), Vector2(60, -20)],
	[&"music", "Music", "four instruments,\ndancing", Vector2(-104, 56.5), Vector2(-92, 63)],
	[&"brawl", "Fighting", "people who fight back,\nany weapon", Vector2(-12, 64), Vector2(-12, 50)],
	[&"fights", "Fencing", "a master, a hothead,\nfour weapons", Vector2(-13, 25), Vector2(-13, 10)],
	[&"range", "Shooting", "bow, crossbow", Vector2(20, -5), Vector2(20, -20)],
	[&"hunt", "Hunt", "chamois, hare", Vector2(59, -65), Vector2(59, -75)],
	[&"ring", "Swinging", "wrestling in shavings", Vector2(-31, 71), Vector2(-29, 80)],
	[&"wood", "Wood", "felling, hauling,\nlog chute", Vector2(8.4, 155), Vector2(8.4, 165)],
	[&"rock", "Rock", "pickaxe,\ncrystals", Vector2(40, 77), Vector2(40, 88)],
	[&"smithy", "Smithy", "forging a knife", Vector2(17, 19), Vector2(20, 11)],
	[&"herbs", "Herbs", "looking, smelling,\ncutting", Vector2(-13, 23), Vector2(-13, 33)],
	[&"tavern", "Tavern", "drinking, and\nstanding afterwards", Vector2(4, 22), Vector2(5, 28)],
]

## One exercise: [station, place, scripts it practises, how it is left].
## "F" = put away, "" = nothing to leave. Those that start at a thing instead
## of a board carry the name of the thing.
const EXERCISES: Array[Array] = [
	[&"climbing", &"moves", [&"Moves"], ""], [&"sneaking", &"moves", [&"Moves"], ""],
	[&"rolling", &"hill", [&"Moves"], ""], [&"sliding", &"hill", [&"Moves"], ""], [&"whistling", &"hill", [&"Whistling"], ""],
	[&"hands", &"hands", [&"OnLadder"], ""],
	[&"tray", &"tray", [&"TwoHands"], ""],
	[&"fog", &"fog", [&"Listening"], ""],
	[&"horse", &"horse", [&"Riding"], "F"],
	[&"ski_top", &"snow", [&"Skiing"], "F"],
	[&"sledge_empty", &"snow", [&"Sledging"], "F"], [&"sledge_hay", &"snow", [&"Sledging"], "F"], [&"sledge_wood", &"snow", [&"Sledging"], "F"],
	[&"piste_race", &"piste", [&"AlpineSkiing"], "F"], [&"piste_free", &"piste", [&"AlpineSkiing"], "F"],
	[&"fishing", &"pond", [&"Fishing"], "F"], [&"swimming", &"pond", [&"Swimmer", &"Moves"], ""],
	[&"diving", &"lake", [&"Swimmer", &"Diving"], ""], [&"nauen", &"lake", [&"Helm"], "F"],
	[&"rest", &"fire", [&"Resting", &"BenchRest", &"Whittling"], ""], [&"seat", &"fire", [&"Resting", &"Whittling"], "F"], [&"cold_fire", &"fire", [&"FireLighting"], "F"],
	[&"fife", &"music", [&"Playing"], "F"], [&"truempi", &"music", [&"Playing"], "F"], [&"alphorn", &"music", [&"Playing"], "F"], [&"oergeli", &"music", [&"Playing"], "F"],
	[&"brawl_one", &"brawl", [&"Wielding"], "F"], [&"brawl_guard", &"brawl", [&"Wielding"], "F"], [&"brawl_free", &"brawl", [&"Wielding"], "F"], [&"brawl_heavy", &"brawl", [&"Wielding"], "F"],
	[&"lesson", &"fights", [&"FightLesson"], "F"], [&"master", &"fights", [&"Fencing"], "F"], [&"youth", &"fights", [&"Fencing"], "F"],
	[&"two", &"fights", [&"Fencing"], "F"], [&"three", &"fights", [&"Fencing"], "F"], [&"halberdier", &"fights", [&"Fencing"], "F"], [&"straw", &"fights", [&"Fencing"], "F"],
	[&"bow_steady", &"range", [&"Archery"], "F"], [&"bow_quick", &"range", [&"Archery"], "F"], [&"bow_strong", &"range", [&"Archery"], "F"], [&"bow", &"range", [&"Archery"], "F"], [&"crossbow", &"range", [&"Archery"], "F"],
	[&"chamois", &"hunt", [&"Hunting"], "F"], [&"hare", &"hunt", [&"Hunting"], "F"],
	[&"wrestling", &"ring", [&"Wrestling"], "F"],
	[&"felling", &"wood", [&"Wielding", &"Felling", &"Hauling"], "F"],
	[&"rock", &"rock", [&"Wielding"], "F"],
	[&"smithing", &"smithy", [&"Smithing"], "F"],
	[&"foraging", &"herbs", [&"Foraging"], "F"],
	[&"cup", &"tavern", [&"Drinking"], "F"],
	[&"flying", &"", [&"Flying"], "F"],
]


static func place(id: StringName) -> Array:
	for one: Array in PLACES:
		if one[0] == id:
			return one
	return []
