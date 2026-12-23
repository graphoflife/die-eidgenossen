class_name TuneEar
extends RefCounted
## Knows a tune when it hears one: compares the last notes of a voice with the
## phrases of all tunes for that instrument.

signal recognised(tune: StringName, phrase: int)

var _phrases: Array[Array] = []
var _heard: Array[int] = []


func _init(voice: InstrumentVoice) -> void:
	for id: StringName in Tune.ids():
		var tune: Tune = Tune.named(id)
		if tune.instrument == voice.instrument.id:
			for i: int in tune.phrases.size():
				_phrases.append([id, i, tune.phrases[i].notes])
	voice.began.connect(_hear)


func _hear(note: int, _loud: float) -> void:
	_heard.append(note)
	if _heard.size() > 16:
		_heard.pop_front()
	for phrase: Array in _phrases:
		var notes: Array = phrase[2]
		if _heard.size() >= notes.size() and _heard.slice(-notes.size()) == notes:
			recognised.emit(phrase[0], phrase[1])
