class_name BowlThing
extends QuestThing
## "bowl": a bowl of soup on a flat stone, and a candle beside it, seen from far by night.
## With every stroke of a "knocking" it trembles.
##   at   a point
##   on   a fact: from then on it stands there; may be left out

const CLAY := Color(0.20, 0.085, 0.045, 0.0)
const SOUP := Color(0.42, 0.27, 0.10, 0.0)
const STONE := Color(0.34, 0.33, 0.30, 0.0)

var _candle: Candle
var _bowl := Node3D.new()
var _trembles: float = 0.0
var _time: float = 0.0


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["on"] as Array[String]))
	check_points(what, ["at"], quest, c)
	c.one_of(what, "on", QuestFile.facts(quest), false)


func _ready() -> void:
	transform.origin = ground("at")
	add_to_group(KnockingThing.FEELS)
	_stand_there()


func _process(delta: float) -> void:
	if _candle == null:
		_stand_there()
		return
	_time += delta
	_trembles = maxf(_trembles - delta * 1.8, 0.0)
	_bowl.rotation = Vector3(sin(_time * 47.0), 0.0, cos(_time * 53.0)) * 0.05 * _trembles


func on_knock() -> void:
	if _candle != null:
		_trembles = 1.0
		_candle.shake()


func _stand_there() -> void:
	if thing.has("on") and not run.facts.has(thing.on):
		return
	var slab := MeshSketch.new()
	slab.stick(Vector3(0, -0.25, 0), Vector3(0, 0.20, 0), 0.46, 0.38, 7, STONE, true)
	BuildingParts.add_mesh(self, slab)
	var sketch := MeshSketch.new()
	sketch.stick(Vector3.ZERO, Vector3.UP * 0.02, 0.055, 0.060, 14, CLAY)
	sketch.stick(Vector3.UP * 0.02, Vector3.UP * 0.095, 0.060, 0.130, 14, CLAY)
	sketch.disc(Vector3.UP * 0.078, Vector3.UP, 0.116, 14, SOUP)
	sketch.stick(Vector3(0.02, 0.075, 0.03), Vector3(0.17, 0.135, 0.10), 0.011, 0.009, 6, BuildingParts.CUT_WOOD, true)
	BuildingParts.add_mesh(_bowl, sketch)
	_bowl.position = Vector3(0.05, 0.20, 0.07)
	add_child(_bowl)
	_candle = Candle.new()
	_candle.position = Vector3(-0.16, 0.20, -0.12)
	_candle.strength = 1.3
	_candle.reach = 6.0
	add_child(_candle)
