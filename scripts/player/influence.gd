class_name Influence
extends Node
## What drink, poppy and henbane do to the player. It owns these values; legs,
## camera, picture, aim and hearing read them. Effects come late, stay, and
## fade; water, bread and cold air help.

signal changed(kind: StringName, level: float)

## Seconds until a dose is felt fully, and until one full measure has faded.
@export var onset_seconds: float = 14.0
@export var fade_seconds: float = 150.0
## How far the legs drift aside when very drunk, share of the stick.
@export var most_drift: float = 0.55
@export var most_sway_deg: float = 4.5
@export var dullest_sound_hz: float = 1500.0

const KINDS: Array[StringName] = [&"drunk", &"numb", &"dream", &"ill"]
const SCREEN: Shader = preload("res://shaders/influence.gdshader")

## Each 0 = nothing, 1 = a lot, up to 1.6 = far too much.
var drunk: float = 0.0
## Poppy: no pain, slow and soft.
var numb: float = 0.0
## Henbane and nightshade: the picture lives.
var dream: float = 0.0
## Something bad was eaten.
var ill: float = 0.0

## Swallowed but not yet felt.
var _waiting: Dictionary = {}
var _time: float = 0.0
var _picture := ColorRect.new()
var _layer := CanvasLayer.new()
var _dull := AudioEffectLowPassFilter.new()
@onready var _player: Player = get_parent()
@onready var _rig: Node3D = _player.get_node("CameraRig")


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = SCREEN
	_picture.material = material
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.layer = 0
	_layer.visible = false
	_layer.add_child(_picture)
	add_child(_layer)


func _exit_tree() -> void:
	_hear(0.0)


## amount: 0.18 = a cup of wine.
func take(kind: StringName, amount: float) -> void:
	_waiting[kind] = float(_waiting.get(kind, 0.0)) + amount


## Water, bread, sleep: shortens everything that is still there.
func sober_up(amount: float) -> void:
	for kind: StringName in KINDS:
		set(kind, maxf(float(get(kind)) - amount, 0.0))
		_waiting[kind] = maxf(float(_waiting.get(kind, 0.0)) - amount, 0.0)


func total() -> float:
	return maxf(maxf(drunk, numb), maxf(dream, ill))


## For the walk of the figure, 0-1.
func unsteady() -> float:
	return clampf(smoothstep(0.15, 1.1, drunk) + numb * 0.35 + dream * 0.45 + ill * 0.5, 0.0, 1.0)


## Pushes the stick aside, so the way becomes a curve.
func drift() -> Vector2:
	var much: float = unsteady() * most_drift
	return Vector2(sin(_time * 0.83) + 0.6 * sin(_time * 1.91 + 1.0), 0.5 * sin(_time * 1.27 + 2.0)) * much * 0.7


## Trembling of aim and hands, radians.
func tremble() -> Vector2:
	var much: float = unsteady() * 0.05
	return Vector2(sin(_time * 1.9) + 0.5 * sin(_time * 4.7), sin(_time * 1.4 + 1.0) + 0.5 * sin(_time * 5.3)) * much


func _process(delta: float) -> void:
	_time += delta * lerpf(1.0, 0.6, clampf(numb, 0.0, 1.0))
	var cold_air: float = 1.0 + 1.0 * smoothstep(6.0, -4.0, Weather.temperature_at(_player.global_position.y))
	for kind: StringName in KINDS:
		var before: float = get(kind)
		var left: float = _waiting.get(kind, 0.0)
		var felt: float = minf(left, delta * maxf(left, 0.15) / onset_seconds * 2.0)
		_waiting[kind] = left - felt
		var now: float = clampf(before + felt - delta / fade_seconds * cold_air, 0.0, 1.6)
		set(kind, now)
		if floori(now * 4.0) != floori(before * 4.0):
			changed.emit(kind, now)
	var much: float = unsteady()
	var slow := Vector2(sin(_time * 0.61) + 0.4 * sin(_time * 1.37), 0.7 * sin(_time * 0.47 + 1.0))
	_rig.set("sway", slow * deg_to_rad(most_sway_deg) * much)
	_rig.set("sway_roll", sin(_time * 0.53 + 0.5) * deg_to_rad(most_sway_deg * 1.1) * much)
	_show()
	_hear(clampf(maxf(drunk * 0.6, maxf(numb, dream * 0.5)), 0.0, 1.0))


func _show() -> void:
	_layer.visible = total() > 0.03
	if not _layer.visible:
		return
	var material: ShaderMaterial = _picture.material
	material.set_shader_parameter(&"drunk", clampf(drunk, 0.0, 1.5))
	material.set_shader_parameter(&"numb", clampf(numb, 0.0, 1.5))
	material.set_shader_parameter(&"dream", clampf(dream, 0.0, 1.5))
	material.set_shader_parameter(&"ill", clampf(ill, 0.0, 1.5))
	material.set_shader_parameter(&"seconds", _time)


## The whole world sounds as if behind a door.
func _hear(much: float) -> void:
	var at: int = -1
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _dull:
			at = i
	if much < 0.03:
		if at >= 0:
			AudioServer.remove_bus_effect(0, at)
		return
	if at < 0:
		AudioServer.add_bus_effect(0, _dull, 0)
	_dull.cutoff_hz = 16000.0 * pow(dullest_sound_hz / 16000.0, much)


## What a drunken tongue makes of a sentence.
static func slur(text: String, much: float, luck: int = 7) -> String:
	if much < 0.2:
		return text
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text) + luck
	var result: String = ""
	for i: int in text.length():
		var c: String = text[i]
		var chance: float = rng.randf()
		if c == "s" and chance < much * 0.8 and not text.substr(i, 3) == "sch":
			result += "sch"
		elif c in "aeiouäöü" and chance < much * 0.22:
			result += c + c
		elif c in "tdkg" and chance < much * 0.25:
			result += ""
		elif c == " " and chance < (much - 0.5) * 0.22:
			result += " ... hg ... "
		else:
			result += c
	return result
