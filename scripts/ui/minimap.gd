class_name Minimap
extends CanvasLayer
## Small round piece of the land around the player: heights, water, forest and ways
## of the place itself, in the colours of the big map. An arrow for the player, a
## fan of light for the view, a small N, and few signs. No list, no numbers, no
## enemies. It goes away by itself where it would only be in the way.

## Options.minimap
const ON: StringName = &"on"
const MOVING: StringName = &"moving"
const OFF: StringName = &"off"
const WAYS: Array[StringName] = [ON, MOVING, OFF]
## So long it stays after one has stopped, seconds.
const LINGERS: float = 2.5

## Tools take pictures of the land, not of the map on it. A test may ask for it.
static var in_tools: bool = false
## So much of the lower right corner the map takes, pixels from below; 0 while it is away.
static var takes: float = 0.0

@export var wide: float = 196.0
@export var from_edge := Vector2(44, 44)
## Half the width of the land that is seen, metres: on foot, between houses, and when
## one is quick.
@export var reach: float = 110.0
@export var town_reach: float = 80.0
@export var quick_reach: float = 260.0
## The disc by night, as a share of the day.
@export var night_light: float = 0.5
@export var fade_seconds: float = 0.35

var _sheet := ColorRect.new()
var _signs := Control.new()
var _north := MapSign.new(&"north")
var _arrow := MapSign.new(&"player")
var _flag := MapSign.new(&"marker")
var _paint := PlacePaint.new(true)
var _reach: float = 110.0
var _turned: float = 0.0
var _still: float = 0.0
var _player: Player


func _ready() -> void:
	layer = 9
	# Else it would stay on the picture while the game stands still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sheet.material = _paint.material
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.modulate.a = 0.0
	_sheet.visible = false
	_signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for one: Control in [_signs, _north, _arrow, _flag]:
		_sheet.add_child(one)
	add_child(_sheet)


func _process(delta: float) -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	var camera: Camera3D = get_viewport().get_camera_3d()
	var wanted: bool = _is_wanted(camera, delta)
	_sheet.modulate.a = move_toward(_sheet.modulate.a, 1.0 if wanted else 0.0, delta / fade_seconds)
	_sheet.visible = _sheet.modulate.a > 0.0 and _player != null and camera != null and not TerrainShape.is_loading
	takes = (_sheet.size.y + from_edge.y) * _sheet.modulate.a if _sheet.visible else 0.0
	if not _sheet.visible:
		return
	var shape: TerrainShape = PlacePaint.land_at(_player.global_position)
	if _paint.use(shape):
		_renew_signs()
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	if Marker.reached_from(at):
		Marker.take_away()
	_sheet.size = (Vector2.ONE * wide * Options.text_scale()).round()
	_sheet.position = get_viewport().get_visible_rect().size - _sheet.size - from_edge
	var usual: float = town_reach if shape.is_town() else reach
	_reach = lerpf(_reach, quick_reach if _speed() > 9.0 else usual, 1.0 - exp(-1.2 * delta))
	var looks: Vector3 = -camera.global_basis.z
	var view: float = atan2(looks.x, -looks.z)
	_turned = view if Options.minimap_turns else 0.0
	_paint.show(at, Vector2.ONE * _reach, _turned, view - _turned)
	_paint.material.set_shader_parameter(&"light", lerpf(night_light, 1.0, smoothstep(-8.0, 6.0, DayClock.sun_height())))
	_place_signs()


## For words that stand `above_edge` pixels over the lower edge on the right: how far they must go up to stand over the map.
static func lifts(above_edge: float, gap: float = 14.0) -> float:
	return maxf(takes + gap - above_edge, 0.0) if takes > 0.0 else 0.0


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## Walking freely with one's own view, outside, and nobody asks for the whole picture.
func _is_wanted(camera: Camera3D, delta: float) -> bool:
	if not (Options.remembers or in_tools) or _player == null or camera == null or Options.minimap == OFF or get_tree().paused or not Prompt.visible:
		return false
	_still = 0.0 if _speed() > 0.5 else _still + delta
	if Options.minimap == MOVING and _still > LINGERS:
		return false
	if Journey.is_busy() or Landscape.running() != null or DebugPanel.is_open or not _player.is_ancestor_of(camera):
		return false
	return not get_tree().get_nodes_in_group(RoomZone.GROUP).any(func(room: RoomZone) -> bool: return room.inside > 0.5)


## Where a point of the place lies on the small map, from its middle, 1 = the rim.
func to_disc(point: Vector2) -> Vector2:
	var off: Vector2 = (point - Vector2(_player.global_position.x, _player.global_position.z)) / _reach
	return off.rotated(-_turned)


func _renew_signs() -> void:
	for old: Node in _signs.get_children():
		_signs.remove_child(old)
		old.queue_free()
	for one: Array in _paint.signs:
		_signs.add_child(MapSign.new(one[0]))


func _place_signs() -> void:
	var r: float = _sheet.size.x * 0.5
	var middle := Vector2(r, r)
	for i: int in _paint.signs.size():
		var spot: Vector2 = to_disc(_paint.signs[i][1])
		var one := _signs.get_child(i) as MapSign
		one.visible = spot.length_squared() < 0.74
		if one.visible:
			one.position = middle + spot * r
	_north.position = middle + Vector2(0, -1).rotated(-_turned) * r * 0.965
	# The figure itself; the fan of light is the view.
	var ahead: Vector3 = -(_player.get_node(^"Body") as Node3D).global_basis.z
	_arrow.position = middle
	_arrow.rotation = atan2(ahead.x, -ahead.z) - _turned
	var marked: Vector2 = Marker.here()
	_flag.visible = marked != Vector2.INF
	if _flag.visible:
		# Farther away it waits at the rim, where one has to go.
		_flag.position = middle + to_disc(marked).limit_length(0.93) * r
