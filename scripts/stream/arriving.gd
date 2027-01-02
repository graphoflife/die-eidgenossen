class_name Arriving
extends RefCounted
## The same player goes on in the next place: where feet, wheels and wings stand there, and that nothing of theirs
## stands in a wall, a tree or below a roof. One for each change: stand() in its very picture, settle_in() when
## everything there lives.

## So much room is looked for at least, metres.
const LEAST_ROOM: float = 0.7
## Farther than this from the player their empty craft is left behind, metres.
const BRINGS_WITHIN: float = 400.0
## Higher than this over the land something stands on a roof, metres.
const ROOF_FROM: float = 1.5
## Upright part of the normal of a roof one can stand on.
const FLATTEST: float = 0.82
## Feet lower than the simple land by at most this are set right when the place takes over, metres.
const MOST_SUNK: float = 10.0
## Whoever flies lower than this over the simple land is as high over the real one after the change, metres.
const KEEPS_OVER: float = 5.0

var _player: Player
## The one flown or steered, else the nearest of one's own.
var _craft: Aircraft
var _craft_on_roof: bool = false
## Nothing of the place stood where the player was: then nobody has to be put aside.
var _was_free: bool
## The simple land one comes from, in the numbers of the place.
var _from: StreamShape
var _ground: StreamGround
var _place: PlaceRoot


func _init(who: Player, was_free: bool, simple: TravellingLand) -> void:
	_player = who
	_was_free = was_free
	_from = simple.shape
	_ground = simple.ground


## The craft that comes along; null = none.
static func craft_of(who: Player) -> Aircraft:
	var found: Aircraft = Going.craft(who)
	if found != null:
		return found
	var most: float = BRINGS_WITHIN
	for one: OwnCraft in OwnCraft.all(who):
		if is_instance_valid(one.craft) and one.craft.global_position.distance_to(who.global_position) < most:
			found = one.craft
			most = found.global_position.distance_to(who.global_position)
	return found


# --- In the picture of the change -----------------------------------------------------

## The land of the place is finer than the simple one, and a house may stand there.
func stand(place: PlaceRoot, land: TrueShape) -> void:
	_place = place
	var at: Vector3 = _player.global_position
	var is_wet: bool = land.is_wet(at.x, at.z)
	_craft = craft_of(_player)
	_craft_on_roof = _craft != null and not _craft.flying and _craft.global_position.y - _from.height_at(_craft.global_position.x, _craft.global_position.z) > ROOF_FROM
	var by: Vector3 = _way_to_stand(land, at, is_wet)
	put_aside(by)
	_stand_rides(land, by, is_wet)
	if not is_wet:
		_ground.stand_on(land, _player.global_position)
	if _craft != null:
		_settle_craft()
	if Going.is_landing(_player):
		_player.other_way.aim(_place.spot_near(_player.global_position))


func _way_to_stand(land: TrueShape, at: Vector3, is_wet: bool) -> Vector3:
	var stood_over: float = _surface(_from, at)
	if not Going.is_down(_player):
		# Low in the air one keeps the height over the ground: the real land may lie some metres higher.
		return Vector3.ZERO if is_wet else Vector3.UP * maxf(clampf(at.y - stood_over, 0.0, KEEPS_OVER) - (at.y - land.height_at(at.x, at.z)), 0.0)
	if _craft_on_roof and Going.craft(_player) != null:
		return Vector3.ZERO
	var spot: Vector3 = _place.spot_near(at, maxf(Going.room_needed(_player), LEAST_ROOM))
	var by := Vector3(spot.x - at.x, 0.0, spot.z - at.z)
	by.y = _surface(land, at + by) - stood_over
	if not is_wet and not Going.floats(_player):
		# Whoever had sunk in a little does not take that along: the ground of the place would hold them in it.
		by.y += clampf(stood_over - at.y, 0.0, MOST_SUNK)
	return by


## What feet, wheels or a swimmer's body go by.
func _surface(land: TrueShape, at: Vector3) -> float:
	return maxf(land.height_at(at.x, at.z), land.water_level_at(at.x, at.z)) if Going.floats(_player) else land.height_at(at.x, at.z)


