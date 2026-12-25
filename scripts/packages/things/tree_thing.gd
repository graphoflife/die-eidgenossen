class_name TreeThing
extends QuestThing
## "tree": a tree that always falls towards a point and can then be walked on.
##   at, towards   points
##   high          metres, 20 if left out
##   blows         of an axe, 3 if left out
##   sets          facts, as soon as it falls
##   sets_down     facts, once it has hit the ground


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "high", "blows", "sets", "sets_down"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "high", 8.0, 32.0, false)
	c.number(what, "blows", 1, 12, false)
	QuestFile.check_sets(what, c)
	QuestFile.check_sets(what, c, "sets_down")


func _ready() -> void:
	var to: Vector2 = point("towards") - point("at")
	var tree: CrossingTree = CrossingTree.make(ground("at"), Vector3(to.x, 0, to.y).normalized(), thing.get("high", 20.0), int(thing.get("blows", 3)))
	tree.lies_already = (thing.get("sets", []) + thing.get("sets_down", []) as Array).any(func(fact: String) -> bool: return run.facts.has(fact))
	tree.began_to_fall.connect(func(_way: Vector3) -> void: run.learn(thing.get("sets", [])))
	tree.crashed.connect(func(_from: Vector3, _to: Vector3) -> void: run.learn(thing.get("sets_down", [])))
	add_child(tree)
