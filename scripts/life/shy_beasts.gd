class_name ShyBeasts
extends LifeKind
## Hare, marmots and chamois. They feed, stand up to look around, and run:
## the hare in zigzags, marmots into their burrow, chamois up the slope.

enum {FEED, WATCH, STEP, RUN, HIDE}

@export var shyness: float = 14.0
## From this distance on it stops feeding and watches the traveller.
@export var alert: float = 24.0
@export var walk_pace: float = 0.6
@export var run_pace: float = 8.0
## Height of a leap in full flight, metres.
@export var leap: float = 0.0
## Runs in zigzags, as hares do.
@export var doubles_back: bool = false
## Watching: breast up, radians, and hips lowered, share of the height of the belly.
@export var rise: float = 0.0
@export var crouch: float = 0.0
## Small game ambles in soft hops instead of steps.
@export var ambles: bool = false
@export var roam: float = 9.0
@export var spread: float = 1.0
@export var burrow: bool = false
@export var voice: StringName = &""
@export var hiding_time: float = 24.0

## (x, z, height) -> bool: may it live here?
var habitat: Callable


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if sense.is_inside_land(place.x, place.z) and habitat.call(place.x, place.z, place.y) and sense.is_outside(place) else NOWHERE


func settle(animal: Animal, number: int) -> void:
	if burrow and number == 0:
		_dig(animal.home)
	for i: int in 8:
		var spot: Vector3 = sense.around(animal.home, 1.1 if burrow else 0.0, spread)
		if habitat.call(spot.x, spot.z, spot.y):
			animal.at = spot
			break
	animal.state = FEED
	animal.left = randf_range(1.0, 5.0)
	_stand(animal, 1.0)


## The burrow stays where it is while the colony lives there.
func _dig(at: Vector3) -> void:
	var mound: MeshInstance3D = get_node_or_null("Burrow")
	if mound == null:
		mound = MeshInstance3D.new()
		mound.name = "Burrow"
		mound.mesh = AnimalModel.open(&"burrow").near
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		material.set_shader_parameter(&"breath", 0.0)
		mound.material_override = material
		mound.visibility_range_end = 110.0
		add_child(mound)
	var up: Vector3 = sense.shape.normal_at(at.x, at.z)
	# The hole opens downhill.
	var down := Vector3(up.x, 0, up.z).normalized() if up.y < 0.999 else Vector3.BACK
	mound.global_transform = Transform3D(Basis.looking_at((down - up * down.dot(up)).normalized(), up), at)


func act(animal: Animal, delta: float) -> void:
	if animal.state != RUN and animal.state != HIDE:
		_keep_watch(animal)
	match animal.state:
		FEED: _feed(animal, delta)
		WATCH: _watch(animal, delta)
		STEP: _step(animal, delta)
		RUN: _run(animal, delta)
		HIDE: _hide_away(animal, delta)
	animal.turn = animal.ease_to(animal.turn, animal.look, 6.0, delta)


func _keep_watch(animal: Animal) -> void:
	if sense.danger(animal.at, shyness) or animal.leaving:
		_alarm(animal)
	elif sense.danger(animal.at, alert) and animal.state != WATCH:
		animal.state = WATCH
		animal.left = 2.0


func _alarm(animal: Animal) -> void:
	if voice != &"" and animal.group.calm > 5.0 and not animal.leaving:
		say(voice, 2, animal.at, 0.0)
	animal.group.calm = 0.0
	for other: Animal in animal.group.members:
		if other.state != RUN and other.state != HIDE:
			other.state = RUN
			# It takes them a moment.
			other.left = -randf_range(0.0, 0.5)
			other.look = 0.0
			other.steps = 0
			other.goal = other.home if burrow else NOWHERE


func _belly(animal: Animal) -> float:
	return (measure(animal, &"belly", 0.1) as float) * animal.size


func _stand(animal: Animal, share: float) -> void:
	stand_on_ground(animal, share)


## Breast up and hips down; upright ones lean against the slope.
func _hold(animal: Animal, lean: float, sink: float, speed: float, delta: float) -> void:
	animal.lean = animal.ease_to(animal.lean, lean - animal.pitch * minf(lean, 1.0), speed, delta)
	animal.sink = animal.ease_to(animal.sink, sink, speed, delta)


