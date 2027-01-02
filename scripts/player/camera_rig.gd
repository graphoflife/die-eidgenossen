class_name CameraRig
extends Node3D
## Over-the-shoulder camera. Turns with mouse or right stick. It breathes with
## speed and landscape: closer in the woods, wider over open country, a little
## up when the way climbs. It never fights the mouse and only shakes when something
## large comes down close by, see quake().

@export var mouse_sensitivity: float = 0.0022
@export var stick_sensitivity: float = 2.4
@export var pitch_min_deg: float = -65.0
@export var pitch_max_deg: float = 55.0
@export var pivot_height: float = 1.62
@export var shoulder_offset: float = 0.55
## So far to the free side while somebody runs along a wall.
@export var wall_offset: float = 1.25
## So far the eye stays over the ground, metres.
@export var eye_over_ground: float = 0.15
@export var distance: float = 2.9
## Closer behind the player inside a room.
@export var room_distance: float = 1.9
@export var room_shoulder_offset: float = 0.42
## Higher = follows the player more tightly.
@export var follow_speed: float = 14.0
## Up and down the camera follows more softly, so that steps do not shake it.
@export var follow_height: float = 9.0
## While aiming.
@export var aim_distance: float = 1.75
@export var aim_shoulder_offset: float = 0.80
@export var aim_field_of_view: float = 50.0
## While something wide is carried on the left.
@export var carry_offset: float = 0.05
@export var carry_extra: float = 0.55
@export var sneak_height: float = 1.18
@export var field_of_view: float = 68.0
@export var run_field_of_view: float = 74.0
## The eye keeps so many metres above a water surface, unless somebody dives.
@export var above_water: float = 0.30
## Higher = the eye comes below the surface more quickly after somebody who dives.
@export var dives_after: float = 7.0
## Walls push the camera in quickly but softly, and let it out again slowly: seconds.
@export var push_seconds: float = 0.13
@export var let_out_seconds: float = 0.8
## Who stands or walks, slower than this, metres per second, is not left behind a trunk: the eye goes round it, in so many seconds.
@export var goes_round_below: float = 4.6
@export var round_seconds: float = 0.65
## While one walks it goes no further aside than this, metres: a wider swing is worse than a trunk that passes.
@export var round_walking: float = 0.8
@export_group("Breathing")
## Off: always the same distance.
@export var breathes: bool = true
## Metres added over open country and while running; taken away between trees and walls.
@export var open_extra: float = 0.75
@export var run_extra: float = 0.45
@export var narrow_less: float = 0.55
## Seconds until most of such a change has happened. Shorter than 1.5 feels nervous.
@export var breath_seconds: float = 2.6
## The view tilts by this share of the slope ahead.
@export var slope_share: float = 0.30
@export_group("Standing still")
## Off: a stop shows nothing more than walking does.
@export var stop_opens_view: bool = true
## Seconds without a step or the mouse, then the view opens where the land is wide.
@export var stop_wait: float = 4.0
@export var stop_extra: float = 1.7
@export var stop_rise: float = 0.35
@export_group("Help on the way")
## Off: only the hand turns the view.
@export var follows_ways: bool = true
## The view follows the path after so many seconds without the mouse.
@export var way_wait: float = 1.8
@export var way_turn_deg: float = 26.0
@export_group("Resting")
## Seconds without the mouse until the camera looks for a picture by itself.
@export var frame_wait: float = 2.5
@export var frame_drift_deg: float = 2.2

@onready var _arm: SpringArm3D = $Arm
@onready var _camera: Camera3D = $Arm/Camera
@onready var _player: Player = get_parent()
@onready var _body: Node3D = _player.get_node("Body")

