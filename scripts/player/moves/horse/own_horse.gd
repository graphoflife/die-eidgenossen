class_name OwnHorse
extends Node
## The wanderer's own horse: a whistle, and it comes at a gallop from where
## nobody looks, anywhere out of doors. Lives beside the player. If it cannot
## find a way it turns up again nearer, still out of sight: it is never stuck.

## No answer inside a room.
@export var needs_open_air: float = 0.5
## Places it may come from, metres away, the best first.
@export var comes_from: Array[float] = [36.0, 28.0, 20.0, 13.0]
## Nearer than this it simply runs from where it stands.
@export var hears_from: float = 70.0
## Whoever waits longer finds it just round the corner.
@export var longest_wait: float = 6.0
## Seconds between two whistles that mean: the other one.
@export var twice_within: float = 0.7
@export var mount_radius: float = 3.0

var horse: Horse

var _player: Player
var _survival: Survival
var _mount: Interactable
var _waited: float = 0.0
var _since: float = 100.0
var _places: OutOfSight


static func of(player: Player) -> OwnHorse:
	return player.get_node_or_null("OwnHorse")


func _init() -> void:
	name = "OwnHorse"


func _ready() -> void:
	_player = get_parent()
	_survival = _player.get_node("Survival")
	_places = OutOfSight.new(_player)
	var whistling: Whistling = _player.get_node("Whistling")
	whistling.whistled.connect(func() -> void: whistling.brings = _hear())


## Horse, car, aeroplane or helicopter: whichever was used last hears the whistle. Whistled twice, the next one comes.
func _hear() -> bool:
	var car := OwnCar.of(_player)
	if not car.allowed:
		return call_it()
	var crafts: Array[OwnCraft] = OwnCraft.all(_player)
	var ring: Array[Node] = [null, car]
	ring.append_array(crafts)
	var now: int = maxi(ring.find_custom(func(one: Node) -> bool: return one != null and one.get("is_next")), 0)
	if _since < twice_within:
		now = (now + 1) % ring.size()
		OwnCraft.choose(_player, ring[now])
	_since = 0.0
	if ring[now] != car:
		car.stop()
	for one: OwnCraft in crafts:
		if one != ring[now]:
			one.stop()
	if now == 0:
		return call_it()
	if is_instance_valid(horse) and horse.is_coming():
		horse.come_to(null)
	return ring[now].call(&"call_it")


func _process(delta: float) -> void:
	# The first call takes a long picture: that is no pause between two whistles.
	_since += minf(delta, 0.1)
	if not is_instance_valid(horse):
		return
	var free: bool = _player.other_way == null and _player.is_physics_processing() and not horse.ridden
	if free and not _mount.enabled:
		_mount.start_cooling()
	_mount.enabled = free
	if horse.is_coming():
		_waited += delta
		if _waited > longest_wait:
			_come_nearer()


## False = nobody can come here.
func call_it() -> bool:
	if is_instance_valid(horse) and horse.ridden or not _player.is_physics_processing():
		return false
	if _survival.inside > needs_open_air:
		Prompt.tell("Not in here. Whistle outside.", 2.5)
		return false
	_waited = 0.0
	if not is_instance_valid(horse):
		adopt(Horse.new())
		if not _put(comes_from):
			horse.free()
			return false
		_player.get_parent().add_child(horse)
	else:
		var far: float = horse.global_position.distance_to(_player.global_position)
		if far < mount_radius:
			# It is here already: whistle a tune.
			return false
		if far > hears_from or far > 12.0 and absf(horse.global_position.y - _player.global_position.y) > 25.0:
			_put(comes_from)
	horse.come_to(_player)
	return true


## This one is theirs from now on: it hears the whistle and lets them mount.
## The one before stays where it is and belongs to nobody.
func adopt(other: Horse) -> void:
	OwnCraft.choose(_player, null)
	if other == horse:
		return
	if is_instance_valid(horse):
		horse.remove_from_group(&"own_horse")
		horse.lost.disconnect(_come_nearer)
		_mount.queue_free()
	horse = other
	horse.add_to_group(&"own_horse")
	horse.lost.connect(_come_nearer)
	_mount = Interactable.new()
	_mount.text = "Mount the horse"
	_mount.radius = mount_radius
	_mount.position.y = 0.4
	horse.add_child(_mount)
	_mount.used.connect(mount)


func mount() -> void:
	if _player.other_way == null:
		OwnCraft.choose(_player, null)
		_player.go_by(Riding.new(horse))


func _come_nearer() -> void:
	_waited = 0.0
	if not horse.is_coming():
		return
	var far: float = horse.global_position.distance_to(_player.global_position)
	if not _put(comes_from.filter(func(from: float) -> bool: return from < maxf(far * 0.8, 14.0)) + [8.0, 5.0]):
		return
	horse.come_to(_player)


# --- Where it comes from -------------------------------------------------------------

func _put(distances: Array) -> bool:
	var places: Array[Transform3D] = _places.find(distances)
	if places.is_empty():
		return false
	if horse.is_inside_tree():
		horse.global_transform = places[0]
		Smooth.jump(horse)
	else:
		horse.transform = places[0]
	horse.velocity = Vector3.ZERO
	horse.flying = false
	horse.speed = 9.0
	return true
