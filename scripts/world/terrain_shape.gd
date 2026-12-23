class_name TerrainShape
extends RefCounted
## The land of the current place: stored heights, water and trodden ground.
## x = east, z = south, y = up. Everything else asks this class. Each place has
## its own class (EntlebuchShape, LucerneShape) that fills in the methods at the
## end; the scene of a place calls use() before anything else exists.

const USUAL_SIZE: float = 1024.0
const STEP: float = 1.0           ## spacing of the stored heights
## Side of the playable square, metres. A region may ask for more with `size` in
## its file, a multiple of 64. Changes only in use(), before a place is built.
static var SIZE: float = USUAL_SIZE
static var HALF: float = SIZE * 0.5
static var RES: int = int(SIZE) + 1
## The formulas are only worked out at every second point; the points between
## follow a smooth curve. Fine enough for the land, and four times faster.
static var COARSE_RES: int = floori(SIZE * 0.5) + 1
const COARSE_STEP: float = 2.0

const LAND_SEED: int = 1478
const TREE_LINE: float = 315.0
## Places without a file in data/regions/, see Regions.
const PLACES: Dictionary = {
	&"entlebuch": "res://scripts/world/entlebuch_shape.gd",
	&"lucerne": "res://scripts/lucerne/lucerne_shape.gd",
	&"open": "res://scripts/land/open_shape.gd",
	&"dev": "res://scripts/dev/dev_shape.gd",
}

static var place: StringName = &"entlebuch"
static var _shared: TerrainShape

var heights := PackedFloat32Array()
var height_texture: ImageTexture
## Red: forest. Green: bare rubble and earth, see bare_at().
var forest_texture: ImageTexture
## Height of the nearest water surface. Ground below it is under water.
var water_texture: ImageTexture
## Lanes and house plots, see Trodden.
var trodden_texture: ImageTexture
## All lanes, paths and streets, see GradedWay.
var ways: Array[GradedWay] = []
## Which crop grows where; null = no fields here.
var fields: FieldMap
## Benches: [position, direction of the view].
var rests: Array[Array] = []
## Where people dug or heaped up earth beside a way, 0-255 for each height.
var banks := PackedByteArray()
var bank_texture: ImageTexture
var trodden_image: Image
var _water_levels := PackedFloat32Array()
## The hamlet of this place, or null.
var hamlet: HamletPlan
## False where nobody has built the ways: no steps, no edges, no slabs.
var ways_are_built: bool = true
## Path, brook, bridges and shelter, see Ways.shared().
var trails: Ways

var _broad := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _rows: Array[PackedFloat32Array] = []


## Chooses the place. Called by the root of its scene while it is created.
static func use(id: StringName) -> void:
	if id != place:
		_shared = null
	place = id
	SIZE = Regions.find(id).get("size", USUAL_SIZE)
	HALF = SIZE * 0.5
	RES = int(SIZE) + 1
	COARSE_RES = floori(HALF) + 1
	Trodden.HALF = HALF
	Trodden.PIXELS = int(SIZE) * Trodden.PER_METRE


## The year or the spot has changed: build again on next use.
static func forget() -> void:
	_shared = null


## Built once, on first use.
static func shared() -> TerrainShape:
	if _shared == null:
		_shared = (load(PLACES.get(place, Regions.find(place).get("shape", ""))) as GDScript).new()
		_shared._build()
	return _shared


## How deep the water stands here, 0 on dry land.
func water_depth_at(x: float, z: float) -> float:
	return maxf(water_level_at(x, z) - height_at(x, z), 0.0)


## Is there river, lake or brook here? Read from the stored grid.
func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	var ix: int = clampi(roundi((x + HALF) / STEP), 0, RES - 1)
	var iz: int = clampi(roundi((z + HALF) / STEP), 0, RES - 1)
	return _water_levels[iz * RES + ix] > height_at(x, z) - margin


## Metres to the nearest lane or path; 6 = none within 3.7 metres.
func trodden_distance(x: float, z: float) -> float:
	var px: int = clampi(int((x + HALF) * Trodden.PER_METRE), 0, Trodden.PIXELS - 1)
	var pz: int = clampi(int((z + HALF) * Trodden.PER_METRE), 0, Trodden.PIXELS - 1)
	return (1.0 - trodden_image.get_pixel(px, pz).r) * Trodden.REACH


