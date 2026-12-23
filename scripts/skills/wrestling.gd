class_name Wrestling
extends Skill
## Schwingen: both hold the other's breeches, and nobody lets go. Strength is
## no use. The other one shifts the weight from leg to leg; whoever pulls along
## with it brings the body out of balance, and then a short pull is enough.
## Moving keys pull and lean, use throws, aim stands low and firm.

signal round_over(won: bool)

enum State {GRIP, HOLD, THROW, DOWN, DUST}

## How fast a pull works, and how much of it turns against oneself.
@export var pull_strength: float = 1.05
@export var recoil: float = 0.24
## Pulling along with the weight against pulling at a post.
@export var with_weight: float = 1.7
@export var against_weight: float = 0.45
## A throw that fails: so much of one's own balance is lost, so much of the
## other's lead is left, and so weakly one pulls while he stands firm.
@export var failed_costs: float = 0.50
@export var failed_leaves: float = 0.40
@export var firm_share: float = 0.30
## Beyond this the other one can be thrown, beyond 1 one falls.
@export var ripe_from: float = 0.60
@export var throw_effort: float = 0.10
@export var brace_effort: float = 0.10
## Distance between the feet of both.
@export var apart: float = 0.86
## Heads beside each other, not into each other.
@export var beside: float = 0.09
## The camera goes half round, so that both are seen.
@export var view_turn: float = 0.95
@export var most_lean: float = 0.30

var state: State = State.GRIP
var other: Wrestler
## Middle of the ring: wrestling happens there.
var ring := Vector3.ZERO
## Level directions in which the bodies are out of balance, length 1 = falls.
var mine := Vector3.ZERO
var pull := Vector3.ZERO
var wins: int = 0
var losses: int = 0

var _time: float = 0.0
var _won: bool = false
var _axis := Vector3.FORWARD
var _middle := Vector3.ZERO
var _survival: Survival
var _mark := BalanceMark.new()
var _fall := ThrownBody.new()
var _throw_way := Vector3.ZERO
var _tried: float = 0.0


func _begin() -> void:
	_survival = player.get_node("Survival")
	add_child(_mark)
	_axis = (other.global_position - player.global_position) * Vector3(1, 0, 1)
	_axis = _axis.normalized() if _axis.length() > 0.1 else Vector3.FORWARD
	_middle = ring
	_go(State.GRIP)
	other.busy = true


func _end() -> void:
	figure.transform = Transform3D(Basis(Vector3.UP, figure.rotation.y), Vector3.ZERO)
	other.let_go()


func _wait(_delta: float) -> void:
	player.put_away.call_deferred()


func _go(to: State) -> void:
	state = to
	_time = 0.0


func _work(delta: float) -> void:
	_time += delta
	_tried = maxf(_tried - delta, 0.0)
	player.rooted = true
	match state:
		State.GRIP:
			_come_close(delta)
		State.HOLD:
			_struggle(delta)
		State.THROW:
			_throw()
		State.DOWN:
			_lie()
		State.DUST:
			_dust_off()
	_mark.visible = state == State.HOLD
	if state == State.HOLD:
		_mark.show_balance(other.global_position, other.balance, ripe_from, global_position_of(mine))


func global_position_of(balance: Vector3) -> Vector3:
	return player.global_position + balance * 0.45


# --- Rounds --------------------------------------------------------------------------

func _come_close(delta: float) -> void:
	mine = Vector3.ZERO
	other.balance = Vector3.ZERO
	var share: float = 1.0 - exp(-4.0 * delta)
	_stand(share)
	if wins + losses == 0:
		rig.set("yaw", lerp_angle(float(rig.get("yaw")), atan2(-_axis.x, -_axis.z) + view_turn, 1.0 - exp(-2.5 * delta)))
	var reach: float = smoothstep(0.5, 1.4, _time)
	_hold_breeches(reach)
	other.hold_breeches(figure, reach)
	if _time > 1.7:
		other.start_round(wins + 1)
		Lines.say("swing_go", 1.8)
		_go(State.HOLD)


func _stand(share: float) -> void:
	var off: Vector3 = _axis * apart * 0.5 + _axis.cross(Vector3.UP) * beside
	var here: Vector3 = _middle - off
	var there: Vector3 = _middle + off
	var at: Vector3 = player.global_position
	player.global_position = Vector3(lerpf(at.x, here.x, share), at.y, lerpf(at.z, here.z, share))
	other.stand_at(there, -_axis, share)
	player.facing = atan2(-_axis.x, -_axis.z)


func _struggle(delta: float) -> void:
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	pull = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, float(rig.get("yaw")))
	var firm: bool = Input.is_action_pressed(&"aim") and _survival.stamina > 0.03
	var tired: float = lerpf(0.55, 1.0, smoothstep(0.0, 0.25, _survival.stamina))
	if firm:
		_survival.spend(brace_effort * delta)
		pull = Vector3.ZERO
	# Pull along with the weight, not against it.
	var agree: float = pull.dot(other.moving_to) if other.moving_to != Vector3.ZERO else 0.0
	var gain: float = lerpf(against_weight, with_weight, smoothstep(-0.2, 0.75, agree))
	if other.stands_firm():
		gain *= firm_share
	other.balance += pull * pull_strength * gain * tired * delta
	other.advance_round(delta, mine)
	mine += (other.tug * (0.42 if firm else 1.0) + pull * (0.55 if other.tug != Vector3.ZERO else recoil) - mine * (2.6 if firm else 1.1)) * delta
	mine += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * influence.unsteady() * 2.0 * delta
	# The pair turns slowly, as wrestlers do.
	var side: Vector3 = _axis.cross(Vector3.UP)
	_axis = _axis.rotated(Vector3.UP, -(pull.dot(side) * 0.5 + 0.10 * sin(_time * 0.7)) * delta).normalized()
	_middle += (pull * 0.22 + other.tug * 0.10 + (ring - _middle) * 0.3) * delta
	_stand(1.0 - exp(-10.0 * delta))
	_lean(figure, mine)
	motion.crouch = maxf(motion.crouch, 0.65 if firm else 0.30)
	_hold_breeches(1.0)
	other.hold_breeches(figure, 1.0)
	if pressed() and _tried <= 0.0:
		_try_throw()
	elif mine.length() > 1.0 or other.wants_to_throw(mine):
		_start_throw(false, mine)


