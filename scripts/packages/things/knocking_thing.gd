class_name KnockingThing
extends QuestThing
## "knocking": somebody knocks behind the rock by night: three strokes, a pause, two.
## It is heard far away, and seen up close: with every stroke dust trickles and a small
## stone jumps, for those who play without sound. While somebody with a lantern stands
## close it is still, but it always answers the blows of the player, and a "bell" by day.
## It changes on the way there: far off only a dull beat, nearer stone on stone, close by
## something is dragged between the strokes. When the player steps up to it for the first
## time it breaks off, and then begins again, quick and loud.
##   at, towards          points: where it comes from, and the side one hears it on
##   from_hour, until_hour   the night, 21 and 5 if left out
##   off                  facts: with any of them it is over
## Close to the blocks of the valley it comes out of their front, however deep one is in.

const STROKES: Array[float] = [0.0, 0.75, 1.5, 3.1, 3.85]
const EVERY: float = 8.5
const LANTERN_NEAR: float = 26.0
## So long after the last blow of the player comes the answer, and at most so many strokes.
const ANSWERS_AFTER: float = 1.3
const MOST_ANSWERS: int = 5
## Dust and stones only for who can see them, metres.
const SEEN: float = 60.0
const DUST := Color(1.0, 0.95, 0.85)
## Stone on stone from here on, something dragged from here on, and here it hears the player, metres.
const CLEAR: float = 170.0
const DRAGS: float = 45.0
const STEPS: float = 15.0
const HOLDS_BREATH: float = 2.8
const QUICK: Array[float] = [0.0, 0.42, 0.84, 1.26, 1.68, 2.10, 2.52]
## Whoever hears bells, and whoever trembles with every stroke.
const HEARS: StringName = &"hears_bells"
const FEELS: StringName = &"feels_knocks"

## For tests: strokes so far.
var strokes: int = 0

var _time: float = 0.0
var _blows: int = 0
var _answer_in: float = -1.0
## Seconds until each stroke of the answer.
var _answer: Array[float] = []
var _has_heard: bool = false
var _voice := AudioStreamPlayer3D.new()
var _wall: RockWall


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["towards", "from_hour", "until_hour", "off"] as Array[String]))
	check_points(what, ["at", "towards"], quest, c)
	c.number(what, "from_hour", 0.0, 24.0, false)
	c.number(what, "until_hour", 0.0, 24.0, false)
	for fact: Variant in c.list(what, "off", 1, 20) if what.has("off") else []:
		if not QuestFile.facts(quest).has(str(fact)):
			c.say("\"off\" names the fact \"%s\", but nothing sets it" % fact)


func _ready() -> void:
	Sounds.make_buses()
	add_to_group(HEARS)
	transform = Transform3D(turn(), ground("at", 1.1))
	# A blow against rock carries through a quiet valley.
	_voice.unit_size = 26.0
	_voice.max_distance = 600.0
	_voice.volume_db = 2.0
	_voice.bus = Sounds.NEAR
	add_child(_voice)


func _process(delta: float) -> void:
	_follow_wall()
	if _is_over():
		return
	_answer_blows(delta)
	_hear_steps()
	if not is_night() or _answer_in >= 0.0 or not _answer.is_empty() or _is_lantern_near():
		# The next time it begins with the first stroke.
		_time = -2.5
		return
	var before: float = _time
	_time += delta
	for at: float in STROKES:
		if before <= at and _time > at:
			_strike()
	if before <= 5.6 and _time > 5.6 or before <= 2.1 and _time > 2.1:
		_drag()
	if _time > EVERY:
		_time = -0.01


func is_night() -> bool:
	var from: float = thing.get("from_hour", 21.0)
	var until: float = thing.get("until_hour", 5.0)
	var now: float = DayClock.hours
	return now >= from or now < until if from > until else now >= from and now < until


## The first time somebody comes close: silence. Then with all strength.
func _hear_steps() -> void:
	if _has_heard or not is_night() or strokes == 0 or not _is_before(run.player.global_position) or run.player.global_position.distance_to(global_position) > STEPS:
		return
	_has_heard = true
	if _answer_in >= 0.0 or not _answer.is_empty() or _is_lantern_near():
		return
	_answer.assign(QUICK.map(func(at: float) -> float: return at + HOLDS_BREATH))


func on_bell() -> void:
	if _is_over() or _answer_in >= 0.0 or not _answer.is_empty():
		return
	_answer.assign(STROKES)


func _is_over() -> bool:
	return (thing.get("off", []) as Array).any(func(fact: String) -> bool: return run.facts.has(fact))


