class_name OnLadder
extends OtherWay
## Up and down a ladder. Hand after hand; with one hand full it takes longer,
## because the free one has to let go for every rung.

@export var speed: float = 1.05
@export var one_handed: float = 0.50
## Distance of the body from the rungs, metres.
@export var away: float = 0.36
@export var step_off_seconds: float = 0.45

var ladder: Ladder
## Feet above the foot of the ladder, metres.
var height: float = 0.0

var _leaving: float = -1.0
var _off_from := Vector3.ZERO
var _off_to := Vector3.ZERO
var _rung: int = 0


func _init(which: Ladder, from: float) -> void:
	ladder = which
	height = from
	runs_smooth = true


func hands_needed() -> int:
	return 0


func _begin() -> void:
	motion.given.plain()
	player.velocity = Vector3.ZERO
	_rung = int(height / Ladder.RUNG)


func _advance(delta: float) -> void:
	figure.rotation.y = lerp_angle(figure.rotation.y, ladder.global_rotation.y, 1.0 - exp(-14.0 * delta))
	if _leaving >= 0.0:
		_step_off(delta)
		return
	var up: float = stick().y
	var free: int = player.hands.free_hands()
	var pace: float = speed * (1.0 if free == 2 else one_handed) * survival.speed_factor()
	if free < 2:
		# The free hand lets go and reaches for the next rung.
		pace *= 0.55 + 0.9 * maxf(sin(height / Ladder.RUNG * TAU), 0.0)
	height += up * pace * delta
	if Input.is_action_just_pressed(&"jump") or height < 0.0:
		player.on_foot.call_deferred()
		height = maxf(height, 0.0)
	elif height > ladder.high - 0.1:
		_leaving = 0.0
		_off_from = player.global_position
		_off_to = ladder.to_global(Vector3(0, ladder.high, 0) + ladder.step_off)
	var goal: Vector3 = ladder.to_global(Vector3(0, height, away))
	player.velocity = (goal - player.global_position) / maxf(delta, 0.001)
	player.global_position = player.global_position.lerp(goal, 1.0 - exp(-16.0 * delta))
	player.velocity = Vector3.ZERO
	if int(height / Ladder.RUNG) != _rung:
		_rung = int(height / Ladder.RUNG)
		SkillSounds.play(self, &"step_wood", player.global_position, -10.0, 1.1)
		if free < 2 and _rung % 2 == 0:
			SkillSounds.play(self, &"creak", ladder.global_position, -14.0)
	_pose()


func _step_off(delta: float) -> void:
	_leaving += delta / step_off_seconds
	var share: float = minf(_leaving, 1.0)
	var at: Vector3 = _off_from.lerp(_off_to, smoothstep(0.35, 1.0, share))
	at.y = lerpf(_off_from.y, _off_to.y, smoothstep(0.0, 0.6, share))
	player.global_position = at
	if share >= 1.0:
		player.on_foot.call_deferred()


func _pose() -> void:
	var pose: GivenPose = motion.given
	pose.hips = Vector3(0, 0.90, 0.02)
	pose.curl = 6.0
	pose.head = -8.0
	pose.closed = 0.9
	var c: float = height / (Ladder.RUNG * 2.0)
	for i: int in 2:
		# Left hand with the right foot.
		pose.ankles[i] = Vector3((i * 2 - 1) * 0.11, 0.42 + _limb(c + i * 0.5), -0.14)
		pose.tilts[i] = 0.15
		pose.hands[i] = Vector3((i * 2 - 1) * 0.19, 1.85 + _limb(c + (1 - i) * 0.5), -away + 0.03)
		pose.elbows[i] = Vector3((i * 2 - 1) * 0.7, -0.9, 0.2)


## Height of a hand or foot against the body: rests on its rung while the body
## rises, then goes two rungs up.
func _limb(turn: float) -> float:
	var part: float = turn - floorf(turn)
	return (smoothstep(0.55, 1.0, part) - part) * Ladder.RUNG * 2.0 - 0.02
