class_name Carried
extends Node3D
## Something one can hold in one hand. Its origin is its foot: there it stands
## on a table. What becomes of it when it falls, each thing says itself.
## Put one anywhere in the world and the player can take it; see TwoHands.

signal taken
## Stands somewhere again, put down or fallen.
signal came_to_rest
## Can no longer be carried.
signal lost

enum State {STANDS, HELD, FALLS, GONE}

const GROUP: StringName = &"carried"
## Where a flying thing feels for what is in its way, over its foot.
const MIDDLE: float = 0.08
const GRAVITY: float = 9.8
## Name of the tool for Hit: what is thrown only knocks people down.
const THROWN: StringName = &"cudgel"

## "Take ..."
@export var title: String = "it"

var state: State = State.STANDS
var velocity := Vector3.ZERO
## How much it pulls at the arm: 0 = nothing, 1 = a full jug, 2 = as much as one can carry.
var weight: float = 0.0
var hands: TwoHands
## Flies on purpose: it strikes what it meets and springs back.
var thrown: bool = false
## Hardest knock of this flight, metres per second.
var _hardest: float = 0.0
var _thrower: Node3D
## Struck by this throw already: it does not hang on them.
var _met: Object
var _glide: Tween
## It lies on something that can move.
var _on_loose: bool = false
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Hit.GROUP)
	top_level = true


func can_be_taken() -> bool:
	return state == State.STANDS or state == State.FALLS


func be_taken(by: TwoHands) -> void:
	hands = by
	state = State.HELD
	thrown = false
	velocity = Vector3.ZERO
	_ray.exclude = [by.player.get_rid()]
	_taken()
	taken.emit()


## Put down with care.
func stand_at(place: Transform3D) -> void:
	hands = null
	_on_loose = false
	state = State.STANDS
	global_transform = place
	_put_down()
	came_to_rest.emit()


func fall(way: Vector3) -> void:
	hands = null
	state = State.FALLS
	velocity = way
	_let_go()


func be_thrown(way: Vector3, by: Node3D) -> void:
	thrown = true
	_hardest = 0.0
	_thrower = by
	_met = null
	fall(way)


func _physics_process(delta: float) -> void:
	if state == State.FALLS:
		_drop(delta)
	elif state == State.STANDS:
		if _on_loose:
			_look_below()
		_stand(delta)


func _drop(delta: float) -> void:
	if thrown and _meets(delta):
		return
	velocity.y -= GRAVITY * delta
	var from: Vector3 = global_position + Vector3.UP * MIDDLE
	_ray.from = from
	_ray.to = from + velocity * delta + Vector3.DOWN * 0.08
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty() and hit.normal.y < 0.6:
		# Against a wall: down along it.
		velocity = velocity.bounce(hit.normal) * Vector3(0.25, 0.6, 0.25)
		return
	global_position += velocity * delta
	var ground: TerrainShape = TerrainShape.shared()
	var water: float = ground.water_level_at(global_position.x, global_position.z)
	if global_position.y < water and ground.height_at(global_position.x, global_position.z) < water - 0.15:
		global_position.y = water
		SkillSounds.play(self, &"splash", global_position, -6.0, 1.3)
		_land(0.0, true)
	elif not hit.is_empty():
		var speed: float = -velocity.y
		global_position = hit.position
		_land(speed, false)
		_on_loose = hit.collider is RigidBody3D


## What lies on a heap comes down with it.
func _look_below() -> void:
	_ray.from = global_position + Vector3.UP * MIDDLE
	_ray.to = global_position + Vector3.DOWN * MIDDLE
	if get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		fall(Vector3.ZERO)


## On a throw: strikes whatever is in the way. False = the way is free.
func _meets(delta: float) -> bool:
	var speed: float = velocity.length()
	var ahead: Vector3 = velocity / speed if speed > 0.001 else Vector3.DOWN
	var from: Vector3 = global_position + Vector3.UP * MIDDLE
	var to: Vector3 = from + velocity * delta + ahead * Vector3(1, 0, 1) * footprint() * 0.8
	_ray.from = from
	_ray.to = to
	var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	var somebody: Hit = HitFinder.on_the_way(self, from, wall.position if not wall.is_empty() else to, footprint() * 0.6, self)
	if somebody != null and (HitFinder.thing(somebody) == _thrower or HitFinder.thing(somebody) == _met):
		somebody = null
	if somebody == null and wall.is_empty():
		return false
	_hardest = maxf(_hardest, speed)
	var out: Vector3 = wall.normal if somebody == null else -ahead
	var at: Vector3 = wall.position if somebody == null else somebody.at
	if somebody != null:
		_met = HitFinder.thing(somebody)
		Hit.strike_known(somebody, THROWN, force(), velocity, _thrower)
	elif speed > 2.5:
		var hit: Hit = Hit.make(THROWN, force() * clampf(speed / 12.0, 0.3, 1.5), velocity, at, _thrower)
		hit.out = out
		hit.on(wall.collider)
	if is_brittle() and speed > 2.5:
		# The pieces lie on the ground, not in the air before the wall.
		thrown = false
		global_position = _below(at + out * 0.1)
		_land(speed, false)
		return true
	if somebody == null and wall.collider is RigidBody3D and force() > 1.5:
		# Heavy things go on through what is light.
		_ray.exclude = _ray.exclude + [wall.rid]
		velocity *= 0.8
		return true
	var springs: Vector3 = velocity.slide(out) * 0.72 - velocity.project(out) * spring()
	velocity = springs
	global_position = at + out * 0.02 - Vector3.UP * 0.08 * (0.0 if out.y > 0.6 else 1.0)
	if out.y > 0.6 and velocity.y < 1.2:
		thrown = false
		global_position = at
		_land(_hardest, false)
		_on_loose = somebody == null and wall.collider is RigidBody3D
	return true


