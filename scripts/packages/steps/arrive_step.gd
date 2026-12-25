class_name ArriveStep
extends QuestStep
## "arrive": the player comes near a point, in whatever way.
##   to     the point
##   near   metres, 3 if left out
##   away   true: the player goes further away from it than `near`
##   unless             a fact or a list: once one is known, arriving means nothing any more
##   words, words_de    what one notices then, may be left out
##   done   where it goes on


static func targets(what: Dictionary) -> Array[String]:
	return [what.done]


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["to", "near", "away", "unless", "words", "words_de", "done"] as Array[String]))
	c.one_of(what, "to", QuestFile.names(quest, "points"))
	c.number(what, "near", 0.5, 200.0, false)
	if what.has("away") and not what.away is bool:
		c.say("\"away\" is true or false")
	check_unless(what, quest, c)
	check_said(what, c)
	QuestFile.check_way(what, "done", quest, c)


func _ready() -> void:
	show_mark(func() -> Vector3: return ground(step.to, 1.5))


func _process(_delta: float) -> void:
	var away: Vector2 = Vector2(run.player.global_position.x, run.player.global_position.z) - QuestFile.vector(run.quest.points[step.to])
	if is_off():
		return
	if (away.length() < float(step.get("near", 3.0))) != step.get("away", false):
		set_process(false)
		say_words()
		over.emit(step.done)
