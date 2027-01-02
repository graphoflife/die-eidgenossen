class_name FigureMotion
extends RefCounted
## Moves the bones of a figure like a living person. The owner sets the values
## in the first block. FigureFeet walks and plants the feet; here the pelvis
## rides on the legs, the trunk turns against it, arms, hands and clothes
## follow on springs and the head stays calm. FigureHands holds and gestures.

## Length of a stick below the hand that holds it.
## From the ankle to the heel of the shoe: back and down, metres.
const HEEL := Vector2(0.05, 0.07)
const STICK_GRIP: float = 1.02
const UPPER_ARM: float = 0.288
## Steps get so much shorter on a slope: x walking and uphill, y running downhill.
const SHORTER := Vector2(0.45, 0.20)
const FOREARM: float = 0.325  # to the middle of the hand
const HIP_HEIGHT: float = 0.882  # of the joints when walking upright

# What the owner tells.
## Velocity over the ground in the world, m/s.
var velocity := Vector3.ZERO
var airborne: bool = false
## Upward speed, m/s.
var rising: float = 0.0
## Rise of the ground ahead and to the right, metres per metre.
var slope := Vector2.ZERO
## Speed of the body's turning, radians per second.
var turning: float = 0.0
## Depth of the water around the legs, metres; snow under the feet, 0-1.
var water: float = 0.0
var snow: float = 0.0
## Wind in the figure's own directions, m/s: x = from left to right, y = from front to back.
var wind := Vector2.ZERO
## 0 = calm breath, 1 = gasping. 0 = warm, 1 = freezing.
var strain: float = 0.0
var cold: float = 0.0
## Where to look, radians: x = to the left, y = up. Weight 0 = nowhere special.
var look_at := Vector2.ZERO
var look_weight: float = 0.0
var sitting: bool = false
## Height of the seat and of the floor under the feet while sitting, metres.
var seat_height: float = 0.50
var seat_floor: float = 0.0
## Hands hold on to these points of the figure's own space, for oars.
var handles: Array[Vector3] = []
## Both hands talk while standing.
var talking: float = 0.0
## Standing the knees are almost straight, metres higher than in a walk.
const STAND_TALL: float = 0.022
## Standing on one leg: the pelvis goes over it, metres, and is higher there, radians.
const SWAY: float = 0.056
const HIP_UP: float = 0.095
## Hands: a fist in a run.
const RUN_HAND: float = 1.30
## Arms hang this far from the body, radians.
const ARM_AWAY: float = 0.015
## Sneaking: so much lower are the hips, metres.
const SNEAK_DEEP: float = 0.22
## A jog is more upright than a run: this share of the lean is left.
const JOG_LEAN: float = 0.45
## Resting face: how far the lids are closed, how much of a smile stays, and how far eyes wander (radians).
const LIDS: float = 0.05
const REST_SMILE: float = 0.15
const GLANCE := Vector2(0.30, 0.10)
## At rest eyes look a little past you, radians.
const PAST := Vector2(0.09, -0.025)
## The breastbone goes ahead of the belly, radians.
## Rate at which the hips give way when a leg turns out too short.
const SINKS: float = 32.0
const CHEST_OUT: float = 0.045
## Under a borrowed walk: in steps of x metres the hips are y metres lower than in the library.
const LONGER_STEPS := Vector2(1.02, 0.055)
var stoop: float = 0.0
## How far head and neck sit lower than on the player, metres.
var neck_drop: float = 0.0
## How much closer to the body than usual the arms hang, radians.
var arm_in: float = 0.0
var _tall: float = 0.0
var carries: int = FigureLook.Carries.NOTHING
## Hat to be held in strong wind; sword, bag and cloak on the left arm.
var has_hat: bool = true
var has_sword: bool = true
var has_cape: bool = true
var has_cloak: bool = false
var has_skirt: bool = true
## The skirt reaches down to the shoes: heels push it too.
var long_skirt: bool = false
## How far a leg also lifts the cloth over the other leg, in front and behind.
var skirt_share := Vector2(0.35, 0.35)
## A wide skirt stands off the legs: so far they move before they lift it, radians.
var skirt_slack: float = 0.0
var gestures: bool = true
## Hands that brush through high grass, left and right, 0-1.
var brush := Vector2.ZERO
## 0-1: two fingers at the lips, for a whistle.
var whistles: float = 0.0
## Seen from afar: no springs, no small life.
var simple: bool = false

## 0-1: sneaking with deep knees; unsteady from drink.
var crouch: float = 0.0
var drunk: float = 0.0
## A movement of its own, see FigureActs: its name, how far it is (0-1, or
## seconds for endless ones) and the height of an edge over the feet at its start.
var act: StringName = &""
var act_time: float = 0.0
## Being hit: SwordPlay.Cut the blow came with, -1 = no side; 1 = a light one.
var act_side: int = -1
var act_force: float = 1.0
## Weight in one hand pulls the body: -1 left, 1 right.
var burden: float = 0.0
var act_height: float = 1.0
## A climb that begins hanging at the edge.
var act_hangs: bool = false
## Half the thickness of what each hand holds, metres: so far the fingers close.
var grip_thick: Array[float] = [FigureFist.USUAL, FigureFist.USUAL]
## Where the elbows of the left and the right arm point, seen from the figure; ZERO = as the arm likes.
var grip_elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How far the left and the right arm may stretch, share of their length; more than usual makes nearly straight arms.
var grip_stretch := Vector2(FigureGrips.LONGEST, FigureGrips.LONGEST)
## False when the hands follow the head: a body leaning after them would run ahead of itself.
var grips_lean: bool = true
## The pose for act &"given".
var given := GivenPose.new()
## How the body sits while `act` is "rest".
var seated: RestPose
## Shoulders against hips, radians, positive = to the left.
var twist: float = 0.0
## Share of it that the hips turn, too.
var twist_hips: float = 0.15
## A step into a blow.
var lunge := FigureLunge.new()
## Handles for the left and the right hand in the figure's own space: along y,
## thumb towards +y. Weights: x = left, y = right.
var grips: Array[Transform3D] = []
var grip_weight := Vector2.ZERO
var _grips_before: Array[Transform3D] = []
var _grips_kept: int = -10
## The scabbard is empty.
var sword_drawn: bool = false

# What others may read.
var feet: FigureFeet
## How much hips, chest and arms do in every step.
var gait: FigureGait = FigureGait.new()
## How this person stands around.
var stance: FigureStance
var blink: float = 0.0
## Shares of the expressions, see assets/people: open mouth, smile, frown, raised brows.
var mouth_open: float = 0.0
var smile: float = 0.0
var frown: float = 0.0
var raised: float = 0.0
var sad: float = 0.0
## Eyes that smile: 0.4 = narrowed, 1 = closed in a soft bow.
var joy: float = 0.0
## One brow up, the other down.
var doubt: float = 0.0
## What the face shows; set through Figure.feel().
var feeling := FigureFeeling.new()
## 0-1: glad to see somebody who is near; smiles and lifts the brows.
var warmth: float = 0.0
## Posed trunk, for the hands.
var chest := Transform3D.IDENTITY
var pelvis := Transform3D.IDENTITY
var time: float = 0.0
## 0 = standing, 1 = walking or running.
var moving: float = 0.0
var lean: float = 0.0
var air: float = 0.0

