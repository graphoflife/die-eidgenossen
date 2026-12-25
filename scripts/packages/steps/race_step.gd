class_name RaceStep
extends QuestStep
## "race": along a course of the quest, through its gates, against the clock.
##   course     name of the course
##   by         what one rides on: see BY
##   from       point where one stands at the beginning
##   done       all gates and the finish
##   missed     arrived, but a gate was left out
##   given_up   left the course or got off
## The best time is kept for each quest and course.

## For now only skis. A car or a boat becomes one line here.
const BY: Array[String] = ["race_skis", "free_skis"]

var race: Race
var _others: Array[Race] = []


static func outcomes() -> Array[String]:
	return ["done", "missed", "given_up"]


static func targets(what: Dictionary) -> Array[String]:
	var found: Array[String] = []
	found.assign(outcomes().filter(func(way: String) -> bool: return what.has(way)).map(func(way: String) -> String: return what[way]))
	return found


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, QuestStep.COMMON + (["course", "by", "from"] as Array[String]) + outcomes())
	c.one_of(what, "course", quest.courses.keys() if quest.get("courses") is Dictionary else [])
	c.one_of(what, "by", BY)
	c.one_of(what, "from", quest.points.keys() if quest.get("points") is Dictionary else [])
	for way: String in outcomes():
		QuestFile.check_way(what, way, quest, c)


func _ready() -> void:
	var course: Dictionary = run.quest.courses[step.course]
	for other: Node in get_tree().get_nodes_in_group(Race.GROUP):
		if other is Race:
			_others.append(other)
			(other as Race).rest(true)
	race = Race.along(PackedVector2Array((course.line as Array).map(func(p: Array) -> Vector2: return QuestFile.vector(p))))
	race.from = course.start
	race.to = course.finish
	race.best = run.state.number("best_" + str(step.course), INF)
	add_child(race)
	var gates: Array = course.get("gates", [])
	for i: int in gates.size():
		race.add_gate(gates[i][0], gates[i][1], i % 2 == 1, course.get("gate_width", 4.0))
	race.finished.connect(_on_finished)
	race.broken_off.connect(func() -> void: over.emit(step.given_up))
	var at: Vector2 = QuestFile.vector(run.quest.points[step.from])
	var to: Vector2 = race.middle.call(race.from + 5.0) - at
	var yaw: float = atan2(-to.x, -to.y)
	run.player.put_at(TerrainShape.shared().on_ground(at, 0.05), yaw)
	var racing: bool = step.by == "race_skis"
	run.player.go_by(AlpineSkiing.new(racing, SkiOutfit.Kind.RACE if racing else SkiOutfit.Kind.JACKET))


## Got off before the start: that also counts as given up.
func _process(_delta: float) -> void:
	if not race.running and run.player.other_way == null:
		set_process(false)
		over.emit(step.given_up)


func _on_finished(seconds: float, missed: int, best: bool) -> void:
	set_process(false)
	if best:
		run.state.keep("best_" + str(step.course), seconds)
	over.emit(step.done if missed == 0 else step.missed)


func _exit_tree() -> void:
	for other: Race in _others:
		if is_instance_valid(other):
			other.rest(false)
