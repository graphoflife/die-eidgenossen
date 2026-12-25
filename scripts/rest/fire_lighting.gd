class_name FireLighting
extends Skill
## Lighting a fire with steel, flint and tinder: a few calm strokes until the
## tinder glows, then blow, not too weak and not too strong, until it flames.

enum Step {STRIKE, BLOW, DONE}

@export var stroke_seconds: float = 0.62
## Chance of the first stroke in dry weather; every further stroke adds some.
@export var first_chance: float = 0.30
@export var chance_more: float = 0.22
## How quickly the glow rises while blowing and falls without.
@export var glow_rise: float = 0.42
@export var glow_fall: float = 0.17
## Glow that lets the tinder catch, and seconds it needs there.
@export var good_glow := Vector2(0.45, 0.80)
@export var catch_seconds: float = 2.6

var fire: CampFire
var step: Step = Step.STRIKE
var glow: float = 0.0
var caught: float = 0.0
var strokes: int = 0

var _time: float = 0.0
var _down: float = 0.0
var _stroke: float = 10.0
var _steel: Node3D
var _flint: Node3D
var _spark := OmniLight3D.new()
var _ember := MeshInstance3D.new()
var _ember_paint := StandardMaterial3D.new()


func _init(at: CampFire) -> void:
	fire = at


func _begin() -> void:
	var iron := MeshSketch.new()
	iron.box(Vector3(0, 0.0, -0.012), Vector3(0.007, 0.085, 0.020), Tools.IRON)
	_steel = Tools.assemble(iron, null, Tools.IRON, 0.4)
	var stone := MeshSketch.new()
	stone.box(Vector3(0, 0.0, -0.01), Vector3(0.022, 0.055, 0.034), Color(0.10, 0.095, 0.090, 1.0), Basis(Vector3.UP, 0.4))
	_flint = Tools.assemble(null, stone)
	for part: Node3D in [_steel, _flint]:
		part.top_level = true
		add_child(part)
	_spark.light_color = Color(1.0, 0.62, 0.30)
	_spark.omni_range = 2.2
	_spark.light_energy = 0.0
	_spark.top_level = true
	add_child(_spark)
	_ember.top_level = true
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.03
	ball.radial_segments = 8
	ball.rings = 4
	_ember.mesh = ball
	_ember_paint.albedo_color = Color(0.05, 0.02, 0.01)
	_ember_paint.emission_enabled = true
	_ember_paint.emission = Color(1.0, 0.30, 0.06)
	_ember.material_override = _ember_paint
	add_child(_ember)


func hints() -> Array:
	return [[&"use", "strike the steel"], [&"put_away", "leave it"]]


func holds_body() -> bool:
	return true


func _work(delta: float) -> void:
	_time += delta
	_stroke += delta
	var to: Vector3 = fire.global_position - player.global_position
	player.facing = atan2(-to.x, -to.z)
	player.rooted = true
	_down = move_toward(_down, 0.0 if step == Step.DONE else 1.0, delta * 2.2)
	motion.act = &"kneel" if _down > 0.0 else &""
	motion.act_time = 0.0  # both hands are busy: no picking
	motion.look_at = Vector2(0, -0.7)
	motion.look_weight = 1.0
	rig.set("extra_distance", -0.9 * smoothstep(0.0, 1.0, _down))
	hud.bar = -1.0
	match step:
		Step.STRIKE:
			if pressed() and _stroke > stroke_seconds and _down > 0.8:
				_stroke = 0.0
				strokes += 1
		Step.BLOW:
			_blow(delta)
		Step.DONE:
			if _down <= 0.0:
				player.put_away()
				return
	if step == Step.STRIKE and _stroke < stroke_seconds and _stroke + delta >= stroke_seconds * 0.45 and _stroke - delta < stroke_seconds * 0.45:
		_sparks_fly()
	_show(delta)


func dampness() -> float:
	return clampf(Weather.wetness * 0.6 + Weather.rainfall_at(fire.global_position.y), 0.0, 1.0)


func _sparks_fly() -> void:
	if _spark.light_energy > 1.0:
		return
	_spark.light_energy = 3.0
	sound(&"anvil", _steel.global_position, -20.0, 2.6)
	var chance: float = (first_chance + chance_more * (strokes - 1)) * (1.0 - 0.7 * dampness())
	if randf() < chance:
		step = Step.BLOW
		glow = 0.40
		caught = 0.0
		Prompt.tell("It glows", 3.0)
		Prompt.hints([[&"use", "hold to blow, gently"]], 4.0)
	elif strokes == 3 and dampness() > 0.4:
		Lines.say("fire_wet")


func _blow(delta: float) -> void:
	var blows: bool = held()
	glow += delta * (glow_rise if blows else -glow_fall)
	if blows and fposmod(_time, 1.1) < delta:
		sound(&"breath_out", player.global_position + Vector3.UP, -8.0, 0.9)
	hud.bar = glow
	hud.good = good_glow
	if glow > good_glow.x and glow < good_glow.y:
		caught += delta / catch_seconds * (1.0 - 0.6 * dampness())
	if glow > 1.0:
		# Blown apart: a part of the work is lost, not all of it.
		glow = 0.30
		caught *= 0.5
		Prompt.tell("Too strong, the tinder flies away", 1.6)
	elif glow <= 0.0:
		step = Step.STRIKE
		strokes = 1
		Prompt.tell("Gone out", 1.6)
		Prompt.hints([[&"use", "strike again"]], 3.0)
	elif caught >= 1.0:
		step = Step.DONE
		fire.catch_fire()
		Lines.say("fire_lit", 2.6)


func _show(delta: float) -> void:
	_spark.light_energy = maxf(_spark.light_energy - delta * 14.0, 0.0)
	_ember.global_position = fire.global_position + Vector3(0, 0.12, 0)
	_ember.visible = step == Step.BLOW
	_ember_paint.emission_energy_multiplier = 6.0 * glow
	var share: float = smoothstep(0.5, 1.0, _down) * (1.0 if step == Step.STRIKE else 0.0)
	var beat: float = clampf(_stroke / stroke_seconds, 0.0, 1.0)
	var swing: float = sin(PI * beat) if beat < 1.0 else 0.0
	var flint: Transform3D = Skill.pointing(Vector3(-0.055, 0.44, -0.46), Vector3(0.5, 0.75, -0.2), Vector3.FORWARD)
	var steel: Transform3D = Skill.pointing(Vector3(0.075, 0.53 - 0.11 * sin(TAU * beat * 0.5 + PI * 0.5) * swing - 0.06 * swing, -0.45), Vector3(-0.25, 0.9, -0.2), Vector3.FORWARD)
	motion.grips = [flint, steel]
	motion.grip_weight = Vector2.ONE * share
	_steel.visible = share > 0.4
	_flint.visible = share > 0.4
	_steel.global_transform = out(steel)
	_flint.global_transform = out(flint)
	if _spark.light_energy > 0.5:
		_spark.global_position = _flint.global_position


func _end() -> void:
	rig.set("extra_distance", 0.0)
	motion.act = &""