func _feed(animal: Animal, delta: float) -> void:
	_stand(animal, 1.0 - exp(-8.0 * delta))
	animal.going = move_toward(animal.going, 0.0, delta * 4.0)
	var reach: Vector3 = measure(animal, &"reach_down", Vector3(1.0, -0.1, 0.0))
	_hold(animal, reach.y, minf(reach.z * animal.size, _belly(animal) * 0.35), 4.0, delta)
	animal.nod = animal.ease_to(animal.nod, reach.x + 0.05 * sin(animal.clock * 5.5), 4.0, delta)
	animal.look = 0.25 * sin(animal.clock * 0.7)
	animal.left -= delta
	if animal.left > 0.0:
		return
	if randf() < 0.4:
		animal.state = WATCH
		animal.left = randf_range(2.0, 6.0)
		return
	for i: int in 5:
		var next: Vector3 = sense.around(animal.at, 0.6, 3.0)
		if next.distance_to(animal.home) < roam and habitat.call(next.x, next.z, next.y) and sense.is_open(animal.at + Vector3.UP * 0.3, next + Vector3.UP * 0.3):
			animal.goal = next
			animal.state = STEP
			animal.left = 8.0
			return
	animal.left = 2.0


## Upright, only the head moves.
func _watch(animal: Animal, delta: float) -> void:
	_stand(animal, 1.0 - exp(-6.0 * delta))
	animal.going = move_toward(animal.going, 0.0, delta * 4.0)
	_hold(animal, rise, _belly(animal) * crouch, 6.0, delta)
	animal.nod = animal.ease_to(animal.nod, -0.05, 6.0, delta)
	if sense.danger(animal.at, alert * 1.3):
		var there: Vector3 = sense.person - animal.at
		var angle: float = angle_difference(animal.yaw, atan2(-there.x, -there.z))
		animal.look = clampf(angle, -1.3, 1.3)
		if absf(angle) > 1.3:
			animal.face(there, 2.0, delta)
	elif randf() < delta * 0.9:
		animal.look = randf_range(-1.2, 1.2)
	animal.left -= delta
	if animal.left <= 0.0 and not sense.danger(animal.at, alert):
		animal.state = FEED
		animal.left = randf_range(3.0, 9.0)


func _step(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.at
	way.y = 0.0
	animal.nod = animal.ease_to(animal.nod, 0.15, 5.0, delta)
	animal.look = 0.0
	_hold(animal, 0.0, 0.0, 7.0, delta)
	animal.left -= delta
	if way.length() < 0.12 or animal.left <= 0.0:
		animal.state = FEED
		animal.left = randf_range(3.0, 9.0)
		return
	animal.face(way, 2.5, delta)
	if animal.ahead().dot(way.normalized()) > 0.6:
		_move(animal, walk_pace, 2.0 if ambles else 1.0, delta)
	else:
		_stand(animal, 1.0 - exp(-8.0 * delta))


## The next step: straight on, or round what stands right before it. The look
## goes along at the height where its feet really are.
func _free_step(animal: Animal, metres: float) -> Vector3:
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.7, -1.7]:
		var way: Vector3 = animal.ahead().rotated(Vector3.UP, turn if animal.luck > 0.5 else -turn)
		var next: Vector3 = animal.at + way * (metres + 0.15)
		next.y = sense.shape.height_at(next.x, next.z)
		if sense.is_open(animal.at + Vector3.UP * 0.2, next + Vector3.UP * 0.2):
			return way * metres
	return Vector3.ZERO


## Forward by its gait. gait: 1 = walks, 2 = bounds.
func _move(animal: Animal, speed: float, gait: float, delta: float) -> void:
	animal.going = move_toward(animal.going, gait, delta * 6.0)
	var way: Vector3 = _free_step(animal, speed * delta)
	animal.at += way
	if way == Vector3.ZERO:
		# Shut in on this side: turn, and look for another way at once.
		animal.yaw += (4.0 if animal.luck > 0.5 else -4.0) * delta
		animal.velocity.z = 0.0
	var bounds: float = clampf(animal.going - 1.0, 0.0, 1.0)
	# Slower bounds are shorter, but never shorter than half.
	var run_length: float = measure(animal, &"stride_run", 1.0)
	animal.stride(speed * delta, lerpf(measure(animal, &"stride_walk", 0.4), run_length, bounds))
	_stand(animal, 1.0 - exp(-12.0 * delta))
	# All four feet are in the air after the hind legs have pushed off.
	var pushed: float = animal.phase * TAU
	var flight: float = clampf((animal.phase - 0.24) / 0.26, 0.0, 1.0)
	var quick: float = smoothstep(0.5, run_pace, speed)
	animal.at.y += leap * lerpf(0.4, 1.0, quick) * sin(flight * PI) * bounds
	animal.lean = lerpf(animal.lean, 0.14 * cos(pushed - TAU * 0.24) * bounds, 1.0 - exp(-20.0 * delta))
	if bounds <= 0.0:
		animal.roll += 0.025 * sin(pushed)


