extends Node
## Open tools/lauberhorn_test.tscn and press F6. A skier, steered by pad events
## alone, goes down the whole Lauberhorn; then falls, getting lost, starting again.
## With `pictures` set, it only takes pictures on the way, in a real window; with
## `speed` it measures how long a picture takes at 130 km/h, alone on the computer.

@export var parts: Array[String] = []
## Which course: a region <course>_2026 with a scene of the same name.
@export var which: String = "lauberhorn"
## Published heights: name of the mark, metres above the sea, how far off it may lie.
const HEIGHTS: Dictionary[String, Array] = {
	"lauberhorn": [[&"start", 2315.0, 8.0], [&"hundschopf", 1975.0, 12.0], [&"kernen", 1825.0, 10.0], [&"hanegg", 1590.0, 15.0], [&"finish", 1287.0, 8.0]],
	"corviglia": [[&"start", 2840.0, 15.0], [&"finish", 2040.0, 10.0]],
	"piste_nationale": [[&"start", 2514.0, 8.0], [&"finish", 1545.0, 8.0]]}
## Where `speed` measures: name of the mark, metres after it.
const MEASURED: Dictionary[String, Array] = {
	"lauberhorn": [[&"start", 120.0], [&"minsch", -10.0], [&"hanegg", 20.0]],
	"corviglia": [[&"start", 120.0], [&"rominger", -20.0], [&"laerchen", 20.0]],
	"piste_nationale": [[&"bella", 0.0], [&"mur", -20.0], [&"last", -20.0]]}
## The steepest piece lies just behind this mark: name, least rise over run.
const STEEPEST: Dictionary[String, Array] = {"lauberhorn": [&"hundschopf", 0.8], "corviglia": [&"start", 0.75], "piste_nationale": [&"mur", 0.6]}
## Folder for pictures; empty = test.
@export var pictures: String = ""
@export var speed: bool = false
## Pictures at these places of the course: name of the mark, metres after it, and
## perhaps where one looks, in degrees from north to the east; else as in play.
const SHOTS: Dictionary = {
	"start": [&"start", 1.0], "eiger": [&"start", 0.0, 128.0], "upper": [&"start", 190.0], "kurve": [&"kurve", 5.0], "hundschopf_before": [&"hundschopf", -55.0], "hundschopf": [&"hundschopf", -3.0], "hundschopf_air": [&"hundschopf", 22.0],
	"minsch": [&"minsch", 2.0], "alpweg": [&"alpweg", 15.0], "kernen": [&"kernen", 5.0], "water": [&"water", -45.0], "langen": [&"langen", 30.0],
	"langen_hut": [&"langen", 285.0], "hanegg": [&"hanegg", 60.0], "seilers": [&"seiler", -75.0], "silber": [&"silber", 5.0], "ziel_s": [&"ziel_s", 5.0], "schuss": [&"schuss", 10.0], "finish": [&"finish", -30.0], "finish_right": [&"finish", 5.0, 75.0], "finish_end": [&"finish", 35.0, -10.0]}

var _player: Player
var _rig: Node3D
var _run: DownhillRun
var _pilot := CoursePilot.new()
var _failures: int = 0
var _deepest: float = 0.0
var _fastest: float = 0.0
var _falls: Array[String] = []
var _flights: Array[String] = []
var _flying: bool = false
var _passed: Dictionary[StringName, String] = {}
var _seconds: float = 0.0
var _splits: Array[String] = []
var _missed_at: Array[String] = []


