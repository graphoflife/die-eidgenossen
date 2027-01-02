class_name TerrainShape
extends RefCounted
## The land of the current place: stored heights, water and trodden ground.
## x = east, z = south, y = up. Everything else asks this class. Each place has
## its own class (TrueShape, LucerneShape) that fills in the methods at the
## end; the scene of a place calls use() before anything else exists.

const USUAL_SIZE: float = 1024.0
## The skyline is looked for from here to there, every step so many times longer.
const SKYLINE_FROM: float = 12.0
const SKYLINE_REACH: float = 3500.0
const SKYLINE_STEP: float = 1.13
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
	&"open": "res://scripts/land/open_shape.gd",
	&"dev": "res://scripts/dev/dev_shape.gd",
	&"valley": "res://scripts/valley/valley_shape.gd",
	&"kit": "res://scripts/kit/sheets/kit_shape.gd",
	&"lab": "res://scripts/lab/lab_shape.gd",
	&"lab_meadow": "res://scripts/lab/platforms/meadow_shape.gd",
	&"lab_high": "res://scripts/lab/platforms/high_shape.gd",
	&"lab_shore": "res://scripts/lab/platforms/shore_shape.gd",
	&"lab_gorge": "res://scripts/lab/platforms/gorge_shape.gd",
	&"lab_village": "res://scripts/lab/platforms/village_shape.gd",
	&"lab_collection": "res://scripts/lab/collection/collection_shape.gd",
}
## Side of such a place if it is not the usual one, metres.
const SIZES: Dictionary = {&"lab": 1024.0, &"lab_meadow": 64.0, &"lab_high": 64.0, &"lab_shore": 64.0, &"lab_gorge": 64.0, &"lab_village": 64.0, &"lab_collection": 1024.0}

## The place one stands in. While the next one is built around somebody who walks on, the game still hears the old
## name; whoever builds, on another core or for WorldStream, hears the new one. As with `between`.
static var place: StringName:
	get:
		return stands_in if between != null and stands_in != &"" and Ahead.is_game() else _chosen
	set(id):
		_chosen = id
static var _chosen: StringName = &"entlebuch_1478"
## Set by WorldStream as long as `between` counts.
static var stands_in: StringName = &""
static var _shared: TerrainShape
## A journey is building the next land on another core: until it is done nobody on the main thread may ask for it.
static var is_loading: bool = false
## What the main thread sees instead while one flies between places, see WorldStream.
static var between: TerrainShape

## Of this land; the static ones belong to the next place as soon as it is chosen.
var half: float = HALF
var res: int = RES
var heights := PackedFloat32Array()
var height_texture: ImageTexture
## Red: forest. Green: bare rubble and earth, see bare_at(). Blue: 0 = bog, 0.5 = usual meadow, 1 = dry steppe.
var forest_texture: ImageTexture
## The same as numbers, once it is there.
var forest_image: Image
## Height of the nearest water surface. Ground below it is under water.
var water_texture: ImageTexture
## Lanes and house plots, see Trodden.
var trodden_texture: ImageTexture
## Pastures, hay meadows and fields, see FieldMosaic; null = none.
var tended_texture: ImageTexture
## A place where the grass is kept short: x, z, radius in metres, share eaten 0-1.
var grazed := Vector4.ZERO
## A second such place.
var grazed_too := Vector4.ZERO
## How much steeper than usual grass still grows: 0 = earth shows from about 38
## degrees, 0.1 = from about 47, as on alps and grassy ridges.
var turf_holds: float = 0.0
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
## Path, bridges and shelter, see Ways.shared().
var trails: Ways

var _broad := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _rows: Array[PackedFloat32Array] = []


## Chooses the place. Called by the root of its scene while it is created.
static func use(id: StringName) -> void:
	if id != _chosen:
		forget()
	_chosen = id
	SIZE = Regions.find(id).get("size", SIZES.get(id, USUAL_SIZE))
	HALF = SIZE * 0.5
	RES = int(SIZE) + 1
	COARSE_RES = floori(HALF) + 1
	Trodden.HALF = HALF
	Trodden.PIXELS = int(SIZE) * Trodden.PER_METRE


## The year or the spot has changed: build again on next use.
static func forget() -> void:
	_shared = null


## The next place is not needed after all: the land that still stands is the one of the game again.
static func take_back(land: TerrainShape, id: StringName) -> void:
	use(id)
	_shared = land
	is_loading = false


## The land of the place itself, also while one flies between places; may be null.
static func built() -> TerrainShape:
	return _shared


## Built once, on first use.
static func shared() -> TerrainShape:
	if between != null and Ahead.is_game():
		return between
	if is_loading and Ahead.is_game():
		push_error("The land is asked for while a journey is still building it.")
	if _shared == null:
		_shared = (load(PLACES.get(place, Regions.find(place).get("shape", ""))) as GDScript).new()
		_shared._build()
	return _shared


