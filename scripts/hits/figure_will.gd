class_name FigureWill
extends RefCounted
## What somebody does after a blow or a fright: run away, or fight back. It
## moves the body that FigureBlow holds, so it works for everybody, whoever
## owns the figure; in the end the body walks back to where its owner wants it.

## Lays the weapon down and wants no more; or goes, because nobody threatens any longer.
signal gave_up
signal content

enum Wish {NONE, FLEE, WAIT, FIGHT, HOME, STOP, YIELD}

const FLEE_PACE: float = 4.6
const HOME_PACE: float = 1.35
const FIGHT_PACE: float = 3.2
## Who fights back with bare hands, share of all without a weapon.
const BOLD: float = 0.5
const BOLD_ARMED: float = 0.9
## Below this share of life everybody runs.
const HAD_ENOUGH: float = 0.35
## A fight ends when the other one is so far away, metres, or after so long, seconds.
const LETS_GO: float = 16.0
const TIRED_AFTER: float = 40.0
const HEARS: float = 14.0
const MOST_HELPERS: int = 2
## Who only wants to stop somebody: metres kept, how far they give way, metres between two.
const STOPS_AT: float = 2.7
const GIVES_WAY: float = 2.5
const BESIDE: float = 1.45
## Whoever fights beside others keeps so far from the next one, metres, and goes aside so fast.
const APART: float = 1.7
const ASIDE_PACE: float = 1.6
const STOP_PACE: float = 1.9
## Heart lost by an own wound, and when one of them falls. At 0 it is over.
const WOUND: float = 0.40
const LOSS: float = 0.30
## Without a weapon before them they leave after so many seconds.
const PEACE: float = 3.0
const YIELDS_FOR: float = 14.0
## From this strength on a blow breaks off that of a steady one, too: held long, or after a step aside.
const BREAKS: float = 1.9

## Only one strikes at a time; the others wait their turn.
static var _striker: FigureWill
static var _next_alarm: int = 0

var wish: Wish = Wish.NONE
var velocity := Vector3.ZERO
var target: Node3D
## What is in the hand, a name of Gear.ALL; empty = a sword for who is armed, or fists.
var weapon: StringName = &""
var play: SwordPlay
var _air: SwingAir
## 0-1, drawn by lot: who fights back.
var courage: float = randf()
## 0-1 while a blow is on its way.
var threat: float = 0.0
## A partner for practice: neither runs nor strikes back, always has life left.
var stays: bool = false
## Never killed: falls, and gives up when on the feet again.
var spares: bool = false
## Runs when only this share of life is left; 0 = fights until the fall.
var had_enough: float = HAD_ENOUGH
## Times the usual: the pause between two blows, and how long one sees a blow coming.
var rests: float = 1.0
var warns: float = 1.0
## Once the own blow is raised, a usual hit hurts but does not break it off. A strong one,
## a guard at the last moment and everything that throws people about still do.
var steady: bool = false
## 1 = sure of oneself, 0 = gives up. Only for those who came to stop somebody.
var resolve: float = 1.0

var _figure: Figure
var _tool: StringName = &"fist"
## 1 = just hit while steady, and to which side: a short jerk.
var _jerk: float = 0.0
var _jerk_side: float = 1.0
var _model: Node3D
var _for: float = 0.0
var _from := Vector3.ZERO
var _pause: float = 0.0
var _raising: float = -1.0
var _stuck: float = 0.0
var _turn: float = 0.0
var _next_look: float = 0.0
var _stops: bool = false
var _company: Array[FigureWill] = []
var _post := Vector3.ZERO
var _patience: float = 0.0
var _peace: float = 0.0
var _laid: Node3D
## Times the usual pace on the way home.
var _hurry: float = 1.0
var _query := PhysicsRayQueryParameters3D.new()


func _init(of: Figure) -> void:
	_figure = of


## Who is about to strike, or null.
static func striker() -> Figure:
	if _striker == null or _striker.threat <= 0.0 or not is_instance_valid(_striker._figure):
		return null
	return _striker._figure


