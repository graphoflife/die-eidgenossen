class_name PostThing
extends QuestThing
## "post": a waypost with an arm. Tall enough to be seen from afar.
##   at, towards   points: where it stands and where its arm points
##   high          metres, 3 if left out


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "high"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "high", 1.0, 8.0, false)


func _ready() -> void:
	var high: float = thing.get("high", 3.0)
	transform = Transform3D(turn(), ground("at"))
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.6, 0), Vector3(0.06, high, 0), 0.10, 0.08, 8, BuildingParts.OLD_LOG, true)
	sketch.box(Vector3(0.05, high - 0.42, -0.62), Vector3(0.07, 0.34, 1.5), BuildingParts.CUT_WOOD)
	for side: float in [-1.0, 1.0]:
		# The arm ends in a point.
		sketch.box(Vector3(0.05, high - 0.42 + side * 0.075, -1.42), Vector3(0.068, 0.24, 0.24), BuildingParts.CUT_WOOD, Basis(Vector3.RIGHT, PI * 0.25))
	BuildingParts.add_mesh(self, sketch)
	var body := StaticBody3D.new()
	BuildingParts.add_box(body, Vector3(0, high * 0.5, 0), Vector3(0.2, high, 0.2))
	add_child(body)
