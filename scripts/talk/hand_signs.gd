class_name HandSigns
extends Node
## The wanderer answers with head and hands instead of words. play(&"nod") shows
## one sign on the player's figure. Runs after the figure has moved, so that
## walking and resting stay as they are below it.

## Seconds each sign takes. The names are the "sign" of an answer in data/talk/.
const SECONDS: Dictionary = {&"nod": 1.0, &"shake": 1.2, &"shrug": 1.3, &"point": 1.5, &"hands": 1.6, &"bow": 1.5, &"wave": 1.4, &"laugh": 1.3, &"finger": 1.3}
## What the hands do: right hand and left hand (aside, up, ahead) in metres, elbow out,
## how far the fingers are closed. INF = this hand stays where it is.
const HANDS: Dictionary = {
	&"shrug": [Vector3(0.40, 1.13, -0.24), Vector3(-0.40, 1.13, -0.24), 0.15],
	&"point": [Vector3(0.30, 1.38, -0.52), Vector3.INF, 0.45],
	&"hands": [Vector3(0.22, 1.08, -0.42), Vector3(-0.22, 1.08, -0.42), 0.05],
	&"bow": [Vector3(0.02, 1.22, -0.20), Vector3.INF, 0.25],
	&"wave": [Vector3(0.40, 1.58, -0.22), Vector3.INF, 0.05],
	&"finger": [Vector3(0.05, 1.46, -0.24), Vector3.INF, 0.9],
}
## Small sounds from the throat come with these.
const FACES: Dictionary = {&"nod": &"listening", &"laugh": &"laughing", &"shrug": &"doubtful", &"bow": &"glad", &"wave": &"glad"}

var figure: Figure
## Where the head looks meanwhile, in the world; INF = as usual.
var towards := Vector3.INF
var held: float = 0.0

var _sign: StringName = &""
var _time: float = 0.0


func _ready() -> void:
	process_priority = 1


func play(what: StringName) -> void:
	_sign = what
	_time = 0.0
	if FACES.has(what) and figure.has_method(&"feel"):
		figure.call(&"feel", FACES[what], 1.0, SECONDS[what])


func is_playing() -> bool:
	return _sign != &""


## Before the figure moves: the head. Called by Talking.
func turn_head(delta: float) -> void:
	held = move_toward(held, 1.0 if towards != Vector3.INF else 0.0, delta * 3.0)
	if held <= 0.0 or towards == Vector3.INF:
		return
	var motion: FigureMotion = figure.motion
	var there: Vector3 = figure.to_local(towards) - Vector3.UP * 1.56
	var look := Vector2(clampf(atan2(-there.x, -there.z), -1.2, 1.2), clampf(atan2(there.y, Vector2(there.x, there.z).length()), -0.5, 0.5))
	var share: float = _share()
	match _sign:
		&"nod": look.y -= 0.24 * share * (0.5 - 0.5 * cos(_time * 12.6))
		&"shake": look.x += 0.30 * share * sin(_time * 11.0)
		&"bow": look.y -= 0.55 * share
		&"laugh": look.y += 0.12 * share + 0.03 * sin(_time * 22.0)
	motion.look_at = motion.look_at.lerp(look, held)
	motion.look_weight = lerpf(motion.look_weight, 1.0, held)


func _share() -> float:
	var long: float = SECONDS.get(_sign, 1.0)
	return smoothstep(0.0, 0.25, _time) * smoothstep(long, long - 0.35, _time)


func _process(delta: float) -> void:
	if _sign == &"":
		return
	_time += delta
	if _time > float(SECONDS[_sign]):
		_sign = &""
		return
	if not HANDS.has(_sign) or figure.motion.holds_tool():
		return
	var how: Array = HANDS[_sign]
	for i: int in 2:
		var at: Vector3 = how[1 - i]
		if at == Vector3.INF:
			continue
		if _sign == &"wave":
			at.x += 0.07 * sin(_time * 13.0)
		var side: float = -1.0 if i == 0 else 1.0
		figure.motion.hands().guide(i, at, Vector3(side, -0.8, 0.3), _share(), how[2])
