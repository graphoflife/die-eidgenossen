class_name PlanksThing
extends QuestThing
## "planks": long planks beside each other, each can be carried to a gap.
##   at, towards   points: the middle of the stack, and where the planks point
##   count         1 to 6
##   used          facts: for each that is known one plank is no longer here


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "count", "used"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "count", 1, 6)
	if what.has("used"):
		for fact: Variant in c.list(what, "used", 1, 6):
			if not QuestFile.facts(quest).has(str(fact)):
				c.say("asks for the fact \"%s\", but nothing sets it" % fact)


func _ready() -> void:
	var gone: int = (thing.get("used", []) as Array).filter(func(fact: String) -> bool: return run.facts.has(fact)).size()
	var turned: Basis = turn()
	for i: int in maxi(int(thing.count) - gone, 0):
		var at: Vector3 = ground("at") + turned.x * i * (Plank.WIDE + 0.12)
		# As the slope lies.
		var ends: Array[Vector3] = []
		for way: float in [1.0, -1.0]:
			var end: Vector3 = at + turned.z * way * Plank.LONG * 0.42
			end.y = TerrainShape.shared().height_at(end.x, end.z) + 0.10
			ends.append(end)
		var one := Plank.new()
		one.transform = Transform3D(Basis.looking_at(ends[1] - ends[0], Vector3.UP), ends[0].lerp(ends[1], 0.5))
		add_child(one)
