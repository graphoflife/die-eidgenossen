extends Node
## Open in a real window. Whoever flies as high as the clouds stand must see the far ones too:
## compares the picture of the game with one that takes far more steps along each ray.

## Of 96 x 54 looks so many may miss a cloud.
@export var lost_most: int = 80

var _failures: int = 0
var _effect: CloudEffect
var _eye: Camera3D

func _ready() -> void:
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Weather.auto_change = false
	DayClock.running = false
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	WorldTime.use(2025)
	OpenShape.choose(Vector2(660000, 190000))
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(5.0).timeout
	Weather.jump_to(&"clear")
	_eye = Camera3D.new()
	_eye.far = 400000.0
	_eye.fov = 75.0
	get_tree().root.add_child(_eye)
	_eye.make_current()
	await get_tree().create_timer(1.0).timeout
	var clouds := get_tree().root.find_children("Clouds", "Clouds", true, false)[0] as Clouds
	_effect = clouds.get("_effect")
	Quality.values = Quality.values.duplicate()
	var usual: Variant = Quality.values.cloud_steps
	for state: StringName in [&"clear", &"broken_layers", &"overcast", &"thick_fog"]:
		Weather.jump_to(state)
		for high: float in [2000.0, 2600.0, 3600.0]:
			_eye.global_position = Vector3(0, high, 0)
			_eye.rotation = Vector3(0.0, 0.4, 0)
			var got: Array[Image] = []
			for steps: Variant in [usual, 600]:
				Quality.values.cloud_steps = steps
				for i: int in 25:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				got.append(_veil())
			var gone: int = 0
			var much: int = 0
			for y: int in 54:
				for x: int in 96:
					much += int(got[1].get_pixel(x, y).r > 0.5)
					gone += int(got[1].get_pixel(x, y).r - got[0].get_pixel(x, y).r > 0.35)
			_check("%s, %d m" % [state, high], gone <= lost_most, "%d of %d looks lost" % [gone, much])
	print("cloud reach test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)

func _check(what: String, good: bool, seen: String) -> void:
	_failures += int(not good)
	print("%s  %s  (%s)" % ["ok  " if good else "FAIL", what, seen])


func _veil() -> Image:
	var size: Vector2i = _effect.get("_veil_size")
	var made := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGH, RenderingServer.get_rendering_device().texture_get_data(_effect.get("_veil"), 0))
	made.resize(96, 54, Image.INTERPOLATE_NEAREST)
	return made
