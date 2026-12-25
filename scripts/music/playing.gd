class_name Playing
extends Skill
## Playing an instrument, the same way for all of them.
##   Keys 1-9: nine notes, low to high. Shift strong, Ctrl soft.
##   Left mouse button held: sideways the note, up and down the loudness.
##   Right mouse button: the left hand holds a deep chord, where there is one.
##   Whoever walks off puts the instrument away.
##   Gamepad: left stick chooses the note, right trigger is the breath, left trigger the deep chord.
## All notes suit each other, so nobody can play wrong. A note ends when the key
## is let go, when the window loses the keyboard, and at last when the breath does.

@export var usual_loudness: float = 0.62
@export var strong_loudness: float = 1.0
@export var soft_loudness: float = 0.22
## How fast loudness follows, per second.
@export var swell_speed: float = 9.0
## Mouse way from the lowest to the highest note, and from soft to strong, pixels.
@export var mouse_across: float = 620.0
@export var mouse_up: float = 260.0
@export var stick_from: float = 0.45
@export var trigger_from: float = 0.12
## Seconds of silence that fill the lungs.
@export var breathe_in: float = 0.8

var instrument: Instrument
var voice: InstrumentVoice
var echo: ValleyEcho
## The deep chord of the other hand, null = none.
var companion: InstrumentVoice
var strip := NoteStrip.new()

var _hold: InstrumentHold
var _keys: Array[int] = []
var _by_mouse: bool = false
var _pointer := Vector2(0.5, 0.5)
var _stick := Vector2.ZERO
var _trigger: float = 0.0
var _by_pad: int = -1
var _breath: float = 1.0
## The breath has run out: silent until something new is played.
var _spent: bool = false
var _seat: MusicSeat


func _init(which: StringName) -> void:
	instrument = Instrument.named(which)


func _begin() -> void:
	voice = InstrumentVoice.new(instrument, false)
	add_child(voice)
	if instrument.companion != &"":
		companion = InstrumentVoice.new(Instrument.named(instrument.companion), false)
		add_child(companion)
	echo = ValleyEcho.new(voice, player)
	add_child(echo)
	strip.names = instrument.names
	add_child(strip)
	_hold = InstrumentHold.make(instrument.id)
	_hold.skill_figure = figure
	add_child(_hold)
	voice.began.connect(_hold.on_note)


func hints() -> Array:
	var all: Array = [[&"numbers", "play"], [&"use", "hold and move to play"], [&"run", "strong"], [&"sneak", "soft"], [&"jump", "sit down"], [&"put_away", "put away"]]
	if companion != null:
		all.insert(4, [&"aim", "deep chord"])
	return all


func holds_body() -> bool:
	return true


func _end() -> void:
	_let_all_go()
	stand_up()
	motion.look_weight = 0.0
	motion.mouth_open = 0.0
	echo.outlive(player.get_parent())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_let_all_go()


func _let_all_go() -> void:
	_keys.clear()
	_by_mouse = false
	_by_pad = -1
	_trigger = 0.0
	if voice != null:
		voice.quiet()
	if companion != null:
		companion.quiet()


# --- From the hands to the note ---------------------------------------------------

## Notes begin here and not in _process: every hundredth of a second counts.
func _input(event: InputEvent) -> void:
	if player == null or not visible:
		return
	if event is InputEventKey:
		if _walks_off(event):
			player.put_away()
			return
		_on_key(event)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_by_mouse = event.is_pressed()
		_pointer = Vector2(clampf((maxi(voice.note(), 3) + 0.5) / instrument.count(), 0.0, 1.0), 0.6)
		_choose(_by_mouse)
	elif event is InputEventMouseMotion and _by_mouse:
		var way: Vector2 = (event as InputEventMouseMotion).screen_relative
		_pointer = (_pointer + Vector2(way.x / mouse_across, -way.y / mouse_up)).clampf(0.0, 0.999)
		_choose()
		# Meanwhile the camera rests.
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		_on_pad(event)


## With the keyboard only: the stick chooses notes.
func _walks_off(event: InputEventKey) -> bool:
	return _seat == null and [&"move_forward", &"move_back", &"move_left", &"move_right"].any(func(way: StringName) -> bool: return event.is_action_pressed(way))


