class_name PlantSpot
extends RefCounted
## What a plant finds at one spot of the land: height above the sea, slope,
## sun, water, shade, rock and old snow. Use one for each thread and move it
## with look(). The kinds of places are those of data/plants.json.

## Steepness is 1 - normal.y, as in terrain.gdshader.
## Ground this much higher than the mean so many metres around it stays dry.
const HILLTOP_REACH: float = 16.0
const HILLTOP_DROP: float = 0.5
const GENTLE: float = 0.09
const MEADOW_STEEP: float = 0.17
const STONY_FROM: float = 0.10
const LEDGE_FROM: float = 0.29
const LEDGE_TO: float = 0.56
## Between these heights hay meadows turn into alps, metres above the sea.
const HAY_UP_TO: float = 1500.0
const ALPS_FROM: float = 900.0
const STONY_GRASS_FROM: float = 1250.0
const SHRUBS_FROM: float = 1250.0
## Snow stays longest in hollows; so near to it the snow bed begins, see old_snow().
const SNOW_EDGE: float = 0.085

var at := Vector2.ZERO
var height: float
var sea: float
var steep: float
## Which way the slope looks: above 0 to the sun, below 0 to the north.
var sunny: float
var forest: float
## 0 = acid ground, 1 = bare limestone.
var lime: float
var inner: bool
## Above 0: old winter snow lies here in spring.
var snow: float
var water_depth: float
var places: int
## Tells leaf_forest from needle_forest: how thick broad-leaved crowns are above, 0-1. Below 0 = go by height.
var leaves: float = -1.0

var _shape: TerrainShape
var _noise: Image


## noise = the soft noise. Handed in, because threads must not fetch it from the graphics card.
func _init(shape: TerrainShape, soft_noise: Image) -> void:
	_noise = soft_noise
	_shape = shape


func look(spot: Vector2) -> void:
	at = spot
	height = _shape.height_at(at.x, at.y)
	sea = _shape.sea_height(height)
	var normal: Vector3 = _shape.normal_at(at.x, at.y)
	steep = 1.0 - normal.y
	sunny = normal.z
	forest = _shape.forest_at(at.x, at.y, height)
	inner = _shape.is_inner_alps(at.x, at.y)
	snow = old_snow()
	water_depth = _shape.water_depth_at(at.x, at.y) if _shape.is_wet(at.x, at.y) else 0.0
	var soft: float = noise(at * 0.013)
	# Humus on level ground hides the lime below; bare slopes show it.
	var humus: float = smoothstep(0.42, 0.56, noise(at * 0.021 + Vector2(0.4, 0.4)))
	lime = clampf(_shape.lime_at(at.x, at.y) * (1.0 - 0.62 * humus * smoothstep(0.13, 0.05, steep)) + 0.22 * smoothstep(0.08, 0.26, steep) * float(_shape.lime_at(at.x, at.y) > 0.3), 0.0, 1.0)
	places = _places(soft)


func _places(soft: float) -> int:
	# Where a map says what lies here, its word goes before the rules; ledges and shores stay.
	match _shape.mapped_kind(at.x, at.y) if water_depth <= 0.05 and forest < 0.35 else -1:
		CoverMap.Kind.BOG:
			return PlantBook.DAMP | (PlantBook.SHORE if _shape.is_wet(at.x, at.y, 0.9) else 0)
		CoverMap.Kind.SCREE:
			return PlantBook.SCREE
		CoverMap.Kind.ROCK:
			return PlantBook.LEDGE | (PlantBook.STONY_GRASS if steep < 0.20 else 0)
		CoverMap.Kind.ICE:
			return 0
	if water_depth > 0.05:
		return (PlantBook.REED if water_depth < 0.7 else 0) | (PlantBook.WATER if water_depth > 0.6 and water_depth < 2.2 else 0)
	var found: int = 0
	if forest > 0.60:
		var broad: float = leaves if leaves >= 0.0 else smoothstep(1400.0, 1000.0, sea)
		found = (PlantBook.LEAF_FOREST if broad > 0.12 else 0) | (PlantBook.NEEDLE_FOREST if broad < 0.45 else 0)
	elif forest > 0.12:
		found = PlantBook.EDGE
	if _shape.is_wet(at.x, at.y, 0.9) and steep < 0.2:
		found |= PlantBook.SHORE
	if forest > 0.35:
		return found
	if steep < 0.035 and noise(at * 0.0055 + Vector2(0.08, 0.92)) > 0.57 and not _drains() or found & PlantBook.SHORE:
		found |= PlantBook.DAMP
	elif steep < MEADOW_STEEP:
		found |= (PlantBook.MEADOW if sea < HAY_UP_TO else 0) | (PlantBook.PASTURE if sea > ALPS_FROM else 0)
	if sea > SHRUBS_FROM and steep < 0.32 and noise(at * 0.0078 + Vector2(0.23, 0.77)) > 0.50:
		found |= PlantBook.SHRUBS
	if sea > STONY_GRASS_FROM or lime > 0.8:
		found |= PlantBook.STONY_GRASS if steep > STONY_FROM and steep < 0.36 else 0
		var grain: float = noise(at * 0.19) * 0.58 + noise(Vector2(at.y, -at.x) * 0.063 + Vector2(0.2, 0.2)) * 0.42
		# The same rule as the scree of terrain.gdshader.
		found |= PlantBook.SCREE if steep > 0.24 and steep < 0.40 and soft * 0.6 + grain * 0.4 > 0.52 else 0
	if steep > LEDGE_FROM and steep < LEDGE_TO:
		found |= PlantBook.LEDGE
	if _shape.dry_at(at.x, at.y) > 0.4:
		# Steppe: nothing of the lush meadow holds on here.
		found = found & ~(PlantBook.MEADOW | PlantBook.DAMP) | PlantBook.STONY_GRASS
	if snow < 0.0 and snow > -SNOW_EDGE and steep < 0.25:
		found |= PlantBook.SNOW_BED
	return found


## Water runs off a hilltop: the ground around lies lower.
func _drains() -> bool:
	var around: float = 0.0
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		around += _shape.height_at(at.x + side.x * HILLTOP_REACH, at.y + side.y * HILLTOP_REACH) * 0.25
	return height - around > HILLTOP_DROP


## As old_snow() in shaders/include/ground_color.gdshaderinc: above 0 it lies here in spring.
func old_snow() -> float:
	var cool: float = _shape.growing_height(height)
	if cool < 215.0:
		return -1.0
	return noise(at * 0.0125 + Vector2(0.13, 0.13)) + (noise(at * 0.09) - 0.5) * 0.16 - lerpf(1.0, 0.54, smoothstep(215.0, 400.0, cool))


## The soft noise as shaders see it, 0-1.
func noise(uv: Vector2) -> float:
	const SIZE: int = NoiseTextures.SIZE
	var p: Vector2 = uv * SIZE - Vector2(0.5, 0.5)
	var x: int = floori(p.x)
	var y: int = floori(p.y)
	var a: float = lerpf(_noise.get_pixel(posmod(x, SIZE), posmod(y, SIZE)).r, _noise.get_pixel(posmod(x + 1, SIZE), posmod(y, SIZE)).r, p.x - x)
	var b: float = lerpf(_noise.get_pixel(posmod(x, SIZE), posmod(y + 1, SIZE)).r, _noise.get_pixel(posmod(x + 1, SIZE), posmod(y + 1, SIZE)).r, p.x - x)
	return lerpf(a, b, p.y - y)
