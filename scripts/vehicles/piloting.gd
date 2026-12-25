class_name Piloting
extends Driving
## The player in an aeroplane or helicopter. On the ground forward is gas; in the air
## forward is down and back is up. Interact in the air: out, with the parachute.

var craft: Aircraft

var _height_follow: float = 9.0


func _init(of: Aircraft) -> void:
	super(of)
	craft = of


func _begin() -> void:
	super()
	_height_follow = float(rig.get("follow_height"))
	_hud.more = func() -> String:
		return "%d m" % roundi(craft.above()) if what.flying else ""


func _end() -> void:
	super()
	rig.set("follow_height", _height_follow)
	rig.set("roll", 0.0)


func _ask() -> void:
	var push: Vector2 = stick()
	var pad: bool = Device.kind == Device.Kind.PAD
	var pulls: float = Input.get_action_strength(&"use") if pad else 0.0
	var brakes: float = Input.get_action_strength(&"aim") if pad else 0.0
	what.steer = clampf(push.x * 1.1, -1.0, 1.0)
	what.full = Input.is_action_pressed(&"run") or pulls > 0.5 and not craft is Helicopter
	what.gas = maxf(maxf(push.y, 0.0), 1.0 if what.full else pulls)
	what.brake = maxf(maxf(-push.y, 0.0), brakes)
	craft.nose = push.y
	craft.more = what.full
	craft.lift = maxf(Input.get_action_strength(&"jump"), pulls) - maxf(Input.get_action_strength(&"sneak"), brakes)
	craft.less = Input.is_action_pressed(&"sneak") or brakes > 0.3
	if Input.is_action_just_pressed(&"roll") and what.has_method(&"trick"):
		what.call("trick", signf(push.x) if absf(push.x) > 0.15 else 1.0)


func _leave() -> void:
	if not what.flying:
		super()
		return
	var goes: Vector3 = what.velocity * 0.6
	did.emit(&"jumped")
	craft.let_go()
	player.on_foot()
	player.velocity = goes
	player.global_position = what.global_position + Vector3.UP * 0.4
	player.go_by(WingSuit.new(WingSuit.Kind.GLIDE, WingSuit.State.HANGS))


func _look(delta: float) -> void:
	if not what.flying:
		rig.set("roll", lerpf(float(rig.get("roll")), 0.0, 1.0 - exp(-3.0 * delta)))
		super(delta)
		return
	var pace: float = what.velocity.length()
	var fast: float = smoothstep(18.0, what.fastest, pace)
	var soft: float = 1.0 - exp(-3.0 * delta)
	rig.set("extra_distance", lerpf(float(rig.get("extra_distance")), what.camera_far + 1.4 - 1.2 * fast, soft))
	rig.set("lower", lerpf(float(rig.get("lower")), what.camera_low, soft))
	rig.set("rush", 20.0 * fast)
	rig.set("follow_speed", _rig_follow + pace * 2.2)
	rig.set("follow_height", _height_follow + pace * 2.2)
	rig.set("roll", lerpf(float(rig.get("roll")), craft.bank * 0.30, soft))
	lead_camera(delta, what.heading(), craft.eye_pitch(), 1.0)
