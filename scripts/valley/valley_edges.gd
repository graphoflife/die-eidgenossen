class_name ValleyEdges
extends CanvasLayer
## Whoever gets over the edge of the valley: a dark blink, and one stands at the last safe place.
## That holds for the land outside the walls and for the road behind the rockfall, if one came
## down to it over the walls; through the passage it is open. Up on the rockfall the stones roll
## away under the feet, back towards the valley. On the walls one may stand and look out.

@export var fallen_below: float = -45.0     ## metres under the square
@export var dark_seconds: float = 0.35
@export var remember_every: float = 0.8
## A safe place is level so far around, metres, and nowhere deeper than this.
@export var safe_around: float = 6.0
@export var safe_drop: float = 3.0

## Loose stones: push towards the valley and upwards, metres per second, and so often.
@export var roll_push := Vector2(6.5, 1.0)
@export var roll_every: float = 0.45

const KEPT: int = 6

@onready var _player: Player = get_node("../Player")
var _dark := ColorRect.new()
var _safe: Array[Vector3] = []
var _next: float = 0.0
var _busy: bool = false
var _shape: ValleyShape
var _roll: float = 0.0
var _stones: AudioStreamPlayer3D
## Reached the west over the walls, not through the passage.
var _came_over: bool = false


func _ready() -> void:
	layer = 45
	_shape = TerrainShape.shared() as ValleyShape
	_dark.color = Color(0.02, 0.02, 0.03)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	_dark.visible = false
	add_child(_dark)
	_stones = Sounds.player_3d(self, &"land_gravel_1", 2.0, 6.0)


func _physics_process(delta: float) -> void:
	if _busy:
		return
	var at: Vector3 = _player.global_position
	# Only the valley itself clears this, not the far mouth of the passage: one can also come down there.
	if at.x > ValleyPlan.point("rock_face").x + 8.0:
		_came_over = false
	elif at.y > ValleyShape.LEVEL + ValleyShape.BELOW_CREST:
		_came_over = true
	var behind: bool = _shape.is_behind_rockfall(at)
	if at.y < ValleyShape.LEVEL + fallen_below or (_came_over if behind else _shape.is_outside(at)):
		_bring_back()
		return
	_roll -= delta
	if _roll <= 0.0 and _player.is_on_floor() and _shape.is_loose(at):
		_roll = roll_every
		_stones.stream = Sounds.pick(&"land_gravel")
		_stones.global_position = at
		_stones.play()
		_player.stagger(roll_every, Vector3(roll_push.x, roll_push.y, 0.0))
	_next -= delta
	if _next <= 0.0:
		_next = remember_every
		# Not in the west beyond the rockfall either, or one would be brought back there again and again.
		if not _came_over and _is_safe(at):
			_safe.append(_player.global_position)
			if _safe.size() > KEPT:
				_safe.remove_at(0)


func _is_safe(at: Vector3) -> bool:
	var land: TerrainShape = _shape
	if absf(at.y - land.height_at(at.x, at.z)) > 1.0 or land.is_wet(at.x, at.z, 0.3):
		return false
	for i: int in 8:
		var spot: Vector2 = Vector2(at.x, at.z) + Vector2.from_angle(i * TAU / 8.0) * safe_around
		if land.height_at(spot.x, spot.y) < at.y - safe_drop:
			return false
	return true


func _bring_back() -> void:
	_busy = true
	_dark.visible = true
	await create_tween().tween_property(_dark, ^"modulate:a", 1.0, dark_seconds).finished
	var back: Vector3 = TerrainShape.shared().on_ground(ValleyPlan.point("well") + Vector2(-10, 4))
	if not _safe.is_empty():
		back = _safe[-1]
	_came_over = false
	_player.put_at(back + Vector3.UP * 0.05)
	await create_tween().tween_property(_dark, ^"modulate:a", 0.0, dark_seconds * 1.6).finished
	_dark.visible = false
	_busy = false
