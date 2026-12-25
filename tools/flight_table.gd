extends Node
## Writes the table of all goals into docs/JOURNEY.md: by which way one gets
## there and what the last run of tools/flight_test_places_*.tscn found.

const FILE: String = "res://docs/JOURNEY.md"
const FROM: String = "<!-- table of places: written by tools/flight_table.tscn -->"
const TO: String = "<!-- end of the table of places -->"


func _ready() -> void:
	var results: Dictionary = preload("res://tools/flight_test_places.gd").known_results()
	var lines := PackedStringArray([FROM, "| Goal | Year | Arrives by | As a goal | As a start, leaving by |", "|---|---|---|---|---|"])
	var good: int = 0
	var all: Array[Dictionary] = FlightStops.all()
	for stop: Dictionary in all:
		var found: Dictionary = results.get(stop.id, {})
		var goal: String = found.get("goal", "not tested")
		good += 1 if goal == "ok" and found.has("start") else 0
		var way: String = "clouds" if stop.point == Vector2.INF else "flight"
		lines.append("| %s | %s | %s | %s | %s |" % [stop.id, str(stop.year) if stop.year > 0 else "any", way, "works" if goal == "ok" else goal, found.get("start", "not tested")])
	lines.append("")
	lines.append("%d of %d goals work in both directions." % [good, all.size()])
	lines.append(TO)
	var text: String = FileAccess.get_file_as_string(FILE)
	var table: String = "\n".join(lines)
	if text.contains(FROM):
		text = text.substr(0, text.find(FROM)) + table + text.substr(text.find(TO) + TO.length())
	else:
		text += "\n## From everywhere to everywhere\n" + table + "\n"
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	print("%d of %d goals work in both directions" % [good, all.size()])
	get_tree().quit()
