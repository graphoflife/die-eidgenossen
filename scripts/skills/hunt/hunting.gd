class_name Hunting
extends Archery
## The hunt: read the prints, feel the wind, sneak while the animal feeds and
## be still while it looks, one good shot. Whoever hits badly follows the
## trail to its end. At the animal one kneels down.

signal reached(stage: Stage)
## good: one animal taken home; false: lost, or gave up.
signal finished(good: bool)

enum Stage {TRACK, STALK, FOLLOW, THANKS, DONE}

@export var read_reach: float = 2.2
## From here on it is time to sneak, metres.
@export var near: float = 60.0
## The crossbow is heard so far while it is spanned, metres.
@export var span_noise: float = 13.0
@export var kneel_reach: float = 2.6
@export var thanks_seconds: float = 4.5
## A wounded animal is lost after so many seconds, or if one goes this far away.
@export var lost_seconds: float = 260.0
@export var lost_metres: float = 150.0

var field: HuntField
var stage: Stage = Stage.TRACK

var _told: Dictionary[StringName, bool] = {}
var _follow_for: float = 0.0
var _kneeling: float = 0.0
var _thanked: float = 0.0
var _reading: float = 0.0
var _hunt_hud := HuntHud.new()
var _next_line: float = 0.0


func _init() -> void:
	crossbow = true
	sighted_at = 25.0


func hints() -> Array:
	return [[&"interact", "read prints, test the wind"], [&"sneak", "sneak"], [&"use", "hold to span, then shoot"], [&"put_away", "end the hunt"]]


func _begin() -> void:
	how = BowWay.get_way(&"steady")
	super()
	_hunt_hud.quarry = field.quarry
	add_child(_hunt_hud)
	field.quarry.fled.connect(_on_fled)
	field.quarry.hit.connect(_on_hit)
	field.quarry.lies_still.connect(func(_at: Vector3) -> void: _told[&"lies"] = true)
	loosed.connect(_on_loosed)
	get_tree().create_timer(7.2).timeout.connect(_say_once.bind(&"hunt_wind"))


func _end() -> void:
	super()
	player.rooted = false
	player.facing = NAN
	player.speed_limit = INF
	motion.look_weight = 0.0
	if stage != Stage.DONE:
		finished.emit(false)
	field.end()


func holds_body() -> bool:
	return stage == Stage.THANKS or _reading > 0.0


func _work(delta: float) -> void:
	_next_line -= delta
	if stage == Stage.THANKS:
		_thank(delta)
		return
	if _reading > 0.0:
		_read(delta)
		return
	super(delta)
	if not Input.is_action_pressed(&"aim") and not held() and not _wound:
		# Whoever wants to run may run. Everybody will hear it.
		player.speed_limit = INF
	field.sense.noise = span_noise if held() and not _wound else 0.0
	match stage:
		Stage.TRACK, Stage.STALK: _seek()
		Stage.FOLLOW: _follow(delta)
	if stage != Stage.THANKS:
		_use_hands()


## A loaded crossbow is carried ready, but one can lower it and walk.
func _seek() -> void:
	var animal: Animal = field.quarry.nearest_to(player.global_position)
	if animal == null:
		return
	var far: float = animal.at.distance_to(player.global_position)
	if stage == Stage.TRACK and far < near:
		stage = Stage.STALK
		reached.emit(stage)
		_say_once(&"hunt_near")
	if stage == Stage.TRACK and _distance(field.wrong_way) < 1.5 and _distance(field.right_way) > 9.0:
		_say_once(&"hunt_wrong")


func _use_hands() -> void:
	var there: float = _distance(field.right_way) if stage != Stage.FOLLOW else _to_sign()
	var at_wrong: bool = stage == Stage.TRACK and _distance(field.wrong_way) < 1.2 and there > read_reach
	var can_read: bool = there < read_reach or at_wrong
	if can_read:
		Prompt.offer("Read the ground")
	if Input.is_action_just_pressed(&"interact") and _kneeling <= 0.0:
		if can_read:
			_reading = 2.6
			_told[&"nothing_here"] = at_wrong
		else:
			throw_grass()


func _distance(line: PackedVector2Array) -> float:
	var here := Vector2(player.global_position.x, player.global_position.z)
	var least: float = INF
	for i: int in line.size() - 1:
		least = minf(least, Geometry2D.get_closest_point_to_segment(here, line[i], line[i + 1]).distance_to(here))
	return least


func _to_sign() -> float:
	var least: float = INF
	for at: Vector3 in field.flight.signs:
		least = minf(least, at.distance_to(player.global_position))
	return least


## Down on one knee, eyes on the ground.
func _read(delta: float) -> void:
	_reading -= delta
	_kneel_pose(delta, _reading > 0.45)
	if _reading < 1.7 and _reading + delta >= 1.7:
		if _told.get(&"nothing_here", false):
			Lines.say("hunt_wrong")
		elif stage == Stage.FOLLOW:
			Prompt.tell(tr("Bent stalks and a few hairs. It went %s.") % _compass(_flight_way()), 3.4)
		else:
			_say_once(&"hunt_track")
			if _told.get(&"track_read", false):
				Prompt.tell(tr("%s. It went %s.") % [tr({&"hare": "Long soles, close together: a hare", &"chamois": "Two narrow points, spread apart: chamois"}[StringName(field.quarry.title)]), _compass(_trail_way())], 3.4)
			_told[&"track_read"] = true
	if _reading <= 0.0:
		_rise()