## Horse and car that stand near by, each on its own ground. by: so far all of it has been moved already.
func _stand_rides(land: TrueShape, by: Vector3, is_wet: bool) -> void:
	for one: Node3D in ComesAlong.rides(_player):
		if one is CharacterBody3D and not one is Aircraft and (_player.other_way == null or not one in _player.other_way.carries()):
			var stands: Vector3 = one.global_position
			if not is_wet:
				_ground.stand_on(land, stands)
			one.call(&"shift", Vector3.UP * (land.height_at(stands.x, stands.z) - _from.height_at(stands.x - by.x, stands.z - by.z) - by.y))


## Player, camera and all that comes along, a little further.
func put_aside(by: Vector3) -> void:
	_player.global_position += by
	CameraRig.of(_player).shift(by)
	ComesAlong.tell(_player, by)


## It stands in the next place too, but not in a wall. A roof is only there when all is awake:
## until then it neither falls nor moves.
func _settle_craft() -> void:
	_craft.room = FlightRoom.here()
	if not _craft.flying and not _craft_on_roof and Going.craft(_player) == null:
		var stands: Vector3 = _craft.global_position
		var spot: Vector3 = _place.spot_near(stands, _craft.stands_on)
		_craft.global_position = Vector3(spot.x, maxf(spot.y - 0.05, stands.y) if spot.distance_to(stands) < 0.5 else spot.y, spot.z)
		Smooth.jump(_craft)
	_craft.set_physics_process(not _craft_on_roof)
	_craft.home = _craft.global_transform


# --- When everything lives ------------------------------------------------------------

func settle_in() -> void:
	if is_instance_valid(_craft) and not _craft.flying:
		await _clear_craft()
	_craft = null
	if is_instance_valid(_ground):
		_ground.go(_player.global_position)
	# Who moves is not stuck in anything.
	if _was_free and Vector2(_player.velocity.x, _player.velocity.z).length() > 0.5:
		return
	if _player.other_way == null:
		_place.step_free(_player)
	elif Going.is_down(_player) and Going.craft(_player) == null and not _player.other_way.in_water():
		await _clear_ride()


## Horse, car, sledge or the skier with room around them; simple trees and real ones stand elsewhere.
func _clear_ride() -> void:
	var rides: Array[Node3D] = _player.other_way.carries()
	var body: CharacterBody3D = _player
	if not rides.is_empty() and rides[0] is CharacterBody3D:
		body = rides[0]
	if body.get(&"floats") or not rides.is_empty() and rides[0] is FloatLog:
		return
	var by: Vector3 = await _place.step_free(body, _player.other_way.room_needed())
	if by != Vector3.ZERO and is_instance_valid(body):
		body.global_position -= by
		put_aside(by)


## The real trees stand elsewhere than the simple ones: not in the wings. The real roof may be
## a little higher or lower, or stand beside.
func _clear_craft() -> void:
	var stood: Vector3 = _craft.global_position
	var top: Vector3 = _roof_below(stood) if _craft_on_roof else Vector3.INF
	if _craft_on_roof:
		_craft.global_position = top if top != Vector3.INF else _place.spot_near(stood, _craft.stands_on)
		_craft.set_physics_process(true)
	if top == Vector3.INF:
		await _place.step_free(_craft, _craft.stands_on)
	if not is_instance_valid(_craft):
		return
	Smooth.jump(_craft)
	_craft.home = _craft.global_transform
	if Going.craft(_player) != null and _craft.global_position.distance_to(stood) > 2.0:
		# The camera comes along at once; the picture melts over it.
		var by: Vector3 = _craft.global_position - stood
		_player.global_position += by
		Smooth.jump(_player)
		CameraRig.of(_player).shift(by)


## Flat enough to stand on, and no ground; INF = no such roof.
func _roof_below(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.DOWN * 20.0)
	ray.exclude = [_craft.get_rid(), _player.get_rid()]
	var hit: Dictionary = _craft.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < FLATTEST or (hit.position as Vector3).y - TerrainShape.shared().height_at(at.x, at.z) < ROOF_FROM:
		return Vector3.INF
	return hit.position
