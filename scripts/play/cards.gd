class_name Cards
extends RefCounted
## What can be played: one small file per mission (data/missions/) and per
## landscape (data/landscapes/). The menu shows them, Journey.play() starts them.
##
##   id        unique name, also of the file
##   name      what people read
##   text      one or two sentences for the map
##   name_de, text_de   the same in German, see Words
##   middle    Swiss coordinates (LV03): metres east, metres north; the pin on
##             the map, and where one arrives if there is no `region`
##   region    id of the region it plays in; leave out for open land
##   year      the year it plays in
##   season    spring, summer, autumn, winter
##   hour      time of day, 0-24
##   weather   a state of the Weather system, clear if left out
##   scene     a scene that is added to the place and runs the rest; may be empty
##   minutes   how long it takes, roughly
##   status    0 idea, 1 playable, 2 finished
## Missions only:   skills = what one does, e.g. ["fight"]
##                  truth = {"documented": [...], "invented": [...]} for the last page
##                  quest, package = only in missions from packages, see Packages; there
##                  `middle` may be missing: such a mission has no pin on the map
## Landscapes only: kind = bench, walk or ride

const MISSIONS: String = "res://data/missions/"
const LANDSCAPES: String = "res://data/landscapes/"

static var _read: Dictionary[String, Array] = {}


static func all(folder: String) -> Array[Dictionary]:
	if not _read.has(folder):
		var found: Array[Dictionary] = []
		for file: String in ResourceLoader.list_directory(folder):
			if file.ends_with(".json"):
				var card: Dictionary = ((load(folder + file) as JSON).data as Dictionary).duplicate()
				card.middle = Vector2(card.middle[0], card.middle[1])
				found.append(card)
		if folder == MISSIONS:
			found.append_array(Packages.cards())
		_read[folder] = found
	var result: Array[Dictionary] = []
	result.assign(_read[folder])
	return result


## Empty if there is none with this id.
static func find(id: String) -> Dictionary:
	for folder: String in [MISSIONS, LANDSCAPES]:
		for card: Dictionary in all(folder):
			if card.id == id:
				return card
	return {}
