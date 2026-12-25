class_name InstrumentVoice
extends Node3D
## One person's instrument, one note at a time. A new note melts into the one
## before; a note that ends fades and is gone. The player's own voice goes the
## shortest way to the loudspeakers, all others sound from their place.

signal began(note: int, loud: float)
signal swelled(loud: float)
signal ended

const OWN_BUS: StringName = &"OwnMusic"
const SOFTEST_DB: float = -17.0
## Slurred from another note the breath is already there: this much of the
## beginning is left out, seconds.
const SLUR_SKIPS: float = 0.09
const PLAYERS: int = 3
const VIBRATO_HZ: float = 5.1

var instrument: Instrument
## Quieter or louder as a whole, for echoes.
var trim_db: float = 0.0
## Fixed at a place in the world, or right at the player's ear.
var placed: bool = true

var _players: Array[Node] = []
## Level of each player now and where it goes, 0-1.
var _levels := PackedFloat32Array()
var _goals := PackedFloat32Array()
var _now: int = -1
var _note: int = -1
var _loud: float = 0.6
var _age: float = 0.0


func _init(what: Instrument, in_the_world: bool = true) -> void:
	instrument = what
	placed = in_the_world


func _ready() -> void:
	Sounds.make_buses()
	for i: int in PLAYERS:
		if placed:
			var far := AudioStreamPlayer3D.new()
			far.unit_size = instrument.reach
			far.bus = Sounds.NEAR
			_players.append(far)
		else:
			_make_own_bus()
			var near := AudioStreamPlayer.new()
			near.bus = OWN_BUS
			_players.append(near)
		add_child(_players[i])
		_levels.append(0.0)
		_goals.append(0.0)


## Its low-pass darkens soft notes.
static func _make_own_bus() -> void:
	if AudioServer.get_bus_index(OWN_BUS) >= 0:
		return
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, OWN_BUS)
	AudioServer.set_bus_send(bus, Sounds.NEAR)
	var soft := AudioEffectLowPassFilter.new()
	soft.resonance = 0.2
	AudioServer.add_bus_effect(bus, soft)


## Far voices lose their bright part first.
func dull(cutoff_hz: float) -> void:
	for player: Node in _players:
		(player as AudioStreamPlayer3D).attenuation_filter_cutoff_hz = cutoff_hz
		(player as AudioStreamPlayer3D).attenuation_filter_db = -28.0


func use_bus(bus: StringName) -> void:
	for player: Node in _players:
		player.set(&"bus", bus)


## The note that sounds now, -1 = silence.
func note() -> int:
	return _note


func loudness() -> float:
	return _loud


func play(which: int, loud: float) -> void:
	which = clampi(which, 0, instrument.count() - 1)
	var slurred: bool = _note >= 0 and instrument.blown
	_loud = clampf(loud, 0.0, 1.0)
	_age = 0.0
	if _now >= 0:
		_goals[_now] = 0.0
	_now = _quietest()
	_note = which
	_levels[_now] = 0.0 if slurred else 1.0
	_goals[_now] = 1.0
	_players[_now].set(&"stream", instrument.streams[which])
	_players[_now].set(&"pitch_scale", 1.0)
	_show_levels()
	_players[_now].call(&"play", SLUR_SKIPS if slurred else 0.0)
	began.emit(which, _loud)


func swell(loud: float) -> void:
	if absf(loud - _loud) < 0.004:
		return
	_loud = clampf(loud, 0.0, 1.0)
	swelled.emit(_loud)


## Ends the note. A plucked one goes on ringing until it has died away.
func quiet() -> void:
	if _note < 0:
		return
	_note = -1
	if instrument.blown:
		_goals[_now] = 0.0
	ended.emit()


## At once and for good, for putting it away.
func hush() -> void:
	quiet()
	for i: int in PLAYERS:
		_goals[i] = 0.0


func is_silent() -> bool:
	return not _players.any(func(player: Node) -> bool: return player.get(&"playing"))


func _process(delta: float) -> void:
	_age += delta
	for i: int in PLAYERS:
		var seconds: float = instrument.fade_in if _goals[i] > 0.0 else (instrument.fade_out if _note < 0 else maxf(instrument.fade_in, 0.03))
		_levels[i] = move_toward(_levels[i], _goals[i], delta / maxf(seconds, 0.001))
		if _levels[i] <= 0.0 and _players[i].get(&"playing"):
			_players[i].call(&"stop")
	_show_levels()
	if _note >= 0 and instrument.vibrato_cents > 0.0:
		# Only long notes begin to swing.
		var cents: float = instrument.vibrato_cents * smoothstep(0.4, 1.1, _age) * sin(_age * TAU * VIBRATO_HZ)
		_players[_now].set(&"pitch_scale", pow(2.0, cents / 1200.0))


func _show_levels() -> void:
	var base: float = lerpf(SOFTEST_DB, 0.0, _loud) + instrument.volume_db + (0.0 if placed else instrument.own_db) + trim_db + Options.music_db()
	for i: int in PLAYERS:
		_players[i].set(&"volume_db", base + linear_to_db(maxf(_levels[i], 0.0001)))
	if not placed:
		var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(OWN_BUS), 0)
		filter.cutoff_hz = instrument.brightness(_loud)


func _quietest() -> int:
	var best: int = 0
	for i: int in PLAYERS:
		if not _players[i].get(&"playing"):
			return i
		if _levels[i] < _levels[best]:
			best = i
	return best


func _exit_tree() -> void:
	hush()
