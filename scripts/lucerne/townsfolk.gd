extends Node3D
## People who walk the streets of Lucerne by day, stop, talk to one another
## and look at the player who comes close. Only something to look at; real
## characters come with M3.

@export var count: int = 38
@export var pace: float = 1.15
## Beyond this distance people are not drawn.
@export var reach: float = 120.0
## Moved in every picture only up to here, further away they take turns, see FigureTurns.
@export var smooth_reach: float = 12.0
## Faces, hair and springy movements up to here; plain ones beyond.
@export var fine_reach: float = 12.0
## Couples and groups who stand and talk in the streets.
@export var talking_groups: int = 4
@export_group("Habits")
## Seconds between two stops, and of a stop.
@export var walk_seconds: Vector2 = Vector2(14.0, 50.0)
@export var stop_seconds: Vector2 = Vector2(3.0, 9.0)
## The player is noticed from here.
@export var notice: float = 5.5
## Two who meet at this distance may stop for a talk.
@export var meet: float = 2.2
## So many times faster people run when somebody has died near them.
@export var flee_factor: float = 3.0


## More of them in front of the market stalls.
const MEETING_POINTS: Array[Vector2] = [Vector2(-119.4, -98.4), Vector2(-106.2, -100.2), Vector2(-116.5, -88.5), Vector2(-33.0, -80.6), Vector2(56.0, 85.0)]


## So many people in a row have different faces.
const NEIGHBOURS: int = 5


class Walker:
	var figure: Figure
	var talker: Talker
	var line := PackedVector2Array()
	var part: int = 0
	var direction: int = 1
	var beside: float = 0.0
	var speed: float = 1.0
	var at := Vector2.ZERO
	## Speed now; people start and stop softly.
	var now: float = 0.0
	var until_change: float = 10.0
	var stopped: bool = false
	## Someone to talk to, or null.
	var partner: Walker
	## Stands for good, in a talking group around this point.
	var group := Vector2.INF
	var place := Vector2.ZERO
	var facing: float = 0.0
	## Seconds since the last picture that showed them, and since the last step.
	var skipped: float = 0.0
	var unwalked: float = 0.0
	var shown: bool = false


## Where people walk: half width and course of each street, and which of them
## how often. Another place fills in its own, see hamlet_folk.gd.
var streets: Array = LucernePlan.STREETS
var walked: Array[int] = [0, 1, 2, 11, 12, 13, 1, 0, 11]
var talked_in: Array[int] = [0, 1, 11, 12]
var meeting_points: Array[Vector2] = MEETING_POINTS

var _shape: TerrainShape = TerrainShape.shared()
var _walkers: Array[Walker] = []
var _rng := RandomNumberGenerator.new()
var _picture: int = 0
## People within the smooth reach in the last picture.
var _near: int = 0
var _player: Node3D


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 78
	for i: int in count:
		var walker := Walker.new()
		var street: Array = streets[walked[i % walked.size()]]
		walker.line = PackedVector2Array(street[1])
		walker.part = _rng.randi() % (walker.line.size() - 1)
		walker.direction = 1 if _rng.randf() < 0.5 else -1
		walker.beside = _rng.randf_range(-0.6, 0.6) * float(street[0])
		walker.at = walker.line[walker.part].lerp(walker.line[walker.part + 1], _rng.randf())
		walker.until_change = _rng.randf_range(2.0, walk_seconds.y)
		_add_person(walker, _any_kind())
	for i: int in talking_groups:
		_add_street_group(i)
	for point: Vector2 in meeting_points:
		_add_group(point)
	_draw_people()


## Cutting and sewing for so many takes long: all processor cores help.
func _draw_people() -> void:
	FigureParts.shared()
	var job: Callable = func(i: int) -> void: _walkers[i].figure.draw()
	WorkerThreadPool.wait_for_group_task_completion(Ahead.add_group(job, _walkers.size(), true))
	for walker: Walker in _walkers:
		Ahead.adopt(self, walker.figure)
		walker.figure.motion.feet.ground = _height_at


func _height_at(p: Vector3) -> float:
	return _floor(Vector2(p.x, p.z)).y


## What people stand on here; paved places know better than the land.
func _floor(at: Vector2) -> Vector3:
	return _shape.on_ground(at)


## Clothes of the time; another year brings its own.
func _dress(kind: TownPeople.Kind) -> FigureLook:
	return TownPeople.dress(kind, _rng)


## What somebody is called in the lines, see docs/TALK.md. Asked after _dress().
func _trade(kind: TownPeople.Kind) -> StringName:
	return StringName((TownPeople.Kind.find_key(kind) as String).to_lower())