var yaw: float = 0.0
var pitch: float = -0.08
## Added while the player sits in a boat.
var extra_distance: float = 0.0
## 0-1: close over the shoulder, set by bow and crossbow.
var aim: float = 0.0
## Added by drink and tired arms, radians.
var sway := Vector2.ZERO
var roll: float = 0.0
## The same for whoever is drunk or ill; apart, because Influence sets it in every picture.
var sway_roll: float = 0.0
## So far the hand has turned the view, with mouse or stick, radians, always growing: whoever flies by the view asks it.
var by_hand: float = 0.0
## Degrees added to the field of view, so that speed can be felt.
var rush: float = 0.0
## Metres the camera looks lower, for a body that lies in the water or sits on a horse (negative).
var lower: float = 0.0
## Metres further over the shoulder, so that the body does not hide whom it fights.
var extra_aside: float = 0.0
## The camera stays below this height, so that it dives as well.
var ceiling: float = INF
## True: the eye may go through the surface, for a body that dives or leaps.
var dives: bool = false
## Pictures in which something else last had mouse and stick, see lead(), and
## last carried something wide, see show_left().
var _led: int = -10
var _shown_left: int = -10
var _wide: float = 0.0
## What is left of a shake, metres.
var _quake: float = 0.0
## The player sits: so many metres lower.
var sunk: float = 0.0
## A picture to glide to while the player rests, null = none.
var frame: ViewFrame
## True: glide there at once and quickly, for something short to look at.
var frame_soon: bool = false
## Seconds since the hand last turned the view; it has to do so once before any help.
var idle: float = 0.0
var hand_seen: bool = false
var _aiming: float = 0.0
## Side of the picture that is free, -1 left to 1 right, 0 = no wall; set by Acrobat.
var off_wall: float = 0.0
var _off_wall: float = 0.0
var _low: float = 0.0
var _in_room: float = 0.0
var _framed: float = 0.0
var _glide: float = 0.0
var _seconds: float = 0.0
var _sinking: float = 0.0
## Landscape around the player: -1 = narrow, 1 = wide open; and slope ahead.
var _width: float = 0.0
var _width_goal: float = 0.0
var _slope: float = 0.0
var _run_share: float = 0.0
var _still: float = 0.0
var _goal_before := Vector3.INF
## Physics step in which zero moved or other land came last.
var _shifted_in: int = -10
var _way: CameraWay
## Metres of the arm that a wall takes away, and what is left of it.
var _pushed: Vector2 = Vector2.ZERO  # with its speed, as the next ones
var free_length: float = 0.0
## The step aside that a wall beside the player takes away, and the one that goes round a trunk, with its speed.
var _narrowed: Vector2 = Vector2.ZERO
var _round: Vector2 = Vector2.ZERO
var _round_goal: float = 0.0
var _next_round: float = 0.0
var _at_once: bool = true
var _under_less: float = 0.0
var _opened: float = 0.0
var _way_turn: float = 0.0
var _next_look: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()


static func of(who: Player) -> CameraRig:
	return who.get_node(^"CameraRig") as CameraRig


## In a new place: its own distance, and it is the eye again.
func look_as_far_as(metres: float) -> void:
	_camera.far = metres
	_camera.make_current()


## Something large falls close by. much: 0 to 1; as strong as "camera push" allows.
func quake(much: float) -> void:
	_quake = maxf(_quake, 0.06 * much * FightStyle.now.push)


