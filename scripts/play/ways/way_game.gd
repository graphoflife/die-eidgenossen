class_name WayGame
extends Node
## The way-finding game, for whoever sits in an aircraft: hangs below Piloting. One begins where one flies, or
## is set down somewhere in the sky, and gets one goal after the other; whether one is right shows only there. See WayRun for the round itself.
## In the hard game there is no hint, no net and no name.
##   equip (R, LB): tapped = the net over the land, held = begin or end the game
##   remind (Tab, cross left): tapped = where does it lie? held = the words above off or on

@export_group("Set down in the sky")
## Metres over the ground, m/s, and metres before the knot one starts from.
@export var high: float = 900.0
@export var pace: float = 200.0
@export var before: float = 2500.0
## The cloud before the eyes comes and goes within so many seconds; the land has at most so long to come.
@export var veil_seconds: float = 0.7
@export var waits_most: float = 14.0

## The praise is read before the next goals are offered, seconds.
@export var offers_after: float = 1.3

enum State {OFF, CLOUDS, FLIES}

## How it was played the last time.
static var was_easy: bool = true
static var was_here: bool = true
## Whoever wants to look only at the land hides the direction; it stays so from goal to goal.
static var hides_words: bool = false

## The creative page wants the game to begin as soon as somebody sits in an aircraft.
static var is_asked_for: bool = false

var state: State = State.OFF
var craft: Aircraft
var lines: NetLines
var _sheet: WaySheet
var _veil: float = 0.0
var _last := Vector2.INF
var _waited: float = 0.0
## Seconds until the three goals are shown; below 0 = nothing to choose.
var _offers_in: float = -1.0


func _init(of: Aircraft) -> void:
	craft = of


func _ready() -> void:
	var net := TapOrHold.new(&"equip", func() -> bool: return true)
	net.tapped.connect(_on_net_tapped)
	net.held.connect(_on_net_held)
	add_child(net)
	var hint := TapOrHold.new(&"remind", func() -> bool: return state == State.FLIES)
	hint.tapped.connect(_on_hint_tapped)
	hint.held.connect(_on_hint_held)
	add_child(hint)
	if WayRun.now != null:
		_show()
		state = State.FLIES
	elif is_asked_for:
		# The menu that asked for it is still closing.
		begin.call_deferred()
	is_asked_for = false


func _exit_tree() -> void:
	PlaceNames.is_quiet = false
	PlaceNames.is_locked = false
	PlaceNames.is_forced = false
	PlaceNames.has_net = false
	Journey.stream.hide(false)
	if state == State.CLOUDS:
		craft.set_physics_process(true)


func _on_net_tapped() -> void:
	if not _is_refused():
		show_net(lines == null)


func _on_net_held() -> void:
	if state == State.OFF:
		begin()
	else:
		end()


func _on_hint_tapped() -> void:
	if _is_refused():
		return
	if not _sheet.is_hinting():
		WayRun.now.hints += 1
		_write()
	_sheet.hint()


## The words above go and come back; that one was right is always told.
func _on_hint_held() -> void:
	hides_words = not hides_words
	Prompt.tell("ways.words_off" if hides_words else "ways.words_on", 1.2)
	_write()


## No help in the hard game.
func _is_refused() -> bool:
	if state == State.OFF or was_easy:
		return false
	Prompt.tell("ways.not_in_hard", 1.5)
	return true


# --- Beginning and ending ------------------------------------------------------------

func begin() -> void:
	if not TerrainShape.shared() is TrueShape:
		Prompt.tell("ways.not_here", 3.0)
		return
	if state == State.CLOUDS:
		return
	if not craft.flying:
		Pause.open("", _ask_level(false))
		return
	var page := WayPage.new("ways.where", [["ways.here", tr("ways.here_is")], ["ways.away", tr("ways.away_is")]], Callable(), 0 if was_here else 1)
	page.next = func(which: int) -> WayPage:
		was_here = which == 0
		return _ask_level(was_here)
	Pause.open("", page)


