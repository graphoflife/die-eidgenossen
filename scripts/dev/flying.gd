class_name Flying
extends OtherWay
## Flying for the maker of the world, F2; again or F: down to the ground in about a second. WASD where the camera looks, Space up,
## Ctrl down, Shift fast. Goes through everything except the ground.

@export var speed: float = 14.0
@export var fast_speed: float = 90.0
## With streaming: who keeps Shift down gets faster and faster, up to this, in so many seconds.
@export var top_speed: float = 300.0
@export var top_after: float = 6.0
@export var response: float = 5.0
## Lowest height over the ground, metres.
@export var lowest: float = 0.4
## Camera: so much tighter for each m/s, or it hangs far behind and flies through trees.
@export var camera_keeps_up: float = 1.6
## So far away at most when it is fast, metres.
@export var camera_far: float = 4.0
## F: down so many times the height per second, so that it takes about a second from anywhere; slowest and fastest, m/s.
@export var dives: float = 5.0
@export var dive_pace := Vector2(6.0, 1200.0)
## So close to the ground F lets go, metres.
@export var lets_go: float = 0.7
@export var dive_response: float = 14.0

## On the way down to walk on, on simple land if the place below is still being built.
var sinks: bool = false
var _hud := SpeedHud.new()
var _flight := Vector3.ZERO
var _fast_for: float = 0.0
## Where one comes down, in metres of the country; INF = not looked for yet.
var _spot := Vector2.INF
## How softly the camera follows on foot: level, and up and down.
var _rig_follows := Vector2.ZERO


func goes_far() -> bool:
	return true


func is_flying() -> bool:
	return true


func is_landing() -> bool:
	return sinks


func _init() -> void:
	runs_smooth = true


func _begin() -> void:
	motion.act = &""
	motion.airborne = true
	rig.set("extra_distance", 1.5)
	_rig_follows = Vector2(float(rig.get("follow_speed")), float(rig.get("follow_height")))
	Journey.stream.prepare()
	_hud.of = func() -> float: return _flight.length()
	_hud.more = func() -> String: return SpeedHud.over_sea(player.global_position.y)
	add_child(_hud)
	add_child(PlaceNames.new())


func _advance(delta: float) -> void:
	# Zero may have moved since the last step: with the land of before one would "land" high up in the air.
	shape = TerrainShape.shared()
	if Input.is_action_just_pressed(&"put_away"):
		come_down()
	var yaw: float = rig.get("yaw")
	var pitch: float = rig.get("pitch")
	var ahead: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var side: Vector3 = Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var up: float = Input.get_action_strength(&"jump") - Input.get_action_strength(&"sneak")
	var is_fast: bool = Input.is_action_pressed(&"run") and stick().length() > 0.1
	_fast_for = _fast_for + delta if is_fast else 0.0
	var wish: Vector3 = (ahead * stick().y + side * stick().x + Vector3.UP * up).limit_length(1.0)
	var most: float = top_speed if Journey.stream.is_on else fast_speed
	var pace: float = lerpf(minf(fast_speed, most), most, smoothstep(1.5, top_after, _fast_for)) if is_fast else speed
	if sinks:
		pace = 1.0
		var at: Vector3 = player.global_position
		# Into a lake one falls from above, not from its bed.
		var over: float = at.y - maxf(shape.height_at(at.x, at.z), shape.water_level_at(at.x, at.z))
		# Roofs, rocks and crowns are solid: down onto the first of them.
		var below: Dictionary = ground_under(at, 0.0, maxf(over, 0.0) + 1.0)
		if not below.is_empty():
			over = minf(over, at.y - (below.position as Vector3).y)
		Journey.stream.make_ground(at)
		wish = Vector3.DOWN * (clampf(over * dives, dive_pace.x, dive_pace.y) if over > 0.2 else 0.0)
		var off := Vector2.ZERO
		if Journey.stream.is_away():
			off = _to_spot(at)
			wish += Vector3(off.x, 0.0, off.y) * dives
		if over < lets_go and off.length() < 1.5:
			player.on_foot()
			return
	_flight = _flight.lerp(wish * pace, 1.0 - exp(-(dive_response if sinks else response) * delta))
	_flight = Journey.stream.hold_back(player.global_position, _flight)
	player.velocity = _flight
	var to: Vector3 = player.global_position + _flight * delta
	to.y = maxf(to.y, shape.height_at(to.x, to.z) + lowest)
	player.global_position = to
	var pace_now: float = _flight.length()
	rig.set("follow_speed", _rig_follows.x + pace_now * camera_keeps_up)
	rig.set("follow_height", _rig_follows.y + pace_now * camera_keeps_up)
	ease_camera(delta, &"extra_distance", lerpf(1.5, camera_far, smoothstep(20.0, 250.0, pace_now)), 8.0)
	if level(_flight).length() > 0.5:
		var body: Node3D = player.get_node("Body")
		body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-6.0 * delta))


## Another spot than the one looked for, because the real place stands there now.
func aim(at: Vector3) -> void:
	_spot = (TerrainShape.shared() as TrueShape).to_swiss(at.x, at.z)


func come_down() -> void:
	sinks = true
	_spot = Vector2.INF


## Level way to the free spot below, metres.
func _to_spot(at: Vector3) -> Vector2:
	var land := shape as TrueShape
	if land == null:
		return Vector2.ZERO
	if _spot == Vector2.INF:
		var free: Vector3 = Journey.stream.landing_spot(at)
		_spot = land.to_swiss(free.x, free.z)
	return land.from_swiss(_spot) - Vector2(at.x, at.z)


## The same flight goes on with the player of the next place.
func take_over(old: Flying) -> void:
	_flight = old._flight
	_fast_for = old._fast_for
	sinks = old.sinks
	_spot = old._spot


func _end() -> void:
	motion.airborne = false
	rig.set("follow_speed", _rig_follows.x)
	rig.set("follow_height", _rig_follows.y)
	player.velocity = Vector3.ZERO


## On or off for the player.
static func toggle(who: Player) -> void:
	if who.other_way is Flying:
		(who.other_way as Flying).come_down()
	else:
		who.go_by(Flying.new())