func _on_key(event: InputEventKey) -> void:
	var note: int = -1
	if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		note = event.physical_keycode - KEY_1
	elif event.physical_keycode >= KEY_KP_1 and event.physical_keycode <= KEY_KP_9:
		note = event.physical_keycode - KEY_KP_1
	if note < 0 or note >= instrument.count() or event.echo:
		return
	strip.with_pad = false
	_keys.erase(note)
	if event.pressed:
		_keys.append(note)
	_choose(event.pressed)
	get_viewport().set_input_as_handled()


func _on_pad(event: InputEventJoypadMotion) -> void:
	match event.axis:
		JOY_AXIS_LEFT_X: _stick.x = event.axis_value
		JOY_AXIS_LEFT_Y: _stick.y = event.axis_value
		JOY_AXIS_TRIGGER_RIGHT: _trigger = event.axis_value
		_: return
	var was: int = _by_pad
	_by_pad = _stick_note() if _trigger > trigger_from else -1
	if _by_pad >= 0:
		strip.with_pad = true
	if was != _by_pad:
		_choose(was < 0)


## Middle = lowest note, then down and on clockwise.
func _stick_note() -> int:
	if _stick.length() < stick_from:
		return 0
	return mini(1 + posmod(roundi((_stick.angle() - PI * 0.5) / (TAU / 8.0)), 8), instrument.count() - 1)


func _wanted_note() -> int:
	if _by_mouse:
		return int(_pointer.x * instrument.count())
	if _by_pad >= 0:
		return _by_pad
	return _keys.back() if not _keys.is_empty() else -1


## Starts, changes or ends the note. anew: the same note is struck once more.
func _choose(anew: bool = false) -> void:
	var wanted: int = _wanted_note()
	if wanted < 0:
		voice.quiet()
		_spent = false
		return
	if anew:
		_spent = false
	if _spent or (wanted == voice.note() and not anew):
		return
	voice.play(wanted, _wanted_loudness() if voice.note() < 0 or not instrument.blown else voice.loudness())


func _wanted_loudness() -> float:
	if _by_mouse:
		return _pointer.y
	if _by_pad >= 0:
		return smoothstep(trigger_from, 1.0, _trigger)
	if Input.is_action_pressed(&"run"):
		return strong_loudness
	return soft_loudness if Input.is_action_pressed(&"sneak") else usual_loudness


# --- Every frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	if player != null and not visible:
		_let_all_go()


func _work(delta: float) -> void:
	player.rooted = true
	voice.global_position = player.global_position + Vector3.UP * 1.5
	_breathe(delta)
	if voice.note() >= 0:
		voice.swell(lerpf(voice.loudness(), _wanted_loudness(), 1.0 - exp(-swell_speed * delta)))
	if companion != null:
		if Input.is_action_pressed(&"aim") and companion.note() < 0:
			companion.play(0, voice.loudness())
		elif not Input.is_action_pressed(&"aim"):
			companion.quiet()
		companion.swell(voice.loudness())
	strip.note = voice.note()
	strip.loud = voice.loudness()
	strip.breath = _breath
	_hold.pose(delta, motion, voice)
	if Input.is_action_just_pressed(&"jump"):
		if _seat != null:
			stand_up()
		else:
			sit_on(MusicSeat.nearest(player))


func _breathe(delta: float) -> void:
	if instrument.breath_seconds <= 0.0:
		return
	if voice.note() < 0:
		_breath = minf(_breath + delta / breathe_in, 1.0)
		return
	_breath -= delta / instrument.breath_seconds * lerpf(0.7, 1.3, voice.loudness())
	if _breath <= 0.0:
		_breath = 0.0
		_spent = true
		voice.quiet()


func sit_on(seat: MusicSeat) -> void:
	if seat == null:
		return
	_seat = seat
	player.global_position = seat.global_position
	player.velocity = Vector3.ZERO
	player.facing = seat.global_rotation.y
	player.set_physics_process(false)
	figure.rotation.y = seat.global_rotation.y
	figure.sit(seat.height)


func stand_up() -> void:
	if _seat == null:
		return
	player.global_position = _seat.global_position - _seat.global_basis.z * 0.55 + Vector3.UP * 0.05
	_seat = null
	player.set_physics_process(true)
	player.facing = NAN
	figure.stand()
