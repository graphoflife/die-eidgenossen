extends SceneTree
## One-time helper: writes input actions, autoloads and shader globals into
## project.godot. The result is already saved, so it only needs to run again
## after a change in the tables below.

const AUTOLOADS: Dictionary = {
	"Quality": "*res://scripts/system/quality.gd",
	"WorldTime": "*res://scripts/system/world_time.gd",
	"Season": "*res://scripts/system/season.gd",
	"DayClock": "*res://scripts/weather/day_clock.gd",
	"Weather": "*res://scripts/weather/weather_system.gd",
	"Device": "*res://scripts/ui/input_device.gd",
	"Options": "*res://scripts/ui/options.gd",
	"Prompt": "*res://scripts/travel/prompt.gd",
	"Journey": "*res://scripts/travel/journey.gd",
	"Pause": "*res://scripts/ui/pause.gd",
	"MoodMusic": "*res://scripts/audio/mood_music.gd",
	"MixerGuard": "*res://scripts/audio/mixer_guard.gd",
}
const SHADER_GLOBALS: Dictionary = {
	"wind_vector": ["vec2", Vector2.ZERO], "wind_travel": ["vec2", Vector2.ZERO],
	"season": ["vec4", Vector4(1, 0, 0, 0)],
	"wetness": ["float", 0.0], "rain_amount": ["float", 0.0], "player_position": ["vec3", Vector3.ZERO],
	"sky_zenith": ["vec3", Vector3.ZERO], "sky_horizon": ["vec3", Vector3.ZERO], "sky_ambient": ["vec3", Vector3.ZERO],
	"sun_dir": ["vec3", Vector3.UP], "air_density": ["vec2", Vector2.ZERO], "sky_pastel": ["float", 0.0], "sky_pastel_light": ["float", 1.0], "sky_cover": ["vec4", Vector4.ZERO], "sky_fire": ["vec2", Vector2(0, 90)],
	"room_min": ["vec3", Vector3.ZERO], "room_max": ["vec3", Vector3.ZERO], "room_turn": ["vec2", Vector2(1, 0)],
	"snow_bands": ["sampler2D", ""], "mountain_heights": ["sampler2D", ""], "mountain_shadow": ["sampler2D", ""], "mountain_shadow_reach": ["float", 3584.0],
	"mountain_shadow_wide": ["sampler2D", ""], "mountain_shadow_wide_reach": ["float", 0.0], "climate_share": ["float", 1.0],
	"cloud_veil": ["sampler2D", ""], "cloud_height": ["float", 1466.0],
}
const KEYS: Dictionary = {
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"look_left": [], "look_right": [], "look_up": [], "look_down": [],
	"run": [KEY_SHIFT], "jump": [KEY_SPACE], "interact": [KEY_E], "debug_panel": [KEY_F1], "fly": [KEY_F2], "remind": [KEY_TAB], "pause": [KEY_ESCAPE],
	"sneak": [KEY_CTRL, KEY_C], "roll": [KEY_Q], "use": [], "aim": [], "put_away": [KEY_F],
	"rest": [KEY_X], "equip": [KEY_R], "map": [KEY_M], "lab_list": [KEY_T], "creative": [KEY_G], "whistle": [KEY_H], "names": [KEY_N], "peaks": [KEY_B],
	"closer": [KEY_PAGEUP], "wider": [KEY_PAGEDOWN],
	"light_next": [KEY_PERIOD], "light_previous": [KEY_COMMA],
}
const AXES: Dictionary = {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"use": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "aim": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"closer": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "wider": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const BUTTONS: Dictionary = {"run": JOY_BUTTON_LEFT_STICK, "jump": JOY_BUTTON_A, "interact": JOY_BUTTON_X, "map": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START,
	"sneak": JOY_BUTTON_RIGHT_STICK, "roll": JOY_BUTTON_B, "put_away": JOY_BUTTON_Y,
	"rest": JOY_BUTTON_DPAD_DOWN, "whistle": JOY_BUTTON_DPAD_UP, "names": JOY_BUTTON_DPAD_DOWN, "peaks": JOY_BUTTON_DPAD_UP, "fly": JOY_BUTTON_DPAD_RIGHT, "remind": JOY_BUTTON_DPAD_LEFT,
	"equip": JOY_BUTTON_LEFT_SHOULDER, "lab_list": JOY_BUTTON_RIGHT_SHOULDER, "creative": JOY_BUTTON_RIGHT_SHOULDER, "closer": JOY_BUTTON_RIGHT_SHOULDER, "wider": JOY_BUTTON_LEFT_SHOULDER,
	"light_next": JOY_BUTTON_DPAD_RIGHT, "light_previous": JOY_BUTTON_DPAD_LEFT}
const MOUSE: Dictionary = {"use": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT}
const SETTINGS: Dictionary = {
	"physics/3d/physics_engine": "Jolt Physics",
	"physics/common/physics_interpolation": true,
	"rendering/anti_aliasing/quality/screen_space_aa": 2,
	"rendering/lights_and_shadows/directional_shadow/size": 3072,
	"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality": 1,
	"rendering/environment/ssao/quality": 0,
	"rendering/environment/volumetric_fog/volume_size": 80,
	"rendering/environment/volumetric_fog/volume_depth": 64,
	"application/boot_splash/image": "res://assets/title/dawn.png",
	"application/boot_splash/bg_color": Color(0.45, 0.58, 0.55),
	"application/boot_splash/stretch_mode": 4,
	"display/window/stretch/mode": "canvas_items",
	"display/window/stretch/aspect": "expand",
}


func _initialize() -> void:
	for id: String in AUTOLOADS:
		ProjectSettings.set_setting("autoload/" + id, AUTOLOADS[id])
	for id: String in SHADER_GLOBALS:
		ProjectSettings.set_setting("shader_globals/" + id, {"type": SHADER_GLOBALS[id][0], "value": SHADER_GLOBALS[id][1]})
	for path: String in SETTINGS:
		ProjectSettings.set_setting(path, SETTINGS[path])
	for action: String in KEYS:
		var events: Array[InputEvent] = []
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			events.append(event)
		if AXES.has(action):
			var motion := InputEventJoypadMotion.new()
			motion.axis = AXES[action][0]
			motion.axis_value = AXES[action][1]
			events.append(motion)
		if MOUSE.has(action):
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE[action]
			events.append(click)
		if BUTTONS.has(action):
			var button := InputEventJoypadButton.new()
			button.button_index = BUTTONS[action]
			events.append(button)
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": events})
	print("save: ", error_string(ProjectSettings.save()))
	quit()
