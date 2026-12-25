class_name LookStep
extends QuestStep
## "look": something can be looked at closely. Nobody says so: the button only
## appears when one stands before it and looks that way.
##   at                  the point
##   above               metres over the ground, 1 if left out
##   near                metres, 2.4 if left out
##   offer, offer_de     what the button does, "Look at the cut"
##   words, words_de     what one sees; nobody speaks it
##   unless              a fact or a list: once one is known there is nothing to see here any more
##   done                where it goes on

## The thing must stand within this angle to the left or right, degrees.
const LOOKED_AT: float = 38.0

var _place: Vector3


static func targets(what: Dictionary) -> Array[String]:
	return [what.done]


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["at", "above", "near", "offer", "offer_de", "words", "words_de", "unless", "done"] as Array[String]))
	c.one_of(what, "at", QuestFile.names(quest, "points"))
	c.number(what, "above", -20.0, 60.0, false)
	c.number(what, "near", 0.5, 30.0, false)
	check_unless(what, quest, c)
	for field: String in ["offer", "offer_de", "words", "words_de"]:
		c.text(what, field)
	QuestFile.check_way(what, "done", quest, c)


func _ready() -> void:
	# Before the skills, which may want the same button.
	process_priority = -15
	_place = ground(step.at, step.get("above", 1.0))
	show_mark(func() -> Vector3: return _place)


func _process(_delta: float) -> void:
	if not _is_before_it():
		return
	Prompt.offer(run.words(step, "offer"), &"interact", _place)
	if Input.is_action_just_pressed(&"interact"):
		set_process(false)
		run.tell(run.words(step, "words"))
		over.emit(step.done)


func _is_before_it() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if is_off():
		return false
	if camera == null or Talking.has_button() or get_tree().paused:
		return false
	if run.player.global_position.distance_to(_place) > float(step.get("near", 2.4)) + 1.0:
		return false
	# Seen from the player, not from the camera: what lies between the two is behind them.
	var way: Vector3 = _place - run.player.global_position
	var level := Vector2(way.x, way.z)
	var view := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z)
	return level.length() < 0.5 or absf(view.angle_to(level)) < deg_to_rad(LOOKED_AT)
