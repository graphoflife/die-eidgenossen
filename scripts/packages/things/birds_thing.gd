class_name BirdsThing
extends QuestThing
## "birds": a great flock rises when something happens. Not for any use.
##   at       a point, the middle of where they sat
##   on       the fact that startles them
##   after    seconds later, 0 if left out
##   count    220 if left out
##   depth    they come from so far below the point, metres, 8 if left out
##   along    a point: they sat in a row in this direction


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["on", "after", "count", "depth", "along"] as Array[String]))
	check_points(what, ["at", "along"], quest, c)
	c.one_of(what, "on", QuestFile.facts(quest))
	c.number(what, "after", 0.0, 60.0, false)
	c.number(what, "count", 5, 500, false)
	c.number(what, "depth", 0.0, 40.0, false)


func _ready() -> void:
	if not run.facts.has(thing.on):
		run.learned.connect(_on_learned)


func _on_learned(fact: String) -> void:
	if fact != thing.on:
		return
	run.learned.disconnect(_on_learned)
	await get_tree().create_timer(thing.get("after", 0.0), false).timeout
	if not is_inside_tree():
		return
	var row: Vector2 = (point("along") - point("at")).normalized()
	add_child(BirdBurst.make(run.player.global_position.y, point("at"), row, float(thing.get("depth", 8.0)), int(thing.get("count", 220))))
