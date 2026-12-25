class_name BoxThing
extends QuestThing
## "box": a plain wooden block with a door, in place of a house that does not stand yet.
##   at, towards   points: its middle, and where the door looks
##   size          [wide, high, deep] in metres


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "size"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	if c.numbers(what.get("size"), 3, "\"size\"", 40.0) and (what.size as Array).any(func(one: float) -> bool: return one < 0.2):
		c.say("\"size\" must be 0.2 or more on every side")


func _ready() -> void:
	var size := Vector3(thing.size[0], thing.size[1], thing.size[2])
	transform = Transform3D(turn(), ground("at"))
	var sketch := MeshSketch.new()
	# It goes down into the ground, however the slope lies.
	sketch.box(Vector3(0, size.y * 0.5 - 1.5, 0), size + Vector3(0, 3.0, 0), BuildingParts.LOG)
	sketch.box(Vector3(0, size.y + 0.12, 0), Vector3(size.x + 0.9, 0.24, size.z + 0.9), BuildingParts.SHINGLE)
	sketch.box(Vector3(0, 1.0, -size.z * 0.5 - 0.03), Vector3(1.1, 2.0, 0.08), BuildingParts.DARK)
	BuildingParts.add_mesh(self, sketch)
	var body := StaticBody3D.new()
	BuildingParts.add_box(body, Vector3(0, size.y * 0.5 - 1.5, 0), size + Vector3(0, 3.0, 0))
	add_child(body)