func _kneel_pose(delta: float, down: bool) -> void:
	_kneeling = move_toward(_kneeling, 1.0 if down else 0.0, delta * 2.6)
	visible = false
	hud.spread = -1.0
	rig.set("aim", 0.0)
	rig.set("extra_distance", -1.2 * smoothstep(0.0, 1.0, _kneeling))
	player.rooted = true
	motion.grips = []
	motion.grip_weight = Vector2.ZERO
	motion.act = &"kneel"
	motion.act_time = _kneeling
	motion.look_at = Vector2(0.0, -0.7)
	motion.look_weight = _kneeling


func _rise() -> void:
	_kneeling = 0.0
	_reading = 0.0
	motion.act = &""
	motion.look_weight = 0.0
	player.rooted = false
	rig.set("extra_distance", 0.0)


func _trail_way() -> Vector2:
	var here := Vector2(player.global_position.x, player.global_position.z)
	var best: int = 0
	var least: float = INF
	for i: int in field.right_way.size() - 1:
		var far: float = Geometry2D.get_closest_point_to_segment(here, field.right_way[i], field.right_way[i + 1]).distance_to(here)
		if far < least:
			least = far
			best = i
	return field.right_way[best + 1] - field.right_way[best]


func _flight_way() -> Vector2:
	var points: PackedVector3Array = field.quarry.trail
	var best: int = 0
	for i: int in points.size():
		if points[i].distance_to(player.global_position) < points[best].distance_to(player.global_position):
			best = i
	var way: Vector3 = points[mini(best + 5, points.size() - 1)] - points[maxi(best - 1, 0)]
	return Vector2(way.x, way.z)


static func _compass(way: Vector2) -> String:
	const NAMES: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return TranslationServer.translate("towards the " + NAMES[posmod(roundi(atan2(way.x, -way.y) / (TAU / 8.0)), 8)])


## A pinch of dry grass shows where the scent goes.
func throw_grass() -> void:
	var from: Vector3 = player.global_position + Vector3.UP * 1.5 - Basis(Vector3.UP, float(rig.get("yaw"))).z * 0.55
	var blades := CPUParticles3D.new()
	var blade := QuadMesh.new()
	blade.size = Vector2(0.016, 0.075)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.86, 0.78, 0.40)
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	blade.material = paint
	blades.mesh = blade
	blades.amount = 34
	blades.one_shot = true
	blades.explosiveness = 0.88
	blades.lifetime = 3.2
	blades.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	blades.emission_sphere_radius = 0.10
	blades.direction = Vector3.UP
	blades.spread = 32.0
	blades.initial_velocity_min = 0.5
	blades.initial_velocity_max = 1.2
	# It drifts with the wind and sinks slowly.
	blades.gravity = Vector3(Weather.wind.x * 0.55, -0.62, Weather.wind.y * 0.55)
	blades.angle_max = 360.0
	blades.angular_velocity_min = -260.0
	blades.angular_velocity_max = 260.0
	blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.get_parent().add_child(blades)
	blades.global_position = from
	blades.emitting = true
	blades.finished.connect(blades.queue_free)
	sound(&"lift_tall_grass", from, -8.0, 1.4)
	if _next_line <= 0.0:
		Prompt.tell(wind_words(), 2.6)


func wind_words() -> String:
	if Weather.wind.length() < field.sense.calm_wind:
		return "No wind. Your smell hangs around you."
	var look: Vector3 = -Basis(Vector3.UP, float(rig.get("yaw"))).z
	var along: float = Weather.wind.normalized().dot(Vector2(look.x, look.z))
	if along < -0.5:
		return "The wind blows in your face. Good."
	return "The wind is at your back and runs ahead of you." if along > 0.5 else "The wind comes from the side."


func _on_loosed(missile: Missile) -> void:
	missile.arrived.connect(func(what: Object, point: Vector3) -> void:
		if what is QuarryBody or field.quarry == null:
			return
		field.quarry.hear_shot(point)
		if stage == Stage.STALK:
			_say(&"hunt_miss"))


func _on_fled(cause: StringName) -> void:
	if stage == Stage.TRACK or stage == Stage.STALK:
		_say(StringName("hunt_" + cause))


func _on_hit(clean: bool) -> void:
	stage = Stage.FOLLOW
	_follow_for = 0.0
	reached.emit(stage)
	sound(&"fight_thud", field.quarry.struck.at, -4.0, 1.25)
	_say(&"hunt_clean" if clean else &"hunt_hurt")


func _follow(delta: float) -> void:
	_follow_for += delta
	var animal: Animal = field.quarry.struck
	var far: float = animal.at.distance_to(player.global_position)
	if _follow_for > lost_seconds or far > lost_metres:
		_say(&"hunt_lost")
		_finish(false)
		return
	if animal.state == Quarry.LIES and far < kneel_reach:
		Prompt.offer("Kneel down")
		if Input.is_action_just_pressed(&"interact"):
			stage = Stage.THANKS
			_thanked = 0.0
			reached.emit(stage)


## A quiet moment. Nobody cheers.
func _thank(delta: float) -> void:
	_thanked += delta
	var to: Vector3 = field.quarry.struck.at - player.global_position
	player.facing = atan2(-to.x, -to.z)
	_kneel_pose(delta, _thanked < thanks_seconds)
	if _thanked >= 1.0 and _thanked - delta < 1.0:
		_say(&"hunt_thanks")
	if _thanked > thanks_seconds + 0.5:
		_rise()
		player.facing = NAN
		_say(&"hunt_done")
		_finish(true)


func _finish(good: bool) -> void:
	stage = Stage.DONE
	finished.emit(good)
	player.put_away()


func _say(group: StringName) -> void:
	_next_line = 3.5
	Lines.say(String(group), 3.8)


func _say_once(group: StringName) -> void:
	if _told.has(group) or stage == Stage.DONE or is_queued_for_deletion():
		return
	_told[group] = true
	_say(group)
