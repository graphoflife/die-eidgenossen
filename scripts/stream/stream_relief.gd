class_name StreamRelief
extends Node
## The fine relief of the land below a flier: gullies, ribs and hollows between
## the measured heights. The graphics card paints the picture for the land ahead
## in strips; when it is there it fades in over the one before.

## Metres between two points of the picture = FarLand.near_side / pixels.
@export var pixels: int = 2048
## The next picture is asked for when the flier is so far from the middle of the last one, share of its side.
@export var renew_after: float = 0.16
@export var fade_seconds: float = 1.2
## The middle of the next picture lies where the flier will be then, seconds; at most a share of the side ahead.
@export var ahead_seconds: float = 9.0
@export var most_ahead: float = 0.30

## Pictures shown so far, for tests.
var shown: int = 0

var _far: FarLand
var _material: ShaderMaterial
var _side: float
## Middle of the picture in use, in the world.
var _middle := Vector2.ZERO
var _busy: bool = false
## Middle of the picture that is being painted, and how far zero has moved since.
var _next := Vector2.ZERO
var _moved := Vector2.ZERO


func _init(far: FarLand) -> void:
	_far = far
	_material = far.material()
	_side = far.near_side


func _exit_tree() -> void:
	LandRelief.softly = false


func follow(at: Vector3, velocity: Vector3) -> void:
	var here := Vector2(at.x, at.z)
	if _busy or here.distance_to(_middle) < _side * renew_after or DisplayServer.get_name() == "headless":
		return
	_renew(here + (Vector2(velocity.x, velocity.z) * ahead_seconds).limit_length(_side * most_ahead))


## Zero has moved: everything lies `by` further.
func shift(by: Vector2) -> void:
	_middle += by
	_material.set_shader_parameter(&"near_middle", _middle)
	_moved += by
	_material.set_shader_parameter(&"next_middle", _next + _moved)


func _renew(around: Vector2) -> void:
	_busy = true
	_next = around
	_moved = Vector2.ZERO
	LandRelief.softly = true
	var land: SwissLand = _far.land()
	var zero: Vector2 = _far.zero()
	var middle: Vector4 = SwissLand.frame(land.middle, land.corner, SwissLand.MIDDLE_STEP, zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, zero)
	LandRelief.paint(self, land, &"stream", false, Vector4(around.x - _side * 0.5, around.y - _side * 0.5, _side, _side), Vector2i(pixels, pixels),
			land.middle_heights, middle, SwissLand.MIDDLE_STEP, TrueShape.pattern_of(zero), _fade_in, wide)


func _fade_in(picture: Texture2D) -> void:
	if float(_material.get_shader_parameter(&"near_side")) < _side:
		# The place had none yet: without one below, this picture would fade in out of the dark.
		_material.set_shader_parameter(&"near_relief", picture)
		_material.set_shader_parameter(&"near_middle", _next + _moved)
	_material.set_shader_parameter(&"near_side", _side)
	_material.set_shader_parameter(&"next_relief", picture)
	_material.set_shader_parameter(&"next_middle", _next + _moved)
	var fade: Tween = create_tween()
	fade.tween_method(func(value: float) -> void: _material.set_shader_parameter(&"next_share", value), 0.0, 1.0, fade_seconds)
	await fade.finished
	_middle = _next + _moved
	_material.set_shader_parameter(&"near_relief", picture)
	_material.set_shader_parameter(&"near_middle", _middle)
	_material.set_shader_parameter(&"next_share", 0.0)
	shown += 1
	_busy = false
