class_name Piloting
extends Driving
## The player in an aeroplane or helicopter. On the ground forward is gas; in the air
## forward is down and back is up. Interact in the air: out, with the parachute.

var craft: Aircraft
var game: WayGame

## So much of the lean of the craft the view leans too.
@export var view_leans: float = 0.12
## So far the hand has to turn the view before that takes the controls, radians.
@export var view_takes: float = 0.02
## After looking around the view has so long to go back before the mouse may fly again, seconds.
@export var view_returns: float = 1.6

## F: it flies on as it goes and only the keys steer, while the hand turns the view as it likes.
var looks_freely: bool = false
var _returns_for: float = 0.0

var _height_follow: float = 9.0
var _view_went: float = 0.0
var _by_hand: float = 0.0


func _init(of: Aircraft) -> void:
	super(of)
	craft = of


func _begin() -> void:
	super()
	Journey.stream.prepare()
	add_child(PlaceNames.new())
	game = WayGame.new(craft)
	add_child(game)
	_by_hand = float(rig.get("by_hand"))
	_height_follow = float(rig.get("follow_height"))
	_hud.more = func() -> String:
		return SpeedHud.over_sea(craft.global_position.y) if what.flying else ""


func is_flying() -> bool:
	return craft.flying


func room_needed() -> float:
	return craft.stands_on


func craft_around() -> Aircraft:
	return craft


## In the air it goes on as well.
func is_steady() -> bool:
	return state == State.DRIVES


func _end() -> void:
	super()
	rig.set("follow_height", _height_follow)
	rig.set("roll", 0.0)


## Whoever was touched last flies: keys at once, the mouse after a few pixels. Never both.
func _mouse_or_keys(push: Vector2) -> void:
	# Mouse and right stick alike: the camera knows how far the hand has turned the view.
	var by_hand: float = rig.get("by_hand")
	_view_went += by_hand - _by_hand
	_by_hand = by_hand
	if looks_freely or _returns_for > 0.0 or not craft.flies_by_mouse() or not what.flying or push.length() > 0.15:
		craft.aims = false
		_view_went = 0.0
	elif _view_went > view_takes:
		craft.aims = true
	_view_went *= 0.9
	if craft.aims:
		craft.aim(float(rig.get("yaw")), float(rig.get("pitch")))


func _choose_view() -> void:
	_returns_for = maxf(_returns_for - get_physics_process_delta_time(), 0.0)
	if looks_freely and not what.flying:
		looks_freely = false
	elif what.flying and Input.is_action_just_pressed(&"put_away"):
		looks_freely = not looks_freely
		_returns_for = 0.0 if looks_freely else view_returns
		Prompt.tell("Look around freely: it flies straight on" if looks_freely else "The view flies along again", 2.2)


func _ask() -> void:
	shape = TerrainShape.shared()
	var push: Vector2 = stick()
	var pad: bool = Device.kind == Device.Kind.PAD
	var pulls: float = Input.get_action_strength(&"use") if pad else 0.0
	var brakes: float = Input.get_action_strength(&"aim") if pad else 0.0
	what.steer = clampf(push.x * 1.1, -1.0, 1.0)
	what.full = Input.is_action_pressed(&"run") or pulls > 0.5 and not craft is Helicopter
	what.gas = maxf(maxf(push.y, 0.0), 1.0 if what.full else pulls)
	what.brake = maxf(maxf(-push.y, 0.0), brakes)
	craft.nose = push.y
	_choose_view()
	_mouse_or_keys(push)
	craft.more = what.full
	craft.lift = maxf(Input.get_action_strength(&"jump"), pulls) - maxf(Input.get_action_strength(&"sneak"), brakes)
	craft.less = Input.is_action_pressed(&"sneak") or brakes > 0.3
	if Input.is_action_just_pressed(&"roll") and what.has_method(&"trick"):
		what.call("trick", signf(what.steer) if absf(what.steer) > 0.15 else 1.0)


func _leave() -> void:
	if not what.flying:
		super()
		return
	# Its speed goes along, as far as a body bears it; the air takes it, see WingSuit.
	var goes: Vector3 = what.velocity.limit_length(craft.flings_most) + Vector3.UP * craft.throws_up
	var falls: bool = craft.above() > craft.falls_from
	did.emit(&"jumped")
	craft.let_go()
	player.on_foot()
	player.velocity = goes
	player.global_position = what.global_position + Vector3.UP * 0.4
	player.go_by(WingSuit.new(WingSuit.Kind.GLIDE, WingSuit.State.FALLS if falls else WingSuit.State.HANGS))


func _look(delta: float) -> void:
	if not what.flying:
		ease_camera(delta, &"roll", 0.0, 3.0)
		super(delta)
		return
	var pace: float = what.velocity.length()
	var fast: float = craft.rush_at(pace)
	ease_camera(delta, &"extra_distance", what.camera_far + 1.4 - 1.2 * fast, 3.0)
	ease_camera(delta, &"lower", what.camera_low, 3.0)
	rig.set("rush", craft.view_widens * fast)
	rig.set("follow_speed", _rig_follow + pace * 2.2)
	rig.set("follow_height", _height_follow + pace * 2.2)
	ease_camera(delta, &"roll", craft.bank * view_leans, 3.0)
	if not craft.aims and not looks_freely:
		lead_camera(delta, what.heading(), craft.eye_pitch(), 1.0)
