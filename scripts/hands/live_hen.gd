class_name LiveHen
extends Carried
## A hen with her own opinion. In the hand she bears walking, but not running,
## rolling and fighting: then she beats her wings and is gone. On the ground she
## runs from whoever comes quickly; whoever sneaks, or waits until she is tired, gets her.

const MASK: int = 1

@export_group("In the hand")
## Unrest per second: while running, from a wriggle, and how it fades.
@export var hates_running: float = 0.55
@export var calms: float = 0.22
@export var wriggle_pause := Vector2(3.0, 7.0)
@export_group("On the ground")
@export var walk: float = 0.35
## Fresh she is faster than a running person.
@export var run: float = 6.4
## Tired she only runs this fast.
@export var tired_run: float = 2.2
## Speed away from the hands when she gets free, m/s.
@export var flutter: float = 3.4
@export var tires_in: float = 5.0
@export var shy_of_walking: float = 3.0
@export var shy_of_sneaking: float = 0.9
@export var stays_near: float = 11.0

## 0 = calm, 1 = she is off.
var unrest: float = 0.0
## Sits still until somebody takes her for the first time.
var dozes: bool = true
var breath: float = 1.0

var _bolts: bool = false
var _runs: bool = false
var _hen := OneAnimal.new(&"hen_brown", 1.05)
var _wriggle: float = 0.0
var _next_wriggle: float = 3.0
var _next_word: float = 2.0
var _home := Vector3.INF
var _goal := Vector3.ZERO
var _left: float = 0.0
var _quiet_for: float = 0.0
var _path := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	title = "hen"
	weight = 0.2


func _ready() -> void:
	super()
	add_child(_hen)
	_path.collision_mask = MASK


func can_ride() -> bool:
	return false


func grip() -> Transform3D:
	# One hand below the breast, the hen on the forearm.
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.075, 0.02))


func place_in_hand(side: float, raised: float) -> Transform3D:
	var shake: float = _wriggle * 0.03
	var turn := Basis(Vector3.UP, -side * 0.35 + 0.5 * shake * sin(_hen.animal.clock * 29.0) / 0.03) * Basis(Vector3.BACK, 6.0 * shake * sin(_hen.animal.clock * 23.0))
	return Transform3D(turn, Vector3(side * 0.21 + shake * sin(_hen.animal.clock * 41.0), 1.00 + 0.26 * raised + shake * absf(sin(_hen.animal.clock * 17.0)), -0.33 - 0.13 * raised))


# --- In the hand ---------------------------------------------------------------------

func carried(delta: float) -> void:
	var animal: Animal = _hen.animal
	var speed: float = Vector2(hands.player.velocity.x, hands.player.velocity.z).length()
	_next_wriggle -= delta
	if _next_wriggle < 0.0:
		_next_wriggle = randf_range(wriggle_pause.x, wriggle_pause.y)
		_wriggle = 1.0
		unrest += 0.10
		_say(-8.0)
	_wriggle = maxf(_wriggle - delta * 1.1, clampf(unrest * 1.2 - 0.3, 0.0, 1.0))
	unrest += delta * (hates_running * smoothstep(3.2, 5.0, speed) + (0.7 if hands.player.moves.kind == Moves.Kind.ROLL else 0.0))
	unrest = maxf(unrest - calms * delta, 0.0)
	animal.going = 0.0
	animal.sink = 0.03
	animal.fold = 1.0 - 0.45 * _wriggle * (0.5 + 0.5 * sin(animal.clock * 34.0))
	animal.turn = 0.7 * sin(animal.clock * 0.9) * signf(sin(animal.clock * 0.37))
	animal.nod = 0.1 + 0.1 * sin(animal.clock * 2.0)
	if unrest >= 1.0:
		_escape()


func jolt() -> bool:
	unrest = 1.0
	return true


func _escape() -> void:
	hands.drop(hands.things.find(self))


func _taken() -> void:
	dozes = false
	unrest = 0.25
	_wriggle = 1.0
	_say(-4.0)


func _put_down() -> void:
	_home = global_position
	_goal = global_position
	_quiet_for = 2.5
	_hen.animal.sink = 0.0


func _let_go() -> void:
	SkillSounds.play(self, &"life/wings_pigeon", global_position, -3.0, 0.92)
	_say(0.0)
	velocity += Vector3.UP * 1.6 + _from_people() * flutter
	_bolts = true
	breath = 1.0
	_quiet_for = 0.0


## She flutters down instead of falling.
func _drop(delta: float) -> void:
	_hen.animal.fold = 0.45 + 0.40 * sin(_hen.animal.clock * 40.0)
	_hen.animal.sink = 0.0
	velocity.y = maxf(velocity.y, -1.8)
	super(delta)


func _land(_speed: float, on_water: bool) -> void:
	if on_water:
		# Hens do not swim. She flutters on, back to where she was at home.
		velocity = ((_home if _home != Vector3.INF else global_position + Vector3.FORWARD) - global_position).limit_length(4.0) + Vector3.UP * 3.0
		return
	_home = global_position
	rest_here()
	_goal = global_position
	_left = 0.0
	if _bolts:
		# Free: not one moment more beside that person.
		_bolts = false
		_flee(_from_people())


