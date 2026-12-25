class_name ValleyEcho
extends Node3D
## Rock walls and houses repeat what a voice plays: each echo is the same
## instrument once more, later, softer and duller, from the place of the wall.

## Look again after walking so far, metres.
@export var look_again: float = 9.0

var finder := EchoFinder.new()
var voice: InstrumentVoice

var _answers: Array[InstrumentVoice] = []
## Per answer: [when, note, loudness]; note -1 = end, -2 = only the loudness changes.
var _waiting: Array[Array] = []
var _clock: float = 0.0
var _stood := Vector3.INF
var _told: float = 0.0
var _without: Array[RID] = []


func _init(whose: InstrumentVoice, body: CollisionObject3D = null) -> void:
	voice = whose
	if body != null:
		_without = [body.get_rid()]


func _ready() -> void:
	top_level = true
	voice.began.connect(func(note: int, loud: float) -> void:
		_told = loud
		_remember(note, loud))
	voice.ended.connect(func() -> void: _remember(-1, 0.0))
	voice.swelled.connect(func(loud: float) -> void:
		if absf(loud - _told) > 0.08:
			_told = loud
			_remember(-2, loud))


func _remember(note: int, loud: float) -> void:
	for i: int in _answers.size():
		_waiting[i].append([_clock + finder.echoes[i].delay, note, loud])


func is_silent() -> bool:
	return _waiting.all(func(list: Array) -> bool: return list.is_empty()) and _answers.all(func(one: InstrumentVoice) -> bool: return one.is_silent())


func _process(delta: float) -> void:
	_clock += delta
	for i: int in _answers.size():
		while not _waiting[i].is_empty() and float(_waiting[i][0][0]) <= _clock:
			var event: Array = _waiting[i].pop_front()
			if event[1] == -1:
				_answers[i].quiet()
			elif event[1] == -2:
				_answers[i].swell(event[2])
			else:
				_answers[i].play(event[1], event[2])


func _physics_process(_delta: float) -> void:
	if voice.instrument.echo_db < -60.0:
		return
	var here: Vector3 = voice.global_position
	if here.distance_to(_stood) > look_again and is_silent():
		_stood = here
		finder.begin(here, _without)
	elif not finder.done:
		finder.advance(get_world_3d().direct_space_state)
		if finder.done:
			_place_answers()


func _place_answers() -> void:
	for old: InstrumentVoice in _answers:
		old.queue_free()
	_answers.clear()
	_waiting.clear()
	for echo: Dictionary in finder.echoes:
		var answer := InstrumentVoice.new(voice.instrument)
		add_child(answer)
		answer.global_position = echo.at
		answer.use_bus(Sounds.FAR)
		answer.dull(echo.bright)
		# Its loudness is set here and not by the distance to the wall.
		answer.trim_db = echo.gain + (0.0 if voice.placed else voice.instrument.own_db) + voice.instrument.echo_db + linear_to_db(maxf(echo.distance / voice.instrument.reach, 1.0))
		_answers.append(answer)
		_waiting.append([])


## The player walks away or puts the instrument down: what is still on its way
## through the valley arrives all the same.
func outlive(world: Node) -> void:
	voice.reparent(self)
	reparent(world)
	voice.hush()
	while not is_silent() or not voice.is_silent():
		await get_tree().process_frame
	queue_free()