## On the side where one can strike, not behind the blocks.
func _is_before(at: Vector3) -> bool:
	return _wall == null or _wall.global_basis.z.dot(at - _wall.front()) > -1.0


## The blocks may be put up anew at any time.
func _follow_wall() -> void:
	var rock: ValleyRock = ValleyRock.here(get_tree())
	if rock == null or rock.wall == _wall and (_wall == null or _wall.is_open()):
		return
	if rock.wall != _wall and rock.global_position.is_finite():
		_wall = rock.wall if rock.wall.front().distance_to(ground("at")) < 9.0 else null
		if _wall != null:
			_wall.blow_fell.connect(_on_blow)
	if _wall != null and not _wall.is_open():
		var out: Vector3 = _wall.global_basis.z
		# The first layer leans forward.
		global_position = _wall.front() + out * (_wall.leans * 0.7 if _wall.stages_done == 0 else 0.1) + Vector3.UP * 1.35


func _on_blow(_share: float) -> void:
	_blows = mini(_blows + 1, MOST_ANSWERS)
	_answer_in = ANSWERS_AFTER
	_answer.clear()


func _answer_blows(delta: float) -> void:
	if _answer_in >= 0.0:
		_answer_in -= delta
		if _answer_in < 0.0:
			for i: int in _blows:
				_answer.append(0.62 * i)
			_blows = 0
		return
	for i: int in _answer.size():
		_answer[i] -= delta
	while not _answer.is_empty() and _answer[0] <= 0.0:
		_answer.pop_front()
		_strike()


func _is_lantern_near() -> bool:
	for one: QuietPerson in run.cast.values():
		for node: Node in one.get_children():
			if node is HungLantern and (node as HungLantern).is_lit() and _is_before(one.global_position) and one.global_position.distance_to(global_position) < LANTERN_NEAR:
				return true
	return false


## Between the strokes: a stone that is too heavy.
func _drag() -> void:
	var far: float = run.player.global_position.distance_to(global_position)
	if far < DRAGS:
		SkillSounds.play(self, &"lift_stone", global_position, lerpf(5.0, -2.0, far / DRAGS), 0.62)


func _strike() -> void:
	strokes += 1
	_voice.stream = Sounds.pick(&"mallet")
	_voice.pitch_scale = 0.62 * randf_range(0.97, 1.03)
	var far: float = run.player.global_position.distance_to(global_position)
	# An answer to a bell carries through the whole valley.
	_voice.unit_size = 26.0 if is_night() else 90.0
	_voice.max_distance = 600.0 if is_night() else 900.0
	_voice.play()
	get_tree().call_group(FEELS, &"on_knock")
	var clear: float = 1.0 - smoothstep(DRAGS, CLEAR, far)
	if clear > 0.0:
		SkillSounds.play(self, &"land_stone", global_position, lerpf(-6.0, 12.0, clear) + lerpf(0.0, 9.0, smoothstep(20.0, 90.0, far)), 0.80)
	SkillSounds.play(self, &"fight_thud", global_position, 2.0, 0.5)
	if far > SEEN:
		return
	var out: Vector3 = _wall.global_basis.z if _wall != null else -global_basis.z
	var across: Vector3 = out.cross(Vector3.UP)
	# Out of a crack over the place, then down along the stones.
	var crack: Vector3 = global_position + Vector3.UP * 0.5 + across * randf_range(-0.25, 0.25) + out * 0.35
	# Brighter by night, or nobody would see it there.
	var dust: Color = DUST * lerpf(2.2, 1.0, smoothstep(-8.0, 8.0, DayClock.sun_height()))
	WoodChips.burst(self, crack, out * 0.7 + Vector3.DOWN * 0.3, WoodChips.Shape.DUST, dust, 10, 1.4, 1.9, 32.0, 0.65)
	WoodChips.burst(self, crack + Vector3.DOWN * 0.3, Vector3.DOWN + out * 0.4, WoodChips.Shape.DUST, dust, 10, 1.9, 2.3, 20.0, 0.5)
	WoodChips.burst(self, crack, out + Vector3.UP * 0.2, WoodChips.Shape.GRIT, DUST, 16, 1.6, 1.2, 40.0, 1.6)
	var stone: LoosePiece = LoosePiece.stone(RockShapes.Kind.values()[0], randi() % RockShapes.PER_KIND, randf_range(0.07, 0.11), 0.05)
	add_child(stone)
	stone.top_level = true
	stone.global_position = global_position + out * 0.55 + across * randf_range(-0.2, 0.2)
	stone.fling(out * randf_range(1.0, 1.8) + Vector3.UP * randf_range(1.6, 2.4) + across * randf_range(-0.5, 0.5))