## How deep the water stands here, 0 on dry land.
func water_depth_at(x: float, z: float) -> float:
	return maxf(water_level_at(x, z) - height_at(x, z), 0.0)


## Is there river, lake or brook here? Read from the stored grid.
func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	var ix: int = clampi(roundi((x + half) / STEP), 0, res - 1)
	var iz: int = clampi(roundi((z + half) / STEP), 0, res - 1)
	return _water_levels[iz * res + ix] > height_at(x, z) - margin


## Metres to the nearest lane or path; 6 = none within 3.7 metres.
func trodden_distance(x: float, z: float) -> float:
	var px: int = clampi(int((x + half) * Trodden.PER_METRE), 0, trodden_image.get_width() - 1)
	var pz: int = clampi(int((z + half) * Trodden.PER_METRE), 0, trodden_image.get_width() - 1)
	return (1.0 - trodden_image.get_pixel(px, pz).r) * Trodden.REACH


## Height inside the playable square, read from the stored grid.
func height_at(x: float, z: float) -> float:
	var gx: float = clampf((x + half) / STEP, 0.0, res - 1.001)
	var gz: float = clampf((z + half) / STEP, 0.0, res - 1.001)
	var ix: int = int(gx)
	var iz: int = int(gz)
	var i: int = iz * res + ix
	var a: float = lerpf(heights[i], heights[i + 1], gx - ix)
	var b: float = lerpf(heights[i + res], heights[i + res + 1], gx - ix)
	return lerpf(a, b, gz - iz)


func normal_at(x: float, z: float) -> Vector3:
	const APART: float = 1.5
	var dx: float = height_at(x - APART, z) - height_at(x + APART, z)
	var dz: float = height_at(x, z - APART) - height_at(x, z + APART)
	return Vector3(dx, APART * 2.0, dz).normalized()


## How far a body in the sky stands above the skyline, in degrees, seen from
## a point. Negative = a mountain hides it.
func degrees_above_skyline(from: Vector3, towards: Vector3) -> float:
	var flat: float = maxf(Vector2(towards.x, towards.z).length(), 0.001)
	var step := Vector2(towards.x, towards.z) / flat
	var steepest: float = -1.0
	var distance: float = SKYLINE_FROM
	while distance < SKYLINE_REACH:
		steepest = maxf(steepest, rise_at(from, step, distance))
		distance *= SKYLINE_STEP
	return rad_to_deg(atan(towards.y / flat) - atan(steepest))


## How steeply one looks up at the land there, metres per metre.
func rise_at(from: Vector3, way: Vector2, distance: float) -> float:
	return (compute_height(from.x + way.x * distance, from.z + way.y * distance) - from.y) / distance


func _build() -> void:
	_setup_noise(_broad, 0.0042, 3, 0)
	_setup_noise(_detail, 0.028, 4, 1)
	_setup_noise(_forest, 0.0075, 3, 3)
	_setup_noise(_ridges, 0.0011, 4, 2)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_prepare()
	var store: LandStore = LandStore.open([place, variant(), WorldTime.year, OpenShape.middle if self is OpenShape else Vector2.ZERO, SIZE, TrueHeights.shared() != null])
	heights = store.recall(&"heights", func() -> PackedFloat32Array: return _refine(_coarse_heights()))
	banks.resize(RES * RES)
	_shape_land()
	bank_texture = ImageTexture.create_from_image(Image.create_from_data(RES, RES, false, Image.FORMAT_R8, banks))
	height_texture = _grid_texture(heights)
	forest_image = store.recall_image(&"woods", _make_forest_image)
	forest_texture = ImageTexture.create_from_image(forest_image)
	_water_levels = store.recall(&"water", func() -> PackedFloat32Array: return _refine(_coarse_water()))
	_add_water(_water_levels)
	water_texture = _grid_texture(_water_levels)
	# Whoever keeps hold of the land that holds him stays in memory for ever.
	if trails != null:
		trails.let_go()
	if fields != null:
		fields.let_go()
	trodden_image = store.recall_image(&"trodden", _make_trodden_image)
	if hamlet != null and hamlet.mosaic != null:
		tended_texture = ImageTexture.create_from_image(store.recall_image(&"tended", hamlet.mosaic.paint))
	store.close()
	trodden_texture = ImageTexture.create_from_image(trodden_image)


## Heights and levels of the water, every COARSE_STEP metres. A big place may know a quicker way.
func _coarse_heights() -> PackedFloat32Array:
	return _run_rows(_compute_row)


func _coarse_water() -> PackedFloat32Array:
	return _run_rows(_compute_water_row)