## Stands against somebody, with or without wanting blood.
func is_against() -> bool:
	return wish == Wish.FIGHT or wish == Wish.STOP


## Who was taken out of the world in the middle of a blow gives the turn away.
func _still_there() -> bool:
	return is_instance_valid(_figure) and _figure.is_inside_tree() and not _figure.is_queued_for_deletion()


## The opponent may have been taken out of the world, too: asked before anything
## else, because a freed one cannot even be compared.
func _has_opponent() -> bool:
	if not is_instance_valid(target):
		target = null
		return false
	return target.is_inside_tree() and not (target is Player and (target as Player).life.is_down())


func busy() -> bool:
	return wish != Wish.NONE


## Looks at a place and waits, then goes home: after something that rushed past.
func look_after(place: Vector3) -> void:
	_from = place
	if wish != Wish.WAIT:
		_drop()
		wish = Wish.WAIT
		_for = 0.0


## After a blow by somebody: anger or fear?
func answer(by: Node3D, life_left: float) -> void:
	if by == null or by == _figure or stays:
		return
	if _stops:
		_patience = minf(_patience, 1.0)
		_lose_heart(WOUND)
		return
	var armed: bool = _figure.look.armed
	var brave: bool = courage < (BOLD_ARMED if armed else BOLD)
	if brave and life_left > had_enough and _figure.look.stoop < 0.5:
		fight(by)
	else:
		flee(by.global_position)


func flee(from: Vector3) -> void:
	_drop()
	wish = Wish.FLEE
	_for = 0.0
	_from = from
	_feel(&"afraid", 0.9, 8.0)


func fight(whom: Node3D) -> void:
	target = whom
	_feel(&"angry", 0.8, 10.0)
	if wish == Wish.FIGHT:
		return
	wish = Wish.FIGHT
	_for = 0.0
	_pause = randf_range(0.5, 1.0)
	_raising = -1.0
	_take_arms()


## Steps into somebody's way, side by side with others: ready, but in doubt.
## Strikes a single time when it lasts too long, loses heart with every wound
## and every friend who falls, and leaves when the other puts the weapon away.
func stop(whom: Node3D, together: Array[FigureWill] = []) -> void:
	_drop()
	target = whom
	_company = together
	_stops = true
	_post = _figure.blow.held().origin
	resolve = 1.0
	_peace = 0.0
	wish = Wish.STOP
	_for = 0.0
	_doubt()
	_take_arms()


## Lays down the weapon, sinks a little and shows both hands.
func give_up() -> void:
	var held: Transform3D = _figure.blow.held().orthonormalized()
	var had: StringName = _tool if _model != null else &""
	_drop()
	if had != &"":
		_laid = Gear.model(had)
		_laid.top_level = true
		_figure.add_child(_laid)
		_laid.global_transform = Transform3D(Basis(held.basis.z.normalized(), PI * 0.5) * held.basis, held * Vector3(0.45, 0.05, -0.45))
	wish = Wish.YIELD
	_for = 0.0
	_feel(&"afraid", 0.6, YIELDS_FOR)
	gave_up.emit()


## The others see that one of them lies there.
func has_fallen() -> void:
	for one: FigureWill in _company:
		if one != self and one._stops:
			one._lose_heart(LOSS)


func _lose_heart(much: float) -> void:
	resolve -= much
	if resolve <= 0.01:
		give_up()
	else:
		_feel(&"worried", 1.0 - 0.5 * resolve, 10.0)


func _doubt() -> void:
	_patience = randf_range(5.0, 10.0) * float(Levels.pick(&"fighting", 1.5, 1.0, 0.6))
	_feel(&"worried", 0.6, 12.0)


