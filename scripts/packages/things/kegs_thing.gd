class_name KegsThing
extends QuestThing
## "kegs": small barrels side by side on two beams, some more on top.
##   at, towards   points: the middle of the row, and where the lids look
##   count         1 to 24
##   open          true = without lids: one sees that they are empty

const HIGH: float = 0.62
const WIDE: float = 0.23
const INSIDE := Color(0.030, 0.020, 0.013, 0.0)


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "count", "open"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "count", 1, 24)
	if what.has("open") and not what.open is bool:
		c.say("\"open\" is true or false")


func _ready() -> void:
	transform = Transform3D(turn(), ground("at"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(thing.at))
	var count: int = int(thing.count)
	var below: int = ceili(count * 0.6)
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	var long: float = below * WIDE * 2.12
	for z: float in [-0.18, 0.18]:
		sketch.box(Vector3(0, 0.05, z), Vector3(long + 0.3, 0.14, 0.12), BuildingParts.OLD_LOG)
	for i: int in count:
		var up: bool = i >= below
		var row: int = i - below if up else i
		var wide: int = count - below if up else below
		var x: float = (row - (wide - 1) * 0.5) * WIDE * 2.12
		var y: float = 0.12 + WIDE * (2.78 if up else 1.0)
		_keg(sketch, Vector3(x, y, rng.randf_range(-0.05, 0.05)), rng)
	BuildingParts.add_mesh(self, sketch)
	BuildingParts.add_box(body, Vector3(0, 0.45, 0), Vector3(long, 0.9, HIGH))
	add_child(body)


## Lying, its lid towards -z.
func _keg(sketch: MeshSketch, at: Vector3, rng: RandomNumberGenerator) -> void:
	var wood: Color = BuildingParts.shade(BuildingParts.CUT_WOOD, rng, 0.25)
	wood.a = 0.0
	var z: float = HIGH * 0.5
	sketch.stick(at + Vector3(0, 0, z), at, WIDE * 0.84, WIDE, 14, wood, true)
	sketch.stick(at, at + Vector3(0, 0, -z), WIDE, WIDE * 0.84, 14, wood)
	for hoop: float in [-0.24, -0.10, 0.10, 0.24]:
		var r: float = lerpf(WIDE, WIDE * 0.86, absf(hoop) / z) + 0.008
		sketch.stick(at + Vector3(0, 0, hoop - 0.018), at + Vector3(0, 0, hoop + 0.018), r, r, 14, BuildingParts.LOG)
	var lid: Vector3 = at + Vector3(0, 0, -z)
	if thing.get("open", false):
		# The rim is bright, behind it is nothing.
		sketch.stick(lid + Vector3(0, 0, 0.012), lid, WIDE * 0.84, WIDE * 0.84, 14, wood, true)
		sketch.stick(lid, lid + Vector3(0, 0, -0.004), WIDE * 0.72, WIDE * 0.72, 14, INSIDE, true)
	else:
		sketch.stick(lid + Vector3(0, 0, 0.03), lid, WIDE * 0.80, WIDE * 0.80, 14, BuildingParts.OLD_LOG, true)
