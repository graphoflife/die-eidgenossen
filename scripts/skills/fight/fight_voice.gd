class_name FightVoice
extends RefCounted
## What is said around a fight. The master explains the mistake, the youth
## boasts, the halberdier saves his breath. Lines: data/fight_lines.json.

## Not more often than this, seconds.
const PAUSE: float = 2.6

var quiet: bool = false

var _last: int = -100000


func _say(group: String, seconds: float, always: bool = false) -> void:
	var now: int = Time.get_ticks_msec()
	if quiet or not always and now - _last < PAUSE * 1000.0:
		return
	_last = now
	Lines.say(group, seconds)


func greet(against: Array[Opponent]) -> void:
	_say("fight_two_start" if against.size() > 1 else "fight_%s_start" % against[0].temper.id, 4.0, true)


func hit(who: Opponent) -> void:
	if who.me.hits_left > 0:
		_say("fight_%s_hit" % who.temper.id, 2.0)


## Why did it land? That is what one can learn from.
func struck(hero: Combatant, by: Opponent) -> void:
	if hero.hits_left <= 0:
		return
	if by.temper.id != &"master":
		_say("fight_%s_struck" % by.temper.id, 2.2)
	elif hero.strength < 0.15:
		_say("fight_master_tired", 2.6)
	else:
		_say("fight_master_struck", 2.4)


func broken(by: Opponent) -> void:
	_say("fight_master_broken" if by.temper.id == &"master" else "fight_%s_struck" % by.temper.id, 2.6)


func over(won: bool, against: Array[Opponent]) -> void:
	var who: String = "two" if against.size() > 1 else String(against[0].temper.id)
	_say("fight_%s_%s" % [who, "won" if won else "lost"], 4.5, true)


func left() -> void:
	_say("fight_left", 3.5, true)