func _ask_level(from_here: bool) -> WayPage:
	return WayPage.new("creative.way_game", [["ways.easy", tr("ways.easy_is")], ["ways.hard", tr("ways.hard_is")]], _set_out.bind(from_here), 0 if was_easy else 1)


func _set_out(level: int, from_here: bool) -> void:
	was_easy = level == 0
	WayRun.now = null
	show_net(false)
	hides_words = false
	if from_here:
		var at: Vector2 = (TerrainShape.shared() as TrueShape).to_swiss(craft.global_position.x, craft.global_position.z)
		WayRun.now = WayRun.new(was_easy, -1, at)
		_offers_in = offers_after
		_show()
		_fly_off(tr("ways.from_here"))
		return
	_offers_in = -1.0
	_show()
	state = State.CLOUDS
	_waited = 0.0
	_sheet.write(tr("ways.wants"), "")


## Whoever goes back without choosing gets the first one.
func _offer() -> void:
	var run: WayRun = WayRun.now
	_write()
	if run.offers.size() < 2 or not Pause.can_open():
		return
	var lines: Array = run.offers.map(func(way: FlightNet.Way) -> Array:
		return [FlightNet.title_of(way.other(run.here)), FlightNet.words(way, run.here) + "  " + tr("ways.about") % roundi(way.km)])
	_sheet.visible = false
	Pause.open("", WayPage.new("ways.next", lines, _choose))


func _choose(which: int) -> void:
	WayRun.now.choose(which)
	_write()


func end() -> void:
	if WayRun.now != null:
		Prompt.tell(tr("ways.ended") % WayRun.now.found, 4.0)
	WayRun.now = null
	state = State.OFF
	_offers_in = -1.0
	Journey.stream.hide(false)
	PlaceNames.is_quiet = false
	PlaceNames.is_locked = false
	craft.set_physics_process(true)
	if _sheet != null:
		_sheet.queue_free()
		_sheet = null


func _show() -> void:
	if _sheet == null:
		_sheet = WaySheet.new()
		add_child(_sheet)
	# The names would tell everything. The button brings them back for whoever wants them.
	PlaceNames.is_quiet = true
	PlaceNames.is_locked = not was_easy
	if WayRun.now != null:
		_write()


func _write() -> void:
	var run: WayRun = WayRun.now
	if hides_words:
		_sheet.write("", "")
		return
	# While one may still choose, nothing is said yet.
	_sheet.write(run.words() if _offers_in < 0.0 or not run.is_easy else "", tr("ways.count") % [run.found, run.hints] if run.is_easy else tr("ways.count_hard") % run.found)


func show_net(on: bool) -> void:
	if on == (lines != null):
		return
	if on and not TerrainShape.shared() is TrueShape:
		Prompt.tell("ways.not_here", 2.0)
		return
	PlaceNames.is_forced = on
	PlaceNames.has_net = on
	if on:
		lines = NetLines.new()
		add_child(lines)
	else:
		lines.leave()
		lines = null
	Prompt.tell("ways.net_on" if on else "ways.net_off", 1.2)


# --- While one flies -----------------------------------------------------------------

func _process(delta: float) -> void:
	if state == State.CLOUDS or _veil > 0.0:
		_veil = move_toward(_veil, 1.0 if state == State.CLOUDS else 0.0, delta / veil_seconds)
		if _sheet != null:
			_sheet.veil(smoothstep(0.0, 1.0, _veil))
	match state:
		State.CLOUDS:
			_change_the_sky(delta)
		State.FLIES:
			# Hidden while one chooses.
			_sheet.visible = true
			_watch()
			if _offers_in >= 0.0:
				_offers_in -= delta
				if _offers_in < 0.0:
					_offer()


