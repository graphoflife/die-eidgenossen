class_name ClothsThing
extends QuestThing
## "cloths": poles beside a way, a long cloth hanging from each.
##   at, towards   points: the first pole and the last
##   count         2 to 20
##   color         [red, green, blue], 0 to 1; black if left out
##   other         one of them, counted from 1, is something else: somebody's washing

const HIGH: float = 3.6


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "count", "color", "other"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "count", 2, 20)
	c.number(what, "other", 1, 20, false)
	if what.has("color"):
		c.numbers(what.color, 3, "\"color\"")


func _ready() -> void:
	var from: Vector2 = point("at")
	var way: Vector2 = point("towards") - from
	var tint: Array = thing.get("color", [0.012, 0.011, 0.014])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(thing.at))
	var sketch := MeshSketch.new()
	var count: int = int(thing.count)
	for i: int in count:
		var foot: Vector3 = TerrainShape.shared().on_ground(from + way * i / (count - 1.0))
		var turned := Basis(Vector3.UP, atan2(-way.x, -way.y) + rng.randf_range(-0.25, 0.25))
		sketch.stick(foot + Vector3.DOWN * 0.5, foot + Vector3.UP * HIGH, 0.07, 0.05, 7, BuildingParts.OLD_LOG, true)
		sketch.stick(foot + Vector3.UP * (HIGH - 0.15), foot + turned * Vector3(0.95, HIGH - 0.15, 0), 0.035, 0.03, 6, BuildingParts.OLD_LOG, true)
		if i + 1 == int(thing.get("other", 0)):
			for k: int in 3:
				sketch.box(foot + turned * Vector3(0.22 + 0.28 * k, HIGH - 0.45 - 0.05 * k, 0), Vector3(0.22, 0.52 + 0.10 * k, 0.02), Color(0.72, 0.69, 0.60, 0.0), turned)
			continue
		var long: float = rng.randf_range(1.5, 2.1)
		for k: int in 4:
			# In folds, a little longer on one side.
			sketch.box(foot + turned * Vector3(0.17 + 0.21 * k, HIGH - 0.18 - (long + 0.1 * k) * 0.5, 0.025 * (k % 2)), Vector3(0.22, long + 0.1 * k, 0.02), Color(tint[0], tint[1], tint[2], 0.0), turned * Basis(Vector3.UP, 0.18 if k % 2 == 0 else -0.18))
	BuildingParts.add_mesh(self, sketch)