func _below(at: Vector3) -> Vector3:
	var down := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0)
	down.exclude = _ray.exclude
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(down)
	return ground.position if not ground.is_empty() else at


func rest_here() -> void:
	thrown = false
	state = State.STANDS
	velocity = Vector3.ZERO
	came_to_rest.emit()


func be_gone() -> void:
	state = State.GONE
	visible = false
	lost.emit()


func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	if state != State.STANDS or not visible or global_position.distance_squared_to(at) > (reach + 1.0) * (reach + 1.0):
		return []
	return [HitSpot.make(self, global_position, 0.12, 0.35)]


## Whatever stands about flies away; what is brittle breaks.
func take_hit(hit: Hit) -> StringName:
	_ray.exclude = []
	fall(hit.way * 3.4 * hit.strength + Vector3.UP * 2.4)
	return &"wood"


# --- What each thing says --------------------------------------------------------

## Half as thick as what the fist closes around, metres.
func grip_thick() -> float:
	return FigureFist.USUAL


## Where the fist holds it: a handle along y with the thumb towards +y.
func grip() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))


## Where it is held while one aims, from the feet: behind the ear, ready to go.
func place_to_throw(side: float) -> Transform3D:
	return Transform3D(place_in_hand(side, 1.0).basis, Vector3(side * 0.30, 1.52, 0.16))


## Where the thing is in the figure's own space. side: -1 left, 1 right;
## raised: 0-1, held up and out.
func place_in_hand(side: float, raised: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(side * 0.25, 0.92 + 0.28 * raised, -0.36 - 0.12 * raised))


## Every frame in the hand.
func carried(_delta: float) -> void:
	pass


## Every frame, after the hand has moved it.
func placed(_delta: float) -> void:
	pass


## A blow or a hard roll. True = it slips out of the hand.
func jolt() -> bool:
	return true


## Which hand takes it when both are free.
func best_hand() -> int:
	return 1


## It looks after interact and both buttons itself while it is in the hand; see work().
func works_itself() -> bool:
	return false


func work(_delta: float) -> void:
	pass


## With this in the hand one does not roll but spins on the spot, see Moves.spin().
func spins() -> bool:
	return false


## Share of the usual speed, besides the weight.
func pace() -> float:
	return 1.0


## Does the little sign for the button of this hand help here?
func shows_button() -> bool:
	return true


## Radius of the place it needs on a board, metres.
func footprint() -> float:
	return 0.09


## How hard it strikes when thrown: 1 = a stone, 3 = a barrel.
func force() -> float:
	return 0.6 + weight


## Metres per second when it leaves the hand.
func throw_speed() -> float:
	return lerpf(18.0, 13.0, clampf(weight * 0.5, 0.0, 1.0))


## Share of the speed with which it springs back from a wall.
func spring() -> float:
	return 0.35


## Breaks on whatever it meets.
func is_brittle() -> bool:
	return false


## May it stand on a tray?
func can_ride() -> bool:
	return true


## Lies on something that is carried; whoever carries it says where.
func ride(by: TwoHands) -> void:
	if _glide != null:
		_glide.kill()
	hands = by
	state = State.HELD
	velocity = Vector3.ZERO
	_ray.exclude = [by.player.get_rid()]
	_taken()
	taken.emit()


## It stands already, but is still seen on its way there.
func glide_from(from: Transform3D, seconds: float = 0.17) -> void:
	var to: Transform3D = global_transform
	global_transform = from
	_glide = create_tween()
	_glide.tween_property(self, ^"global_transform", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _taken() -> void:
	pass


func _put_down() -> void:
	pass


func _let_go() -> void:
	pass


## speed: metres per second downwards.
func _land(_speed: float, _on_water: bool) -> void:
	rest_here()


func _stand(_delta: float) -> void:
	pass


## The whole sentence stands in data/words/, because German needs its own article.
func offer_words() -> String:
	return "Take the " + title