## Away from the player, or anywhere.
func _from_people() -> Vector3:
	var who := get_tree().get_first_node_in_group(&"player") as Player
	var way: Vector3 = (global_position - who.global_position) * Vector3(1, 0, 1) if who != null else Vector3.ZERO
	return way.normalized() if way.length() > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)


# --- On the ground --------------------------------------------------------------------

func _stand(delta: float) -> void:
	var animal: Animal = _hen.animal
	if dozes:
		animal.sink = 0.05
		animal.turn = 0.5 * sin(animal.clock * 0.5)
		return
	animal.sink = 0.0
	_quiet_for -= delta
	_next_word -= delta
	if _next_word < 0.0:
		_next_word = randf_range(4.0, 9.0)
		_say(-12.0)
	var who := get_tree().get_first_node_in_group(&"player") as Player
	var away: Vector3 = (global_position - who.global_position) * Vector3(1, 0, 1) if who != null else Vector3.INF
	var shy: float = shy_of_sneaking if who != null and (who.sneaking or who.velocity.length() < 0.3) else shy_of_walking
	var flees: bool = _quiet_for <= 0.0 and away.length() < shy
	if flees and (not _runs or _left < 0.15):
		_flee(away)
	_left -= delta
	if _left <= 0.0:
		_runs = false
		_left = randf_range(1.0, 3.5)
		_goal = global_position if randf() < 0.55 else _open_way(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(0.5, 1.8))
	_go(delta, flees or _fleeing())
	breath = clampf(breath + (delta / 5.0 if animal.going < 1.5 else -delta / tires_in), 0.0, 1.0)


func _fleeing() -> bool:
	return _runs and _left > 0.0


func _flee(away: Vector3) -> void:
	_hen.animal.state = 1
	_runs = true
	_left = randf_range(0.5, 1.0)
	var way: Vector3 = away.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8))
	# Not out of the world: she circles around where she belongs.
	if _home != Vector3.INF and global_position.distance_to(_home) > stays_near * 0.6:
		way = (way + (_home - global_position).normalized() * 1.1).normalized()
	_goal = _open_way(way, 3.2)
	if randf() < 0.4:
		_say(-6.0)


## The first direction without a wall, close to the wished one.
func _open_way(way: Vector3, far: float) -> Vector3:
	var at: Vector3 = global_position
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.7]:
		var goal: Vector3 = at + way.rotated(Vector3.UP, turn) * far
		_path.from = at + Vector3.UP * 0.25
		_path.to = goal + Vector3.UP * 0.25
		if get_world_3d().direct_space_state.intersect_ray(_path).is_empty() and TerrainShape.shared().water_depth_at(goal.x, goal.z) < 0.02:
			return goal
	return at


func _go(delta: float, running: bool) -> void:
	var animal: Animal = _hen.animal
	var way: Vector3 = (_goal - global_position) * Vector3(1, 0, 1)
	if not running:
		animal.state = 0
	if way.length() < 0.06:
		animal.going = move_toward(animal.going, 0.0, delta * 6.0)
		animal.nod = lerpf(animal.nod, 1.0 if fposmod(animal.clock * 0.45, 1.0) < 0.35 else 0.0, 1.0 - exp(-14.0 * delta))
		animal.fold = 1.0
		_fall_to_ground(delta)
		return
	var speed: float = lerpf(tired_run, run, smoothstep(0.0, 0.4, breath)) if running else walk
	rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), (12.0 if running else 4.0) * delta)
	var step: Vector3 = way.limit_length(speed * delta)
	_path.from = global_position + Vector3.UP * 0.2
	_path.to = _path.from + way.normalized() * 0.28
	if not get_world_3d().direct_space_state.intersect_ray(_path).is_empty():
		_goal = global_position
		_left = 0.0
		return
	global_position += step
	animal.going = move_toward(animal.going, 2.0 if running else 1.0, delta * 8.0)
	animal.nod = lerpf(animal.nod, 0.05, 1.0 - exp(-8.0 * delta))
	animal.fold = 0.80 + 0.12 * sin(animal.clock * 31.0) if running else 1.0
	animal.stride(step.length(), _hen.measure(&"stride_run" if running else &"stride_walk", 0.2))
	_fall_to_ground(delta)


## Up a step, down from a table.
func _fall_to_ground(delta: float) -> void:
	_path.from = global_position + Vector3.UP * 0.35
	_path.to = global_position + Vector3.DOWN * 3.0
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_path)
	if hit.is_empty():
		return
	global_position.y = maxf(hit.position.y, global_position.y - 2.4 * delta) if hit.position.y < global_position.y else hit.position.y


func _say(volume_db: float) -> void:
	SkillSounds.play(self, &"life_hen", global_position + Vector3.UP * 0.25, volume_db)
