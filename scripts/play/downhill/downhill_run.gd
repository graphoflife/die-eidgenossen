class_name DownhillRun
extends Node3D
## One of the great downhill courses, ready to ski: the piste, start and finish,
## the clock with the best time, and one key that takes one back to the start.
## Needs a DownhillShape below it.

signal began
## Time at a named place; `against` = seconds behind the best run, INF without one.
signal split(id: StringName, seconds: float, against: float)
signal arrived(seconds: float, best: bool)

## The skier waits so many metres before the line of the start, and the clock
## starts as far behind it.
@export var before_start: float = 3.0
@export var clock_after: float = 4.0
## After a fall one stands on the skis again so soon, seconds, and glides on so fast, m/s.
@export var up_again: float = 1.3
@export var goes_on_with: float = 9.0
## Landing harder than this throws one over, m/s into the snow; the practice piste is stricter.
@export var hard_landing: float = 17.0
@export var hits_from: float = 6.0
## Whoever is so far beside the groomed snow, metres, for so long, is set back.
@export var too_far: float = 28.0
@export var lost_seconds: float = 1.2
## Who arrives this near to the start stands on the skis at once, metres.
@export var starts_within: float = 45.0

const BEST_FILE: String = "user://ski_times.cfg"

var course: SkiCourse
var race := Race.new()
var skis: AlpineSkiing

## This run, and the best one, which goes along as a ghost.
var log_now := RunLog.new()
var log_best: RunLog
var ghost := GhostSkier.new()

var spectators: Spectators

var _nets: Array[PisteNet] = []
var _splits: Array[StringName] = []
var _ribbons: Array[CourseRibbon] = []
var _lost: float = 0.0
var _fallen: float = -1.0
var _start: float = 0.0
var _finish: float = 0.0


func _enter_tree() -> void:
	course = (TerrainShape.shared() as DownhillShape).course
	SkiSnow.lay(course.snow)


func _exit_tree() -> void:
	SkiSnow.take_away(course.snow)


func build_ahead() -> void:
	course = (TerrainShape.shared() as DownhillShape).course
	_ribbons = CourseRibbon.all_of(course)
	var lines: Array[PackedVector2Array] = CourseFittings.nets(course)
	for line: PackedVector2Array in lines:
		_nets.append(PisteNet.along(line))
	spectators = Spectators.make(CourseFittings.crowds(course, lines))


func _ready() -> void:
	Ahead.finish(self)
	add_to_group(&"downhill")
	for ribbon: CourseRibbon in _ribbons:
		add_child(ribbon)
	for net: PisteNet in _nets:
		add_child(net)
	add_child(spectators)
	_start = course.marks[&"start"]
	_finish = course.marks[&"finish"]
	race.middle = course.middle
	race.from = _start + clock_after
	race.to = _finish
	race.best = _read_best()
	race.tells = false
	log_best = RunLog.kept(course.id) if Options.remembers else null
	race.started.connect(func() -> void: log_now.clear())
	race.finished.connect(_on_finished)
	race.broken_off.connect(ghost.hide)
	add_child(race)
	for gate: Vector3 in CourseFittings.gates(course):
		race.add_gate(gate.x, gate.y, false, gate.z)
	ghost.run = log_best
	add_child(ghost)
	for id: String in course.card.get("splits", []):
		_splits.append(StringName(id))
	add_child(CourseThings.start_hut(course, _start - before_start - 0.8))
	add_child(CourseThings.arch(course, _finish, tr("ski.finish")))
	if course.card.has("bridge"):
		add_child(CourseThings.rail_bridge(course, course.marks[StringName(course.card.bridge.at)] + float(course.card.bridge.after), course.card.bridge.half))
	_offer(course.middle(_start - before_start - 1.5), "ski.put_on")
	_offer(course.middle(_finish + 24.0) + Vector2(4.0, 0.0), "ski.to_the_start")
	_credit()
	_welcome()


func _offer(at: Vector2, words: String) -> void:
	var spot := Interactable.new()
	spot.text = tr(words)
	spot.radius = 5.0
	spot.position = TerrainShape.shared().on_ground(at, 1.0)
	spot.used.connect(func() -> void:
		if skis == null:
			start())
	add_child(spot)


func _credit() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var credit: Label = Ink.over_picture(Ink.label("©swisstopo", Ink.SMALL, Ink.SOFT))
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(credit)


## Who comes to the start in winter stands on the skis as soon as the picture is there.
func _welcome() -> void:
	await get_tree().process_frame
	while Journey.is_busy():
		await get_tree().process_frame
	var who: Player = _player()
	if who == null or who.other_way != null:
		return
	var away: float = Vector2(who.global_position.x, who.global_position.z).distance_to(course.middle(_start))
	if away < starts_within and Weather.snow_cover_at(who.global_position.y) > 0.4:
		start()


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


