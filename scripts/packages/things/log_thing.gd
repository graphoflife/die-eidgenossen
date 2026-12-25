class_name LogThing
extends QuestThing
## "log": floats in a stream or lake; the player can ride it as far as the water goes.
##   at      a point in the water
##   sets    facts, as soon as somebody rides it


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["sets"] as Array[String]))
	check_points(what, ["at"], quest, c)
	QuestFile.check_sets(what, c)


func _ready() -> void:
	var at: Vector2 = point("at")
	var flow: Vector2 = TerrainShape.shared().current_at(at.x, at.y)
	var it := FloatLog.new()
	it.position = ground("at")
	it.rotation.y = atan2(-flow.x, -flow.y)
	it.ridden.connect(func() -> void: run.learn(thing.get("sets", [])))
	add_child(it)
