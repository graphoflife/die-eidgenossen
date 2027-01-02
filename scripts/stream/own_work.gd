class_name OwnWork
extends RefCounted
## Stopwatch for the stream's own work on the main thread, only for tests: WorldStream.work.

var is_on: bool = false
## In the last frame, and the longest since a test has set it back, milliseconds.
var last_ms: float = 0.0
var longest_ms: float = 0.0
## Which part took how long in the longest frame.
var longest_parts: Dictionary[String, float] = {}

var _parts: Dictionary[String, float] = {}
var _tick: float = 0.0


## By the clock it counts waiting for a busy computer, by the core also what came just before: the smaller one is true.
func of(what: Callable) -> void:
	if not is_on:
		what.call()
		return
	var began: int = Time.get_ticks_usec()
	var worked: float = Ahead.own_ms()
	what.call()
	last_ms = minf((Time.get_ticks_usec() - began) / 1000.0, Ahead.own_ms() - worked)
	if last_ms > longest_ms:
		longest_ms = last_ms
		longest_parts = _parts.duplicate()
	_parts.clear()


## What has been done since the mark before; "" = begin.
func mark(part: String) -> void:
	if not is_on:
		return
	var now: float = Time.get_ticks_usec() / 1000.0
	if part != "":
		_parts[part] = now - _tick
	_tick = now