var _bones: Skeleton3D
var _hands: FigureHands
var _acts: FigureActs
var _grips: FigureGrips
## Crouch and drink, softened.
var _low: float = 0.0
var _dizzy: float = 0.0
var _head := Quaternion.IDENTITY
var _look := Follower.new(1.1, 0.85)
var _eyes := Vector2.ZERO
var _eye_goal := Vector2.ZERO
var _was_warm: bool = false
var _next_blink: float = 2.0
var _next_glance: float = 1.0
var _greeting: float = 0.0
var _speed_before := Vector3.ZERO
## Lean from speeding up and braking, sideways lean, push.
var _weight := Follower.new(1.7, 0.62)
var _trunk := Follower.new(2.6, 0.72)
var _arms: Array[Follower] = [Follower.new(2.7, 0.60), Follower.new(2.7, 0.60)]
var _forearms: Array[Follower] = [Follower.new(2.2, 0.55), Follower.new(2.2, 0.55)]
var _things := Follower.new(1.25, 0.42)
var _skirt := Follower.new(1.5, 0.45)
var _hanging: FigureSkirt = FigureSkirt.new()
var _crouch := Follower.new(2.4, 0.62)
var _floor: float = 0.0
var _sunk: float = 0.0
var _falling: float = 0.0
## Fall between two steps, and what is left over from another rhythm.
var _bob: float = 0.0
var _bob_over: float = 0.0
## Seconds the face has rested, because it is far away.
var _unseen: float = 0.0
var _was_airborne: bool = false
var _rng := RandomNumberGenerator.new()
## Nobody is symmetrical: small lasting differences of this person.
var _habit: Vector4