func _add_person(walker: Walker, kind: TownPeople.Kind) -> void:
	var look: FigureLook = _dress(kind)
	TownPeople.tell_apart(look, _looks_before())
	walker.speed = pace * _rng.randf_range(0.85, 1.25) * lerpf(1.0, 0.55, look.stoop)
	walker.figure = Figure.new()
	walker.figure.look = look
	walker.figure.animate_itself = false
	walker.figure.motion_seed = _rng.randi()
	walker.figure.visible = false
	walker.talker = Talker.give(walker.figure, _trade(kind))
	walker.place = _spot(walker)
	_walkers.append(walker)


## Those made just before stand beside this one in a group, or walk the same streets.
func _looks_before() -> Array[FigureLook]:
	var looks: Array[FigureLook] = []
	for walker: Walker in _walkers.slice(-NEIGHBOURS):
		looks.append(walker.figure.look)
	return looks


## A group at the side of a street.
func _add_street_group(i: int) -> void:
	var street: Array = streets[talked_in[i % talked_in.size()]]
	var line := PackedVector2Array(street[1])
	var part: int = (i * 2 + 1) % (line.size() - 1)
	var along: Vector2 = (line[part + 1] - line[part]).normalized()
	var middle: Vector2 = line[part].lerp(line[part + 1], _rng.randf_range(0.25, 0.75)) + along.orthogonal() * float(street[0]) * (0.5 if i % 2 == 0 else -0.5)
	_add_group(middle)


## Two or three people in a circle.
func _add_group(middle: Vector2) -> void:
	var size: int = _rng.randi_range(2, 3)
	var turn: float = _rng.randf() * TAU
	for k: int in size:
		var walker := Walker.new()
		var angle: float = turn + TAU * k / size + _rng.randf_range(-0.2, 0.2)
		walker.group = middle
		walker.at = middle + Vector2(sin(angle), cos(angle)) * _rng.randf_range(0.62, 0.78)
		walker.facing = angle
		_add_person(walker, _any_kind())


func _any_kind() -> TownPeople.Kind:
	return TownPeople.any_kind(_rng)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	_picture += 1
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var ahead := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z).normalized()
	var out: bool = DayClock.april_hour() > 5.5 and DayClock.april_hour() < 20.5
	var near: int = 0
	for i: int in _walkers.size():
		var walker: Walker = _walkers[i]
		# Who is out of sight walks on in larger steps.
		walker.unwalked += delta
		var struck: bool = walker.figure.blow != null and walker.figure.blow.busy()
		if struck:
			walker.unwalked = 0.0
		if walker.group == Vector2.INF and not struck and (walker.figure.visible or (_picture + i) % 8 == 0):
			_walk(walker, walker.unwalked)
			walker.unwalked = 0.0
		var away: Vector2 = walker.place - eye
		var far: float = away.length()
		var seen: bool = out and far < reach
		if walker.figure.visible != seen:
			walker.figure.visible = seen
		walker.skipped += delta
		if not seen:
			walker.shown = false
			continue
		if far < smooth_reach:
			near += 1
		var each: int = FigureTurns.each(far, away.dot(ahead), _near, smooth_reach)
		if walker.shown and not struck and (_picture + i) % each != 0:
			continue
		_show(walker, minf(walker.skipped, 0.25), far)
		walker.skipped = 0.0
		walker.shown = true
	_near = near


func _spot(walker: Walker) -> Vector2:
	if walker.group != Vector2.INF:
		return walker.at
	var along: Vector2 = (walker.line[walker.part + 1] - walker.line[walker.part]).normalized()
	return walker.at + along.orthogonal() * walker.beside