## Behind the cloud: first it closes, then one is somewhere else, then it waits until the land is there.
func _change_the_sky(delta: float) -> void:
	if _veil < 1.0:
		return
	Journey.stream.hide(true)
	if WayRun.now == null:
		if Journey.stream.state != WorldStream.State.AWAY:
			_go_out()
		elif Journey.stream.doing == "":
			WayRun.now = WayRun.new(was_easy)
			_set_down()
		return
	_waited += delta
	if _waited > 0.5 and Journey.stream.is_settled() or _waited > waits_most:
		craft.set_physics_process(true)
		Journey.stream.hide(false)
		_offers_in = offers_after
		_write()
		_fly_off(tr("ways.start") % FlightNet.title_of(WayRun.now.here))


func _fly_off(words: String) -> void:
	state = State.FLIES
	_last = Vector2.INF
	if was_easy:
		_sheet.praise(words)
		Prompt.hints(HowTo.pairs(HowTo.find(&"way_game")), 9.0)


## Out of the place one is in, high above its end: from there the whole country is open, see WorldStream.
func _go_out() -> void:
	var stream: WorldStream = Journey.stream
	if stream.doing != "" and stream.state != WorldStream.State.LEAVING:
		return
	var shape := TerrainShape.shared() as TrueShape
	var beyond: float = shape.half + maxf(stream.seen_until, stream.leaves_after) + 100.0
	var at := Vector3(0.0, 0.0, -beyond)
	var swiss: Vector2 = shape.to_swiss(at.x, at.z)
	at.y = shape.land.height_at(swiss.x, swiss.y) - TrueShape.SEA_LEVEL_OF_ZERO + high
	if craft.global_position.distance_to(at) > 1.0:
		_hang(at, 0.0)
	stream.leave()


## It hangs still in the air, whoever sits in it as well.
func _hang(at: Vector3, yaw: float) -> void:
	craft.put_at(at, yaw)
	craft.flying = true
	craft.throttle = 0.7
	Smooth.jump(craft)
	craft.set_physics_process(false)
	(get_tree().get_first_node_in_group(&"player") as Player).global_position = at


func _set_down() -> void:
	var shape := TerrainShape.shared() as TrueShape
	var knot: FlightNet.Knot = FlightNet.knots[WayRun.now.here]
	var yaw: float = randf() * TAU
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var flat: Vector2 = shape.from_swiss(knot.at)
	var top: float = -INF
	for step: int in 9:
		var at := Vector3(flat.x, 0, flat.y) + ahead * before * (step - 5) / 5.0
		var swiss: Vector2 = shape.to_swiss(at.x, at.z)
		top = maxf(top, shape.land.height_at(swiss.x, swiss.y) - TrueShape.SEA_LEVEL_OF_ZERO)
	var from := Vector3(flat.x, top + high, flat.y) - ahead * before
	# It waits until there is land below it.
	_hang(from, yaw)
	if craft is Aeroplane:
		(craft as Aeroplane).pace = pace
	craft.speed = pace
	craft.velocity = ahead * pace
	var rig: Node = get_tree().get_first_node_in_group(&"player").get_node(^"CameraRig")
	rig.set("yaw", yaw)
	rig.set("pitch", 0.0)
	rig.call("snap")


func _watch() -> void:
	var shape := TerrainShape.shared() as TrueShape
	if shape == null or _sheet == null:
		return
	var here: Vector2 = shape.to_swiss(craft.global_position.x, craft.global_position.z)
	if _last == Vector2.INF or here.distance_to(_last) > 3000.0:
		_last = here
	var goal: int = WayRun.now.goal
	if craft.flying and WayRun.now.flew(_last, here):
		_sheet.praise(tr("ways.right") % FlightNet.title_of(goal))
		SkillSounds.play(self, &"gate_good", craft.global_position + craft.velocity * 0.25, 2.0)
		Rumble.play(0.3, 0.15, 0.2)
		_offers_in = offers_after
		_write()
	_last = here
	var next: FlightNet.Knot = FlightNet.knots[WayRun.now.goal]
	var flat: Vector2 = shape.from_swiss(next.at)
	var away: float = here.distance_to(next.at)
	_sheet.aim(Vector3(flat.x, next.height - TrueShape.SEA_LEVEL_OF_ZERO - away * away * TrueShape.DROP, flat.y), away)