## A throw works along the way the other one is already falling.
func _try_throw() -> void:
	_tried = 0.55
	_survival.spend(throw_effort)
	var way: Vector3 = pull.normalized() if pull.length() > 0.3 else other.balance.normalized()
	sound(&"breath_out", player.global_position + Vector3.UP * 1.3, 2.0, 0.85)
	if other.balance.length() > ripe_from and way.dot(other.balance.normalized()) > 0.6:
		_start_throw(true, other.balance)
		return
	# Stands like a tree, and now one's own weight is in the wrong place.
	mine -= way * failed_costs
	var early: bool = other.balance.length() < ripe_from * 0.6
	other.balance *= failed_leaves
	other.laugh_off()
	Lines.say("swing_early" if early else "swing_wrong", 2.6)


func _start_throw(won: bool, way: Vector3) -> void:
	_won = won
	_throw_way = way.normalized()
	other.end_round()
	var body: Node3D = figure
	if won:
		body = other
	_fall.begin(body, _throw_way)
	sound(&"land_leaves", body.global_position, 0.0, 0.8)
	_go(State.THROW)


func _throw() -> void:
	var share: float = clampf(_time / ThrownBody.SECONDS, 0.0, 1.0)
	_hold_breeches(1.0 - smoothstep(0.75, 1.0, share))
	other.hold_breeches(figure, 1.0 - smoothstep(0.5, 0.9, share))
	_fly(share)
	if share < 1.0:
		return
	var at: Vector3 = _fall.goal.origin
	sound(&"land_stone", at, 6.0, 0.45)
	sound(&"land_leaves", at, 8.0, 0.7)
	WoodChips.burst(self, at + Vector3.UP * 0.1, Vector3.UP, WoodChips.Shape.CHIP, Color(0.78, 0.62, 0.38), 46, 2.8, 1.3, 75.0, 0.45)
	WoodChips.burst(self, at + Vector3.UP * 0.1, Vector3.UP, WoodChips.Shape.DUST, Color(0.72, 0.60, 0.42, 0.5), 14, 1.4, 1.6, 85.0, 1.4)
	if _won:
		wins += 1
	else:
		losses += 1
		_survival.spend(0.25)
	Lines.say("swing_won" if _won else "swing_lost", 4.5)
	_go(State.DOWN)
	round_over.emit(_won)


func _fly(share: float) -> void:
	if _won:
		other.motion().airborne = true
		other.motion().crouch = 0.0
		_lean(figure, _throw_way * 0.5 * sin(share * PI))
		motion.crouch = 0.5 * sin(share * PI)
		motion.twist = -0.5 * sin(share * PI)
		_fall.place(other, share)
	else:
		motion.airborne = true
		motion.crouch = 0.0
		motion.act = &""
		other.lean_to(_throw_way * 0.5 * sin(share * PI))
		_fall.place(figure, share)


## On the back in the shavings, then up again.
func _lie() -> void:
	var up: float = smoothstep(1.5, 2.5, _time)
	motion.twist = 0.0
	if _won:
		other.motion().airborne = up < 0.55
		other.motion().crouch = 1.0 - up
		_fall.place(other, 1.0 - up, false)
	else:
		motion.airborne = up < 0.55
		motion.crouch = 1.0 - up
		_fall.place(figure, 1.0 - up, false)
	motion.grip_weight = Vector2.ZERO
	other.motion().grip_weight = Vector2.ZERO
	if _time > 2.6:
		_go(State.DUST)


## The winner wipes the shavings from the loser's back. That is how it is done.
func _dust_off() -> void:
	_stand(0.12)
	_lean(figure, Vector3.ZERO)
	other.lean_to(Vector3.ZERO)
	var wipe: float = smoothstep(0.2, 0.6, _time) * smoothstep(1.8, 1.4, _time)
	var stroke: float = 0.07 * sin(_time * 11.0)
	var giver: Node3D = other
	var taker: Node3D = figure
	if _won:
		giver = figure
		taker = other
	var shoulder: Vector3 = giver.global_transform.affine_inverse() * (taker.global_transform * Vector3(-0.19, 1.38 + stroke, -0.02))
	var hand: Transform3D = Skill.pointing(shoulder, Vector3(-0.2, 0.3, -1.0), Vector3(1, 0, 0))
	var who: FigureMotion = motion if _won else other.motion()
	who.grips = [hand, hand]
	who.grip_weight = Vector2(0, wipe)
	if _time > 2.0:
		_axis = (other.global_position - player.global_position) * Vector3(1, 0, 1)
		_axis = _axis.normalized() if _axis.length() > 0.1 else Vector3.FORWARD
		_go(State.GRIP)


# --- Bodies ---------------------------------------------------------------------------

## The body tips over its feet as far as it has lost its balance.
func _lean(body: Node3D, balance: Vector3) -> void:
	Wrestler.tip(body, balance * most_lean)


## Right hand at the belt, left hand at the rolled leg of the breeches.
func _hold_breeches(share: float) -> void:
	motion.grips = Wrestler.grips_on(figure, other)
	motion.grip_weight = Vector2.ONE * share