## Height inside the playable square, read from the stored grid.
func height_at(x: float, z: float) -> float:
	var gx: float = clampf((x + HALF) / STEP, 0.0, RES - 1.001)
	var gz: float = clampf((z + HALF) / STEP, 0.0, RES - 1.001)
	var ix: int = int(gx)
	var iz: int = int(gz)
	var i: int = iz * RES + ix
	var a: float = lerpf(heights[i], heights[i + 1], gx - ix)
	var b: float = lerpf(heights[i + RES], heights[i + RES + 1], gx - ix)
	return lerpf(a, b, gz - iz)


func normal_at(x: float, z: float) -> Vector3:
	const APART: float = 1.5
	var dx: float = height_at(x - APART, z) - height_at(x + APART, z)
	var dz: float = height_at(x, z - APART) - height_at(x, z + APART)
	return Vector3(dx, APART * 2.0, dz).normalized()


## How far a body in the sky stands above the skyline, in degrees, seen from
## a point. Negative = a mountain hides it.
func degrees_above_skyline(from: Vector3, towards: Vector3) -> float:
	const REACH: float = 3500.0
	var flat: float = maxf(Vector2(towards.x, towards.z).length(), 0.001)
	var step := Vector2(towards.x, towards.z) / flat
	var steepest: float = -1.0
	var distance: float = 12.0
	while distance < REACH:
		var ground: float = compute_height(from.x + step.x * distance, from.z + step.y * distance)
		steepest = maxf(steepest, (ground - from.y) / distance)
		distance *= 1.13
	return rad_to_deg(atan(towards.y / flat) - atan(steepest))


func _build() -> void:
	_setup_noise(_broad, 0.0042, 3, 0)
	_setup_noise(_detail, 0.028, 4, 1)
	_setup_noise(_forest, 0.0075, 3, 3)
	_setup_noise(_ridges, 0.0011, 4, 2)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_prepare()
	var store: LandStore = LandStore.open([place, WorldTime.year, OpenShape.middle, SIZE])
	heights = store.recall(&"heights", func() -> PackedFloat32Array: return _refine(_run_rows(_compute_row)))
	banks.resize(RES * RES)
	_shape_land()
	bank_texture = ImageTexture.create_from_image(Image.create_from_data(RES, RES, false, Image.FORMAT_R8, banks))
	height_texture = _grid_texture(heights)
	forest_texture = ImageTexture.create_from_image(store.recall_image(&"woods", _make_forest_image))
	_water_levels = store.recall(&"water", func() -> PackedFloat32Array: return _refine(_run_rows(_compute_water_row)))
	_add_water(_water_levels)
	water_texture = _grid_texture(_water_levels)
	trodden_image = store.recall_image(&"trodden", _make_trodden_image)
	store.close()
	trodden_texture = ImageTexture.create_from_image(trodden_image)


## Fills a grid on all processor cores, row by row.
func _run_rows(compute: Callable, count: int = COARSE_RES) -> PackedFloat32Array:
	_rows.resize(count)
	var task: int = WorkerThreadPool.add_group_task(compute, count)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var values := PackedFloat32Array()
	for row: PackedFloat32Array in _rows:
		values.append_array(row)
	_rows.clear()
	return values


## From the coarse grid to the fine one, along Catmull-Rom curves.
func _refine(coarse: PackedFloat32Array) -> PackedFloat32Array:
	return _run_rows(_refine_row.bind(coarse), RES)


func _refine_row(row: int, coarse: PackedFloat32Array) -> void:
	@warning_ignore("integer_division")
	var first: int = row / 2 * COARSE_RES
	var middle: PackedFloat32Array = coarse.slice(first, first + COARSE_RES)
	if row % 2 == 1:
		var before: int = maxi(first - COARSE_RES, 0)
		var next: int = first + COARSE_RES
		var after: int = mini(next + COARSE_RES, coarse.size() - COARSE_RES)
		for i: int in COARSE_RES:
			middle[i] = (middle[i] + coarse[next + i]) * 0.5625 - (coarse[before + i] + coarse[after + i]) * 0.0625
	var line := PackedFloat32Array()
	line.resize(RES)
	line[0] = middle[0]
	var a: float = middle[0]
	var b: float = a
	var c: float = middle[1]
	for i: int in COARSE_RES - 1:
		var d: float = middle[i + 2] if i < COARSE_RES - 2 else c
		line[i * 2 + 1] = (b + c) * 0.5625 - (a + d) * 0.0625
		line[i * 2 + 2] = c
		a = b
		b = c
		c = d
	_rows[row] = line


