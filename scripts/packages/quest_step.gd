class_name QuestStep
extends Node3D
## One thing that waits for the player in a quest. The kinds stand in steps/,
## their names in QuestFile.kinds. Several can wait at the same time. Each has
##   static check(step, quest, check)   is it written well?
##   static targets(step)               all steps and ends it can lead to
## and emits `over` with one of these when it is done. It leaves with its node.
## The fields of COMMON are the same for all, see docs/PACKAGE_GUIDE.md.

@warning_ignore("unused_signal")
signal over(to: String)

const COMMON: Array[String] = ["do", "text", "text_de", "sets", "mark"]

var step: Dictionary
var run: QuestRun
## True: it is over, but the player has found out nothing by it.
var in_vain: bool = false


## Over the head of a person or a thing, if the step has "mark": true.
func show_mark(at: Callable) -> void:
	if step.get("mark", false):
		var mark := QuestMark.new()
		mark.place = at
		add_child(mark)


## "unless" names a fact or several: with any of them the step has nothing to do.
func is_off() -> bool:
	var unless: Variant = step.get("unless", [])
	return (unless as Array).any(func(fact: String) -> bool: return run.facts.has(fact)) if unless is Array else run.facts.has(unless)


static func check_unless(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	var unless: Variant = what.get("unless", [])
	for fact: Variant in unless if unless is Array else [unless]:
		if not QuestFile.facts(quest).has(str(fact)):
			c.say("\"unless\" names the fact \"%s\", but nothing sets it" % fact)


## "words", "words_de": what one notices when the step is over; may be left out.
func say_words() -> void:
	if step.has("words"):
		run.tell(run.words(step, "words"))


static func check_said(what: Dictionary, c: PackageCheck) -> void:
	if what.has("words") or what.has("words_de"):
		c.text(what, "words")
		c.text(what, "words_de")


func ground(point: String, above: float = 0.0) -> Vector3:
	return TerrainShape.shared().on_ground(QuestFile.vector(run.quest.points[point]), above)
