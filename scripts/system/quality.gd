extends Node
## Autoload "Quality". Low, medium, high or very high graphics; remembers the choice.
## Only the last one draws every pixel of the screen; the others draw fewer and sharpen:
## sharpness 0 = most, 2 = none. Much of it makes grass and roof edges flicker while running.
## Other systems listen to `changed` and take the values they need.

signal changed

const SETTINGS_FILE: String = "user://settings.cfg"
const LEVELS: Dictionary = {
	&"low": {render_scale = 0.67, sharpness = 0.2, shadow_size = 2048, shafts = false, ssao = false, beams = false, cloud_steps = 44, cloud_stride = 1.7, cloud_pixel = 3,
		grass_share = 0.45, grass_reach = 45.0, tree_detail = 45.0},
	&"medium": {render_scale = 0.8, sharpness = 0.2, shadow_size = 2048, shafts = true, ssao = false, beams = true, cloud_steps = 64, cloud_stride = 1.25, cloud_pixel = 2,
		grass_share = 0.7, grass_reach = 60.0, tree_detail = 65.0},
	&"high": {render_scale = 0.8, sharpness = 1.0, shadow_size = 3072, shafts = true, ssao = false, beams = true, cloud_steps = 72, cloud_stride = 1.0, cloud_pixel = 2,
		grass_share = 1.0, grass_reach = 70.0, tree_detail = 85.0},
	&"very_high": {render_scale = 1.0, sharpness = 1.0, shadow_size = 3072, shafts = true, ssao = true, beams = true, cloud_steps = 88, cloud_stride = 0.8, cloud_pixel = 2,
		grass_share = 1.0, grass_reach = 70.0, tree_detail = 85.0},
}

var level: StringName = &"high"
var values: Dictionary = LEVELS[&"high"]


func _ready() -> void:
	var file := ConfigFile.new()
	file.load(SETTINGS_FILE)
	var weak: bool = RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var stored: StringName = file.get_value("graphics", "quality", &"medium" if weak else &"high")
	use(stored if LEVELS.has(stored) else &"high")


## Switch without remembering it, for tools.
func use(id: StringName) -> void:
	level = id
	values = LEVELS[id]
	var view: Viewport = get_tree().root
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if values.render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = values.render_scale
	view.fsr_sharpness = values.sharpness
	RenderingServer.directional_shadow_atlas_set_size(values.shadow_size, true)
	changed.emit()


## Switch and remember it for the next start.
func choose(id: StringName) -> void:
	use(id)
	var file := ConfigFile.new()
	file.load(SETTINGS_FILE)
	file.set_value("graphics", "quality", id)
	file.save(SETTINGS_FILE)
