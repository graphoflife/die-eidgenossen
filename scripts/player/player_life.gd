class_name PlayerLife
extends Node
## What blows do to the player: five hearts that come back by themselves. At
## zero he falls, the picture goes dark, and he wakes at a quiet spot nearby.
## Nothing is lost.

signal struck(hit: Hit)
signal fell
signal woke

@export var hearts: float = 5.0
## Seconds without a blow until the hearts come back, and hearts per second then.
@export var rests: float = 6.0
@export var heals: float = 0.6
@export var stagger_seconds: float = 0.35
@export var push: float = 3.2
## Nobody is hit twice within this time, seconds.
@export var spared: float = 0.55
@export_group("Falling")
@export var lies_seconds: float = 2.2
@export var dark_seconds: float = 0.7
## He wakes at least so far from where he fell, if he has been there before, metres.
@export var wakes_from: float = 14.0

var left: float = 5.0

var _since: float = 100.0
var _down: float = -1.0
var _woken: bool = false
var _hit_time: float = 1.0
var _hit_side: int = 0
var _hud := SkillHud.new()
var _dark := ColorRect.new()
## Quiet places where he stood lately, newest last.
var _quiet: Array[Vector3] = []
var _next_note: float = 0.0

@onready var _player: Player = get_parent()
@onready var _figure: Figure = _player.get_node("Body")


func _ready() -> void:
	# After the skills have set the pose, before the figure moves.
	process_priority = -1
	left = hearts
	add_child(_hud)
	_hud.hearts_most = Vector2i(roundi(hearts), 0)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_dark.color = Color(0.02, 0.02, 0.03)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	_dark.visible = false
	layer.add_child(_dark)


func land_changed(by: Vector3) -> void:
	for i: int in _quiet.size():
		_quiet[i] += by


func is_down() -> bool:
	return _down >= 0.0


func take(hit: Hit) -> StringName:
	if is_down() or _since < spared and left < hearts:
		return Hit.MISSED
	var wielding := _player.skill as Wielding
	if wielding != null:
		var answer: StringName = wielding.defend(hit)
		if answer != &"flesh":
			return answer
	elif _player.moves.kind == Moves.Kind.ROLL:
		return Hit.MISSED
	_since = 0.0
	left -= hit.bite(&"flesh") * float(Levels.pick(&"fighting", 0.7, 1.0, 1.4))
	var way: Vector3 = (hit.way * Vector3(1, 0, 1)).normalized()
	var local: Vector3 = _figure.global_basis.inverse() * way
	_hit_side = 0 if absf(local.x) < 0.35 else (1 if local.x > 0.0 else 2)
	_hit_time = 0.0
	Rumble.hit(0.8)
	SkillSounds.play(_player, &"breath_out", _player.global_position + Vector3.UP * 1.6, 3.0, 0.95)
	if _player.other_way == null:
		_player.stagger(stagger_seconds, way * push)
	struck.emit(hit)
	if left <= 0.0:
		_fall(hit)
	return &"flesh"


func _fall(hit: Hit) -> void:
	left = 0.0
	_down = 0.0
	_woken = false
	_player.on_foot()
	_player.put_away()
	_player.moves.stop()
	_player.rooted = true
	_figure.knock_down(hit.way)
	fell.emit()


func _process(delta: float) -> void:
	_since += delta
	if _hit_time < 1.0:
		_hit_time += delta / stagger_seconds
		_figure.motion.act = &"hit" if _hit_time < 1.0 else &""
		_figure.motion.act_time = minf(_hit_time, 0.999)
		_figure.motion.act_side = _hit_side if _hit_time < 1.0 else -1
	if is_down():
		_lie(delta)
		return
	if _since > rests:
		left = minf(left + heals * delta, hearts)
	_hud.hearts = Vector2i(ceili(left), 0) if left < hearts else Vector2i(-1, -1)
	_next_note -= delta
	if _next_note <= 0.0 and _since > rests:
		_next_note = 3.0
		_remember()


func _lie(delta: float) -> void:
	_down += delta
	_hud.hearts = Vector2i(-1, -1)
	_dark.visible = true
	_dark.modulate.a = smoothstep(lies_seconds - dark_seconds, lies_seconds, _down) * (1.0 - smoothstep(lies_seconds + 0.5, lies_seconds + 0.5 + dark_seconds, _down))
	if _down > lies_seconds and not _woken:
		_woken = true
		_figure.blow.get_well()
		_player.rooted = false
		_player.put_at(_safe_spot())
		left = hearts
		_since = 100.0
		woke.emit()
	elif _down > lies_seconds + 0.5 + dark_seconds:
		_down = -1.0
		_dark.visible = false


func _remember() -> void:
	var at: Vector3 = _player.global_position
	if not _player.is_on_floor() or _player.other_way != null or not _player.is_physics_processing():
		return
	if TerrainShape.shared().water_level_at(at.x, at.z) > at.y + 0.1:
		return
	if _quiet.is_empty() or _quiet[-1].distance_to(at) > 5.0:
		_quiet.append(at)
		if _quiet.size() > 12:
			_quiet.remove_at(0)


func _safe_spot() -> Vector3:
	var here: Vector3 = _player.global_position
	for i: int in range(_quiet.size() - 1, -1, -1):
		var far: float = _quiet[i].distance_to(here)
		if far > wakes_from and far < 150.0:
			return _quiet[i] + Vector3.UP * 0.05
	return here