func _take_arms() -> void:
	_tool = weapon if weapon != &"" else (&"sword" if _figure.look.armed else &"fist")
	play = SwordPlay.new(WieldWeapon.make(_tool))
	play.broad = true
	if _air != null:
		_air.queue_free()
	_air = SwingAir.new(play, _tool, func() -> Vector3: return _figure.blow.held().origin + Vector3.UP * 1.3)
	_figure.add_child(_air)
	if _tool != &"fist":
		_model = Gear.model(_tool)
		_model.top_level = true
		_figure.add_child(_model)
		_figure.motion.sword_drawn = _tool in [&"sword", &"two_hander"]


func go_home() -> void:
	_drop()
	if wish != Wish.NONE:
		wish = Wish.HOME
		_for = 0.0


## Walks to where the owner wants the body, if nothing else is on the mind.
func walk_home(hurry: float = 1.0) -> void:
	_hurry = hurry
	if wish == Wish.NONE or wish == Wish.HOME:
		wish = Wish.HOME
		_for = 0.0


func forget() -> void:
	_drop()
	wish = Wish.NONE
	velocity = Vector3.ZERO


## Does he keep his blow, although this one meets him? Only against blades and sticks.
func stands_fast(hit: Hit) -> bool:
	if not steady or _raising < 0.0 or hit.fells or hit.lifts > 0.0 or hit.missile != null or hit.strength >= BREAKS:
		return false
	return WieldWeapon.TABLE.has(hit.tool)


## Hit, and still coming: duller than usual, and a jerk on the spot.
func jerk(way_in: Vector3) -> void:
	_jerk = 1.0
	_jerk_side = 1.0 if way_in.x > 0.0 else -1.0
	SkillSounds.play(_figure, &"arms/blunt", _figure.blow.held().origin + Vector3.UP * 1.2, -2.0, 0.8)


## A blow breaks off the own one.
func shaken() -> void:
	_raising = -1.0
	threat = 0.0
	_pause = maxf(_pause, 0.7)
	if play != null:
		play.break_off(1.0)
	if _striker == self:
		_striker = null


func _drop() -> void:
	_stops = false
	if wish == Wish.YIELD:
		_figure.motion.act = &""
	if _laid != null:
		_laid.queue_free()
		_laid = null
	threat = 0.0
	_raising = -1.0
	play = null
	if _air != null:
		_air.queue_free()
		_air = null
	_figure.motion.lunge.follow_blow(null)
	target = null
	if _striker == self:
		_striker = null
	if _model != null:
		_model.queue_free()
		_model = null
		_figure.motion.sword_drawn = false


## `held` is where the body stands; returns where it stands next.
func advance(delta: float, held: Transform3D, home: Transform3D) -> Transform3D:
	_for += delta
	match wish:
		Wish.FLEE:
			held = _go(held, (held.origin - _from) * Vector3(1, 0, 1), FLEE_PACE, delta)
			if _for > 5.0 or held.origin.distance_to(_from) > 26.0:
				wish = Wish.WAIT
				_for = 0.0
		Wish.WAIT:
			held = _face(held, _from - held.origin, 5.0, delta)
			velocity = Vector3.ZERO
			if _for > 7.0:
				go_home()
		Wish.FIGHT:
			held = _fight(held, delta)
		Wish.STOP:
			held = _bar_way(held, delta)
		Wish.YIELD:
			velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
			if _for > YIELDS_FOR:
				go_home()
		Wish.HOME:
			var way: Vector3 = (home.origin - held.origin) * Vector3(1, 0, 1)
			if way.length() < 0.25 or _for > 45.0 or _stuck > 4.0:
				held = home if way.length() > 1.0 else held
				forget()
			else:
				held = _go(held, way, HOME_PACE * (1.0 + 0.8 * smoothstep(6.0, 20.0, way.length())) * _hurry, delta)
	return held


