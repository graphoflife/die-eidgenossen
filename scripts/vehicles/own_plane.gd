class_name OwnPlane
extends OwnCraft
## The small aeroplane, for the whistle too: it glides down to the nearest flat free piece of land
## and rolls out there, in every place and year.

## The last part of the way: length and height it comes from, metres.
@export var way_in: float = 95.0
@export var height: float = 16.0
@export var rolls: float = 34.0


static func of(player: Player) -> OwnPlane:
	return player.get_node_or_null("OwnPlane")


func _init() -> void:
	name = "OwnPlane"
	# About 11, 15, 20 and 24 degrees.
	tries = [Vector2(0.982, 90.0), Vector2(0.965, 130.0), Vector2(0.94, 160.0), Vector2(0.913, 160.0)]


func _make() -> Aircraft:
	return Aeroplane.new()


func is_kind(what: Vehicle) -> bool:
	return what is Aeroplane and not what is Jet


func _card() -> StringName:
	return &"aeroplane"


func _name_of() -> String:
	return "aeroplane"


func _fits(at: Vector3, from: float) -> bool:
	for k: int in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, from + PI * 0.5 + k * TAU / 8.0)
		if _is_open(at, way):
			_ahead = way
			return true
	return false


## A place to stand so near, looking back along the free way it would come in: ready to take off. Origin INF = none.
func runway(within: float) -> Transform3D:
	var spot: Vector3 = _spot
	var way: Vector3 = _ahead
	_spot = Vector3.INF
	var found: bool = tries.any(func(one: Vector2) -> bool: return _find(one.x, minf(one.y, within)))
	var at := Transform3D(Basis(Vector3.UP, _yaw() + PI), _spot + Vector3.UP * 0.05) if found else Transform3D(Basis.IDENTITY, Vector3.INF)
	_spot = spot
	_ahead = way
	return at


func _glide(share: float) -> void:
	var plane := craft as Aeroplane
	var back: float = way_in * (1.0 - share) * (1.0 - share)
	var at: Vector3 = _spot - _ahead * back
	var over: float = height * smoothstep(rolls, way_in, back)
	at.y = maxf(_land(at) + 0.05, _spot.y) + over if over > 0.0 else _land(at) + 0.05
	plane.flying = over > 0.4
	plane.throttle = 0.35 * (1.0 - share)
	plane.speed = 2.0 * way_in / seconds * (1.0 - share)
	plane.pace = plane.speed
	plane.velocity = _ahead * plane.speed
	plane.frame = Basis(Vector3.UP, _yaw()) * Basis(Vector3.RIGHT, 0.05 if plane.flying else 0.0)
	plane.global_transform = Transform3D(Basis(Vector3.UP, _yaw()), at)


## Can it roll out there and come down over what stands before it? Not over the player either.
func _is_open(spot: Vector3, way: Vector3) -> bool:
	var side: Vector3 = way.cross(Vector3.UP) * 4.0
	var last: Vector3 = spot
	for back: float in [8.0, 16.0, 24.0, rolls]:
		var at: Vector3 = _ground(spot - way * back)
		if at == Vector3.INF or absf(at.y - last.y) > 1.2:
			return false
		last = at
	var line: Vector3 = _player.global_position - spot
	var along: float = line.dot(-way)
	if along > -3.0 and along < way_in and Vector3(line.x, 0, line.z).cross(way).length() < 7.0:
		return false
	var high: Vector3 = spot - way * way_in + Vector3.UP * (height + 1.0)
	high.y = maxf(high.y, _land(high) + 3.0)
	for by: Vector3 in [Vector3.ZERO, side, -side]:
		if not _cast(last + by + Vector3.UP * 1.2, high + by).is_empty():
			return false
	return true
