class_name Gear
extends Node
## What the player can take in hand, and the one button for it: put_away draws
## and sheathes, use draws and strikes at once, aim draws and guards or aims.
## Nothing breaks and nothing is used up. The menu only reads this node:
##
##     player.gear.choose(&"axe")

## owned or chosen has changed.
signal changed
signal drawn_changed(is_drawn: bool)

const ALL: Array[StringName] = [&"fist", &"sword", &"two_hander", &"halberd", &"spear", &"dagger", &"axe", &"pickaxe", &"cudgel", &"bow", &"crossbow", &"hook", &"bomb", &"boomerang", &"hoist"]
## name and text are translated through data/words/. reach, power, quickness: 0-1, for bars.
const INFO: Dictionary = {
	&"fist": {"name": "Bare hands", "kind": &"blade", "text": "Only knocks people out. The last blow shoves them far.", "reach": 0.2, "power": 0.2, "quickness": 1.0, "hands": 1},
	&"sword": {"name": "Sword", "kind": &"blade", "text": "Quick, and good for everything.", "reach": 0.5, "power": 0.5, "quickness": 0.8, "hands": 1},
	&"two_hander": {"name": "Two-handed sword", "kind": &"blade", "text": "Wide swings that meet several at once.", "reach": 0.7, "power": 0.8, "quickness": 0.45, "hands": 2},
	&"halberd": {"name": "Halberd", "kind": &"pole", "text": "Long and heavy. The last blow throws down.", "reach": 0.9, "power": 0.9, "quickness": 0.3, "hands": 2},
	&"spear": {"name": "Spear", "kind": &"pole", "text": "Quick thrusts from far away, through two at once.", "reach": 1.0, "power": 0.45, "quickness": 0.7, "hands": 2},
	&"dagger": {"name": "Dagger", "kind": &"blade", "text": "Very short, very quick. The last stab goes deep.", "reach": 0.25, "power": 0.3, "quickness": 1.0, "hands": 1},
	&"axe": {"name": "Axe", "kind": &"tool", "text": "Fells trees, and hits hard.", "reach": 0.4, "power": 0.75, "quickness": 0.5, "hands": 2},
	&"pickaxe": {"name": "Pickaxe", "kind": &"tool", "text": "Breaks rock.", "reach": 0.4, "power": 0.8, "quickness": 0.4, "hands": 2},
	&"cudgel": {"name": "Cudgel", "kind": &"blade", "text": "Only knocks people out. The last blow throws down.", "reach": 0.4, "power": 0.5, "quickness": 0.7, "hands": 1},
	&"bow": {"name": "Bow", "kind": &"bow", "text": "Hold, aim, let go.", "reach": 1.0, "power": 0.5, "quickness": 0.7, "hands": 2},
	&"crossbow": {"name": "Crossbow", "kind": &"bow", "text": "Slow to span, flies straight and hits hard.", "reach": 1.0, "power": 0.9, "quickness": 0.3, "hands": 2},
	&"hook": {"name": "Grapnel", "kind": &"hook", "text": "Pulls you up to walls, trees and beams.", "reach": 1.0, "power": 0.1, "quickness": 0.9, "hands": 2},
	&"bomb": {"name": "Bombs", "kind": &"bomb", "text": "Burst rock, fell trees and throw people about. Keep away.", "reach": 0.9, "power": 1.0, "quickness": 0.6, "hands": 1},
	&"boomerang": {"name": "Boomerang", "kind": &"boomerang", "text": "Meets several, brings small things, and comes back.", "reach": 0.8, "power": 0.3, "quickness": 0.7, "hands": 1},
	&"hoist": {"name": "Hoist", "kind": &"hoist", "text": "Lifts and stacks the heaviest things, and swings them.", "reach": 0.8, "power": 0.6, "quickness": 0.4, "hands": 2},
}

## Everything, for now.
var owned: Array[StringName] = ALL.duplicate()
var chosen: StringName = &"sword"
var drawn: bool = false
## Off while a story wants empty hands.
var allowed: bool = true

var _skill: Skill
## The hands were busy in the last picture: the button belonged to something else.
var _was_busy: bool = true
var _listened: bool = false

@onready var _player: Player = get_parent()


func _ready() -> void:
	# After tools and hands have looked at the buttons.
	process_priority = 10
	Sounds.prepare(ArmsSounds.IN_HAND)


static func info(id: StringName) -> Dictionary:
	return INFO[id]


## A new model, standing along its y axis with the right hand at the origin.
static func model(id: StringName) -> Node3D:
	return GearModels.make(id)


## False while the mouse is free, for example over the F1 panel, and while words wait to be read:
## a click is then no blow.
static func listens() -> bool:
	if Reading.takes(&"use"):
		return false
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Device.kind == Device.Kind.PAD or DisplayServer.get_name() == "headless"


func choose(id: StringName) -> void:
	if id not in owned or id == chosen:
		return
	chosen = id
	if drawn:
		draw()
	changed.emit()


func next(step: int) -> void:
	choose(owned[posmod(owned.find(chosen) + step, owned.size())])


## strikes: the button that drew the weapon also makes the first blow.
func draw(strikes: bool = false) -> void:
	if not allowed:
		return
	if INFO[chosen].kind == &"bow":
		var archery := Archery.new()
		archery.crossbow = chosen == &"crossbow"
		_skill = archery
	elif INFO[chosen].kind == &"hook":
		_skill = Hooking.new()
	elif INFO[chosen].kind == &"bomb":
		_skill = Bombing.new()
	elif INFO[chosen].kind == &"hoist":
		_skill = Hoisting.new()
	elif INFO[chosen].kind == &"boomerang":
		_skill = Boomeranging.new()
	else:
		var wielding := Wielding.new()
		wielding.id = chosen
		wielding.strikes_at_once = strikes
		_skill = wielding
	_player.take_up(_skill)
	_tell(true)


func sheathe() -> void:
	if drawn and _player.skill == _skill:
		_player.put_away()


func _tell(now: bool) -> void:
	if drawn != now:
		drawn = now
		drawn_changed.emit(now)


func _process(_delta: float) -> void:
	if drawn and (not is_instance_valid(_skill) or _player.skill != _skill):
		_skill = null
		_tell(false)
	var busy: bool = _is_busy()
	var now: bool = Gear.listens()
	if not busy and not _was_busy and now and _listened:
		if Input.is_action_just_pressed(&"use"):
			draw(true)
		elif Input.is_action_just_pressed(&"put_away") or Input.is_action_just_pressed(&"aim"):
			draw()
	_listened = now
	_was_busy = busy


func _is_busy() -> bool:
	return not allowed or _player.skill != null or _player.other_way != null or not _player.is_physics_processing() \
			or _player.moves.busy() or _player.rooted or _player.hands.free_hands() < 2 or _player.life.is_down()
