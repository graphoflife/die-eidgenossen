class_name BellThing
extends QuestThing
## "bell": a small bell under a roof on a post, to be rung with the button or a blow.
## The land answers with an echo, and a "knocking" that hears bells answers too.
##   at, towards   points: where it stands, and the side one rings it from
##   offer, offer_de   what the button does
##   sets          facts, when the last echo is gone

const HIGH: float = 1.95
const NEAR: float = 3.0
const BRONZE := Color(0.30, 0.20, 0.07, 0.0)
const PITCH: float = 0.82
## Seconds after the stroke, volume and pitch: the walls of the valley.
const ECHOES: Array[Vector3] = [Vector3(1.15, -9.0, 0.995), Vector3(2.1, -16.0, 0.99)]
const ANSWER: float = 3.2

var strokes: int = 0

var _bell := Node3D.new()
var _swing: float = 0.0
var _time: float = 0.0
## Seconds since the last stroke, INF = all is quiet.
var _since: float = INF


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "offer", "offer_de", "sets"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	for field: String in ["offer", "offer_de"]:
		c.text(what, field)
	QuestFile.check_sets(what, c)


func _ready() -> void:
	# Before the skills, which may want the same button.
	process_priority = -15
	transform = Transform3D(turn(), ground("at"))
	SkillSounds.prepare([&"chapel_bell"])
	var sketch := MeshSketch.new()
	for x: float in [-0.42, 0.42]:
		sketch.stick(Vector3(x, -0.6, 0), Vector3(x * 0.96, HIGH + 0.42, 0), 0.075, 0.062, 8, BuildingParts.OLD_LOG, true)
	sketch.box(Vector3(0, HIGH + 0.36, 0), Vector3(1.02, 0.11, 0.11), BuildingParts.OLD_LOG)
	for z: float in [-1.0, 1.0]:
		sketch.box(Vector3(0, HIGH + 0.56, z * 0.17), Vector3(1.30, 0.035, 0.46), BuildingParts.PLANK, Basis(Vector3.RIGHT, z * 0.62))
	BuildingParts.add_mesh(self, sketch)
	var bell := MeshSketch.new()
	var rings: Array[Vector2] = [Vector2(0.0, 0.055), Vector2(-0.05, 0.095), Vector2(-0.19, 0.115), Vector2(-0.27, 0.150), Vector2(-0.31, 0.185)]
	for i: int in rings.size() - 1:
		bell.stick(Vector3.UP * rings[i].x, Vector3.UP * rings[i + 1].x, rings[i].y, rings[i + 1].y, 16, BRONZE, i == 0)
	bell.stick(Vector3.UP * 0.07, Vector3.ZERO, 0.02, 0.02, 6, BuildingParts.DARK)
	bell.stick(Vector3.DOWN * 0.2, Vector3.DOWN * 0.36, 0.012, 0.030, 8, BuildingParts.DARK, true)
	# A rope to pull.
	bell.stick(Vector3(0, -0.36, 0), Vector3(0, -0.86, 0), 0.011, 0.014, 6, BuildingParts.CUT_WOOD, true)
	BuildingParts.add_mesh(_bell, bell)
	_bell.position.y = HIGH + 0.24
	add_child(_bell)
	var body := StaticBody3D.new()
	for x: float in [-0.42, 0.42]:
		BuildingParts.add_box(body, Vector3(x, HIGH * 0.5, 0), Vector3(0.15, HIGH, 0.15))
	BuildingParts.add_box(body, Vector3(0, HIGH + 0.08, 0), Vector3(0.34, 0.34, 0.34))
	add_child(body)


func take_hit(_hit: Hit) -> StringName:
	ring()
	return Hit.SILENT


func ring() -> void:
	strokes += 1
	_time = 0.0
	_swing = 0.55
	_since = 0.0
	_sound(4.0, PITCH)


func _sound(volume_db: float, pitch: float) -> void:
	SkillSounds.play(self, &"chapel_bell", _bell.global_position, volume_db, pitch)


func _process(delta: float) -> void:
	_offer()
	if _since == INF:
		return
	_time += delta
	_swing *= exp(-0.55 * delta)
	_bell.rotation.x = _swing * sin(_time * 5.2)
	var before: float = _since
	_since += delta
	for echo: Vector3 in ECHOES:
		if before < echo.x and _since >= echo.x:
			_sound(echo.y, PITCH * echo.z)
	if before < ANSWER and _since >= ANSWER:
		get_tree().call_group(KnockingThing.HEARS, &"on_bell")
		run.learn(thing.get("sets", []))
	if _since > 12.0:
		_since = INF
		_bell.rotation.x = 0.0


func _offer() -> void:
	var at: Vector3 = global_position + Vector3.UP * 1.3
	if Talking.has_button() or get_tree().paused or run.player.global_position.distance_to(global_position) > NEAR or not run.player.hands.things.all(func(one: Carried) -> bool: return one == null):
		return
	Prompt.offer(run.words(thing, "offer"), &"interact", at)
	if Input.is_action_just_pressed(&"interact"):
		ring()