## Fills a grid on all processor cores, row by row.
func _run_rows(compute: Callable, count: int = COARSE_RES) -> PackedFloat32Array:
	_rows.resize(count)
	Ahead.compute(compute, count)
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
		if i % 32 == 0:
			Breath.take()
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
		var image: Image = Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGBF, values.to_byte_array())
		image.convert(Image.FORMAT_RGB8)
		return image
	var bytes := PackedByteArray()
	bytes.resize(PIXELS * PIXELS * 3)
	for pz: int in PIXELS:
		for px: int in PIXELS:
			var x: float = (px + 0.5) / PIXELS * SIZE - HALF
			var z: float = (pz + 0.5) / PIXELS * SIZE - HALF
			bytes[(pz * PIXELS + px) * 3] = int(forest_at(x, z, height_at(x, z)) * 255.0)
			bytes[(pz * PIXELS + px) * 3 + 1] = int(bare_at(x, z) * 255.0)
			bytes[(pz * PIXELS + px) * 3 + 2] = 128
	return Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RGB8, bytes)


func _compute_forest_row(row: int, pixels: int) -> void:
	var line := PackedFloat32Array()
	line.resize(pixels * 3)
	var z: float = (row + 0.5) / pixels * SIZE - HALF
	for i: int in pixels:
		if i % 16 == 0:
			Breath.take()
		var x: float = (i + 0.5) / pixels * SIZE - HALF
		line[i * 3] = clampf(forest_at(x, z, height_at(x, z)), 0.0, 1.0)
		line[i * 3 + 1] = bare_at(x, z)
		line[i * 3 + 2] = 0.5 + 0.5 * (dry_at(x, z) - bog_at(x, z))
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


## A block of land on the white floor of the lab: no mountains around it, and
## one can step off its edge.
func stands_alone() -> bool:
	return false


## Rocks that lie at one spot whatever else changes: x, z, radius.
func placed_rocks() -> Array[Vector3]:
	return []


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


## Everything under a roof, for the maps: middle, size, turn in radians.
func footprints() -> Array[Array]:
	var found: Array[Array] = []
	for house: Dictionary in houses():
		found.append([house.at, house.size, house.facing])
	if hamlet != null:
		for site: Dictionary in hamlet.sites.values():
			found.append([site.at, site.size, deg_to_rad(site.facing)])
	return found


## Beyond the square, where no water level is stored: does open water lie here, or within so many metres?
func is_open_water(_x: float, _z: float, _margin: float = 0.0) -> bool:
	return false


## Bridges that are none of `ways`, for the maps: course and half breadth.
func crossings() -> Array[Array]:
	return []


## Is this a place of the one big map, see TrueShape?
func is_true_size() -> bool:
	return false


## Above this height snow lies all year, whatever the season; INF = only what the season keeps.
func snow_line() -> float:
	return INF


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


## How much the wind moves arrows and other things that fly.
func wind_share() -> float:
	return 1.0


## Which of several forms this land has now, if it can choose. Kept lands know it by this.
func variant() -> StringName:
	return &""


## How the rock of this land looks, for uniforms of terrain.gdshader; empty = grey-brown beds.
func rock_look() -> Dictionary:
	return {}


## Haze between here and the far land, if it differs: share of the usual one,
## metres of height over which it thins out, distance of the sky, between
## which distances it turns blue, how much higher valley fog lies and how much
## larger its waves are, how much of the glow of a low sun hangs in it (dazzle).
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


## Sunny slopes of the driest valleys, where the grass is thin and golden all summer, 0-1.
func dry_at(_x: float, _z: float) -> float:
	return 0.0


## Wet ground of a bog, 0-1.
func bog_at(_x: float, _z: float) -> float:
	return 0.0


## What a map says lies here, as CoverMap.Kind; -1 = no map counts.
func mapped_kind(_x: float, _z: float) -> int:
	return -1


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


## Do the animals of a farm live here, if there are houses near?
func has_farm_life(_x: float, _z: float) -> bool:
	return true


## May fruit trees stand here, near a house?
func has_orchard(_x: float, _z: float) -> bool:
	return true


## Reeds stand in quiet water, not along a mountain brook.
func has_reeds() -> bool:
	return true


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


## Town streets with stone paving? Asked for the old place too while the next one, of another size, is there already.
func is_paved(x: float, z: float) -> bool:
	var px: int = clampi(int((x + half) * Trodden.PER_METRE), 0, trodden_image.get_width() - 1)
	var pz: int = clampi(int((z + half) * Trodden.PER_METRE), 0, trodden_image.get_width() - 1)
	return trodden_image.get_pixel(px, pz).g > 0.5


## A floor of its own that steps sound of, whatever its height, "" = none. See Footsteps.
func floor_kind_at(_x: float, _z: float) -> StringName:
	return &""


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