func _init(bones: Skeleton3D, random_seed: int) -> void:
	_bones = bones
	_rng.seed = random_seed
	time = _rng.randf() * 60.0
	_habit = Vector4(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
	feet = FigureFeet.new(random_seed)
	stance = feet.stance_of
	feet.run_stance = gait.run_stance
	feet.borrowed = gait.take_legs
	_hands = FigureHands.new(bones, self, _rng)
	_acts = FigureActs.new(self, bones)
	_grips = FigureGrips.new(self, bones)


func advance(delta: float) -> void:
	time += delta
	feet.place = _drawn_place()
	feet.inside = feet.place.affine_inverse()
	var local: Vector3 = feet.inside.basis * velocity
	feet.velocity = Vector3(local.x, 0, local.z) if not sitting else Vector3.ZERO
	feet.step_factor = (1.0 + 0.03 * _habit.x) * (1.0 - 0.20 * snow - lerpf(SHORTER.x, SHORTER.y, smoothstep(3.6, 5.5, feet.speed) if slope.x < 0.0 else 0.0) * minf(absf(slope.x), 0.8) - 0.25 * stoop - 0.12 * smoothstep(0.2, 0.7, water) - 0.10 * cold) * (1.0 - 0.28 * _low - 0.15 * _dizzy)
	if long_skirt:
		feet.step_factor *= lerpf(gait.skirt_step.x, gait.skirt_step.y, feet.run)
	feet.low = SNEAK_DEEP * _low
	feet.unsteady = _dizzy
	feet.coarse = simple
	feet.grade = atan(slope.x)
	_low = lerpf(_low, crouch, 1.0 - exp(-9.0 * delta))
	_dizzy = lerpf(_dizzy, drunk, 1.0 - exp(-3.0 * delta))
	_acts.prepare(delta)
	lunge.advance(delta, feet.speed)
	_update_face(delta)
	if _acts.whole():
		moving = 0.0
		air = 0.0
		_was_airborne = false
		_look.follow(_wanted_look(), delta)
		_acts.pose(delta)
	else:
		feet.advance(delta)
		moving = feet.moving if not sitting else 0.0
		_update_air(delta)
		_move_trunk(delta)
		_move_legs(delta)
		_move_arms(delta)
		_hands.advance(delta)
		_acts.overlay()
	_acts.soften(delta)
	_grips.advance(delta)
	_move_things(delta)


func hands() -> FigureHands:
	return _hands


## Closes a hand around a handle for a moment, see FigureGrips.hold().
func grip(i: int, handle: Transform3D, share: float) -> void:
	if share > 0.0 and _grips.share(i) < 0.5:
		_grips.hold(i, handle, share)


## For ways that set pose and grips in the beat of the physics: call this before the new ones, see GivenPose.keep().
func keep_pose() -> void:
	given.keep()
	_grips_before = grips.duplicate()
	_grips_kept = Engine.get_physics_frames()


## Call this after them: if the way left the grips alone, a tool sets them in every picture.
func pose_is_set() -> void:
	if grips == _grips_before:
		_grips_kept = -10


## Where a hand holds in this picture.
func grip_now(i: int) -> Transform3D:
	if Engine.get_physics_frames() - _grips_kept > 1 or _grips_before.size() != grips.size():
		return grips[i]
	return _grips_before[i].interpolate_with(grips[i], Engine.get_physics_interpolation_fraction())


## The hand has reached what it shall hold.
func has_taken(i: int) -> bool:
	return _grips.share(i) > 0.9


func holds_tool() -> bool:
	return _grips.busy()


## Where a hand really is now, in the figure's own space: a handle along y,
## like in `grips`. 0 = left, 1 = right.
func hand_place(i: int) -> Transform3D:
	return _grips.place(i)


## See FigureGrips.farthest().
func farthest(i: int, from: Vector3, ahead: Vector3, share_of_arm: float) -> float:
	return _grips.farthest(i, from, ahead, share_of_arm)


## How far along a shaft a hand can hold it: at most `wanted` metres from the
## other hand, nearer when the arm would not reach.
func along(i: int, shaft: Transform3D, wanted: float) -> float:
	var collar: int = FigureRig.COLLAR_L if i == 0 else FigureRig.COLLAR_R
	var shoulder: Vector3 = _bones.transform * (chest * (_bones.get_bone_pose_position(collar) + FigureRig.offset(collar + 1)))
	var best: float = wanted
	var least: float = INF
	var at: float = wanted
	while at > -0.30:
		var far: float = (shaft.origin + shaft.basis.y * at).distance_to(shoulder)
		if far <= FigureGrips.REACH:
			return at
		if far < least:
			least = far
			best = at
		# Past the other hand it may go on behind it.
		at = -0.12 if at > 0.12 and at - 0.02 <= 0.12 else at - 0.02
	return best


## Take over all values at once, after a jump to another place.
func settle() -> void:
	feet.place = _drawn_place()
	feet.inside = feet.place.affine_inverse()
	feet.stand_still()
	_look.set_to(Vector3(look_at.x, look_at.y, 0) * look_weight)
	_speed_before = velocity


## On a spring; for simple movements without the swing.
func _late(spring: Follower, goal: Vector3, delta: float) -> Vector3:
	return spring.drift(goal, delta) if simple else spring.follow(goal, delta)


func turn(bone: int, how: Quaternion) -> void:
	_bones.set_bone_pose_rotation(bone, how)


func _update_air(delta: float) -> void:
	air = move_toward(air, 1.0 if airborne else 0.0, delta * (9.0 if airborne else 8.0))
	if airborne:
		_falling = minf(rising, 0.0)
		if not _was_airborne:
			feet.leave_ground()
	elif _was_airborne:
		_crouch.speed.x -= clampf(-_falling * 0.75, 0.25, 4.2) * lerpf(1.0, 0.45, feet.run)
		feet.land(clampf(-_falling / 6.0, 0.0, 1.0))
	_was_airborne = airborne
	_crouch.follow(Vector3(0.035 * smoothstep(3.0, 4.3, rising) if airborne else 0.0, 0, 0), delta)
	_crouch.value.x = clampf(_crouch.value.x, -0.30, 0.04)


## Helpers and motion hold each other; without this they would stay in memory for ever.
func let_go() -> void:
	_hands = null
	_acts = null
	_grips = null


## Eyes never rest: small jumps, now and then a look aside, then back.
func _glance(delta: float) -> void:
	if feeling.is_dead():
		return
	_next_glance -= delta
	if _next_glance > 0.0:
		return
	var aside: bool = _rng.randf() < lerpf(0.45, 0.18, look_weight)
	var far: Vector2 = GLANCE if aside else GLANCE * 0.16
	_eye_goal = Vector2(_rng.randf_range(-far.x, far.x), _rng.randf_range(-far.y, far.y * 0.6))
	_next_glance = _rng.randf_range(0.35, 1.1) if aside else _rng.randf_range(0.7, 2.8)
	# Lids often close when the eyes jump far.
	if aside and _rng.randf() < 0.35:
		_next_blink = minf(_next_blink, 0.06)


func _update_face(delta: float) -> void:
	# From afar nobody sees it: the face makes up for the time when one comes near.
	_unseen += delta
	if simple:
		return
	delta = _unseen
	_unseen = 0.0
	_glance(delta)
	feeling.advance(delta)
	_greeting = lerpf(_greeting, warmth * (1.0 - strain), 1.0 - exp(-2.2 * delta))
	_next_blink -= delta
	# Lids close faster than they open.
	blink = clampf(1.0 - (_next_blink / 0.06 if _next_blink > 0.0 else -_next_blink / 0.14), 0.0, 1.0)
	if _next_blink < -0.14:
		_next_blink = _rng.randf_range(1.8, 6.0) if _rng.randf() > 0.15 else 0.12
	blink = maxf(blink, feeling.mixed("lids", LIDS) + 0.28 * _dizzy + 0.03 * _habit.y + 0.22 * smoothstep(5.0, 12.0, wind.length()) + 0.12 * strain)
	# The upper lid follows the eye down and up; a smile narrows it a little.
	blink = clampf(blink - _eyes.y * (0.9 if _eyes.y < 0.0 else 0.35) + 0.04 * maxf(smile, 0.0), minf(feeling.mixed("lids", 0.0), 0.0), 1.0)
	var voice: float = maxf(sin(time * 9.0) * 0.6 + sin(time * 14.3 + 1.0) * 0.4, 0.0) * smoothstep(-0.2, 0.3, sin(time * 1.3 + _habit.x * 3.0))
	mouth_open = lerpf(mouth_open, maxf(feeling.mixed("open", 0.0), maxf(talking * voice * 0.55, smoothstep(0.35, 1.0, strain) * (0.40 + 0.12 * sin(time * 4.6)))), 1.0 - exp(-18.0 * delta))
	smile = lerpf(smile, lerpf(feeling.mixed("smile", maxf(0.55 * talking * smoothstep(0.2, 0.9, sin(time * 0.31 + _habit.y * 3.0)), REST_SMILE + 0.07 * _habit.z)), 1.0, feeling.mouth_smiles()), 1.0 - exp(-12.0 * delta))
	frown = lerpf(frown, maxf(feeling.mixed("frown", 0.0), maxf(maxf(0.75 * strain, 0.6 * cold), 0.8 * smoothstep(6.0, 13.0, wind.length()))), 1.0 - exp(-3.0 * delta))
	raised = lerpf(raised, feeling.mixed("raised", 0.22 * _greeting) + talking * smoothstep(0.55, 1.0, sin(time * 0.9 + _habit.w * 3.0)) * 0.7, 1.0 - exp(-7.0 * delta))
	sad = feeling.mixed("sad", 0.0)
	doubt = feeling.mixed("doubt", 0.0)
	# A greeting is one short smile, the eyes first.
	if warmth > 0.5 and not _was_warm:
		feeling.beam()
	_was_warm = warmth > 0.5 or (_was_warm and warmth > 0.2)
	joy = maxf(feeling.mixed("half", 0.0), feeling.eyes_smile())
	blink = maxf(blink * (1.0 - joy), feeling.closes_eyes())
	if feeling.is_dead():
		# Nothing in this face moves by itself any more.
		blink = feeling.mixed("lids", LIDS)
		mouth_open = feeling.mixed("open", 0.0)
		_eye_goal = Vector2(0.0, 0.10)
		joy = 0.0


func _move_trunk(delta: float) -> void:
	var run: float = feet.run
	var still: float = (1.0 - moving) * (1.0 - air) * (0.0 if sitting else 1.0)
	var pace: float = clampf(feet.step / 0.95, 0.35, 1.1) * moving * (1.0 - air)
	var phase: float = feet.phase
	# Standing: one leg carries, the hip over it is higher.
	var rest: float = stance.weight(time) * still * (1.0 - 0.7 * _low)
	var small: float = sin(time * 0.83) * 0.4 + sin(time * 0.47 + 2.0) * 0.6
	var breath: float = sin(time * lerpf(1.45, 4.6, strain))

	# Up and down: lowest when both feet carry; in a run in the middle of the stance.
	var high: float = HIP_HEIGHT + 0.028
	high -= (0.021 + 0.016 * smoothstep(1.4, 2.5, feet.speed) * (1.0 - run)) * moving
	# The body rolls over each leg like a wheel: round at the top, a short dip between.
	var dip: float = 2.0 * (phase - 0.17)
	var whole: float = pow(maxf(feet.forward, 0.0), 2.0) * (1.0 - smoothstep(0.15, 0.50, absf(slope.x)))
	var walking: Vector3 = gait.hips_walking(whole)
	# Downhill the standing knee gives way until the other foot arrives.
	var down: float = clampf(-slope.x, 0.0, 0.8) * moving
	high -= 0.06 * down
	var bob: float = lerpf(gait.soft * whole + walking.z * pace * (1.0 + 0.9 * down) * (1.0 + cos(dip) + 0.30 * cos(2.0 * dip)), gait.spring_low + gait.spring * cos(2.0 * (phase - feet.stance * PI)), run) * moving
	var borrow: float = feet.borrowing() * moving * (1.0 - air) if not sitting else 0.0
	var theirs: PackedFloat32Array = GaitTable.body(phase / TAU, feet.stance, run) if borrow > 0.0 else PackedFloat32Array()
	if borrow > 0.0:
		# Its walk is a slow one. In longer steps the hips are lower, or the legs would not reach.
		var longer: float = LONGER_STEPS.y * smoothstep(0.65, LONGER_STEPS.x, feet.step) * (1.0 - run)
		bob = lerpf(bob, high - theirs[GaitTable.HIGH] + longer, lerpf(gait.take_high.x, gait.take_high.y, run) * borrow)
	if feet.jumped:  # the rhythm began anew: from where the body was, not at once
		_bob_over += _bob - bob
		feet.jumped = false
	_bob_over *= exp(-14.0 * delta)
	_bob = bob
	high -= bob + _bob_over
	# A step or a turn needs looser knees at once, straightening takes its time.
	var tall: float = still * (1.0 - stoop) * (1.0 - _low) * (0.0 if feet.going or absf(turning) > 0.2 else 1.0)
	_tall = lerpf(_tall, tall, 1.0 - exp((-3.0 if tall > _tall else -9.0) * delta))
	high += STAND_TALL * _tall
	high -= 0.020 * absf(rest) + 0.001 * still + stoop * 0.035 + absf(slope.x) * 0.045 * moving + snow * 0.012 * moving
	high += _crouch.value.x + breath * 0.0018 - SNEAK_DEEP * _low
	var sway: float = -lerpf(walking.y, gait.sway.y, run) * cos(phase - TAU * 0.29) * pace + rest * SWAY + small * 0.004 * still
	var ahead: float = 0.0
	var forward: float = feet.forward
	# Drink: the trunk swims behind and catches itself again.
	var reel := Vector3(sin(time * 0.83 + 1.7 * sin(time * 0.31)), sin(time * 1.13 + 2.0 * sin(time * 0.47)), sin(time * 0.71 + 1.0)) * _dizzy
	sway += 0.045 * reel.y

	_feel_weight(delta)
	var leaning: float = -gait.lean.x * moving * forward - gait.lean.y * run * lerpf(JOG_LEAN, 1.0, smoothstep(3.0, 6.0, feet.speed))
	var goal: float = leaning - 0.025 * smoothstep(0.05, 0.25, absf(slope.x)) * moving * forward - 0.52 * _low - 0.10 * _dizzy - clampf(slope.x, -0.5, 0.8) * lerpf(0.05, 0.30, moving) - strain * 0.13 - stoop * 0.46 - cold * 0.10
	goal -= clampf(-wind.y, -7.0, 16.0) * 0.014 + smoothstep(0.3, 0.9, water) * 0.06
	lean = lerpf(lean, goal, 1.0 - exp(-6.0 * delta))
	var bend: float = lean + _weight.value.x + 0.11 * reel.x - _grips.lean.x + lunge.bend()
	var bank: float = _weight.value.y + wind.x * 0.008 + 0.008 * _habit.y + 0.12 * reel.y + _grips.lean.z * 0.5 - _acts.lean_aside + 0.045 * burden + lunge.bank()

	# Pelvis: turns with the leading leg, sinks on the side of the swinging one.
	var hip_yaw: float = -cos(phase + 0.10) * lerpf(gait.hip_turn.x, gait.hip_turn.y, run) * pace * forward + rest * 0.05 + (lunge.turn() if lunge.works else twist * twist_hips) + _acts.yaw * 0.4
	var hip_roll: float = -cos(phase - TAU * 0.16) * lerpf(walking.x, gait.hip_sink.y, run) * pace + rest * HIP_UP
	var hip_tilt: float = 0.022 * cos(2.0 * phase - 0.8) * pace
	var chest_yaw: float = cos(phase - 0.25) * lerpf(gait.chest_turn.x, gait.chest_turn.y, run) * pace * forward
	var chest_roll: float = hip_roll * -gait.chest_level
	if borrow > 0.0:
		var hips_too: float = lerpf(gait.take_hips.x, gait.take_hips.y, run) * borrow
		sway = lerpf(sway, theirs[GaitTable.SIDE], hips_too)
		hip_yaw = lerpf(hip_yaw, theirs[GaitTable.HIP_YAW], hips_too)
		hip_roll = lerpf(hip_roll, theirs[GaitTable.HIP_ROLL], hips_too)
		var chest_too: float = lerpf(gait.take_chest.x, gait.take_chest.y, run) * borrow
		chest_yaw = lerpf(chest_yaw, theirs[GaitTable.CHEST_YAW], chest_too)
		chest_roll = lerpf(chest_roll, theirs[GaitTable.CHEST_ROLL], chest_too)
	if sitting:
		high = seat_height + 0.065
		sway = 0.0
		hip_yaw = 0.0
		hip_roll = 0.0
		bend = -0.02
	var row: float = 0.0
	if handles.size() == 2:
		row = clampf(((handles[0].z + handles[1].z) * 0.5 + 0.42) * 1.35, -0.62, 0.20)
	var hips := Quaternion(Vector3.UP, hip_yaw) * Quaternion(Vector3.BACK, hip_roll + bank) * Quaternion(Vector3.RIGHT, bend * 0.55 + hip_tilt + _crouch.value.x * 1.1 + row * 0.55)
	high = _over_feet(high - _acts.sink, delta) - lunge.sink()
	# A leaning body keeps its weight over the feet.
	ahead += -sin(bend) * -0.05 * (1.0 - run) - _crouch.value.x * 0.18 - _weight.value.x * 0.10 + 0.09 * _low
	ahead -= lunge.shift()
	pelvis = Transform3D(Basis(hips), Vector3(sway, 0, ahead) + Vector3.UP * high)
	pelvis.origin -= pelvis.basis * Vector3(0, -0.03, 0)
	_bones.set_bone_pose_position(FigureRig.HIPS, pelvis.origin)
	turn(FigureRig.HIPS, hips)

	# The chest turns against the hips, a moment later, and leads into a curve.
	var look: Vector3 = _late(_look, _wanted_look(), delta)
	var against := Vector3(chest_yaw + twist + _grips.lean.y + _acts.yaw + 0.10 * reel.z + look.x * lerpf(0.22, 0.12, moving) + clampf(turning, -3.0, 3.0) * 0.045 * moving,
		chest_roll - rest * 0.035 + 0.10 * reel.y + _grips.lean.z * 0.5, 0.0)
	# In a blow the shoulders pull the arms, not the other way round.
	_trunk.rate = lerpf(lerpf(2.6, 1.3, _dizzy), 9.0, maxf(lunge.share, borrow * lerpf(gait.take_chest.x, gait.take_chest.y, run)))
	_trunk.damping = lerpf(0.72, 0.42, _dizzy)
	var chest_turn: Vector3 = _late(_trunk, against, delta)
	var yaw: float = chest_turn.x - hip_yaw
	var spine := Quaternion(Vector3.UP, yaw * 0.42) * Quaternion(Vector3.BACK, (chest_turn.y - hip_roll) * 0.5) * Quaternion(Vector3.RIGHT, (bend - _acts.bend - lunge.curl()) * 0.28 - hip_tilt + row * 0.45 + _crouch.value.x * 0.8)
	var ribs := Quaternion(Vector3.UP, yaw * 0.58) * Quaternion(Vector3.BACK, (chest_turn.y - hip_roll) * 0.5) * Quaternion(Vector3.RIGHT, (bend - _acts.bend * 2.0 - lunge.curl() * 2.0) * 0.17 - stoop * 0.12 - feeling.mixed("bend", 0.0) + CHEST_OUT * (1.0 - stoop) * (1.0 - _low) + breath * lerpf(0.007, 0.028, strain) + _crouch.value.x * 0.5 + look.y * 0.10)
	turn(FigureRig.SPINE, spine)
	turn(FigureRig.CHEST, ribs)
	chest = pelvis * Transform3D(Basis(spine), FigureRig.offset(FigureRig.SPINE)) * Transform3D(Basis(ribs), _bones.get_bone_pose_position(FigureRig.CHEST))
	_move_head(hips * spine * ribs, look, rest, bank, breath)


## Legs of different length or ground: the pelvis sinks until both feet reach.
func _over_feet(high: float, delta: float) -> float:
	if sitting:
		return high
	if airborne:  # what the ground gave or took fades, it does not vanish at once
		_floor *= exp(-9.0 * delta)
		_sunk *= exp(-9.0 * delta)
		return high + _floor - _sunk
	var floors: Array[float] = [0.0, 0.0]
	if feet.ground.is_valid():
		for i: int in 2:
			var foot: FigureFeet.Foot = feet.feet[i]
			floors[i] = (feet.inside * foot.spot).y if foot.mode == FigureFeet.Mode.PLANTED else foot.floor_height
			# An even slope carries the whole body, only what differs from it counts.
			floors[i] += slope.x * foot.ankle.z * moving
	var low: float = lerpf(minf(floors[0], floors[1]), maxf(floors[0], floors[1]), 0.28)
	_floor = lerpf(_floor, low, 1.0 - exp(-11.0 * delta))
	high += _floor
	var wanted: float = high
	# A flat foot in front stays where it is; the pelvis sinks if the leg is too short.
	for foot: FigureFeet.Foot in feet.feet:
		var catches: bool = feet.braced > 0.0 and foot.mode == FigureFeet.Mode.BRACE and foot.way > 0.5
		if catches or foot.mode == FigureFeet.Mode.PLANTED and (feet.braced > 0.0 or foot.ankle.z < 0.05) and (not feet.going or foot.share < feet.stance * 0.5):
			var aside: float = foot.ankle.x - foot.side * 0.092
			var most: float = foot.ankle.y + sqrt(maxf(lerpf(0.655, 0.667, _tall) - foot.ankle.z * foot.ankle.z - aside * aside, 0.2))
			high = minf(high, most + 0.012 * exp(minf(high - most, 0.0) / 0.012) - 0.012)
		elif foot.mode == FigureFeet.Mode.SWING and feet.going and foot.ankle.z < 0.0:
			# They sink towards a foot that is about to land lower, not only when it is there.
			var soon: float = smoothstep(feet.stance + (1.0 - feet.stance) * 0.55, 1.0, foot.share)
			var there: float = foot.meets + FigureFeet.ANKLE + sqrt(maxf(0.655 - foot.ankle.z * foot.ankle.z, 0.2))
			soon *= smoothstep(0.02, 0.09, _floor - foot.meets)
			if soon > 0.0 and feet.ground.is_valid():
				high = lerpf(high, minf(high, there), soon)
	_sunk = lerpf(_sunk, wanted - high, 1.0 - exp((-SINKS if wanted - high > _sunk else -9.0) * delta))
	return wanted - _sunk


## The body leans into a start and a curve and is late when it stops.
func _feel_weight(delta: float) -> void:
	var change: Vector3 = feet.inside.basis * (velocity - _speed_before) / maxf(delta, 0.004)
	_speed_before = velocity
	if airborne or simple or sitting:
		change = Vector3.ZERO
	change = change.limit_length(12.0)
	# The body turns below its lean: what fell back goes on falling there, seen from outside.
	var round_it: float = clampf(-turning * delta, -0.5, 0.5)
	_weight.value = _turned(_weight.value, round_it)
	_weight.speed = _turned(_weight.speed, round_it)
	var push := Vector3(change.z * 0.022, clampf(turning, -4.0, 4.0) * minf(feet.speed, 6.0) * 0.012 - change.x * 0.010, 0.0)
	_late(_weight, push, delta)
	_weight.value = _weight.value.clamp(Vector3(-0.30, -0.22, 0), Vector3(0.22, 0.22, 0))


## A lean (forward and back, aside) seen from a body that has turned.
static func _turned(leaning: Vector3, by: float) -> Vector3:
	var flat: Vector3 = Vector3(-leaning.y, 0.0, leaning.x).rotated(Vector3.UP, by)
	return Vector3(flat.z, -flat.x, leaning.z)


## The head stays level and looks where it is told, whatever the trunk does.
func _move_head(trunk: Quaternion, look: Vector3, rest: float, bank: float, breath: float) -> void:
	var nod: float = 0.018 * cos(2.0 * feet.phase - 1.4) * moving - 0.012 * breath * strain
	var wanted := Quaternion(Vector3.UP, look.x) * Quaternion(Vector3.RIGHT, look.y + nod - stoop * 0.10 + (lean + 0.5 * _low) * 0.12 + _acts.nod - _dizzy * (0.16 + 0.10 * sin(time * 0.77))) * Quaternion(Vector3.BACK, -rest * 0.050 + bank * 0.35 + _dizzy * 0.13 * sin(time * 0.93 - 0.8) + 0.025 * sin(time * 0.31) + 0.02 * _habit.z)
	var local: Quaternion = trunk.inverse() * wanted
	var neck: Quaternion = Quaternion.IDENTITY.slerp(local, 0.45)
	_head = neck.inverse() * local
	set_head(neck, _head)
	if simple:
		return
	# The eyes are there first, the head comes after.
	var gaze: Vector2 = Vector2(_look_goal.x - look.x, _look_goal.y - look.y) + _eye_goal + Vector2(signf(_habit.w) * PAST.x, PAST.y) * (1.0 - look_weight)
	_eyes = _eyes.lerp(gaze.clamp(Vector2(-0.52, -0.35), Vector2(0.52, 0.30)), 0.55)
	var eyes := Quaternion(Vector3.UP, _eyes.x) * Quaternion(Vector3.RIGHT, _eyes.y)
	# Both turn a little towards somebody near.
	var nearer: float = lerpf(0.004, 0.0175, look_weight)
	turn(FigureRig.EYE_L, Quaternion(Vector3.UP, -nearer) * eyes)
	turn(FigureRig.EYE_R, Quaternion(Vector3.UP, nearer) * eyes)


## Turn of the eyes to the left and up, radians.
func eye_turn() -> Vector2:
	return _eyes


## A place beside the head that goes along with it, but does not turn with it. off: metres from
## the joint of the head, for a head of the usual size.
func beside_head(off: Vector3) -> Vector3:
	var large: float = _bones.get_bone_pose_scale(FigureRig.HEAD).x * _bones.get_bone_pose_scale(FigureRig.NECK).x
	return on_head(FigureRig.JOINTS[FigureRig.HEAD]) + off * large


func set_head(neck: Quaternion, head: Quaternion) -> void:
	_head = head
	_bones.set_bone_pose_position(FigureRig.NECK, _neck_at())
	turn(FigureRig.NECK, neck)
	turn(FigureRig.HEAD, head)


func _neck_at() -> Vector3:
	return FigureRig.offset(FigureRig.NECK) + Vector3.DOWN * neck_drop


var _look_goal := Vector2.ZERO


func _wanted_look() -> Vector3:
	var wanted := Vector2(0.40 * sin(time * 0.23 + _habit.w) * sin(time * 0.11 + 1.0), 0.05 * sin(time * 0.37)) * (1.0 - 0.8 * moving)
	wanted = wanted.lerp(look_at.clamp(Vector2(-1.2, -0.6), Vector2(1.2, 0.65)), look_weight)
	# In a curve people look where they will be.
	wanted.x += clampf(turning, -3.5, 3.5) * 0.16
	wanted = _hands.guide_look(wanted)
	wanted.y -= smoothstep(8.0, 14.0, -wind.y) * 0.26 + stoop * 0.02 + 0.10 * moving * (snow + clampf(-slope.x, 0.0, 0.6)) + 0.12 * cold + feeling.mixed("head", 0.0) + feeling.shaking()
	_look_goal = wanted
	return Vector3(wanted.x, wanted.y, 0.0)


func _move_legs(delta: float) -> void:
	var hips: Basis = pelvis.basis.transposed()
	if sitting:
		_sit(hips)
		return
	var joints: Array[Vector3] = [pelvis * FigureRig.offset(FigureRig.THIGH_L), pelvis * FigureRig.offset(FigureRig.THIGH_R)]
	feet.step_on(delta, joints, rising)
	for i: int in 2:
		var foot: FigureFeet.Foot = feet.feet[i]
		if lunge.share <= 0.0:
			lunge.leg(i, foot, feet, joints[i])
			place_leg(i, hips, foot.ankle, foot.tilt, foot.yaw, foot.toes)
			continue
		var usual: Array = [foot.ankle, foot.tilt, foot.yaw, foot.toes]
		lunge.leg(i, foot, feet, joints[i])
		place_leg(i, hips, foot.ankle, foot.tilt, foot.yaw, foot.toes)
		# Below it the usual steps go on.
		foot.ankle = usual[0]
		foot.tilt = usual[1]
		foot.yaw = usual[2]
		foot.toes = usual[3]


func _sit(hips: Basis) -> void:
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# A low seat: the legs lie stretched out in front.
		var far: float = lerpf(0.66, 0.44, smoothstep(0.32, 0.50, seat_height - seat_floor))
		var foot: FigureFeet.Foot = feet.feet[i]
		foot.ankle = Vector3(side * 0.135, seat_floor + 0.092, -far - (0.05 if i == 0 else 0.0))
		foot.tilt = 0.0
		foot.yaw = -side * 0.16
		place_leg(i, hips, foot.ankle, 0.0, foot.yaw, 0.0)


## Where the ankles were meant to be in this picture, for tests.
var leg_goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func place_leg(i: int, hips: Basis, target: Vector3, tilt: float, toe_out: float, toes: float) -> void:
	leg_goals[i] = target
	var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
	var goal: Vector3 = hips * (target - pelvis.origin) - FigureRig.offset(thigh)
	var way: Vector3 = goal
	const A: float = FigureFeet.THIGH
	const B: float = FigureFeet.SHIN
	var upper: Quaternion
	var knee: Quaternion
	# The joints do not lie exactly in one line: correct what is left over.
	for i_try: int in 1 if simple else 3:
		var far: float = clampf(way.length(), 0.25, (A + B) * 0.9995)
		var at_hip: float = acos(clampf((A * A + far * far - B * B) / (2.0 * A * far), -1.0, 1.0))
		var at_foot: float = acos(clampf((B * B + far * far - A * A) / (2.0 * B * far), -1.0, 1.0))
		# The knee points where the toes point, a little less.
		upper = Quaternion(Vector3.DOWN, way.normalized()) * Quaternion(Vector3.UP, toe_out * 0.65) * Quaternion(Vector3.RIGHT, at_hip)
		knee = Quaternion(Vector3.RIGHT, -at_hip - at_foot)
		way += goal - upper * (FigureRig.offset(thigh + 1) + knee * FigureRig.offset(thigh + 2))
	turn(thigh, upper)
	turn(thigh + 1, knee)
	var leg: Quaternion = Quaternion(pelvis.basis) * upper * knee
	turn(thigh + 2, leg.inverse() * Quaternion(Vector3.UP, toe_out) * Quaternion(Vector3.RIGHT, tilt))
	turn(thigh + 3, Quaternion(Vector3.RIGHT, minf(toes, 1.0)))


func _move_arms(delta: float) -> void:
	var run: float = feet.run
	var still: float = 1.0 - moving
	var pace: float = clampf(feet.step / 0.95, 0.3, 1.1) * moving * (1.0 - 0.5 * _low)
	var borrow: float = lerpf(gait.take_arms.x, gait.take_arms.y, run) * feet.suits() * moving * (1.0 - air) * (1.0 - _low) if not sitting else 0.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# 1 = this arm is in front, together with the other leg. The forearm comes later.
		var ahead: float = cos(feet.phase + 0.12) * side * feet.forward
		var late: float = cos(feet.phase - gait.fore_delay) * side
		var last: float = cos(feet.phase - gait.hand_delay) * side
		var own: float = 1.0 + 0.14 * _habit.w * side
		var swing: float = (ahead * lerpf(gait.arm_swing.x, gait.arm_swing.y, run) * own - lerpf(gait.arm_back.x, gait.arm_back.y, run)) * pace + 0.02 * sin(time * 0.9 + side) * still
		var bend: float = lerpf(gait.rest_bend, gait.arm_bend, moving) + 0.07 * side * _habit.x + (gait.bend_more.x + gait.bend_swing.x * maxf(late, -0.3)) * pace * (1.0 - run) + run * moving * (gait.bend_more.y + gait.bend_swing.y * late)
		var away: float = ARM_AWAY - arm_in + gait.walk_elbow * moving + gait.run_elbow * run + 0.10 * smoothstep(0.35, 0.8, water)
		var inward: float = 0.12 + gait.run_inward * run * moving + 0.10 * still
		if borrow > 0.0:
			var lent: Vector4 = Vector4(swing, away, inward, bend).lerp(GaitTable.arm(fposmod(feet.phase / TAU + 0.5 * i, 1.0), feet.stance, run), borrow)
			swing = lent.x
			away = lent.y
			inward = lent.z
			bend = lent.w
		if i == 0 and has_sword and swing < 0.0:
			swing *= 0.6  # close to the sword
		# A bent trunk lets the arms hang straight down.
		swing -= (lean * (1.0 - borrow) + _weight.value.x * 1.4) * (0.8 - 0.4 * run)
		swing += 0.10 * _low
		bend += 0.75 * _low
		away += 0.04 * _low + 0.13 * _dizzy
		_arms[i].rate = lerpf(lerpf(2.7, 9.0, borrow), 1.5, _dizzy)
		_forearms[i].rate = lerpf(2.2, 9.0, borrow)
		if air > 0.0:
			# Running, the arm opposite the front leg goes ahead; standing, both swing up and sink again.
			var fast: float = clampf(feet.speed / 4.0, 0.0, 1.0)
			swing = lerpf(swing, lerpf(0.10 + rising * 0.07, 0.10 - 0.62 * side * feet.air_lead, fast), air)
			bend = lerpf(bend, lerpf(0.55, 1.15, fast), air)
			away = lerpf(away, lerpf(0.42, 0.30, fast) + 0.25 * smoothstep(1.0, -3.0, rising), air)
		if water > 0.45:
			var up: float = smoothstep(0.45, 0.95, water)
			bend = lerpf(bend, 1.25, up)
			away = lerpf(away, 0.42, up)
		var arm := Vector3(swing, away, inward)
		var fore := Vector3(bend, lerpf(0.10, -bend, gait.hand_hang * still) - lerpf(gait.hand_late.x, gait.hand_late.y, run) * last * pace, lerpf(gait.loose_hand + 0.08 * side * _habit.z, RUN_HAND, run * moving))
		arm = _late(_arms[i], arm, delta)
		fore = _late(_forearms[i], fore, delta)
		# Shoulders ride on breath and swing, and creep up in the cold.
		var shrug: float = 0.10 * cold + 0.030 * strain * sin(time * 4.6) + 0.006 * sin(time * 1.45) + 0.06 * air
		turn(FigureRig.COLLAR_L if i == 0 else FigureRig.COLLAR_R, Quaternion(Vector3.UP, side * arm.x * 0.16) * Quaternion(Vector3.BACK, side * shrug))
		var upper: Quaternion = Quaternion(Vector3.BACK, side * arm.y) * Quaternion(Vector3.RIGHT, arm.x) * Quaternion(Vector3.UP, side * arm.z)
		_hands.pose(i, upper, maxf(fore.x, 0.04), Quaternion(Vector3.RIGHT, fore.y), fore.z)


## A point that is fixed to the head, in skeleton space.
func on_head(rest: Vector3) -> Vector3:
	var neck: Transform3D = chest * Transform3D(Basis(_bones.get_bone_pose_rotation(FigureRig.NECK)), _neck_at())
	var large: float = _bones.get_bone_pose_scale(FigureRig.HEAD).x * _bones.get_bone_pose_scale(FigureRig.NECK).x
	return neck * Transform3D(Basis(_head), FigureRig.offset(FigureRig.HEAD)) * ((rest - FigureRig.JOINTS[FigureRig.HEAD]) * large)


## Sword, bag, hat, feather, cape and skirt follow late.
func _move_things(delta: float) -> void:
	var beat: float = cos(2.0 * feet.phase) * moving
	var side: float = cos(feet.phase - 0.5) * moving
	var pull := Vector3(-lean * 0.5 - _weight.value.x * 1.6 + minf(feet.speed, 5.0) * 0.035 + wind.y * 0.012 + 0.05 * beat, -turning * 0.06 + wind.x * 0.012 + 0.05 * side, 0.0)
	var swing: Vector3 = _late(_things, pull, delta)
	if has_sword:
		var hung: float = 0.62 if sitting else maxf(_acts.sword_up, 0.35 * _low)
		_bones.set_bone_pose_scale(FigureRig.HILT, Vector3.ONE * (0.001 if sword_drawn else 1.0))
		turn(FigureRig.SWORD, Quaternion(Vector3.RIGHT, -swing.x * 0.55 - hung) * Quaternion(Vector3.BACK, -0.05 - swing.y * 0.4))
		turn(FigureRig.BAG, Quaternion(Vector3.RIGHT, -lean * 0.45 - swing.x * 0.25) * Quaternion(Vector3.BACK, 0.02 + maxf(swing.y * 0.3, -0.04)))
	if has_cape:
		turn(FigureRig.CAPE, Quaternion(Vector3.RIGHT, -clampf(swing.x * 0.6 - _weight.value.x, 0.0, 0.8)) * Quaternion(Vector3.BACK, swing.y * 0.3))
	if has_skirt:
		_move_skirt(delta)
	if has_hat:
		var gust: float = wind.length()
		var flutter: float = sin(time * 13.0 + sin(time * 5.0) * 2.0) * smoothstep(3.0, 13.0, gust)
		var held: float = _hands.holds_hat
		turn(FigureRig.HAT, Quaternion(Vector3.RIGHT, 0.045 * flutter * (1.0 - held) - 0.05 * held) * Quaternion(Vector3.BACK, -0.05))
		turn(FigureRig.FEATHER, Quaternion(Vector3.RIGHT, clampf(swing.x * 0.35 + flutter * 0.12, -0.5, 0.6) + 0.02 * sin(time * 2.3)) * Quaternion(Vector3.UP, clampf(wind.x * 0.03, -0.45, 0.45) + swing.y * 0.4 + 0.06 * flutter))


## Knees and shins push the cloth in front and behind; between steps it swings
## back late. The hinges never lag behind a leg, so no leg comes through.
func _move_skirt(delta: float) -> void:
	if long_skirt:
		_hang_skirt(delta)
		return
	# When the trunk bends forward, the cloth behind may hang further forward than the hips.
	# Lying or swimming it trails along the legs instead: "down" says nothing there.
	var stands: float = smoothstep(0.2, 0.5, pelvis.basis.y.y)
	var hang: float = -pelvis.basis.get_euler().x * lerpf(0.1, 1.0, stands)
	var rest_behind: float = -clampf(hang, 0.0, 1.2)
	var needs: Array[float] = [0.0, 0.0, rest_behind, rest_behind]
	var outs: Array[float] = [0.0, 0.0]
	var upright: Basis = pelvis.basis.transposed()
	for i: int in 2:
		var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
		var knee: Vector3 = FigureRig.offset(thigh) + Basis(_bones.get_bone_pose_rotation(thigh)) * FigureRig.offset(thigh + 1)
		var ankle: Vector3 = upright * (feet.feet[i].ankle - pelvis.origin)
		for p: Vector3 in [knee, ankle]:
			var front: Vector3 = p - FigureRig.offset(FigureRig.SKIRT_FL)
			var back: Vector3 = p - FigureRig.offset(FigureRig.SKIRT_BL)
			needs[i] = maxf(needs[i], atan2(-front.z, -front.y) + 0.02 - skirt_slack)
			needs[2 + i] = maxf(needs[2 + i], atan2(back.z, -back.y) - 0.05 - skirt_slack)
		outs[i] = FigureSkirt.aside_to_knee(-1.0 if i == 0 else 1.0, FigureRig.offset(thigh), knee)
	# It hangs down straight, whichever hip is higher.
	var plumb: float = -pelvis.basis.get_euler().z * stands
	var swing: Vector3 = _late(_skirt, Vector3(_weight.value.x * -1.2 + wind.y * 0.02 + feet.speed * 0.02, turning * -0.05 + 0.05 * cos(feet.phase - 0.9) * moving + wind.x * 0.02, 0.0), delta)
	var astride: float = _in_saddle()
	var sat: float = smoothstep(FigureSkirt.SITS.x, FigureSkirt.SITS.y, minf(needs[0], needs[1])) * (1.0 - astride)
	for k: int in 4:
		var left: bool = k % 2 == 0
		var own: float = needs[k]
		var beside: float = needs[k + 1 if left else k - 1]
		# Cloth is stretched from one leg to the other.
		var open: float = maxf(own, lerpf(own, beside, skirt_share.x if k < 2 else skirt_share.y))
		var way: float = open if k < 2 else -open
		var free: float = hang - swing.x
		way = maxf(way, free) if k < 2 else minf(way, free)
		if k < 2:
			way += FigureSkirt.OVER_SADDLE * astride
			# On the lap it lies flat, without the slant it is drawn with.
			way -= FigureSkirt.LAP * smoothstep(FigureSkirt.SITS.x, FigureSkirt.SITS.y, way) * (1.0 - astride)
		turn(FigureRig.SKIRT_FL + k, Quaternion(Vector3.BACK, outs[k % 2]) * Quaternion(Vector3.RIGHT, way) * Quaternion(Vector3.BACK, swing.y + plumb))
		_fold_hem(k, sat)


## Astride on a horse, 0-1.
func _in_saddle() -> float:
	return given.saddle if act == &"given" else 0.0


## Somebody sits: a skirt to the knee falls over the knee in front and lies under the thighs behind.
func _fold_hem(k: int, sat: float) -> void:
	var hem: int = (FigureRig.HEM_L if k < 2 else FigureRig.HEM_BL) + k % 2
	var bend := Quaternion(Vector3.RIGHT, sat * (-FigureSkirt.OVER_KNEE if k < 2 else FigureSkirt.UNDER_THIGH))
	# The bone itself lies lower, where long skirts bend.
	var at: Vector3 = FigureRig.offset(hem)
	var bends_at: Vector3 = at * FigureSkirt.SHORT_BEND
	turn(hem, bend)
	_bones.set_bone_pose_position(hem, bends_at + bend * (at - bends_at))


## A long skirt: strips that hang and swing, see FigureSkirt.
func _hang_skirt(delta: float) -> void:
	# Lying or swimming it trails along the legs, see _move_skirt().
	var stands: float = smoothstep(0.2, 0.5, pelvis.basis.y.y)
	var tilted: Vector3 = pelvis.basis.get_euler() * Vector3(lerpf(0.1, 1.0, stands), 1.0, stands)
	var knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var upright: Basis = pelvis.basis.transposed()
	for i: int in 2:
		var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
		knees[i] = FigureRig.offset(thigh) + Basis(_bones.get_bone_pose_rotation(thigh)) * FigureRig.offset(thigh + 1)
		ankles[i] = upright * (feet.feet[i].ankle - pelvis.origin)
	# All in the space of the hips; straight down is tilted there.
	var swing: Vector3 = _late(_skirt, Vector3(_weight.value.x * -1.2 + wind.y * 0.02, turning * -0.05 + 0.07 * cos(feet.phase - 1.1) * moving + wind.x * 0.02, 0.0), delta)
	_hanging.advance(delta, self, knees, ankles, -tilted.x - swing.x)
	var outs: Array[float] = [FigureSkirt.aside(-1.0, knees[0], ankles[0]), FigureSkirt.aside(1.0, knees[1], ankles[1])]
	var lifted: float = FigureSkirt.OVER_SADDLE * _in_saddle()
	for k: int in 4:
		var hem: int = (FigureRig.HEM_L if k < 2 else FigureRig.HEM_BL) + k % 2
		var upper: float = _hanging.upper(k) + (lifted if k < 2 else 0.0)
		turn(FigureRig.SKIRT_FL + k, Quaternion(Vector3.BACK, swing.y - tilted.z + outs[k % 2]) * Quaternion(Vector3.RIGHT, upper))
		turn(hem, Quaternion(Vector3.RIGHT, _hanging.lower(k) - upper))


## A place in the figure's own space that goes along when the chest bends and turns.
func with_chest(local: Transform3D) -> Transform3D:
	var rest := Transform3D(Basis.IDENTITY, FigureRig.JOINTS[FigureRig.CHEST])
	var moved: Transform3D = _bones.transform * chest * rest.affine_inverse() * _bones.transform.affine_inverse()
	return Transform3D(moved.basis.orthonormalized(), moved.origin) * local


## Where the figure is in this picture, not where the physics had it last: or feet and hands
## that keep to a place in the world would tremble there.
func _drawn_place() -> Transform3D:
	var figure := _bones.get_parent() as Node3D
	if figure == null or not figure.is_inside_tree() or not figure.is_physics_interpolated_and_enabled():
		return Ahead.placed(_bones)
	return Smooth.seen(figure) * _bones.transform