func _fight(held: Transform3D, delta: float) -> Transform3D:
	if not _has_opponent() or _for > TIRED_AFTER:
		go_home()
		return held
	var to: Vector3 = (target.global_position - held.origin) * Vector3(1, 0, 1)
	var far: float = to.length()
	if far > LETS_GO:
		go_home()
		return held
	held = _face(held, to, 9.0, delta)
	var reach: float = float(WieldWeapon.TABLE[_tool].reach) * 0.8
	var mine: bool = _striker == null or _striker == self or not _striker._still_there() or _striker.wish != Wish.FIGHT
	var keeps: float = reach if mine else reach + 1.5
	var walks: bool = false
	if _raising < 0.0:
		walks = far > keeps + 0.1 or far < keeps - 0.5
		if far > keeps + 0.1:
			held = _go(held, to.normalized() + 0.8 * _aside(held.origin, to), FIGHT_PACE * smoothstep(0.0, 1.2, far - keeps + 0.25), delta, false)
		elif far < keeps - 0.5:
			held = _go(held, -to, 1.4, delta, false)
		else:
			var aside: Vector3 = _aside(held.origin, to)
			walks = aside != Vector3.ZERO
			if walks:
				held = _go(held, aside, ASIDE_PACE, delta, false)
	if not walks:
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
	_pause -= delta
	if _raising < 0.0 and _pause <= 0.0 and far < reach + 0.35 and mine:
		_striker = self
		_raising = 0.0
		play.strike([SwordPlay.Cut.ABOVE, SwordPlay.Cut.RIGHT, SwordPlay.Cut.LEFT].pick_random() if _tool not in [&"fist", &"spear", &"dagger"] else SwordPlay.Cut.THRUST)
		play.held_back = true
	if _raising >= 0.0:
		_raising += delta
		var shown: float = warns * float(Levels.pick(&"fighting", 0.75, 0.52, 0.36))
		threat = clampf(_raising / shown, 0.0, 1.0)
		if play.held_back and _raising > shown:
			play.held_back = false
	if play.advance(delta):
		_strike(to, reach)
	if _raising >= 0.0 and not play.striking():
		_raising = -1.0
		threat = 0.0
		_pause = randf_range(0.8, 1.2) * rests * float(Levels.pick(&"fighting", 1.5, 1.0, 0.6))
		if _striker == self:
			_striker = null
		if _stops:
			# That was the one blow; now the doubt is back.
			wish = Wish.STOP
			_doubt()
	return held


## Round the opponent, away from the nearest one who fights as well; ZERO = room enough.
func _aside(here: Vector3, to: Vector3) -> Vector3:
	var nearest: float = APART
	var away := Vector3.ZERO
	var beside: Figure
	for node: Node in _figure.get_tree().get_nodes_in_group(Hit.GROUP):
		var one := node as Figure
		if one == null or one == _figure or one.blow == null or one.blow.is_down() or not one.blow.will.is_against():
			continue
		var from: Vector3 = (here - one.blow.held().origin) * Vector3(1, 0, 1)
		if from.length() < nearest:
			nearest = from.length()
			away = from
			beside = one
	if nearest >= APART:
		return Vector3.ZERO
	var round_him: Vector3 = to.normalized().cross(Vector3.UP)
	var side: float = away.dot(round_him)
	# One exactly behind the other: the two always take opposite sides.
	return round_him * (signf(side) if absf(side) > 0.05 else (1.0 if _figure.get_instance_id() < beside.get_instance_id() else -1.0))


