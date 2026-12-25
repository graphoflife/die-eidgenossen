class_name RackThing
extends QuestThing
## "rack": a board on two posts with pegs for long iron drills. Where one hung for
## years the wood stayed pale, so one sees what is missing.
##   at, towards   points: its middle, and where its front looks
##   places        so many drills belong there, 1 to 12
##   left          so many are still there

const APART: float = 0.24
const HIGH: float = 1.62
const LONG: float = 1.05
const PALE := Color(0.40, 0.27, 0.14, 0.0)


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "places", "left"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "places", 1, 12)
	c.number(what, "left", 0, 12)


func _ready() -> void:
	transform = Transform3D(turn(), ground("at"))
	var places: int = int(thing.places)
	var wide: float = places * APART + 0.24
	var sketch := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		sketch.box(Vector3(side * (wide * 0.5 + 0.05), 0.8, 0.05), Vector3(0.12, 2.1, 0.12), BuildingParts.OLD_LOG)
	sketch.box(Vector3(0, 1.10, 0.05), Vector3(wide, 1.36, 0.05), BuildingParts.LOG)
	var irons := MeshSketch.new()
	for i: int in places:
		var x: float = (i - (places - 1) * 0.5) * APART
		sketch.stick(Vector3(x, HIGH, 0.03), Vector3(x, HIGH + 0.02, -0.10), 0.018, 0.015, 6, BuildingParts.CUT_WOOD, true)
		if i < int(thing.left):
			irons.stick(Vector3(x, HIGH + 0.05, -0.035), Vector3(x, HIGH + 0.05 - LONG, -0.035), 0.018, 0.018, 8, Color.WHITE, true)
			irons.stick(Vector3(x, HIGH + 0.05 - LONG, -0.035), Vector3(x, HIGH - 0.03 - LONG, -0.035), 0.018, 0.034, 8, Color.WHITE, true)
		else:
			sketch.box(Vector3(x, HIGH - LONG * 0.5 + 0.03, 0.022), Vector3(0.05, LONG, 0.008), PALE)
	BuildingParts.add_mesh(self, sketch)
	if int(thing.left) > 0:
		var mesh: MeshInstance3D = BuildingParts.add_mesh(self, irons)
		mesh.material_override = Tools.metal(Tools.IRON, 0.5)
	var body := StaticBody3D.new()
	BuildingParts.add_box(body, Vector3(0, 0.9, 0.05), Vector3(wide + 0.2, 1.8, 0.2))
	add_child(body)