func _ready() -> void:
	top_level = true
	yaw = _player.rotation.y
	_player.rotation.y = 0.0
	_arm.spring_length = distance
	# The arm only holds the camera; what is in its way is felt by CameraWay.
	_arm.set_physics_process_internal(false)
	# The engine turns it on again whenever the player goes over into another place: two would set the camera then.
	_arm.tree_entered.connect(_arm.set_physics_process_internal.bind(false))
	_way = CameraWay.new(_player)
	_query.exclude = [_player.get_rid()]
	_camera.fov = field_of_view
	global_position = _goal()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		room.inside_changed.connect(func(amount: float) -> void: _in_room = amount)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _is_now(_led):
			return
		var motion: Vector2 = (event as InputEventMouseMotion).screen_relative
		_turn(-motion * mouse_sensitivity * Options.look_speed)
	elif event is InputEventMouseButton and event.is_pressed() and not DebugPanel.is_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_seconds += delta
	idle += delta
	if _player.other_way != null:
		_player.other_way.turn_camera(delta)
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	_wide = lerpf(_wide, 1.0 if _is_now(_shown_left) else 0.0, 1.0 - exp(-4.0 * delta))
	if stick != Vector2.ZERO and not _is_now(_led):
		# Soft around the middle, for small corrections; slower while aiming.
		_turn(-stick * lerpf(0.35, 1.0, stick.length()) * stick_sensitivity * Options.stick_speed * lerpf(1.0, 0.5, _aiming) * delta)
	_feel_landscape(delta)
	_open_view(delta)
	_follow_way(delta)
	_glide_to_frame(delta)
	_aiming = lerpf(_aiming, aim, 1.0 - exp(-9.0 * delta))
	var lying: bool = _player.moves.busy() and _player.moves.kind not in [Moves.Kind.CLIMB, Moves.Kind.SPIN]
	_low = lerpf(_low, 1.0 if _player.sneaking or lying else 0.0, 1.0 - exp(-6.0 * delta))
	_sinking = lerpf(_sinking, sunk, 1.0 - exp(-2.6 * delta))
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var wide: float = smoothstep(3.0, 5.5, speed)
	rotation = Vector3(0.0, yaw + sway.x, 0.0)
	_arm.rotation.x = clampf(pitch + sway.y + _slope * slope_share * (1.0 - _aiming) * (1.0 - _framed), deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	var aside: float = lerpf(lerpf(shoulder_offset, room_shoulder_offset, _in_room), aim_shoulder_offset, _aiming)
	var far: float = lerpf(lerpf(distance + _breath() * (1.0 - _in_room), room_distance, _in_room), aim_distance, _aiming) + extra_distance + carry_extra * _wide
	aside = lerpf(aside, carry_offset, _wide) + extra_aside * (1.0 - _aiming)
	_off_wall = lerpf(_off_wall, off_wall, 1.0 - exp(-9.0 * delta))
	aside = lerpf(aside, wall_offset * signf(_off_wall), minf(absf(_off_wall) * 1.4, 1.0))
	if frame != null:
		aside = lerpf(aside, frame.aside, smoothstep(0.0, 1.0, _framed))
		far = lerpf(far, frame.distance, smoothstep(0.0, 1.0, _framed))
	_arm.position.x = _step_aside(aside, speed, far, delta)
	var rises: float = sin(-_arm.rotation.x)
	var under: float = clampf((ceiling - global_position.y) / rises, minf(1.1, far), far) if ceiling < INF and rises > 0.05 else far
	# The eye dives softly after the body, not from one picture to the next.
	_under_less = lerpf(_under_less, far - under, 1.0 - exp(-dives_after * delta))
	_arm.spring_length = far - _under_less
	_camera.rotation.z = roll + sway_roll
	_quake *= exp(-5.0 * delta)
	_camera.h_offset = _quake * 0.6 * sin(_seconds * 41.0)
	_camera.v_offset = _quake * sin(_seconds * 53.0)
	var goal: Vector3 = _goal()
	# Further than it can have gone in this picture: it was set down elsewhere. A jet does 6 metres in one.
	if _goal_before == Vector3.INF or goal.distance_to(_goal_before) > 6.0 + _player.velocity.length() * delta * 2.0:
		_goal_before = goal
	if Engine.get_physics_frames() - _shifted_in <= 2:
		# After a reset a body is drawn one step ahead and then stands still for one: no reason to swing after it.
		global_position += goal - _goal_before
	else:
		var at: Vector3 = global_position
		global_position = Vector3(Smooth.follow(at.x, _goal_before.x, goal.x, follow_speed, delta), Smooth.follow(at.y, _goal_before.y, goal.y, follow_height, delta),
			Smooth.follow(at.z, _goal_before.z, goal.z, follow_speed, delta))
	_goal_before = goal
	if not dives and ceiling == INF:
		_stay_dry()
	_reach_back(delta)
	_stay_over_ground()
	# Pressed against a wall the camera would sit inside the head.
	_body.visible = free_length > 0.8 and not (_player.other_way != null and _player.other_way.hides_figure())
	_camera.fov = lerpf(_camera.fov, lerpf(lerpf(field_of_view, run_field_of_view, wide), aim_field_of_view, _aiming) + rush - (frame.narrow * _framed if frame != null else 0.0), 1.0 - exp(-4.0 * delta))


## Felt anew in every picture, not in the beat of the physics, or the camera would move in jerks.
func _reach_back(delta: float) -> void:
	var long: float = _arm.spring_length
	var taken: float = long - _way.free_back(get_world_3d().direct_space_state, _arm.global_position, _arm.global_basis, long)
	_pushed = Vector2(taken, 0.0) if _at_once else _spring(_pushed, taken, push_seconds if taken > _pushed.x else let_out_seconds, delta)
	_at_once = false
	free_length = clampf(long - _pushed.x, 0.05, long)
	_camera.position = Vector3(0, 0, free_length)


## Over the shoulder, but not into the wall beside it, and not behind a trunk that hides the player.
func _step_aside(usual: float, speed: float, far: float, delta: float) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var calm: float = (1.0 - smoothstep(goes_round_below * 0.65, goes_round_below, speed)) * (1.0 - _aiming)
	_next_round -= delta
	if calm < 0.01 or frame != null or off_wall != 0.0:
		_round_goal = 0.0
	elif _next_round <= 0.0:
		_next_round = 0.1
		_round_goal = _way.round_thin(space, global_position, global_basis.x, _arm.global_basis.z, far, usual, usual + _round.x) - usual
		if speed > 0.8 and absf(_round_goal) > round_walking:
			_round_goal = 0.0
	_round = _spring(_round, _round_goal * calm, round_seconds, delta)
	var wanted: float = usual + _round.x
	var lost: float = wanted - _way.free_aside(space, global_position, global_basis.x, wanted)
	_narrowed = Vector2(lost, 0.0) if _at_once else _spring(_narrowed, lost, push_seconds if absf(lost) > absf(_narrowed.x) else let_out_seconds, delta)
	return wanted - _narrowed.x


## A spring that does not swing: it starts and ends softly, whatever the time between two pictures. now = place and speed.
static func _spring(now: Vector2, goal: float, seconds: float, delta: float) -> Vector2:
	var quick: float = 2.0 / seconds
	var off: float = now.x - goal
	var push: float = (now.y + quick * off) * delta
	var fades: float = exp(-quick * delta)
	return Vector2(goal + (off + push) * fades, (now.y - quick * push) * fades)


## Half a picture under water is ugly, and nobody asked for it: whoever stands
## or swims in the water and looks up gets the eye closer and flatter instead.
func _stay_dry() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var eye: Vector3 = _arm.global_transform * Vector3(0, 0, _arm.spring_length)
	var level: float = -INF
	for at: Vector3 in [Smooth.place(_player), eye]:
		var here: float = shape.water_level_at(at.x, at.z)
		if here > shape.height_at(at.x, at.z):
			level = maxf(level, here)
	# Far below it there is a cellar or a cave, not a lake.
	if level == -INF or eye.y > level + above_water or global_position.y < level - 0.8:
		return
	level += above_water
	global_position.y = maxf(global_position.y, level + 0.12)
	var high: float = global_position.y - level
	if _arm.rotation.x > 0.0:
		_arm.spring_length = clampf(high / sin(_arm.rotation.x), minf(1.5, _arm.spring_length), _arm.spring_length)
	_arm.rotation.x = minf(_arm.rotation.x, asin(clampf(high / _arm.spring_length, 0.0, 1.0)))


func ignore(body: CollisionObject3D) -> void:
	# A quest may begin before the camera stands.
	if not is_node_ready():
		await ready
	_way.ignore(body.get_rid())


## Mouse and stick are needed for something else: the camera looks after itself
## and swings behind the walker. Call it every frame; it ends by itself.
func lead(delta: float, how_quick: float = 1.5) -> void:
	_led = Engine.get_process_frames()
	var flat := Vector2(_player.velocity.x, _player.velocity.z)
	if flat.length() > 0.6 and not _player.moves.busy():
		var aside: float = angle_difference(yaw, atan2(-flat.x, -flat.y))
		# Whoever comes towards the camera keeps seeing where he came from.
		if absf(aside) < 2.5:
			yaw = wrapf(yaw + aside * (1.0 - exp(-how_quick * delta)), -PI, PI)
	pitch = lerpf(pitch, -0.20, 1.0 - exp(-1.2 * delta))


func _is_now(picture: int) -> bool:
	return Engine.get_process_frames() - picture <= 2


## Something wide is carried on the left: a little further back and more in the
## middle, so that one sees it. Call it every frame; it ends by itself.
func show_left() -> void:
	_shown_left = Engine.get_process_frames()


## Jump to the player at once, for teleports.
func snap() -> void:
	Smooth.jump(_player)
	_goal_before = Vector3.INF
	global_position = _goal()
	_slope = 0.0
	_at_once = true
	_stay_over_ground()


## Zero has moved, or the player was put a little aside: the camera comes along as if nothing had happened.
func shift(by: Vector3) -> void:
	_shifted_in = Engine.get_physics_frames()
	global_position += by
	if _goal_before != Vector3.INF:
		_goal_before += by
	_stay_over_ground()


## Other land holds, and the player is drawn anew where they are, even if zero has not moved. shift() has done the rest.
func land_changed(_by: Vector3) -> void:
	_shifted_in = Engine.get_physics_frames()


## Walls push the arm in softly, but nobody may see the earth from inside: not when one comes down fast, not when
## finer land has just come that is some decimetres higher. So the ground shortens the arm at once.
func _stay_over_ground() -> void:
	var land: TerrainShape = Journey.stream.land_now() if Journey.stream.is_away() else TerrainShape.shared()
	var from: Vector3 = _arm.global_position
	# In a cellar, in a cave.
	if from.y < _ground_at(land, from):
		return
	var over: float = _eye_over(land)
	while over < eye_over_ground and free_length > 0.06:
		var before := Vector2(free_length, over)
		_set_free(maxf(free_length - 0.25, 0.05))
		over = _eye_over(land)
		if over > eye_over_ground:
			# Between the two, not in steps.
			_set_free(lerpf(free_length, before.x, (over - eye_over_ground) / (over - before.y)))
			return


func _eye_over(land: TerrainShape) -> float:
	var eye: Vector3 = _camera.global_position
	return eye.y - _ground_at(land, eye)


## The simple land is seen as flat triangles, up to half a metre beside its exact height.
func _ground_at(land: TerrainShape, at: Vector3) -> float:
	return (land as StreamShape).drawn_at(at.x, at.z) if land is StreamShape else land.height_at(at.x, at.z)


func _set_free(length: float) -> void:
	free_length = length
	_pushed = Vector2(_arm.spring_length - length, 0.0)
	_camera.position.z = length


## The picture is over; the camera goes back behind the player.
func end_frame() -> void:
	frame = null
	frame_soon = false
	_framed = 0.0
	_glide = 0.0


func _goal() -> Vector3:
	return Smooth.place(_player) + Vector3.UP * (lerpf(pivot_height, sneak_height, _low) - _sinking - lower + stop_rise * _opened)


func _turn(amount: Vector2) -> void:
	by_hand += amount.length()
	hand_seen = true
	idle = 0.0
	yaw = wrapf(yaw + amount.x, -PI, PI)
	pitch = clampf(pitch + amount.y * (-1.0 if Options.invert_look else 1.0), deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


# --- Breathing ----------------------------------------------------------------

func _breath() -> float:
	if not breathes or _player.skill != null and frame == null:
		return 0.0
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_run_share = lerpf(_run_share, smoothstep(3.0, 5.5, speed), 1.0 - exp(-get_process_delta_time() * 1.6))
	return (open_extra * _width if _width > 0.0 else narrow_less * _width) + run_extra * _run_share + stop_extra * _opened


## Four times a second: how open is the land here, and does the way climb?
func _feel_landscape(delta: float) -> void:
	var slow: float = 1.0 - exp(-delta * 2.3 / breath_seconds)
	_width = lerpf(_width, _width_goal, slow)
	var flat := Vector3(_player.velocity.x, 0, _player.velocity.z)
	var goal: float = 0.0
	var shape: TerrainShape = TerrainShape.shared()
	if breathes and _player.skill == null and flat.length() > 0.8 and not _player.moves.busy():
		var ahead: Vector3 = Vector3(-sin(yaw), 0, -cos(yaw))
		var from: Vector3 = _player.global_position
		if absf(from.y - shape.height_at(from.x, from.z)) < 0.6:
			var there: Vector3 = from + ahead * 9.0
			goal = clampf(atan((shape.height_at(there.x, there.z) - from.y) / 9.0), -0.5, 0.5)
	_slope = lerpf(_slope, goal, slow)
	_next_look -= delta
	if _next_look > 0.0:
		return
	_next_look = 0.25
	var eye: Vector3 = _player.global_position + Vector3.UP * 1.5
	var open: float = 0.0
	for k: int in 6:
		var way := Vector3(cos(TAU * k / 6.0 + _seconds), 0.05, sin(TAU * k / 6.0 + _seconds))
		_query.from = eye
		_query.to = eye + way * 9.0
		open += 1.0 / 6.0 if get_world_3d().direct_space_state.intersect_ray(_query).is_empty() else 0.0
	open -= 0.8 * shape.forest_at(eye.x, eye.z, eye.y)
	var sight: float = ViewFrame.sight(shape, eye, Vector3(-sin(yaw), 0, -cos(yaw)))
	_width_goal = clampf((open - 0.62) * 2.2, -1.0, 0.25) + 0.75 * smoothstep(60.0, 420.0, sight) * smoothstep(0.55, 0.95, open)


## Who stops at a view gets more of it, slowly; the first step takes it back.
func _open_view(delta: float) -> void:
	var rests: bool = stop_opens_view and hand_seen and _player.skill == null and _player.velocity.length() < 0.2 and idle > 1.0 and _aiming < 0.1
	_still = _still + delta if rests else 0.0
	var goal: float = smoothstep(0.05, 0.5, _width_goal) if _still > stop_wait else 0.0
	_opened = lerpf(_opened, goal, 1.0 - exp(-delta * (0.55 if goal > _opened else 1.8)))


# --- Help on the way ------------------------------------------------------------

## Who walks along a path without touching the mouse is led around its bends.
func _follow_way(delta: float) -> void:
	var goal: float = 0.0
	if follows_ways and hand_seen and idle > way_wait and _player.skill == null and frame == null \
			and Input.is_action_pressed(&"move_forward") and not Input.is_action_pressed(&"move_back") \
			and _player.is_on_floor() and _player.velocity.length() > 1.0:
		goal = _bend_ahead()
	_way_turn = lerpf(_way_turn, goal, 1.0 - exp(-2.5 * delta))
	yaw = wrapf(yaw + _way_turn * delta, -PI, PI)


## Turning speed that keeps the walker on the way, radians per second.
func _bend_ahead() -> float:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	if shape.trodden_distance(at.x, at.z) > 1.6:
		return 0.0
	var best: float = 0.0
	var least: float = INF
	for k: int in range(-6, 7):
		var turn: float = k * 0.11
		var cost: float = absf(turn) * 0.9
		for far: float in [3.0, 5.5, 8.0]:
			cost += minf(shape.trodden_distance(at.x - sin(yaw + turn) * far, at.z - cos(yaw + turn) * far), 3.0)
		if cost < least:
			least = cost
			best = turn
	if least > 4.5:
		return 0.0  # the way ends or forks away
	return clampf(best * 1.1, -deg_to_rad(way_turn_deg), deg_to_rad(way_turn_deg))


# --- Resting ------------------------------------------------------------------

func _glide_to_frame(delta: float) -> void:
	var wanted: bool = frame != null and (idle > frame_wait or frame_soon and idle > 0.3)
	var quick: float = 4.0 if frame_soon else 1.0
	_framed = move_toward(_framed, 1.0 if wanted else 0.0, delta * (0.22 * quick if wanted else 0.8))
	_glide = move_toward(_glide, quick if wanted else 0.0, delta * (0.35 * quick * quick if wanted else 4.0))
	if frame == null or not wanted:
		return
	var drift: float = deg_to_rad(frame_drift_deg) * sin(_seconds * 0.11)
	var share: float = 1.0 - exp(-0.9 * _glide * delta)
	yaw = lerp_angle(yaw, frame.yaw + drift, share)
	pitch = lerpf(pitch, frame.pitch + drift * 0.3, share)