func _grid_texture(values: PackedFloat32Array) -> ImageTexture:
	return ImageTexture.create_from_image(
			Image.create_from_data(RES, RES, false, Image.FORMAT_RF, values.to_byte_array()))


func _compute_water_row(row: int) -> void:
	var line := PackedFloat32Array()
	line.resize(COARSE_RES)
	for i: int in COARSE_RES:
		line[i] = water_level_at(i * COARSE_STEP - HALF, row * COARSE_STEP - HALF)
	_rows[row] = line


func _compute_row(row: int) -> void:
	var line := PackedFloat32Array()
	line.resize(COARSE_RES)
	var z: float = row * COARSE_STEP - HALF
	for i: int in COARSE_RES:
		line[i] = compute_height(i * COARSE_STEP - HALF, z)
	_rows[row] = line


func _make_forest_image() -> Image:
	const PIXELS: int = 256
	if is_true_size():
		# Woods of the big map cost more to work out: all cores help.
		var values: PackedFloat32Array = _run_rows(_compute_forest_row.bind(PIXELS), PIXELS)
		var image: Image = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGF, values.to_byte_array())
		image.convert(Image.FORMAT_RG8)
		return image
	var bytes := PackedByteArray()
	bytes.resize(PIXELS * PIXELS * 2)
	for pz: int in PIXELS:
		for px: int in PIXELS:
			var x: float = (px + 0.5) / PIXELS * SIZE - HALF
			var z: float = (pz + 0.5) / PIXELS * SIZE - HALF
			bytes[(pz * PIXELS + px) * 2] = int(forest_at(x, z, height_at(x, z)) * 255.0)
			bytes[(pz * PIXELS + px) * 2 + 1] = int(bare_at(x, z) * 255.0)
	return Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RG8, bytes)


func _compute_forest_row(row: int, pixels: int) -> void:
	var line := PackedFloat32Array()
	line.resize(pixels * 2)
	var z: float = (row + 0.5) / pixels * SIZE - HALF
	for i: int in pixels:
		var x: float = (i + 0.5) / pixels * SIZE - HALF
		line[i * 2] = clampf(forest_at(x, z, height_at(x, z)), 0.0, 1.0)
		line[i * 2 + 1] = bare_at(x, z)
	_rows[row] = line


func _setup_noise(noise: FastNoiseLite, frequency: float, octaves: int, offset: int) -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = LAND_SEED + offset
	noise.frequency = frequency
	noise.fractal_octaves = octaves


# --- What each place fills in ------------------------------------------------

## Height from the formula. Works anywhere, also outside the playable square.
func compute_height(_x: float, _z: float) -> float:
	return 0.0


## Water surface near this spot; sinks away from the water, so dry land is dry.
func far_reach() -> float:
	return 3584.0


## How much faster than in the Entlebuch the climate gets colder with height,
## outside the playable land.
func climb() -> float:
	return 1.0


## Is this a town, with paved lanes and houses on both sides?
func is_town() -> bool:
	return false


## Height of the lake or river that the buildings of this place stand in.
func water_line() -> float:
	return 0.0


## Where the sounds of a town come from: "squares", "smithy", "lake"; empty = no town.
func sound_places() -> Dictionary[StringName, Array]:
	return {}


## Every house of a town, see LucernePlan.houses().
func houses() -> Array[Dictionary]:
	return []


## Is this a place of the one big map, see TrueShape?
func is_true_size() -> bool:
	return false


## From metres of height to the climate of the game, see Weather.climate_share.
func climate_share() -> float:
	return 1.0


## Height as the rules for plants know it. They were made for a land of 1:5.
func growing_height(height: float) -> float:
	return height * climate_share()


## True metres above the sea for a height of this place. Plants and animals live by them.
func sea_height(height: float) -> float:
	return height + 434.0


