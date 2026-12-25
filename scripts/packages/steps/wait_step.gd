class_name WaitStep
extends QuestStep
## "wait": until enough is known. This is how threads of a quest come together:
## one waits here for facts that the others set.
##   facts   names of facts
##   least   so many of them are enough; all of them if left out
##   words, words_de   what one notices then, may be left out
##   done    where it goes on


static func targets(what: Dictionary) -> Array[String]:
	return [what.done]


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["facts", "least", "words", "words_de", "done"] as Array[String]))
	var facts: Array = c.list(what, "facts", 1, 40)
	c.number(what, "least", 1, facts.size(), false)
	var known: Array[String] = QuestFile.facts(quest)
	for fact: Variant in facts:
		if not known.has(str(fact)):
			c.say("waits for the fact \"%s\", but no step sets it" % fact)
	check_said(what, c)
	QuestFile.check_way(what, "done", quest, c)


func _process(_delta: float) -> void:
	var there: Array = (step.facts as Array).filter(func(fact: String) -> bool: return run.facts.has(fact))
	if there.size() >= int(step.get("least", (step.facts as Array).size())):
		set_process(false)
		say_words()
		over.emit(step.done)
