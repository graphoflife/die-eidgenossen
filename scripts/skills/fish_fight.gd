class_name FishFight
extends RefCounted
## The fight on a line without a reel. Three things to do: pull, give, lean the
## rod. Every kind asks for them in another way: hold a diving tench, give a
## leaping trout, be gentle with a whitefish. Pure numbers, so tests can play it.

signal began(what: Mode)

enum Mode {REST, WARN, RUN, LEAP, DIVE, SHAKE}
enum End {NONE, LANDED, BROKEN, SLACK, UNHOOKED, WEED}

## Rod and line reach so far, metres.
const REACH: float = 9.0
const LANDING: float = 2.4

var break_seconds: float = 0.55
var slack_seconds: float = 2.6
var warn_seconds: float = 0.60

var kind: FishKind
var kilos: float
var mode: Mode = Mode.REST
var distance: float
## Turned from the first direction, radians; right is positive.
var angle: float = 0.0
## 1 = the line is about to break.
var tension: float = 0.4
## 1 fresh, 0 tired out.
var strength: float = 1.0
## How well the hook sits; 0 = out.
var hook: float = 1.0
## How far it got into the weed.
var weed: float = 0.0
## Side it pulls to: 1 right, -1 left.
var side: float = 1.0
var seconds: float = 0.0

var _left: float = 0.9
var _much: float = 0.0
var _little: float = 0.0
var _next: Mode = Mode.RUN
var _rng: RandomNumberGenerator
var _power: float
var _stamina: float


func _init(what: FishKind, weight: float, far: float, firm: float, rng: RandomNumberGenerator) -> void:
	kind = what
	kilos = weight
	distance = far
	hook = firm
	_rng = rng
	side = 1.0 if rng.randf() < 0.5 else -1.0
	# A heavy one pulls harder, but the good line of a careful angler holds it.
	_power = kind.power * clampf(0.72 + 0.34 * log(1.0 + weight), 0.6, 1.75)
	_stamina = lerpf(0.75, 1.5, smoothstep(0.2, 8.0, weight))


## pull: the button. lean: -1 left to 1 right. Returns how it ended, NONE = goes on.
func step(delta: float, pull: bool, lean: float) -> End:
	seconds += delta
	_left -= delta
	if _left <= 0.0:
		_change()
	var against: float = clampf(-lean * side, -1.0, 1.0)
	var fresh: float = lerpf(0.42, 1.0, strength)
	var goal: float = 0.16 + (0.34 if pull else 0.0)
	var away: float = 0.0
	match mode:
		Mode.REST:
			away = -0.10 if not pull else -(0.62 + 0.45 * (1.0 - strength))
		Mode.WARN:
			goal += 0.05
			away = -0.25 if pull else 0.0
		Mode.RUN:
			goal += (0.50 if pull else 0.20) * _power * fresh
			away = _power * fresh * (0.35 if pull else 1.0)
		Mode.SHAKE:
			goal += (0.26 if pull else 0.10) * _power * fresh * (0.6 + 0.4 * sin(seconds * 21.0))
			away = -0.25 if pull else 0.1
		Mode.LEAP:
			goal += 0.62 * _power if pull else -0.02
		Mode.DIVE:
			goal += (0.30 if pull else 0.04) * _power * fresh
			weed += delta * ((0.46 if not pull else -0.30) * fresh)
	if mode != Mode.DIVE:
		weed -= delta * 0.35
	weed = clampf(weed, 0.0, 1.0)
	# At the end of the reach only leaning or holding turns it.
	if distance >= REACH and away > 0.0:
		goal += 0.28 * _power * fresh
		away = 0.0
	goal *= 1.0 - 0.22 * against
	tension = lerpf(tension, goal, 1.0 - exp(-5.5 * delta))
	distance = clampf(distance + away * delta * (1.0 - 0.35 * maxf(against, 0.0)), LANDING * 0.8, REACH)
	if mode == Mode.RUN:
		angle += side * delta * 0.42 * fresh * (1.0 - 1.35 * maxf(against, 0.0))
	strength -= delta * (0.012 + 0.058 * clampf(tension, 0.0, 0.9) + 0.030 * maxf(against, 0.0)) / (_power * _stamina)
	strength = maxf(strength, 0.0)
	return _judge(delta, pull)


func _judge(delta: float, pull: bool) -> End:
	_much = _much + delta if tension > 0.95 else maxf(_much - delta * 1.5, 0.0)
	_little = _little + delta if tension < 0.21 and mode != Mode.LEAP else maxf(_little - delta * 2.0, 0.0)
	if mode == Mode.LEAP and pull:
		hook -= delta * 0.75
	if tension > kind.mouth:
		hook -= delta * 0.55
	if _much > break_seconds:
		return End.BROKEN
	if hook <= 0.0:
		return End.UNHOOKED
	if _little > slack_seconds:
		return End.SLACK
	if weed >= 1.0:
		return End.WEED
	if distance <= LANDING and strength < 0.30:
		return End.LANDED
	return End.NONE


func _change() -> void:
	var fresh: float = lerpf(0.35, 1.0, strength)
	if mode == Mode.WARN:
		mode = _next
		_left = {Mode.RUN: _rng.randf_range(0.9, 1.9) * fresh, Mode.LEAP: 0.85, Mode.DIVE: _rng.randf_range(1.2, 2.2) * fresh, Mode.SHAKE: 0.8}[mode]
		if mode == Mode.RUN and _rng.randf() < 0.6:
			side = -side
	elif mode == Mode.REST:
		var draw: float = _rng.randf() * (kind.runs + kind.leaps + kind.dives + 0.16)
		if draw < kind.runs:
			_next = Mode.RUN
		elif draw < kind.runs + kind.leaps:
			_next = Mode.LEAP
		elif draw < kind.runs + kind.leaps + kind.dives:
			_next = Mode.DIVE
		else:
			_next = Mode.SHAKE
		mode = Mode.WARN
		_left = warn_seconds
	else:
		mode = Mode.REST
		_left = _rng.randf_range(1.0, 2.2) / fresh
	began.emit(mode)


## What comes next, while it warns.
func coming() -> Mode:
	return _next