## In somebody's way: beside each other on the side they came from, and no
## further back than a few steps.
func _bar_way(held: Transform3D, delta: float) -> Transform3D:
	if not _has_opponent():
		go_home()
		return held
	var player := target as Player
	var here: Vector3 = target.global_position
	var to: Vector3 = (here - held.origin) * Vector3(1, 0, 1)
	if to.length() > LETS_GO:
		go_home()
		return held
	_peace = _peace + delta if player != null and not player.gear.drawn else 0.0
	if _peace > PEACE:
		content.emit()
		go_home()
		return held
	var all: Array[FigureWill] = _company.filter(func(one: FigureWill) -> bool: return one._stops and one._still_there())
	var middle := Vector3.ZERO
	for one: FigureWill in all:
		middle += one._post / all.size()
	if all.is_empty():
		middle = _post
	var out: Vector3 = ((middle - here) * Vector3(1, 0, 1)).normalized()
	var place: float = (all.find(self) - (all.size() - 1) * 0.5) * BESIDE if all.size() > 1 else 0.0
	# Never pressed back further than GIVES_WAY behind the place where they stood.
	var from_middle: float = minf((middle - here).dot(out), STOPS_AT)
	if (here + out * STOPS_AT - middle).dot(out) > GIVES_WAY:
		from_middle = (middle - here).dot(out) + GIVES_WAY
	else:
		from_middle = STOPS_AT
	var goal: Vector3 = here + out * from_middle + out.cross(Vector3.UP) * place
	held = _face(held, to, 7.0, delta)
	var way: Vector3 = (goal - held.origin) * Vector3(1, 0, 1)
	if way.length() > 0.3:
		held = _go(held, way, STOP_PACE * smoothstep(0.0, 0.9, way.length()), delta, false)
	else:
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	play.advance(delta)
	_patience -= delta
	if _patience <= 0.0 and _peace <= 0.0 and (_striker == null or not _striker._still_there()):
		wish = Wish.FIGHT
		_for = 0.0
		_pause = 0.0
		_feel(&"angry", 0.6, 3.0)
	return held


## Whoever stepped aside just now decides himself what that is worth.
func _strike(to: Vector3, reach: float) -> void:
	threat = 0.0
	if to.length() > reach + 0.7 and not (target is Player and to.length() < reach + 2.4 and (target as Player).skill is Wielding and ((target as Player).skill as Wielding).just_stepped()):
		return
	Hit.strike(target, _tool, clampf(float(WieldWeapon.TABLE[_tool].strength), 0.8, 1.4), to, target.global_position - to.normalized() * 0.3 + Vector3.UP * 1.25, _figure)


## The arms and the weapon, before the pose is worked out.
func pose(delta: float) -> void:
	var motion: FigureMotion = _figure.motion
	if wish == Wish.YIELD:
		_show_hands(motion)
		return
	motion.lunge.follow_blow(play)
	if play == null:
		motion.grips = []
		motion.grip_weight = Vector2.ZERO
		return
	var place: Transform3D = play.place(delta)
	_jerk = move_toward(_jerk, 0.0, delta / 0.28)
	motion.twist = play.twist_now() + 0.5 * _jerk * _jerk * _jerk_side
	place.origin += motion.lunge.carries()
	motion.crouch = maxf(motion.crouch, 0.2)
	var both: bool = WieldWeapon.TABLE[_tool].both or _tool == &"sword"
	# The body may have walked away from the place of its figure; the hands go with it.
	var stands: Transform3D = _figure.blow.held().orthonormalized()
	var body: Transform3D = Smooth.seen(_figure).affine_inverse() * stands
	var shaft: Transform3D = body * place
	motion.grips = [shaft.translated_local(Vector3(0, motion.along(0, shaft, play.left_now()), 0)) if both else body * Transform3D(Basis.IDENTITY, Vector3(-0.16, 1.28, -0.34)), shaft.translated_local(Vector3(0, play.right_now(), 0))]
	motion.grip_weight = Vector2.ONE
	if _model != null:
		_model.global_transform = stands * place


## Knees a little bent, both open hands beside the head, eyes on the ground.
func _show_hands(motion: FigureMotion) -> void:
	var into: float = smoothstep(0.0, 0.5, _for)
	var it: GivenPose = motion.given
	it.plain()
	motion.grips = []
	motion.grip_weight = Vector2.ZERO
	motion.act = &"given"
	var body: Transform3D = Smooth.seen(_figure).affine_inverse() * _figure.blow.held().orthonormalized()
	it.hips = body * Vector3(0.0, 0.92 - 0.12 * into, 0.05)
	it.curl = 16.0 * into
	it.head = 14.0 * into
	it.closed = 0.05
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		it.ankles[i] = body * Vector3(side * 0.13, 0.09, -0.08 if i == 0 else 0.10)
		it.hands[i] = body * Vector3(side * 0.34, lerpf(0.95, 1.42, into), -0.28)


