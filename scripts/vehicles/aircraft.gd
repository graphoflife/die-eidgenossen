class_name Aircraft
extends Vehicle
## What all have that flies: orders for the air, a room to fly in, a place where it
## belongs, and the parachute for whoever leaves it up there. See Aeroplane, Helicopter.

## An empty one is back at its place after so long, seconds.
@export var comes_home_in: float = 2.5
## So many seconds before the end of the place the open country is made ready.
@export var leaves_ahead: float = 1.2
## Whoever gets out higher than this falls freely first; lower the parachute opens at once, metres.
@export var falls_from: float = 160.0
## Getting out throws one up so fast, clear of the tail, m/s.
@export var throws_up: float = 0.0

## Where one may fly; null = as the place says.
var room: FlightRoom
var home: Transform3D
## Room it needs where it stands, metres.
var stands_on: float = 5.0
## Over open country it rises so high over the land, metres.
var highest: float = FlightRoom.COUNTRY_TOP
## Speed widens the view by so many degrees.
var view_widens: float = 20.0
## Whoever jumps out takes along at most this speed, metres per second.
var flings_most: float = INF
## Orders of the driver: 1 = nose down, -1 = nose up; more and less gas, or up and down.
var nose: float = 0.0
var more: bool = false
var less: bool = false
## Straight up 1, straight down -1, for what can hang in the air.
var lift: float = 0.0
## How hard the engine works, 0 to 1.
var throttle: float = 0.0
## The way it lies in the air.
var frame := Basis.IDENTITY
## Nose down and lean to the left, radians, for the camera.
var dip: float = 0.0
var bank: float = 0.0

## Without a home of its own nobody finds it again where it took off: it is simply gone.
var stays_home: bool = true

## Zero moves and places change under whatever flies: always the land of now.
var _shape: TerrainShape:
	get:
		return TerrainShape.shared()
## The mouse leads it, see aim(); as long as nobody touches stick or keys.
var aims: bool = false
var _empty: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	super()
	if room == null:
		room = FlightRoom.here()
	home = global_transform
	_query.exclude = [get_rid()]
	_query.collision_mask = collision_mask
	add_child(MakeWay.new(self))


func taken_by() -> Driving:
	return Piloting.new(self)


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	dip = 0.0
	bank = 0.0
	throttle = 0.0
	frame = Basis(Vector3.UP, yaw)
	_empty = 0.0


func go_home() -> void:
	if not stays_home:
		queue_free()
		return
	put_at(home.origin, home.basis.get_euler().y)


## Zero has moved, see WorldStream.
func shift(by: Vector3) -> void:
	super(by)
	home.origin += by


## Where the place ends the open country begins. The walls there stop walkers; whatever flies is so quick that it would
## bump into them before WorldStream takes them away, so it passes, and says in time that it goes. Call it every step.
func _pass_the_end() -> void:
	if flying and driver != null and room.is_country:
		PlaceEnd.pass_through(self, velocity, leaves_ahead)


## May the mouse fly it, and not only turn the view?
func flies_by_mouse() -> bool:
	return false


## The nose shall go where somebody looks: direction and height of their view, radians.
func aim(_view_yaw: float, _view_pitch: float) -> void:
	pass


## How far the camera looks up or down behind it, radians.
func eye_pitch() -> float:
	return clampf(-dip * 0.7 - 0.12, -1.1, 0.9)


## Whoever flew it has jumped out.
func let_go() -> void:
	_empty = 0.001


## Metres of air under the wheels.
func above() -> float:
	var here: Vector3 = global_position
	return here.y - _floor(here)


## How much this speed rushes past the eye, 0-1.
func rush_at(speed: float) -> float:
	return smoothstep(18.0, fastest, speed)


## Ground or water, whichever lies higher.
func _floor(at: Vector3) -> float:
	return maxf(_shape.height_at(at.x, at.z), _shape.water_level_at(at.x, at.z))


func in_water() -> bool:
	var here: Vector3 = global_position
	return _shape.water_level_at(here.x, here.z) > here.y + 0.35 and _shape.water_level_at(here.x, here.z) - _shape.height_at(here.x, here.z) > 0.8


func _leave_alone(delta: float) -> void:
	if flying or in_water() or _empty > 0.0:
		_empty += delta
		if _empty > comes_home_in:
			go_home()


func _ground(up: float, down: float) -> Dictionary:
	_query.from = global_position + Vector3.UP * up
	_query.to = global_position + Vector3.DOWN * down
	return get_world_3d().direct_space_state.intersect_ray(_query)


## Turns the nose towards the ground, whichever way it lies.
func _nod(angle: float) -> void:
	var front: Vector3 = -frame.z
	var axis: Vector3 = front.cross(Vector3.DOWN)
	if axis.length() > 0.05:
		frame = Basis(axis.normalized(), minf(angle, front.angle_to(Vector3.DOWN))) * frame


## Too much: smoke, and whoever flew it hangs on the parachute. It waits at home.
func _break() -> void:
	var at: Vector3 = global_position + Vector3.UP * 1.3
	var flung: Vector3 = Vector3(velocity.x, 0, velocity.z) * 0.35 + Vector3.UP * 9.0
	var high: bool = above() > 7.0
	SmokePuff.burst(get_parent(), at)
	SkillSounds.play(self, sound_bump, at, 8.0, 0.55)
	SkillSounds.play(self, &"car_pop", at, 8.0, 0.6)
	Rumble.hit(1.0)
	happened.emit(&"broke")
	var who := driver as Player
	go_home()
	if who != null:
		who.velocity = flung
		who.go_by(WingSuit.new(WingSuit.Kind.GLIDE, WingSuit.State.HANGS if high else WingSuit.State.TUMBLES))
