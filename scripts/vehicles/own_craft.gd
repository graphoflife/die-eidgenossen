class_name OwnCraft
extends Node
## A craft of one's own that the whistle calls out of the air, in every place and year: it finds
## free land near by and comes down there. Lives beside the player, as OwnHorse and OwnCar do.
## What all of them share stands here; see OwnPlane and OwnHelicopter.

@export var needs_open_air: float = 0.5
## It lands so far from the player, metres, the nearest place first.
@export var lands_from: float = 12.0
## Free all around, for wings or rotor, metres.
@export var room: float = 6.0
## Tried one after the other: upright part of the normal of the land, and how far away at most, metres.
@export var tries: Array[Vector2] = []
## The last part of the way takes so long.
@export var seconds: float = 4.2
## Nearer than this it stays where it is.
@export var stands_near: float = 35.0

var craft: Aircraft
## Was it used last, and not the horse, the car or another craft?
var is_next: bool = false

var _player: Player
var _query := PhysicsRayQueryParameters3D.new()
## On the way in: spot, direction of the flight, time.
var _spot := Vector3.INF
var _ahead := Vector3.FORWARD
var _time: float = 0.0
var _flattest: float = 0.98
var _hinted: bool = false


## All crafts of this player, in the order in which whistling again brings them.
static func all(player: Player) -> Array[OwnCraft]:
	var found: Array[OwnCraft] = []
	for one: Node in player.get_children():
		if one is OwnCraft:
			found.append(one)
	return found


## This one hears the next whistle: OwnCar, an OwnCraft, or null for the horse.
static func choose(player: Player, what: Node) -> void:
	var car := OwnCar.of(player)
	car.is_next = car == what
	for one: OwnCraft in all(player):
		one.is_next = one == what


## The player of the next place chooses as the one before did.
static func same_choice(from: Player, to: Player) -> void:
	OwnCar.of(to).is_next = OwnCar.of(from).is_next
	for one: OwnCraft in all(from):
		(to.get_node(NodePath(one.name)) as OwnCraft).is_next = one.is_next


func _ready() -> void:
	_player = get_parent()
	_query.exclude = [_player.get_rid()]
	_query.collision_mask = _player.collision_mask


# --- What each kind says for itself ---------------------------------------------------

func _make() -> Aircraft:
	return null


## Is this one of its kind?
func is_kind(_what: Vehicle) -> bool:
	return false


## Its page in data/howto, for the buttons.
func _card() -> StringName:
	return &""


func _name_of() -> String:
	return ""


## Can it come down here? Sets the direction it comes in. from: angle of the view.
func _fits(_at: Vector3, _from: float) -> bool:
	return false


## share: 0 = it appears, 1 = it stands.
func _glide(_share: float) -> void:
	pass


# --- Calling ----------------------------------------------------------------------------

func is_coming() -> bool:
	return _spot != Vector3.INF


## False = it cannot come here.
func call_it() -> bool:
	if not _player.is_physics_processing() or is_instance_valid(craft) and craft.driver != null or is_coming():
		return false
	if (_player.get_node("Survival") as Survival).inside > needs_open_air:
		Prompt.tell("Not in here. Whistle outside.", 2.5)
		return false
	if is_instance_valid(craft) and craft.global_position.distance_to(_player.global_position) < stands_near:
		return false
	if not tries.any(func(one: Vector2) -> bool: return _find(one.x, one.y)):
		Prompt.tell("No flat free land for the %s near here." % _name_of(), 2.5)
		return false
	if not is_instance_valid(craft):
		take(_make())
		_player.get_parent().add_child(craft)
	if _spot.distance_to(_player.global_position) > 60.0:
		Prompt.tell(tr("The %s lands %%d m from here." % _name_of()) % (roundi(_spot.distance_to(_player.global_position) / 10.0) * 10), 3.0)
	_time = 0.0
	craft.put_at(_spot, _yaw())
	craft.home = craft.global_transform
	craft.set_physics_process(false)
	_glide(0.0)
	Smooth.jump(craft)
	return true


## Another one was wanted after all.
func stop() -> void:
	if is_coming() and is_instance_valid(craft):
		craft.queue_free()
		craft = null
	_spot = Vector3.INF


## The one before the change of place, or the one just made.
func take(of_mine: Aircraft) -> void:
	craft = of_mine
	craft.stays_home = false
	_query.exclude = [_player.get_rid(), craft.get_rid()]


## The player sits in one of its kind: the buttons once, for one's own.
func boarded(what: Aircraft) -> void:
	choose(_player, self)
	if what == craft and not _hinted:
		_hinted = true
		Prompt.hints(HowTo.pairs(HowTo.find(_card())), 9.0)


func _physics_process(delta: float) -> void:
	if not is_coming():
		return
	if not is_instance_valid(craft):
		_spot = Vector3.INF
		return
	_time += delta
	_glide(minf(_time / seconds, 1.0))
	if _time >= seconds:
		craft.put_at(_spot, _yaw())
		craft.set_physics_process(true)
		_spot = Vector3.INF


## Zero has moved while it was coming.
func shift(by: Vector3) -> void:
	if is_coming():
		_spot += by


# --- Where it comes down ------------------------------------------------------------------

func _yaw() -> float:
	return atan2(-_ahead.x, -_ahead.z)


func _land(at: Vector3) -> float:
	return TerrainShape.shared().height_at(at.x, at.z)


func _find(flattest: float, within: float) -> bool:
	_flattest = flattest
	var camera: Camera3D = _player.get_viewport().get_camera_3d()
	var looks: Vector3 = -camera.global_basis.z if camera != null else Vector3.FORWARD
	var from: float = atan2(looks.z, looks.x)
	var away: float = lands_from
	while away <= within:
		var steps: int = maxi(ceili(TAU * away / 8.0), 8)
		for i: int in steps:
			# Before the eyes first, then to the sides.
			var turn: float = ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0) * TAU / steps
			var at: Vector3 = _ground(_player.global_position + Vector3(cos(from + turn), 0, sin(from + turn)) * away)
			if at != Vector3.INF and _has_room(at) and _fits(at, from):
				_spot = at
				return true
		away += 7.0
	return false


## Flat dry ground with nothing on it, INF = none.
func _ground(at: Vector3) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	if not Journey.stream.is_away() and maxf(absf(at.x), absf(at.z)) > TerrainShape.HALF - 10.0 or shape.building_distance(at.x, at.z) < room:
		return Vector3.INF
	var high: float = shape.height_at(at.x, at.z)
	if shape.water_level_at(at.x, at.z) > high - 0.05 or shape.normal_at(at.x, at.z).y < _flattest:
		return Vector3.INF
	var hit: Dictionary = _cast(Vector3(at.x, high + 14.0, at.z), Vector3(at.x, high - 1.0, at.z))
	if hit.is_empty() or absf((hit.position as Vector3).y - high) > 0.35:
		return Vector3.INF
	return hit.position


func _has_room(spot: Vector3) -> bool:
	for ring: float in [0.5, 1.0]:
		for i: int in 8:
			var at: Vector3 = spot + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * room * ring
			if _ground(at) == Vector3.INF:
				return false
	return true


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	_query.from = from
	_query.to = to
	return _player.get_world_3d().direct_space_state.intersect_ray(_query)