func _face(held: Transform3D, to: Vector3, how_quick: float, delta: float) -> Transform3D:
	if to.length() > 0.05:
		var yaw: float = lerp_angle(held.basis.get_euler().y, atan2(-to.x, -to.z), 1.0 - exp(-how_quick * delta))
		held.basis = Basis(Vector3.UP, yaw)
	return held


## One step on the ground, round whatever stands in the way.
func _go(held: Transform3D, way: Vector3, pace: float, delta: float, turns: bool = true) -> Transform3D:
	if way.length() < 0.01:
		velocity = Vector3.ZERO
		return held
	way = way.normalized()
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = 0.12
		var found: bool = false
		# First the way it already goes round something.
		for turn: float in [0.0, _turn, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]:
			if _is_open(held.origin, way.rotated(Vector3.UP, turn)):
				_turn = turn
				found = true
				break
		_stuck = 0.0 if found else _stuck + 0.12
	if _stuck > 0.0:
		velocity = Vector3.ZERO
		return held
	way = way.rotated(Vector3.UP, _turn)
	velocity = velocity.lerp(way * pace, 1.0 - exp(-8.0 * delta))
	held.origin += velocity * delta
	held.origin.y = lerpf(held.origin.y, _ground(held.origin), 1.0 - exp(-14.0 * delta))
	return _face(held, velocity, 9.0, delta) if turns else held


func _is_open(at: Vector3, way: Vector3) -> bool:
	if not _ray(at + Vector3.UP * 0.7, at + Vector3.UP * 0.7 + way * 1.1).is_empty():
		return false
	var there: Vector3 = at + way * 1.0
	var high: float = _ground(there)
	var shape: TerrainShape = TerrainShape.shared()
	return absf(high - at.y) < 0.9 and not (high < shape.water_level_at(there.x, there.z) - 0.35 and shape.water_depth_at(there.x, there.z) > 0.35)


func _ground(at: Vector3) -> float:
	var seen: Dictionary = _ray(at + Vector3.UP * 0.9, at + Vector3.DOWN * 1.6)
	return (seen.position as Vector3).y if not seen.is_empty() else TerrainShape.shared().height_at(at.x, at.z)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	var player := _figure.get_tree().get_first_node_in_group(&"player") as Player
	_query.exclude = [player.get_rid()] if player != null else []
	return _figure.get_world_3d().direct_space_state.intersect_ray(_query)


func _feel(what: StringName, strength: float, seconds: float) -> void:
	if _figure.has_method(&"feel"):
		_figure.call(&"feel", what, strength, seconds)


# --- The others -------------------------------------------------------------------

## Somebody was struck: who sees it runs, some with a weapon come to help, one calls.
static func alarm(victim: Figure, by: Node3D, at: Vector3) -> void:
	if by == null or Time.get_ticks_msec() < _next_alarm:
		return
	_next_alarm = Time.get_ticks_msec() + 2500
	var helpers: int = 0
	var called: bool = false
	for node: Node in victim.get_tree().get_nodes_in_group(Hit.GROUP):
		var one := node as Figure
		if one == null or one == victim or not one.is_visible_in_tree() or one.get_parent() is Player or one.get_parent().has_method(&"figure_hit"):
			continue
		var away: float = one.global_position.distance_to(at)
		if away > HEARS or one.blow != null and (one.blow.is_down() or one.blow.will.busy()):
			continue
		var will: FigureWill = one.wake()
		if one.look.armed and one.look.childlike < 0.3 and helpers < MOST_HELPERS:
			helpers += 1
			will.fight(by)
		else:
			will.flee(at)
		if not called and one.look.childlike < 0.3:
			called = true
			Lines.say("help" if will.wish == Wish.FIGHT else "fright", 2.6)