func _ready() -> void:
	Options.for_tools = true
	DayClock.running = false
	WorldTime.use(2026)
	Season.use(&"winter")
	Weather.jump_to(&"clear")
	DayClock.set_hours(12.2)
	var began: int = Time.get_ticks_msec()
	var place: Node = (load("res://scenes/%s_2026.tscn" % which) as PackedScene).instantiate()
	Ahead.build(place)
	add_child(place)
	print("place built in %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	print("      land: %s" % [LandStore.times])
	Ahead.times.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("      parts: %s" % [Ahead.times.slice(0, 12)])
	_player = place.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_run = place.get_node("World/Run")
	add_child(_pilot)
	_pilot.course = _run.course
	_pilot.gates = CourseFittings.gates(_run.course)
	_run.split.connect(func(id: StringName, seconds: float, against: float) -> void: _splits.append("%s %.1f (%+.1f)" % [id, seconds, against]))
	await _wait(1.0)
	if speed:
		await _measure()
	elif pictures != "":
		await _take_pictures()
	else:
		for part: String in ["land", "fittings", "train", "back", "upright", "tuck"] if parts.is_empty() else parts:
			await call(&"_test_" + part)
		print("lauberhorn test: %d failure(s), %.0f s of play" % [_failures, Time.get_ticks_msec() / 1000.0])
	get_tree().quit(1 if _failures > 0 else 0)


func _process(delta: float) -> void:
	if _run == null or _run.skis == null or not is_instance_valid(_run.skis):
		return
	_seconds += delta
	var at: Vector3 = _player.global_position
	var r: SkiRun = _run.skis.run
	_fastest = maxf(_fastest, r.speed())
	_deepest = maxf(_deepest, TerrainShape.shared().height_at(at.x, at.z) - at.y)
	var down: float = _run.course.nearest(at.x, at.z).x
	if _flying and not r.flying and r.last_air > 0.35:
		_flights.append("%d m: %.1f s, %.0f m" % [down, r.last_air, r.last_leap])
	_flying = r.flying
	for id: StringName in _run.course.marks:
		if not _passed.has(id) and down > _run.course.marks[id]:
			_passed[id] = "%s %.1f s %.0f km/h" % [id, _run.race.seconds, r.speed() * 3.6]


func _test_land() -> void:
	var course: SkiCourse = _run.course
	var shape: DownhillShape = TerrainShape.shared()
	for one: Array in HEIGHTS[_run.course.id]:
		var at: Vector2 = course.middle(course.marks[one[0]])
		var high: float = shape.sea_height(shape.height_at(at.x, at.y))
		_check("%s lies at its height" % one[0], absf(high - one[1]) < one[2], "%.0f m, published %.0f m" % [high, one[1]])
	var steepest: float = 0.0
	for i: int in 60:
		var down: float = course.marks[STEEPEST[course.id][0]] - 20.0 + i
		var a: Vector2 = course.middle(down)
		var b: Vector2 = course.middle(down + 5.0)
		steepest = maxf(steepest, (shape.height_at(a.x, a.y) - shape.height_at(b.x, b.y)) / 5.0)
	_check("it is steep at %s" % STEEPEST[course.id][0], steepest > STEEPEST[course.id][1], "%.0f degrees" % rad_to_deg(atan(steepest)))
	# Nearer to the border the land runs out into the coarser far land.
	var out: float = 0.0
	for i: int in course.line.size():
		var down: float = i * SkiCourse.APART
		var ahead: Vector2 = course.ahead_at(down)
		for side: float in [-1.0, 1.0]:
			var edge: Vector2 = course.line[i] + Vector2(-ahead.y, ahead.x) * course.half_at(down) * side
			out = maxf(out, maxf(absf(edge.x), absf(edge.y)))
	_check("all groomed snow lies on the fine land", out < TerrainShape.HALF - TrueShape.RIM, "%.0f m to the border" % (TerrainShape.HALF - out))


func _test_fittings() -> void:
	var course: SkiCourse = _run.course
	var gates: Array[Vector3] = CourseFittings.gates(course)
	var tight: float = INF
	for gate: Vector3 in gates:
		tight = minf(tight, course.half_at(gate.x) - absf(gate.y) - gate.z - PisteGate.CLOTH)
	_check("gates stand on the piste", gates.size() > 20 and tight > 0.0, "%d gates, %.1f m to the edge" % [gates.size(), tight])
	var long: float = 0.0
	var inside: float = INF
	var nets: Array[PackedVector2Array] = CourseFittings.nets(course)
	for net: PackedVector2Array in nets:
		for i: int in net.size():
			if i > 0:
				long += net[i].distance_to(net[i - 1])
			var at: Vector2 = course.nearest(net[i].x, net[i].y)
			if at != Vector2.INF and at.x < course.long:
				inside = minf(inside, absf(at.y) - course.half_at(at.x))
	_check("nets stand beside the piste, never on it", nets.size() > 3 and inside > 1.0, "%d nets, %.0f m, %.1f m from the piste" % [nets.size(), long, inside])
	var people: int = 0
	var nearest: float = INF
	for crowd: Spectators.Crowd in _run.spectators.crowds:
		people += crowd.spots.size()
		for spot: Vector4 in crowd.spots:
			var at: Vector2 = course.nearest(spot.x, spot.z)
			if at != Vector2.INF:
				nearest = minf(nearest, absf(at.y) - course.half_at(at.x))
	_check("spectators stand behind the nets", people > 60 and people < 200 and nearest > PisteGate.TOUCH + 2.0, "%d in %d crowds, %.1f m from the piste" % [people, _run.spectators.crowds.size(), nearest])
	var note := RunLog.new()
	note.seconds = 12.5
	note.splits = [3.0, 7.0]
	for i: int in 30:
		note.write(i * 0.05, Vector3(i, 0, -i), 0.1, 0.2, 1.0)
	note.keep("_test")
	var again: RunLog = RunLog.kept("_test")
	_check("a run is kept and read again", again != null and again.seconds == note.seconds and again.splits == note.splits and again.track == note.track, "%d notes" % note.count())
	_check_which_counts()
	var broken := FileAccess.open(RunLog.FOLDER + "_test.run", FileAccess.WRITE)
	broken.store_var(["old", 1])
	broken.close()
	_check("an unreadable one is left alone", RunLog.kept("_test") == null, "")
	DirAccess.remove_absolute(RunLog.FOLDER + "_test.run")


func _test_train() -> void:
	var trains: Array[Node] = _run.find_children("*", "SmallTrain", true, false)
	if trains.is_empty():
		return
	var train: SmallTrain = trains[0]
	var bridge: Node3D = train.get_parent()
	var course: SkiCourse = _run.course
	var clear: float = INF
	for x: int in range(-int(train.ends.x), int(train.ends.y)):
		var at: Vector3 = bridge.global_transform * Vector3(x, 0, 0)
		var near: Vector2 = course.nearest(at.x, at.z)
		if absf(x) > float(course.card.bridge.half) and near != Vector2.INF:
			clear = minf(clear, absf(near.y) - course.half_at(near.x))
	_check("the viaduct stands clear of the piste", clear > 0.0, "%.1f m" % clear)
	_begin(0.0)
	_pilot.on = false
	_run.skis.put_back(TerrainShape.shared().on_ground(course.middle(course.marks[&"water"] - 60.0), 0.05), Vector3.ZERO)
	train._rests = 0.0
	await _until(func() -> bool: return train.is_going, 5.0)
	var from: float = train.position.x
	_check("the train sets out when the skier comes", train.is_going and train.visible, "from %.0f m" % from)
	var passed: bool = false
	while train.is_going:
		passed = passed or absf(train.position.x) < 1.0
		await get_tree().process_frame
	_check("it crosses the piste and vanishes", passed and not train.visible, "at %.0f m" % train.position.x)
	_player.on_foot()
	await _wait(0.2)


## Missed gates, seconds, and what is the best run afterwards.
func _check_which_counts() -> void:
	var wrong: Array[String] = []
	for one: Array in [[2, 200.0, 200.0, 2], [1, 210.0, 200.0, 2], [3, 190.0, 190.0, 3], [0, 230.0, 230.0, 0], [1, 150.0, 230.0, 0], [0, 220.0, 220.0, 0], [0, 225.0, 220.0, 0]]:
		_run.log_now.clear()
		var clean_best: bool = one[0] == 0 and one[1] < _run.race.best
		if clean_best:
			_run.race.best = one[1]
		_run.race.finished.emit(one[1], one[0], clean_best)
		if _run.log_best.seconds != one[2] or _run.log_best.missed != one[3] or _run.ghost.run != _run.log_best:
			wrong.append(str(one))
	_check("a clean run counts more, else the fastest", wrong.is_empty(), ", ".join(PackedStringArray(wrong)))
	_run.log_best = null
	_run.ghost.run = null
	_run.race.best = INF


func _test_upright() -> void:
	await _go_down(0.0)
	_check("four splits on the way", _splits.size() == 4, "; ".join(PackedStringArray(_splits)))
	_check("the run is the ghost now", _run.ghost.run != null and _run.ghost.run.count() > 1000, "%d notes" % (_run.ghost.run.count() if _run.ghost.run != null else 0))
	_begin(1.0)
	await _until(func() -> bool: return _run.race.running and _run.race.seconds > 6.0, 30.0)
	_check("the ghost goes along", _run.ghost.visible, "%.0f m away" % _run.ghost.global_position.distance_to(_player.global_position))
	_pilot.on = false
	SkiPilot.let_go()


func _test_tuck() -> void:
	await _go_down(1.0)


func _go_down(tuck: float) -> void:
	var result: Array = []
	_run.arrived.connect(func(s: float, best: bool) -> void: result.assign([s, best]))
	_begin(tuck)
	await _until(func() -> bool: return not result.is_empty(), 300.0)
	_pilot.on = false
	SkiPilot.let_go()
	print("      ", "; ".join(PackedStringArray(_passed.values())))
	print("      flights: ", "; ".join(PackedStringArray(_flights)))
	print("      falls: ", "; ".join(PackedStringArray(_falls)))
	_check("from top to bottom, tuck %.0f" % tuck, not result.is_empty(), "%s, fastest %.0f km/h" % [Race.clock(result[0]) if not result.is_empty() else "never", _fastest * 3.6])
	_check("through every gate", _run.race.missed == 0, "%d missed: %s" % [_run.race.missed, ", ".join(PackedStringArray(_missed_at))])
	_check("without a fall", _falls.is_empty(), "%d" % _falls.size())
	_check("on the snow, not in it", _deepest < 0.25, "%.2f m" % _deepest)


func _on_gate(clean: bool, gate: PisteGate) -> void:
	if not clean and _run.race.running:
		_missed_at.append("%.0f m" % (gate.get_meta(&"down") as float))


func _test_back() -> void:
	_run.start()
	await _wait(0.3)
	var course: SkiCourse = _run.course
	_run.skis.put_back(TerrainShape.shared().on_ground(course.middle(700.0), 0.05), Vector3(course.ahead_at(700.0).x, -0.2, course.ahead_at(700.0).y) * 25.0)
	await _wait(0.5)
	_run.skis.fall()
	var secs: float = 0.0
	await get_tree().process_frame
	while _run.skis.state != AlpineSkiing.State.RIDE and secs < 10.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
	_check("on the skis again within two seconds", secs < 2.0, "%.1f s, %.0f km/h" % [secs, _player.velocity.length() * 3.6])
	var aside: Vector2 = course.middle(900.0) + Vector2(-course.ahead_at(900.0).y, course.ahead_at(900.0).x) * 60.0
	_run.skis.put_back(TerrainShape.shared().on_ground(aside, 0.05), Vector3(0, 0, 0.1))
	await _wait(2.0)
	var at: Vector2 = course.nearest(_player.global_position.x, _player.global_position.z)
	_check("whoever gets lost stands on the piste again", absf(at.y) < course.half_at(at.x) + 2.0, "%.0f m aside" % at.y)
	await get_tree().process_frame
	Input.action_press(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(&"interact")
	await _wait(0.2)
	var top: Vector2 = course.middle(course.marks[&"start"])
	_check("one press and one stands at the start", Vector2(_player.global_position.x, _player.global_position.z).distance_to(top) < 8.0 and not _run.race.running, "%.0f m from it, clock %s" % [Vector2(_player.global_position.x, _player.global_position.z).distance_to(top), _run.race.running])
	_check_feel()
	_player.on_foot()
	await _wait(0.2)


## The numbers under "feel" in the file of the course reach the skis.
func _check_feel() -> void:
	var card: Dictionary = _run.course.card
	var was: Dictionary = card.get("feel", {})
	var usual: float = _run.skis.run.drag_tuck
	card["feel"] = {"speed": 2.0, "grip": 1.3, "hard_landing": 25.0}
	_run.start()
	var skis: AlpineSkiing = _run.skis
	_check("a course sets speed, grip and landings", is_equal_approx(skis.run.drag_tuck, usual / 4.0) and skis.grip == 1.3 and skis.run.hard_landing == 25.0, "")
	card["feel"] = was
	_run.start()


func _begin(tuck: float) -> void:
	_falls.clear()
	_splits.clear()
	_missed_at.clear()
	for gate: PisteGate in _run.race.gates:
		if not gate.passed.is_connected(_on_gate.bind(gate)):
			gate.passed.connect(_on_gate.bind(gate))
	_flights.clear()
	_passed.clear()
	_deepest = 0.0
	_fastest = 0.0
	_run.start()
	_run.skis.did.connect(func(what: StringName) -> void:
		if what == &"fell":
			var at: Vector2 = _run.course.nearest(_player.global_position.x, _player.global_position.z)
			_falls.append("%d m, %.0f aside, %.0f km/h, blow %.1f" % [at.x, at.y, _player.velocity.length() * 3.6, _run.skis.run.landed]))
	_pilot.way = _run.skis
	_pilot.tuck = tuck
	_pilot.on = true


func _take_pictures() -> void:
	get_window().size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(pictures)
	var shots: Dictionary = SHOTS if which == "lauberhorn" else _each_mark()
	for id: String in shots:
		if not parts.is_empty() and id not in parts:
			continue
		var down: float = _run.course.marks[shots[id][0]] + float(shots[id][1])
		_begin(0.6)
		var from: float = maxf(down - 70.0, _run.course.marks[&"start"] - 3.0)
		if from > _run.course.marks[&"start"]:
			var a: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(from), 0.05)
			var b: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(from + 4.0), 0.05)
			var fast: float = 13.0 if id in ["alpweg", "kernen", "water", "ziel_s"] else 21.0
			_run.skis.put_back(a, (b - a).normalized() * fast)
			_rig.set("yaw", atan2(a.x - b.x, a.z - b.z))
			_rig.call("snap")
		await _until(func() -> bool:
			var at: Vector3 = _player.global_position
			return _run.course.nearest(at.x, at.z).x >= down, 12.0)
		if (shots[id] as Array).size() > 2:
			_pilot.on = false
			SkiPilot.let_go()
			_player.on_foot()
			_rig.set("yaw", -deg_to_rad(shots[id][2]))
			_rig.set("pitch", 0.06)
			_rig.call("snap")
			await _wait(0.4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(pictures.path_join(id + ".jpg"), 0.9)
		_pilot.on = false
		SkiPilot.let_go()


## For a course without places of its own in SHOTS: every mark, a little behind it, and the end.
func _each_mark() -> Dictionary:
	var found: Dictionary = {}
	for mark: Dictionary in _run.course.card.marks:
		found[mark.id] = [StringName(mark.id), 2.0]
	found["finish_before"] = [&"finish", -45.0]
	return found


func _measure() -> void:
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for from: Array in MEASURED[which]:
		_begin(1.0)
		var down: float = _run.course.marks[from[0]] + from[1]
		var a: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down), 0.05)
		var b: Vector3 = TerrainShape.shared().on_ground(_run.course.middle(down + 4.0), 0.05)
		_run.skis.put_back(a, (b - a).normalized() * 36.0)
		_rig.set("yaw", atan2(a.x - b.x, a.z - b.z))
		_rig.call("snap")
		await _wait(1.0)
		print("speed %s: %s" % [from[0], await _look_at_clock(4.0)])


func _look_at_clock(seconds: float) -> String:
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var took: Array[float] = []
	var drawn: float = 0.0
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	var worked: float = Ahead.own_ms()
	while Time.get_ticks_msec() < until:
		var began: int = Time.get_ticks_usec()
		await get_tree().process_frame
		took.append((Time.get_ticks_usec() - began) / 1000.0)
		drawn += RenderingServer.viewport_get_measured_render_time_gpu(view)
	took.sort()
	return "%.0f fps, 95 of 100 under %.1f ms, slowest %.1f ms, drawing %.1f ms, own work %.1f ms, %d calls, %.0f km/h" % [took.size() / seconds, took[int(took.size() * 0.95)], took[-1], drawn / took.size(),
			(Ahead.own_ms() - worked) / took.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _player.velocity.length() * 3.6]


func _until(done: Callable, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0 and not done.call():
		await get_tree().process_frame
		left -= get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