## The rock below: 0 = acid (granite, gneiss), 1 = limestone. See PlantSpot.
func lime_at(_x: float, _z: float) -> float:
	return 0.5


## Share of broad-leaved trees in the woods here, 0-1.
func leaf_wood_at(_x: float, _z: float, height: float) -> float:
	var sea: float = sea_height(height)
	return lerpf(0.80, 0.52, smoothstep(550.0, 900.0, sea)) * (1.0 - smoothstep(950.0, 1300.0, sea))


## In the dry valleys inside the Alps, where larch and stone pine are at home?
func is_inner_alps(_x: float, _z: float) -> bool:
	return false


## How far the camera must see.
func view_distance() -> float:
	return 11000.0


## Haze between here and the far land, if it differs: share of the usual one,
## metres of height over which it thins out, distance of the sky, between
## which distances it turns blue, how much higher valley fog lies and how much
## larger its waves are.
func air() -> Dictionary:
	return {}


## Height of the water surface.
func water_level_at(_x: float, _z: float) -> float:
	return -60.0


## 0 = open meadow, 1 = dense forest.
func forest_at(_x: float, _z: float, _height: float) -> float:
	return 0.0


## Bare rubble and earth after a rockslide, 0-1: no grass, no flowers.
func bare_at(_x: float, _z: float) -> float:
	return 0.0


## Metres to the nearest wall, 0 inside a building.
func building_distance(_x: float, _z: float) -> float:
	return 1000.0


## Lanes and paths, as lines along which small stones lie.
func paths() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for way: GradedWay in ways:
		if way.kind != GradedWay.Kind.STREET:
			lines.append(way.line)
	return lines


## May the land be dug here, 0-1? Not under houses and not at the water.
func may_dig(_x: float, _z: float, _height: float) -> float:
	return 1.0


## May trees and boulders stand here?
func is_free(x: float, z: float, margin: float) -> bool:
	return building_distance(x, z) >= margin and trodden_distance(x, z) >= 1.2 + margin * 0.4


## Trees that must stand at one spot whatever else changes: [kind, place, size].
func planted_trees() -> Array[Array]:
	return []


## Chance for a single tree outside the forest.
func lone_tree_chance(_x: float, _z: float) -> float:
	return 0.006


## Do the simple trees outside the playable square grow here?
func outer_forest_at(_x: float, _z: float) -> bool:
	return true


## Places where a boulder may lie in running water; else anywhere.
func boulder_spot(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(-505.0, 505.0), rng.randf_range(-505.0, 505.0))


## Nearest running water: position, w = loudness 0-1.
func running_water_near(at: Vector3) -> Vector4:
	return Vector4(at.x, at.y, at.z, 0.0)


## Where the bell hangs; INF = there is none.
func bell_position() -> Vector3:
	return Vector3.INF


## Lake or pond, not running water.
func is_still_water(_x: float, _z: float) -> bool:
	return false


## Where running water flows to, x = east, y = south.
func current_at(_x: float, _z: float) -> Vector2:
	return Vector2.UP


## 0 = gentle, 1 = bare and stony as on a pass.
func stony_at(_height: float) -> float:
	return 0.0


## Ground on which a way is planned: over running water it is a bridge.
func way_ground(x: float, z: float) -> float:
	return height_at(x, z)


## Do all animals of valley and forest live here, or only those of a summit?
func has_valley_life() -> bool:
	return true


## Where cattle stand; empty = none.
func barns() -> Array[Vector3]:
	return []


## Town streets with stone paving?
func is_paved(x: float, z: float) -> bool:
	var px: int = clampi(int((x + HALF) * Trodden.PER_METRE), 0, Trodden.PIXELS - 1)
	var pz: int = clampi(int((z + HALF) * Trodden.PER_METRE), 0, Trodden.PIXELS - 1)
	return trodden_image.get_pixel(px, pz).g > 0.5


## Shortcuts for the debug panel.
func places() -> Dictionary:
	return {}


## Other times of one building here, for the debug panel: text -> what to call.
func times() -> Dictionary:
	return {}


func on_ground(at: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(at.x, height_at(at.x, at.y) + up, at.y)


func _prepare() -> void:
	pass


func _shape_land() -> void:
	pass


func _add_water(_levels: PackedFloat32Array) -> void:
	pass


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, building_distance, Rect2())
