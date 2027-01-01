class_name FigureFeeling
extends RefCounted
## Plain feelings a face can show: Figure.feel(&"angry", 0.5). Each is a mixture of
## the expressions in FigureParts.SHAPES, plus lids, head and chest.

## A smile is an event: joy narrows the eyes and lifts the corners of the mouth for a
## moment, seconds; then the rest of the look stays. Laughter and a greeting close them.
## Brows: frown, raised, sad, doubt. Lids: lids (0 = open, below 0 = wide open), half
## (narrowed from below). Mouth: smile, open. Radians: head (positive = up), bend (chest ahead).
## full: what is added only near full strength: rage, terror and agony open the mouth.
const LOOKS: Dictionary = {
	&"calm": {},
	&"listening": {smile = 0.35, half = 0.40, lids = 0.05, head = -0.02},
	&"glad": {joy = 0.9, smile = 0.40, raised = 0.10, lids = 0.08, head = 0.02},
	&"laughing": {joy = 2.2, smile = 0.60, open = 0.22, raised = 0.25, lids = 0.12, head = 0.06, bend = -0.03},
	&"angry": {frown = 1.9, smile = -0.72, lids = 0.26, half = 0.20, head = -0.09, bend = 0.05, full = {frown = 0.4, open = 0.62, half = 0.14, smile = -0.17, bend = 0.06}},
	&"sad": {sad = 1.10, smile = -0.72, lids = 0.24, head = -0.16, bend = 0.09},
	&"surprised": {raised = 1.10, open = 0.42, smile = -0.66, lids = -0.14, head = 0.05, bend = -0.05},
	&"afraid": {sad = 1.0, raised = 0.55, open = 0.20, smile = -0.72, lids = -0.12, head = -0.02, bend = -0.07, full = {open = 0.50, raised = 0.35, lids = -0.14, bend = -0.05}},
	&"worried": {sad = 0.80, frown = 0.45, smile = -0.33, lids = 0.0, head = -0.03},
	&"doubtful": {doubt = 1.4, smile = -0.50, half = 0.18, lids = 0.05, head = -0.04},
	&"pain": {frown = 1.9, sad = 0.55, smile = -0.50, open = 0.12, lids = 0.62, head = -0.08, bend = 0.10, full = {frown = 0.7, sad = 0.35, open = 0.46, lids = 0.36, smile = -0.17, head = 0.16}},
	&"tired": {sad = 0.45, smile = -0.28, lids = 0.46, head = -0.12, bend = 0.10},
	&"exhausted": {sad = 0.85, smile = -0.44, open = 0.30, lids = 0.56, head = -0.20, bend = 0.20},
	&"dead": {smile = -0.22, open = 0.05, lids = 1.0},
}
const MOUTH: Array[String] = ["smile", "open"]
const PARTS: Array[String] = ["smile", "frown", "raised", "sad", "doubt", "open", "lids", "half", "head", "bend"]
## How fast a face changes, per second: brows and lids first, the mouth after them, everything slower back.
const COMING: float = 9.0
const MOUTH_AFTER: float = 9.0
const GOING: float = 3.0
## From this strength on the values of `full` come in.
const FULL_FROM: float = 0.55
## The short smile: how long it comes, how much later the mouth follows, and how long it goes, seconds.
const COMES: float = 0.25
const MOUTH_LATER: float = 0.07
const GOES: float = 0.65
## How far the lids come down when a laugh or a greeting closes the smiling eyes.
const CLOSES: float = 0.80
## Laughter shakes the head a little, radians.
const SHAKES: float = 0.018

var name: StringName = &"calm"
var strength: float = 1.0
## 1 while a greeting is on the face, whatever else it feels.
var greeting: float = 0.0
var _now: Dictionary = {}
var _weight: float = 0.0
var _mouth_weight: float = 0.0
var _since: float = 99.0
var _holds: float = 0.9
var _left: float = 0.0
var _before: StringName = &"calm"
var _before_strength: float = 1.0


func show(what: StringName, much: float, seconds: float = 0.0) -> void:
	if not LOOKS.has(what):
		push_warning("Figures do not know the feeling '%s', only %s" % [what, LOOKS.keys()])
		return
	if seconds > 0.0 and _left <= 0.0:
		_before = name
		_before_strength = strength
	var again: bool = what == name and seconds <= 0.0
	_left = maxf(seconds, 0.0)
	if LOOKS[what].has("joy") and not again:
		_smile_for(LOOKS[what].joy, 0.0)
	name = what
	strength = clampf(much, 0.0, 1.0)


## One short smile for somebody, then the face is as before.
func beam() -> void:
	_smile_for(LOOKS[&"glad"].joy, 1.0)


func _smile_for(holds: float, for_somebody: float) -> void:
	_since = 0.0
	_holds = holds
	greeting = for_somebody


func _event() -> float:
	return maxf(greeting, strength if LOOKS[name].has("joy") else 0.0)


func eyes_smile() -> float:
	# Also in a faint smile the whole way: half of it would look sly.
	return smoothstep(0.0, 0.4, _event()) * smoothstep(0.0, COMES, _since) * smoothstep(COMES + _holds + GOES, COMES + _holds, _since)


## How far the smile closes the eyes: a glad look keeps them open.
func closes_eyes() -> float:
	return CLOSES * eyes_smile() * maxf(greeting, 1.0 if name == &"laughing" else 0.0)


func mouth_smiles() -> float:
	return _event() * smoothstep(0.0, COMES, _since - MOUTH_LATER) * smoothstep(COMES + _holds + GOES * 1.5, COMES + _holds, _since)


func is_dead() -> bool:
	return name == &"dead"


func shaking() -> float:
	return SHAKES * sin(_since * 21.0) * eyes_smile() if name == &"laughing" else 0.0


## Values glide from one feeling to the next.
func advance(delta: float) -> void:
	_since += delta
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			name = _before
			strength = _before_strength
	var look: Dictionary = LOOKS[name]
	var goal: float = 0.0 if look.is_empty() else strength
	_weight = lerpf(_weight, goal, 1.0 - exp(-(COMING if goal > _weight else GOING) * delta))
	_mouth_weight = lerpf(_mouth_weight, _weight, 1.0 - exp(-MOUTH_AFTER * delta))
	if look.is_empty():
		return
	var share: float = 1.0 - exp(-COMING * delta)
	var more: Dictionary = look.get("full", {})
	var much: float = smoothstep(FULL_FROM, 1.0, strength)
	for part: String in PARTS:
		var wanted: float = look.get(part, 0.0) + more.get(part, 0.0) * much
		_now[part] = lerpf(_now.get(part, wanted) if _weight > 0.02 else wanted, wanted, share)


## What a part of the face becomes under this feeling; usual = without it.
func mixed(part: String, usual: float) -> float:
	var weight: float = _mouth_weight if part in MOUTH else _weight
	return lerpf(usual, _now.get(part, usual), weight) if weight > 0.001 else usual