func _run(animal: Animal, delta: float) -> void:
	animal.sink = animal.ease_to(animal.sink, 0.0, 12.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.0, 8.0, delta)
	animal.left += delta
	if animal.left < 0.0:
		return
	var wish: Vector3
	if burrow:
		wish = animal.goal - animal.at
		wish.y = 0.0
		if wish.length() < 0.35:
			animal.state = HIDE
			animal.left = 0.0
			return
	else:
		wish = _way_out(animal)
	animal.face(wish, 7.0 if burrow else 4.5, delta)
	_move(animal, run_pace * (minf(wish.length() + 0.3, 1.0) if burrow else smoothstep(-0.1, 0.5, animal.left)), 2.0, delta)
	if not burrow and animal.at.distance_to(sense.eye) > nearest and sense.hidden(animal.at, 1.5):
		animal.gone = animal.leaving or animal.left > 3.0
	elif not burrow and not animal.leaving and animal.left > 5.0 and not sense.danger(animal.at, alert * 1.4):
		# Far enough: a new home.
		animal.home = animal.at
		animal.group.calm = 6.0
		animal.state = WATCH
		animal.left = 4.0


## Away from the traveller, with sudden turns, around water, walls and cliffs.
func _way_out(animal: Animal) -> Vector3:
	var away: Vector3 = animal.at - sense.threat(animal.at)
	away.y = 0.0
	animal.steps += 1
	if animal.steps % 5 != 1 and animal.velocity.z != 0.0:
		return Vector3(sin(animal.velocity.y), 0, cos(animal.velocity.y))
	var zigzag: float = (0.7 if sin(animal.left * 3.1 + animal.luck * 6.0) > 0.0 else -0.7) if doubles_back else 0.0
	var best: Vector3 = away.normalized()
	for turn: float in [zigzag, zigzag * 0.3, 0.8, -0.8, 1.5, -1.5, 2.3, -2.3, PI]:
		var out: Vector3 = away.normalized().rotated(Vector3.UP, turn)
		var there: Vector3 = sense.on_ground(animal.at.x + out.x * 4.5, animal.at.z + out.z * 4.5)
		if _can_run(animal.at, there):
			best = out
			break
	animal.velocity.y = atan2(best.x, best.z)
	animal.velocity.z = 1.0
	return best


func _can_run(from: Vector3, to: Vector3) -> bool:
	return sense.is_inside_land(to.x, to.z) and not sense.shape.is_wet(to.x, to.z, 0.1) and sense.shape.building_distance(to.x, to.z) > 1.0 \
			and sense.shape.normal_at(to.x, to.z).y > 0.55 and sense.is_open(from + Vector3.UP * 0.45, to + Vector3.UP * 0.45)


## Down into the hole; after a while one looks out again.
func _hide_away(animal: Animal, delta: float) -> void:
	animal.left += delta
	var wait: float = hiding_time * (0.8 + animal.luck * 0.8)
	if animal.left < wait:
		animal.shown = maxf(animal.shown - delta * 4.0, 0.0)
		animal.at = animal.at.lerp(animal.home, 1.0 - exp(-10.0 * delta))
		animal.nod = 0.6
		animal.going = 0.0
		animal.lean = 0.0
		if animal.left > 1.0:
			animal.shown = 0.0
			animal.gone = animal.leaving
		return
	if sense.danger(animal.home, shyness * 1.3) or animal.leaving:
		animal.left = wait - 5.0
		animal.shown = 0.0
		return
	animal.at = animal.home + animal.ahead() * 0.5
	animal.group.calm = 6.0
	animal.state = WATCH
	animal.left = 7.0
