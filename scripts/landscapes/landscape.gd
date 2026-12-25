class_name Landscape
extends Node3D
## A landscape one only looks at: from a bench, on a walk, out of a train. The
## scene of a card in data/landscapes/, added to its place by Journey.play().
## Keeps the screen empty, lets the day pass slowly and changes light, season
## and weather when asked. BenchView, TrailWalk and later a ride fill in the rest.
##
## For the menu: Landscape.running() is the one that runs, or null.
##   moods()            the lights this card offers: [{name, hour, season, weather}]
##   step_mood(1 or -1) the next or the one before, as the d-pad does
##   use_mood(number)   one of them, behind a short dark moment
##   show_mood(mood)    any other
##   set_hour(hour)     the sun wanders there
##   set_season(id), set_weather(id)
##
## More fields of its card:
##   under        small words below the name, like height and place
##   moods        see above; each may also have wet = true and its own look
##   day_minutes  real minutes for a whole day

## Hour, season or weather were changed by a person, not by time itself.
signal mood_changed(hour: float, season: StringName, weather: StringName)

@export var day_minutes: float = 48.0
## Seconds until the sun has wandered to another hour.
@export var hour_glide: float = 5.0
@export var dark_seconds: float = 0.55
@export var weather_seconds: float = 12.0

static var _running: Landscape

var card: Dictionary = {}
var player: Player
var rig: Node3D
var shape: TerrainShape

var _title: LandscapeTitle
var _day_before: float = 24.0
var _blend_before: float = 45.0
var _glide: Tween
var _dipping: bool = false
## The light last chosen; at the start the one nearest to the hour of the card.
var _mood: int = 0


static func running() -> Landscape:
	return _running if is_instance_valid(_running) else null


func _ready() -> void:
	_running = self
	card = Journey.card
	player = get_tree().get_first_node_in_group(&"player")
	rig = player.get_node("CameraRig")
	shape = TerrainShape.shared()
	(player.get_node("Hud") as CanvasLayer).visible = false
	var help: Node = get_tree().current_scene.get_node_or_null(^"DebugPanel")
	if help != null:
		help.set("_hint_seconds", 0.0)
	_day_before = DayClock.minutes_per_day
	_blend_before = Weather.blend_seconds
	DayClock.minutes_per_day = card.get("day_minutes", day_minutes)
	for i: int in moods().size():
		if absf(moods()[i].hour - DayClock.hours) < absf(moods()[_mood].hour - DayClock.hours) and moods()[i].get("season", "") == card.get("season", ""):
			_mood = i
	_title = LandscapeTitle.new()
	add_child(_title)
	_begin()
	if Journey.is_busy():
		await Journey.started
		# The journey shows everything again on arriving.
		(player.get_node("Hud") as CanvasLayer).visible = false
	Weather.wind_override = moods()[_mood].get("wind", -1.0) if not moods().is_empty() else -1.0
	_title.show_words(Words.of(card, "name"), Words.of(card, "under"))


func _exit_tree() -> void:
	DayClock.minutes_per_day = _day_before
	Weather.blend_seconds = _blend_before
	Weather.wind_override = -1.0
	if _running == self:
		_running = null


## Nobody freezes who only came to look.
func _physics_process(_delta: float) -> void:
	var body: Survival = player.get_node("Survival")
	body.warmth = 1.0
	body.dampness = minf(body.dampness, 0.3)


## D-pad left and right or , and . go through the lights; the keys 1 to 9 choose one.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"light_next"):
		step_mood(1)
	elif event.is_action_pressed(&"light_previous"):
		step_mood(-1)
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + mini(moods().size(), 9):
		use_mood(key.physical_keycode - KEY_1)


# --- Light, season, weather ------------------------------------------------------

func moods() -> Array:
	return card.get("moods", [])


func step_mood(by: int) -> void:
	if not _dipping and not moods().is_empty():
		use_mood(posmod(_mood + by, moods().size()))


func use_mood(number: int) -> void:
	if number >= 0 and number < moods().size():
		if not _dipping:
			_mood = number
		await show_mood(moods()[number])


## Any light at all: {hour, season, day (from 1 January), weather, wet, wind}, each may be missing.
func show_mood(mood: Dictionary) -> void:
	if _dipping:
		return
	_dipping = true
	await _title.go_dark(dark_seconds)
	if _glide != null:
		_glide.kill()
	Season.use(StringName(mood.get("season", Season.current)))
	if mood.has("day"):
		Season.set_day(int(mood.day))
	DayClock.set_hours(mood.get("hour", DayClock.hours))
	var weather := StringName(mood.get("weather", "clear"))
	Weather.jump_to(weather)
	# Metres per second, for water that must lie still; else the wind of the weather.
	Weather.wind_override = mood.get("wind", -1.0)
	if mood.get("wet", false):
		Weather.wetness = 1.0
	_look_at(mood.get("look", card.get("look", {})))
	# A moment for shadows and clouds to settle.
	await get_tree().create_timer(0.35).timeout
	_say_changed()
	await _title.go_bright(dark_seconds * 1.6)
	_dipping = false


func set_hour(hour: float) -> void:
	if _glide != null:
		_glide.kill()
	var far: float = wrapf(hour - DayClock.hours, -12.0, 12.0)
	var from: float = DayClock.hours
	_glide = create_tween()
	_glide.tween_method(func(share: float) -> void: DayClock.set_hours(from + far * share), 0.0, 1.0, hour_glide).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_callback(_say_changed)


func set_season(id: StringName) -> void:
	await _title.go_dark(dark_seconds)
	Season.use(id)
	await get_tree().create_timer(0.35).timeout
	_say_changed()
	await _title.go_bright(dark_seconds * 1.6)


func set_weather(id: StringName) -> void:
	Weather.blend_seconds = weather_seconds
	Weather.wind_override = -1.0
	Weather.change_to(id)
	_say_changed()


func _say_changed() -> void:
	mood_changed.emit(DayClock.hours, Season.current, Weather.target_state)


# --- What each kind fills in -------------------------------------------------------

func _begin() -> void:
	pass


## A light may have its own first picture, for example towards the sun.
func _look_at(_look: Dictionary) -> void:
	pass
