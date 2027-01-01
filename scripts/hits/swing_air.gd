class_name SwingAir
extends Node
## The air a blow moves: watches one SwordPlay and starts the woosh so early that its loudest
## moment falls on the fastest one of the blade. A held blow is silent until it falls, one that is
## broken off stays silent. While it is held one hears the air being drawn in, and where it meets
## something the woosh makes room for the hit. Anything thrown or cast goes through at().

## Every file arms/swish... has its loudest moment here, seconds; tools/cut_style.py takes care of it.
const PEAK: float = 0.24
## A tool that is not led by a SwordPlay is fastest so long before it meets, seconds.
const BEFORE_HIT: float = 0.015
const STEP: float = 1.0 / 120.0
const LOOKS_AHEAD: int = 200
## The tip is about so far from the hand, metres; only its fastest moment counts.
const TIP: float = 0.9
## Held so long before one hears it, seconds, and how loud, dB.
const GATHERS: StringName = &"arms/gathers"
const GATHERS_AFTER: float = 0.18
const GATHERS_DB: float = -1.0
## The woosh is gone so quickly once the blow meets, seconds.
const MAKES_ROOM: float = 0.04

var play: SwordPlay
var tool: StringName
## Where it is heard: a function without arguments that gives a place.
var place: Callable
var louder: float = 0.0

var _heard: int = 0
var _gathered: int = 0
var _air: AudioStreamPlayer3D
## The blow that has been looked at, and the seconds to its fastest moment.
var _seen: int = 0
var _left: float = 0.0


func _init(p_play: SwordPlay, p_tool: StringName, p_place: Callable, p_louder: float = 0.0) -> void:
	play = p_play
	tool = p_tool
	place = p_place
	louder = p_louder
	# After all who lead a weapon.
	process_priority = 5


func _process(delta: float) -> void:
	if _air != null and play.frozen > 0.0:
		_quiet(MAKES_ROOM)
	if play.held_back and play.striking() and play.blows != _gathered and play.held_for > GATHERS_AFTER:
		_gathered = play.blows
		_air = SkillSounds.play(self, GATHERS, place.call(), GATHERS_DB + louder)
	# In a slow picture the blow may be past before its air was heard; it still comes, unless something was met.
	var missed: bool = play.met and (_seen != play.blows or play.frozen > 0.0 or play.rebounds)
	if play.blows == _heard or play.held_back or missed or not play.striking():
		if play.blows == _gathered and _heard != _gathered and not play.striking():
			_quiet(0.12)
		return
	if _seen != play.blows:
		_seen = play.blows
		_left = _seconds_to_fastest()
	elif play.frozen <= 0.0:
		_left -= delta
	var row: Array = ArmsSounds.strong_swish(tool) if play.is_heavy else ArmsSounds.swish(tool)
	var pitch: float = row[2]
	if _left - PEAK / pitch > delta * 0.5:
		return
	_heard = play.blows
	_quiet(0.08)
	_air = at(self, row[0], place.call(), float(row[1]) + louder, pitch, _left)


func _quiet(seconds: float) -> void:
	if is_instance_valid(_air):
		SkillSounds.hush(_air, seconds)
	_air = null


## Its loudest moment comes in so many seconds, at most PEAK / pitch.
static func at(parent: Node, id: StringName, where: Vector3, volume_db: float, pitch: float, seconds: float = 0.03) -> AudioStreamPlayer3D:
	return SkillSounds.play(parent, id, where, volume_db, pitch, 0.0, maxf(PEAK - maxf(seconds, 0.0) * pitch, 0.0))


## Each weapon has a curve of its own: a halberd is fastest high up, a sword where it meets. So the
## blow is struck to its end in thought and measured. Seconds from now.
func _seconds_to_fastest() -> float:
	var ahead: SwordPlay = play.twin()
	var falls_from: float = ahead.seconds_to_hit() - ahead.seconds_of_fall()
	var most: float = 0.0
	var best: float = 0.0
	var last := Vector3.INF
	for i: int in LOOKS_AHEAD:
		ahead.advance(STEP)
		if ahead.met or not ahead.striking():
			break
		var tip: Vector3 = ahead.place(STEP) * Vector3(0, TIP, 0)
		var pace: float = tip.distance_to(last) if last != Vector3.INF else 0.0
		last = tip
		if ahead.time > falls_from and pace > most:
			most = pace
			best = (i + 0.5) * STEP
	return best