## On the skis at the top, from wherever one is.
func start() -> void:
	var who: Player = _player()
	if Weather.snow_cover_at(who.global_position.y) < 0.4:
		Season.use(&"winter")
	var down: float = _start - before_start
	var ahead: Vector2 = course.ahead_at(down)
	who.put_at(TerrainShape.shared().on_ground(course.middle(down), 0.05), atan2(-ahead.x, -ahead.y))
	skis = AlpineSkiing.new(true)
	skis.run.hard_landing = hard_landing
	skis.run.hits_from = hits_from
	who.go_by(skis)
	skis.did.connect(_on_did)
	_fallen = -1.0
	_lost = 0.0
	Prompt.hints(HowTo.pairs(HowTo.find(&"piste")))
	if log_best != null:
		Prompt.tell(_words("best_run", log_best.seconds, log_best.missed), 4.0)
	began.emit()


func _on_did(what: StringName) -> void:
	if what == &"fell":
		_fallen = 0.0
		spectators.gasp(_player().global_position)


func _process(delta: float) -> void:
	var who: Player = _player()
	if who == null or not is_instance_valid(skis) or who.other_way != skis:
		skis = null
		return
	if Input.is_action_just_pressed(&"interact"):
		start()
		return
	_live_run(who)
	if _fallen >= 0.0:
		_fallen += delta
		if _fallen > up_again:
			set_back()
		return
	var at: Vector2 = course.nearest(who.global_position.x, who.global_position.z)
	var off: bool = at == Vector2.INF or absf(at.y) > course.half_at(at.x) + too_far
	_lost = _lost + delta if off else 0.0
	if _lost > lost_seconds:
		set_back()


## Back on the skis, on the piste, where one left it; the clock runs on.
func set_back() -> void:
	_fallen = -1.0
	_lost = 0.0
	var who: Player = _player()
	var at: Vector2 = course.nearest(who.global_position.x, who.global_position.z)
	var down: float = race.reached() if race.running else (at.x if at != Vector2.INF else _start)
	var inside: float = maxf(course.half_at(down) - 3.0, 0.0)
	var aside: float = clampf(at.y, -inside, inside) if at != Vector2.INF and absf(at.x - down) < 12.0 else 0.0
	var ahead: Vector2 = course.ahead_at(down)
	var spot: Vector3 = TerrainShape.shared().on_ground(course.middle(down) + Vector2(-ahead.y, ahead.x) * aside, 0.05)
	var next: Vector3 = TerrainShape.shared().on_ground(course.middle(down + 4.0) + Vector2(-ahead.y, ahead.x) * aside, 0.05)
	skis.put_back(spot, (next - spot).normalized() * goes_on_with)


# --- Times ----------------------------------------------------------------------------------

## Writes the run down, tells the splits and moves the ghost.
func _live_run(who: Player) -> void:
	if not race.running:
		ghost.hide()
		return
	log_now.write(race.seconds, who.global_position, skis.run.yaw, skis.run.tilt, skis.run.tuck)
	ghost.show_at(race.seconds, who.global_position)
	var i: int = log_now.splits.size()
	if i >= _splits.size() or race.reached() < course.marks[_splits[i]]:
		return
	log_now.splits.append(race.seconds)
	var against: float = race.seconds - log_best.splits[i] if log_best != null and i < log_best.splits.size() else INF
	split.emit(_splits[i], race.seconds, against)
	Prompt.tell("%s   %s%s" % [_name_of(_splits[i]), Race.clock(race.seconds), "" if against == INF else "   %+.2f" % against], 2.6)


func _name_of(id: StringName) -> String:
	for mark: Dictionary in course.card.marks:
		if StringName(mark.id) == id:
			return Words.of(mark, "name")
	return id


## A clean run always counts more than one with missed gates; without any clean
## one, the fastest of the others is the best so far and leaves its ghost too.
func _on_finished(seconds: float, missed: int, clean_best: bool) -> void:
	ghost.hide()
	var first: bool = log_best == null
	var best: bool = clean_best
	if missed > 0:
		best = race.best == INF and (first or log_best.missed > 0 and seconds < log_best.seconds)
	if clean_best:
		_keep_best(seconds)
	if best or missed == 0 and (first or log_best.missed > 0):
		log_now.seconds = seconds
		log_now.missed = missed
		log_best = log_now
		log_now = RunLog.new()
		ghost.run = log_best
		if Options.remembers:
			log_best.keep(course.id)
	Prompt.tell(_words("done_best" if best else "done", seconds, missed), 6.0)
	arrived.emit(seconds, best)
	Prompt.hints([[&"interact", tr("ski.again")]], 12.0)


func _words(id: String, seconds: float, missed: int) -> String:
	return SkiTexts.of(id + "_missed") % [Race.clock(seconds), missed] if missed > 0 else SkiTexts.of(id) % Race.clock(seconds)


func _read_best() -> float:
	var file := ConfigFile.new()
	return file.get_value("best", course.id, INF) if file.load(BEST_FILE) == OK else INF


func _keep_best(seconds: float) -> void:
	if not Options.remembers:
		return
	var file := ConfigFile.new()
	file.load(BEST_FILE)
	file.set_value("best", course.id, seconds)
	file.save(BEST_FILE)
