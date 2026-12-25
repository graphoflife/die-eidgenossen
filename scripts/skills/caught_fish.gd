class_name CaughtFish
extends Carried
## A fish out of the water. One can hold it up, throw it at somebody or let it
## swim. On the ground it flaps until it is back in the water or lies still.

const GROUP_CAUGHT: StringName = &"caught_fish"
const FLAPS: float = 14.0
## The rod comes back into the hand if one still stands so near, metres.
const STAYS: float = 6.0

var kilos: float
var _model: FishModel
var _flapping: float = FLAPS
var _next: float = 0.0
## Where it was caught, and whether the rod waits for free hands.
var _stood := Vector3.INF
var _angler: Player


func _init(kind: FishKind, heavy: float, drawn: float) -> void:
	kilos = heavy
	title = "fish"
	weight = clampf(kilos * 0.14, 0.2, 1.6)
	_model = FishModel.new(kind, kilos)
	_model.scale = Vector3.ONE * drawn
	_model.position.y = 0.09
	add_child(_model)
	add_to_group(GROUP_CAUGHT)


## As soon as the hands are free again they take the rod.
func rod_waits(who: Player) -> void:
	_angler = who
	_stood = who.global_position


func size() -> float:
	return _model.long * _model.scale.x


func _is_big() -> bool:
	return kilos >= FishPond.BIG


func _process(delta: float) -> void:
	if state == State.HELD:
		_model.alive = maxf(_model.alive - delta * 0.12, 0.25)
	if _angler == null or state == State.HELD:
		return
	var who: Player = _angler
	if who.global_position.distance_to(_stood) > STAYS or who.skill != null or who.other_way != null:
		_angler = null
	elif who.hands.free_hands() == 2 and state != State.FALLS:
		_angler = null
		who.take_up(QuickFishing.new())


func grip() -> Transform3D:
	return _side_grip(1.0 if hands == null or hands.things[1] == self else -1.0) if _is_big() else Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.05, 0.05))


func _side_grip(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.02, -side * size() * 0.2))


## Held across the chest, so that everybody sees its side; a big one on both arms.
func place_in_hand(side: float, raised: float) -> Transform3D:
	var turn := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, 0.10 * sin(Time.get_ticks_msec() * 0.02) * _model.alive)
	if _is_big():
		return Transform3D(turn, Vector3(0.0, 1.02 + 0.35 * raised, -0.42))
	return Transform3D(turn, Vector3(side * 0.24, 1.05 + 0.40 * raised, -0.40))


func place_to_throw(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.90, 0.0)) if _is_big() else Transform3D(Basis(Vector3.UP, side * 0.25), Vector3(side * 0.34, 1.45, 0.05))


func placed(_delta: float) -> void:
	if not _is_big():
		return
	var other: int = 1 - hands.things.find(self)
	var body: Node3D = hands.player.get_node(^"Body")
	hands.lend(other, body.global_transform.affine_inverse() * global_transform * _side_grip(TwoHands.SIDES[other]), 1.0)


func footprint() -> float:
	return 0.14


func force() -> float:
	return clampf(0.7 + kilos * 0.2, 0.9, 3.0)


func spring() -> float:
	return 0.45


func can_ride() -> bool:
	return false


func _taken() -> void:
	_flapping = FLAPS
	global_basis = Basis(Vector3.UP, global_basis.get_euler().y)


func _let_go() -> void:
	_model.alive = 1.0


func _drop(delta: float) -> void:
	super(delta)
	if thrown and state == State.FALLS:
		var across: Vector3 = Vector3.UP.cross(velocity).normalized()
		if across.is_normalized():
			global_basis = (Basis(across, 9.0 * delta) * global_basis).orthonormalized()


func _land(speed: float, on_water: bool) -> void:
	if on_water:
		var drops := SwimSpray.new()
		get_parent().add_child(drops)
		drops.splash(global_position, clampf(0.3 + kilos * 0.08, 0.3, 1.0))
		get_tree().create_timer(2.0).timeout.connect(drops.queue_free)
		WaterRipples.touch(global_position, 0.4, -0.05)
		be_gone()
		_angler_again()
		get_tree().create_timer(1.0).timeout.connect(queue_free)
		return
	if speed > 2.0:
		SkillSounds.play(self, &"life_plop", global_position, -2.0, 0.7)
	global_basis = Basis(Vector3.UP, global_basis.get_euler().y) * Basis(Vector3.BACK, PI * 0.5)
	rest_here()


func _angler_again() -> void:
	if _angler != null and _angler.global_position.distance_to(_stood) < STAYS and _angler.skill == null:
		_angler.take_up(QuickFishing.new())
	_angler = null


## Flaps, most often towards the water.
func _stand(delta: float) -> void:
	_flapping -= delta
	_next -= delta
	_model.alive = clampf(_flapping / FLAPS, 0.0, 1.0) * 0.9
	if _next > 0.0 or _flapping <= 0.0:
		return
	_next = randf_range(0.45, 0.9)
	SkillSounds.play(self, &"life_plop", global_position, -12.0, 1.5)
	var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.6
	var pond := get_tree().get_first_node_in_group(FishPond.GROUP) as Node3D
	if pond != null and pond.global_position.distance_to(global_position) < 30.0:
		way = ((pond.global_position - global_position) * Vector3(1, 0, 1)).normalized() * 1.1
	fall(way.rotated(Vector3.UP, randf_range(-0.7, 0.7)) + Vector3.UP * randf_range(1.5, 2.4))
