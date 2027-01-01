class_name FightLesson
extends Fencing
## The master shows it once: stop a cut, throw one back and answer, step out
## of the way. Nobody loses here; he only goes on when it has worked.

enum Stage {GUARD, PARRY, STEP, ANSWER, DONE}

@export var guards_needed: int = 2
## He shows every cut so long, seconds.
@export var slow_warning: float = 1.05
@export var seconds_at_the_end: float = 3.5

var stage: Stage = Stage.GUARD

var _master: Opponent
var _usual: FightTemper
var _guarded: int = 0
var _leaves_in: float = -1.0
var _stepped: bool = false


func _begin() -> void:
	_master = opponents[0]
	_usual = _master.mind.temper
	var slow: FightTemper = FightTemper.master()
	slow.warning = slow_warning
	slow.least_warning = slow_warning
	slow.pause = Vector2(1.3, 1.8)
	slow.feints = 0.0
	slow.heavy = 0.0
	slow.thrusts = 0.0
	slow.guards = 0.0
	slow.steps_back = 0.0
	_master.mind.temper = slow
	speaker.quiet = true
	super()
	Lines.teach("lesson_guard", 6.0)


func _end() -> void:
	super()
	_master.mind.temper = _usual


func _work(delta: float) -> void:
	me.hits_left = me.hits_most
	_master.me.hits_left = _master.me.hits_most
	if stage == Stage.STEP and me.safe:
		_stepped = true
	super(delta)
	hud.hearts = Vector2i(-1, -1)
	if _leaves_in > 0.0:
		_leaves_in -= delta
		if _leaves_in <= 0.0:
			finished.emit(true)
			player.put_away.call_deferred()


func _on_struck(outcome: Combatant.Outcome, by_hero: bool) -> void:
	super(outcome, by_hero)
	match stage:
		Stage.GUARD:
			if not by_hero and outcome in [Combatant.Outcome.GUARDED, Combatant.Outcome.PARRIED]:
				_guarded += 1
				if _guarded >= guards_needed:
					_go_on(Stage.PARRY, "lesson_parry")
		Stage.PARRY:
			if not by_hero and outcome == Combatant.Outcome.PARRIED:
				_go_on(Stage.ANSWER, "lesson_answer")
			elif not by_hero and outcome == Combatant.Outcome.GUARDED:
				Lines.teach("lesson_early", 2.6)
		Stage.ANSWER:
			if by_hero and outcome == Combatant.Outcome.HIT:
				_go_on(Stage.STEP, "lesson_step")
		Stage.STEP:
			if not by_hero and (outcome == Combatant.Outcome.DODGED or outcome == Combatant.Outcome.SHORT and _stepped):
				_go_on(Stage.DONE, "lesson_done")
				_leaves_in = seconds_at_the_end


func _go_on(next: Stage, line: String) -> void:
	stage = next
	_stepped = false
	Lines.teach(line, 6.0)
