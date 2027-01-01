class_name Drinking
extends Skill
## One cup, from the table to the mouth. What it does belongs to Influence.

const THINGS: Dictionary = {
	&"cider": {text = "Drink a cup of cider", drunk = 0.10, line = "drink_cider"},
	&"wine": {text = "Drink a cup of wine", drunk = 0.19, line = "drink_wine"},
	&"spirit": {text = "Take burnt wine (medicine!)", drunk = 0.42, numb = 0.10, line = "drink_spirit"},
	&"water": {text = "Drink water and eat bread", sober = 0.45, line = "drink_water"},
	&"poppy": {text = "Take the poppy drink", numb = 0.75, line = "drink_poppy"},
	&"smoke": {text = "Breathe the henbane smoke", dream = 0.85, line = "drink_smoke"},
	&"theriac": {text = "Buy theriac from Venice", line = "drink_theriac"},
}
const SECONDS: float = 1.7

var what: StringName = &"wine"

var _cup: Node3D
var _time: float = 0.0
var _swallowed: bool = false


func _begin() -> void:
	_cup = Tools.cup()
	motion.grip_thick[1] = 0.035
	_cup.top_level = true
	add_child(_cup)


func _work(delta: float) -> void:
	_time += delta
	player.speed_limit = 1.2
	motion.act = &"drink"
	motion.act_time = clampf(_time / SECONDS, 0.0, 1.0)
	var up: float = smoothstep(0.1, 0.55, _time) * smoothstep(SECONDS, SECONDS - 0.4, _time)
	var tilt: float = smoothstep(0.45, 1.0, _time) * smoothstep(SECONDS - 0.2, SECONDS - 0.55, _time)
	var place: Transform3D = Skill.pointing(Vector3(0.26, 1.02, -0.30).lerp(Vector3(0.045, 1.60, -0.17), up), Vector3(0, cos(tilt * 1.25), sin(tilt * 1.25)), Vector3.FORWARD)
	motion.grips = [Transform3D.IDENTITY, place]
	motion.grip_weight = Vector2(0, 1)
	_cup.global_transform = out(place)
	if _time > 0.95 and not _swallowed:
		_swallowed = true
		_swallow()
	if _time > SECONDS:
		player.put_away()


func _swallow() -> void:
	var thing: Dictionary = THINGS[what]
	sound(&"drip", player.global_position + Vector3.UP * 1.6, -2.0, 0.7)
	for kind: StringName in Influence.KINDS:
		if thing.has(kind):
			influence.take(kind, thing[kind])
	if thing.has("sober"):
		influence.sober_up(thing.sober)
	if influence.drunk > 0.75 and randf() < 0.6:
		Lines.say("drink_much", 3.6, influence.drunk)
	else:
		Lines.say(thing.line, 3.2, influence.drunk)