func _walk(walker: Walker, delta: float) -> void:
	if walker.talker.is_busy():
		walker.now = move_toward(walker.now, 0.0, delta * 5.0)
		walker.place += Vector2(-walker.figure.basis.z.x, -walker.figure.basis.z.z) * walker.now * delta
		return
	if walker.talker.is_down():
		walker.now = 0.0
		return
	if walker.talker.flees():
		_flee(walker)
	walker.until_change -= delta
	if walker.until_change < 0.0:
		walker.stopped = not walker.stopped
		walker.partner = null
		var span: Vector2 = stop_seconds if walker.stopped else walk_seconds
		walker.until_change = _rng.randf_range(span.x, span.y)
	elif not walker.stopped and _picture % 20 == 0 and walker.until_change < walk_seconds.y * 0.5:
		_greet_someone(walker)
	walker.now = move_toward(walker.now, 0.0 if walker.stopped else walker.speed * (flee_factor if walker.talker.flees() else 1.0), delta * (6.0 if walker.talker.flees() else 1.8))
	if walker.now > 0.0:
		var goal: Vector2 = walker.line[walker.part + (1 if walker.direction > 0 else 0)]
		walker.at = walker.at.move_toward(goal, walker.now * delta)
		if walker.at.distance_to(goal) < 0.05:
			walker.part += walker.direction
			if walker.part < 0 or walker.part > walker.line.size() - 2:
				walker.direction *= -1
				walker.part = clampi(walker.part, 0, walker.line.size() - 2)
	# Round the corners instead of jumping to the next street line.
	walker.place = walker.place.move_toward(_spot(walker), (walker.now * 1.8 + 0.2) * delta) if walker.place.distance_to(_spot(walker)) < 6.0 else _spot(walker)


## Along the street, away from where somebody died.
func _flee(walker: Walker) -> void:
	walker.stopped = false
	walker.partner = null
	walker.until_change = maxf(walker.until_change, 1.0)
	var along: Vector2 = walker.line[walker.part + 1] - walker.line[walker.part]
	var away: Vector2 = walker.place - Vector2(Deeds.death_at.x, Deeds.death_at.z)
	if absf(along.normalized().dot(away.normalized())) > 0.2:
		walker.direction = 1 if along.dot(away) > 0.0 else -1


## Two who pass close to one another stop for a chat.
func _greet_someone(walker: Walker) -> void:
	for other: Walker in _walkers:
		if other != walker and other.group == Vector2.INF and other.partner == null and not other.stopped and walker.place.distance_to(other.place) < meet:
			var seconds: float = _rng.randf_range(6.0, 14.0)
			for one: Walker in [walker, other]:
				one.stopped = true
				one.until_change = seconds
				one.partner = other if one == walker else walker
			return


func _show(walker: Walker, delta: float, far: float) -> void:
	var figure: Figure = walker.figure
	var goal: float = walker.facing
	var talks: bool = walker.partner != null or walker.group != Vector2.INF
	if walker.talker.is_busy():
		goal = walker.talker.turn_to_partner(figure.global_position)
	elif walker.partner != null:
		goal = _towards(walker.place, walker.partner.place)
	elif walker.group == Vector2.INF:
		var ahead: Vector2 = _spot(walker) - walker.place
		if ahead.length() < 0.15:
			ahead = (walker.line[walker.part + 1] - walker.line[walker.part]) * walker.direction
		goal = atan2(-ahead.x, -ahead.y)
	figure.rotation.y = lerp_angle(figure.rotation.y, goal, 1.0 - exp(-4.0 * delta)) if walker.shown else goal
	figure.position = _floor(walker.place)
	var motion: FigureMotion = figure.motion
	var heading: Vector3 = -figure.basis.z
	motion.velocity = heading * walker.now
	motion.simple = far > fine_reach
	figure.set_near(far < fine_reach, far < smooth_reach * 2.0)
	if not walker.shown:
		figure.settle()
	else:
		var ahead: Vector3 = _floor(walker.place + Vector2(heading.x, heading.z) * 0.4) - figure.position
		motion.slope = Vector2(clampf(ahead.y / 0.4, -0.7, 0.7), 0.0)
	motion.talking = move_toward(motion.talking, 1.0 if talks and walker.now < 0.1 else 0.0, delta * 1.5)
	_look_about(walker, talks)
	walker.talker.pose(delta)
	motion.gestures = far < fine_reach
	figure.animate(delta)


func _look_about(walker: Walker, talks: bool) -> void:
	var motion: FigureMotion = walker.figure.motion
	motion.look_weight = 0.0
	motion.warmth = 0.0
	if _player == null:
		return
	var to_player: Vector3 = _player.global_position - walker.figure.global_position
	var near: float = Vector2(to_player.x, to_player.z).length()
	if near > notice or near < 0.3:
		return
	var aside: float = angle_difference(walker.figure.rotation.y, atan2(-to_player.x, -to_player.z))
	if absf(aside) < 1.9:
		motion.look_at = Vector2(aside, atan2(to_player.y + 1.6 - 1.6 * walker.figure.look.height, near))
		motion.warmth = smoothstep(notice * 0.8, notice * 0.4, near)
		motion.look_weight = smoothstep(notice, notice * 0.6, near) * (0.55 if talks else 0.95)


func _towards(from: Vector2, to: Vector2) -> float:
	return atan2(from.x - to.x, from.y - to.y)
