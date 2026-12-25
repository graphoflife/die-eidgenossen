class_name KitWish
extends RefCounted
## What one asks of a house, in a few plain words and numbers. Everything has a
## good value already; place and century alone are enough.

## All words a recipe may use for a house.
const WORDS: Array[String] = ["kind", "region", "mood", "build", "paint", "roof", "century", "wealth", "age", "size", "density", "luck", "room", "smokeless", "state", "gate"]
const ROOMS: Array[String] = ["", "inn", "home", "laid", "cleared", "one"]

## See "kinds", "regions" and "moods" in data/kit/styles.json.
var kind: String = "house"
var region: String = "hills"
var mood: String = "warm"
## How the walls are made: logs, boards, timber, stone; empty = as usual in the region.
var build: String = ""
## Clear colour of the plaster, see "paints"; empty = from the mood.
var paint: String = ""
## tiles, shingles or weighted (shingles under stones, low); empty = as usual there.
var roof: String = ""
## A room to walk into on the ground floor: inn, home, laid (a table set
## for five, nobody there), cleared, one, see KitHomeThings; empty = the door stays shut.
var room: String = ""
## open, shuttered or dead, see TownStates.
var state: String = "open"
## "open" = one can step into the workshop behind the gate.
var gate: String = ""
## Nobody at home: no smoke, no light.
var smokeless: bool = false
var century: float = 15.0
## All from 0 to 1.
var wealth: float = 0.5
var age: float = 0.5
var size: float = 0.5
## 0 = alone in a meadow, 1 = wall to wall in a town.
var density: float = 0.2
## 0 = from the place.
var luck: int = 0


func is_lived_in() -> bool:
	return not smokeless and state == "open"


## From a recipe or a test. Unknown words are named, not guessed.
static func from(words: Dictionary) -> KitWish:
	var wish := KitWish.new()
	for key: String in words:
		if key in ["kind", "region", "mood", "build", "paint", "roof", "room", "state", "gate"]:
			wish.set(key, String(words[key]))
		elif key in ["century", "wealth", "age", "size", "density"]:
			wish.set(key, float(words[key]))
		elif key == "smokeless":
			wish.smokeless = bool(words[key])
		elif key == "luck":
			wish.luck = int(words[key])
	return wish


## Names in a recipe that the kit does not know, for the checker.
static func unknown(words: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	for pair: Array in [["kind", "kinds"], ["region", "regions"], ["mood", "moods"], ["paint", "paints"]]:
		if words.has(pair[0]) and not (KitStyles.data()[pair[1]] as Dictionary).has(words[pair[0]]):
			found.append("%s \"%s\"" % [pair[0], words[pair[0]]])
	if words.get("build", "logs") not in ["logs", "boards", "timber", "stone"]:
		found.append("build \"%s\"" % words.build)
	if words.get("room", "") not in ROOMS:
		found.append("room \"%s\"" % words.room)
	if words.get("state", "open") not in TownStates.STATES:
		found.append("state \"%s\"" % words.state)
	if words.get("gate", "") not in ["", "open"]:
		found.append("gate \"%s\"" % words.gate)
	if words.get("roof", "tiles") not in ["tiles", "shingles", "weighted"]:
		found.append("roof \"%s\"" % words.roof)
	return found
