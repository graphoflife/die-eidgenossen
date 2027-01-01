class_name Clouds
extends Node
## The clouds that stand in space: heaps, broken layers and the closed cover of grey days. They keep
## their height above the sea and their place over the land, only the wind carries them; one flies
## between, through and above them. SkyController says each picture how they look (follow());
## CloudEffect draws them. Without a graphics card only the places are known.

## Whoever walks is not swallowed by a heap: it opens around him, kilometres.
@export var clearing: float = 0.55
## Between these heights above the ground walking becomes flying, metres.
@export var walks_below: float = 25.0
@export var flies_above: float = 120.0
## Seconds until the clouds have closed or opened around somebody.
@export var clearing_seconds: float = 2.5
## What the land throws back at the bellies: meadows (spring, summer, autumn, winter) and snow.
@export var meadow_light: Array[Color] = [Color(0.17, 0.25, 0.08), Color(0.17, 0.25, 0.07), Color(0.27, 0.22, 0.09), Color(0.20, 0.18, 0.12)]
@export var snow_light := Color(0.60, 0.66, 0.74)
## The land lies about this much below the bases of the heaps, metres.
@export var land_below: float = 1050.0
## The closed cover hangs this much above the bases of the heaps and is so thick, kilometres. Also in clouds_march.glsl.
const COVER_UP: float = 0.35
const COVER_THICK: float = 1.05
## The rest of cloud_data.glslinc from sun_dir on, in its order: a direction or colour and the number behind it.
const LOOK: Array[Array] = [[&"sun_dir", &"night"], [&"moon_dir", &"sky_pastel"], [&"sky_zenith", &"sky_pastel_light"], [&"sky_horizon", &"share"],
	[&"glow_color", &"heap_cover"], [&"cloud_light", &"layered"], [&"cloud_shadow", &"closed"], [&"cover_light", &"scraps"], [&"cover_dark", &"clearing"],
	[&"ground_light", &"night"]]

## Swiss kilometres of the point zero of the scene, x = east, y = -north.
var zero := Vector2.ZERO
## Kilometres that the wind has carried the clouds.
var drift := Vector2.ZERO

var _shape: TerrainShape = TerrainShape.shared()
var _floor: CloudFloor
var _effect: CloudEffect
var _veil: Texture2DRD
var _clearing: float = -1.0

static var _no_veil: ImageTexture


func build_ahead() -> void:
	_floor = CloudFloor.shared(_shape)


func _ready() -> void:
	Ahead.finish(self)
	stand_on(_shape)
	if _no_veil == null:
		_no_veil = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGF))
	LastingPicture.give(&"cloud_veil", _no_veil)
	if RenderingServer.get_rendering_device() == null:
		return
	_effect = CloudEffect.new()
	_effect.pictures = [CloudMap.shared(), CloudBillows.shared(), NoiseTextures.soft(), CloudCells.shared(), _floor.texture]
	_effect.main_target = RenderingServer.viewport_get_render_target(get_tree().root.get_viewport_rid())
	_effect.give_veil = _give_veil
	var compositor := Compositor.new()
	compositor.compositor_effects = [_effect]
	(get_node(^"../WorldEnvironment") as WorldEnvironment).compositor = compositor
	Quality.changed.connect(_apply_quality)
	_apply_quality()


func _exit_tree() -> void:
	if _effect != null:
		_effect.enabled = false
	# The next place may have given its own already.
	if _veil != null and LastingPicture.shows(&"cloud_veil", _veil):
		LastingPicture.give(&"cloud_veil", _no_veil)


## The land has another point zero from now on.
func stand_on(shape: TerrainShape) -> void:
	_shape = shape
	zero = Vector2((shape as TrueShape).zero.x, -(shape as TrueShape).zero.y) * 0.001 if shape is TrueShape else Vector2.ZERO


## From a place in the scene in kilometres to its place among the clouds: this much less.
func travel() -> Vector2:
	return drift - zero


## Where this spot of the scene (metres) lies among the clouds: x, z on their map, y above their bases, kilometres.
func place_of(spot: Vector3) -> Vector3:
	var flat: Vector2 = Vector2(spot.x, spot.z) * 0.001 - travel()
	return Vector3(flat.x, (spot.y - base_at(spot)) * 0.001, flat.y)


## Mean height of the bases above or below this spot, metres in the scene.
func base_at(spot: Vector3) -> float:
	return _floor.at(Vector2(spot.x, spot.z) * 0.001 + zero) * 1000.0 - TrueShape.SEA_LEVEL_OF_ZERO


## 0 = below the closed cover of rain clouds, 1 = above it in the sun.
func over_cover(eye: Vector3) -> float:
	var base: float = base_at(eye)
	return smoothstep(base + (COVER_UP + 0.45) * 1000.0, base + (COVER_UP + COVER_THICK + 0.1) * 1000.0, eye.y)


## The map of the bases, for shaders that read cloud_field.gdshaderinc.
func floor_map() -> CloudFloor:
	return _floor


## How the clouds look now: the fields of LOOK, and sky_fire.
func follow(look: Dictionary[StringName, Variant], eye: Vector3) -> void:
	RenderingServer.global_shader_parameter_set(&"cloud_height", base_at(eye))
	if _effect == null:
		return
	look[&"clearing"] = _open_around(eye)
	look[&"ground_light"] = _light_from_land(base_at(eye) - land_below, look[&"cloud_light"], look[&"sun_dir"])
	var amount: float = maxf(look[&"heap_cover"], maxf(look[&"layered"], look[&"closed"]))
	var values := PackedFloat32Array([0.0, 0.0, drift.x, drift.y, _floor.frame.x, _floor.frame.y, _floor.frame.z, _floor.frame.w])
	for pair: Array in LOOK:
		var color: Vector3 = look[pair[0]]
		values.append_array([color.x, color.y, color.z, look[pair[1]]])
	var fire: Vector2 = look[&"sky_fire"]
	values.append_array([fire.x, fire.y, float(Quality.values.cloud_steps), Quality.values.cloud_stride])
	_effect.zero_among_clouds = [float(zero.x) - drift.x, TrueShape.SEA_LEVEL_OF_ZERO * 0.001, float(zero.y) - drift.y]
	_effect.look = values
	_effect.is_drawn = amount > 0.02 and float(look[&"share"]) > 0.001


## Sunlight that comes back from the land at this height, as a colour.
func _light_from_land(height: float, sunlight: Vector3, sun_dir: Vector3) -> Vector3:
	var land: Color = (Season.pick(meadow_light[0], meadow_light[1], meadow_light[2], meadow_light[3]) as Color).lerp(snow_light, Weather.snow_cover_at(height))
	return Vector3(land.r, land.g, land.b) * sunlight * smoothstep(0.02, 0.6, sun_dir.y)


## Kilometres of open air around the eye.
func _open_around(eye: Vector3) -> float:
	var above: float = eye.y - _shape.height_at(eye.x, eye.z)
	var wanted: float = clearing * (1.0 - smoothstep(walks_below, flies_above, above))
	_clearing = wanted if _clearing < 0.0 else move_toward(_clearing, wanted, get_process_delta_time() * clearing / clearing_seconds)
	return _clearing


func _apply_quality() -> void:
	_effect.pixel_size = Quality.values.cloud_pixel


## Told by the renderer: all shaders read from now on how much cloud stands before things.
func _give_veil(picture: RID) -> void:
	if not is_inside_tree():
		return
	_veil = Texture2DRD.new()
	_veil.texture_rd_rid = picture
	LastingPicture.give(&"cloud_veil", _veil)
