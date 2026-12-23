class_name HouseStyle
extends RefCounted
## Everything that makes one house of the town differ from the next: its way of
## building, colours and proportions. Drawn from the seed of the house.

enum Build { TIMBER, BOARDS, STONE }
enum Windows { SINGLE, PAIRS, RIBBON }
enum Braces { CROSS, BENT, FAN, PLAIN }

const PLASTERS: Array[Color] = [Color(0.92, 0.65, 0.29, 1.0), Color(0.86, 0.48, 0.11, 1.0), Color(0.82, 0.36, 0.17, 1.0), Color(0.92, 0.60, 0.24, 1.0),
	Color(0.66, 0.190, 0.070, 1.0), Color(0.94, 0.71, 0.39, 1.0), Color(0.62, 0.55, 0.24, 1.0)]
const BEAMS: Array[Color] = [Color(0.170, 0.066, 0.026, 0.0), Color(0.100, 0.046, 0.024, 0.0), Color(0.225, 0.062, 0.026, 0.0), Color(0.215, 0.105, 0.038, 0.0)]
const BOARDS: Array[Color] = [Color(0.340, 0.150, 0.048, 0.0), Color(0.255, 0.092, 0.034, 0.0), Color(0.400, 0.200, 0.062, 0.0), Color(0.230, 0.150, 0.082, 0.0)]
const SHUTTERS: Array[Color] = [Color(0.330, 0.045, 0.020, 0.0), Color(0.060, 0.150, 0.050, 0.0), Color(0.035, 0.130, 0.140, 0.0), Color(0.420, 0.210, 0.045, 0.0)]
const TILES: Array[Color] = [Color(0.470, 0.130, 0.046, 0.5), Color(0.530, 0.180, 0.055, 0.5), Color(0.360, 0.090, 0.048, 0.5), Color(0.330, 0.140, 0.066, 0.5), Color(0.235, 0.160, 0.095, 0.5)]
const LIMES: Array[Color] = [Color(0.88, 0.80, 0.64, 1.0), Color(0.80, 0.74, 0.62, 1.0), Color(0.90, 0.76, 0.52, 1.0), Color(0.84, 0.66, 0.42, 1.0)]
const PLANKS: Array[Color] = [Color(0.250, 0.128, 0.060, 0.0), Color(0.195, 0.094, 0.048, 0.0), Color(0.300, 0.178, 0.092, 0.0), Color(0.265, 0.190, 0.130, 0.0), Color(0.160, 0.086, 0.050, 0.0), Color(0.225, 0.165, 0.118, 0.0)]
const SHINGLES: Array[Color] = [Color(0.330, 0.285, 0.240, 0.5), Color(0.275, 0.220, 0.170, 0.5), Color(0.370, 0.325, 0.280, 0.5), Color(0.240, 0.185, 0.135, 0.5), Color(0.275, 0.245, 0.135, 0.5)]
const STONES: Array[Color] = [Color(0.345, 0.285, 0.195, 1.0), Color(0.310, 0.280, 0.220, 1.0), Color(0.375, 0.290, 0.170, 1.0), Color(0.280, 0.275, 0.210, 1.0)]

var build: Build
var windows: Windows
var braces: Braces
var wall: Color
var beam: Color
var boards: Color
var shutter: Color
var stone: Color
var tile: Color
## The ground floor: bare masonry or plastered like the rest.
var ground: Color
var ground_high: float
var floor_high: float
var jetty: float
## Windows: width of one light, height, height of the sill above the floor.
var light := Vector2(0.58, 1.0)
var sill: float = 0.92
var gable_to_street: bool = false
var stepped: bool = false
var hipped: bool = false
var gallery: bool = false
var oriel: bool = false
var hoist: bool = false
var steepness: float = 0.65
## Planks lie between the posts instead of standing.
var lying: bool = false


static func from(house: Dictionary, rng: RandomNumberGenerator) -> HouseStyle:
	var style := HouseStyle.new()
	var w: float = house.size.x
	var dice: float = rng.randf()
	style.build = Build.TIMBER if dice < 0.52 else (Build.BOARDS if dice < 0.74 else Build.STONE)
	style.windows = (rng.randi() % 3) as Windows
	style.braces = (rng.randi() % 4) as Braces
	style.wall = _pick(PLASTERS, rng, 0.07)
	style.beam = _pick(BEAMS, rng, 0.12)
	style.boards = _pick(BOARDS, rng, 0.10)
	style.shutter = _pick(SHUTTERS, rng, 0.10)
	style.stone = _pick(STONES, rng, 0.08)
	style.tile = _pick(TILES, rng, 0.10)
	style.ground = style.stone if rng.randf() < 0.55 and style.build != Build.STONE else style.wall
	if style.build == Build.BOARDS and style.ground != style.stone:
		style.ground = _pick(PLASTERS, rng, 0.05)
	style.ground_high = rng.randf_range(2.75, 3.25)
	style.floor_high = rng.randf_range(2.25, 2.6)
	style.jetty = 0.0 if style.build == Build.STONE else rng.randf_range(0.26, 0.46)
	style.light = Vector2(rng.randf_range(0.52, 0.66), rng.randf_range(0.92, 1.12))
	style.gable_to_street = rng.randf() < (0.85 if w < 5.9 else (0.45 if w < 8.0 else 0.12))
	style.stepped = style.build == Build.STONE and style.gable_to_street and rng.randf() < 0.6
	style.hipped = not style.stepped and rng.randf() < 0.42
	style.gallery = style.build == Build.BOARDS and rng.randf() < 0.7 or style.build == Build.TIMBER and rng.randf() < 0.12
	style.oriel = not style.gallery and w > 5.8 and rng.randf() < (0.45 if style.build == Build.STONE else 0.22)
	style.hoist = rng.randf() < 0.55
	style.steepness = rng.randf_range(0.62, 0.86) if style.gable_to_street else rng.randf_range(0.52, 0.66)
	if house.get("old", false):
		style._make_old(w, rng, house.get("stone", false))
	return style


## The town before 1500: mostly houses of posts and planks under shingles with
## the eaves to the street, between them fewer of stone with tiles.
func _make_old(w: float, rng: RandomNumberGenerator, of_stone: bool) -> void:
	var dice: float = 1.0 if of_stone else rng.randf()
	build = Build.BOARDS if dice < 0.68 else (Build.TIMBER if dice < 0.76 else Build.STONE)
	light = Vector2(rng.randf_range(0.44, 0.54), rng.randf_range(0.66, 0.86))
	sill = 1.05
	if build == Build.STONE:
		wall = _pick(LIMES, rng, 0.05)
		ground = wall if rng.randf() < 0.6 else stone
		jetty = 0.0
		gallery = false
		gable_to_street = w < 9.0 and rng.randf() < 0.55
		stepped = gable_to_street and rng.randf() < 0.75
		tile = _pick(TILES, rng, 0.10) if rng.randf() < 0.85 else _pick(SHINGLES, rng, 0.12)
	else:
		lying = build == Build.BOARDS
		boards = _pick(PLANKS, rng, 0.12)
		wall = _pick(LIMES, rng, 0.06)
		ground = stone if rng.randf() < 0.42 else (boards if build == Build.BOARDS else wall)
		jetty = rng.randf_range(0.18, 0.40)
		gallery = build == Build.BOARDS and rng.randf() < 0.45
		oriel = false
		stepped = false
		gable_to_street = rng.randf() < 0.10
		tile = _pick(SHINGLES, rng, 0.12) if rng.randf() < 0.93 else _pick(TILES, rng, 0.10)
	hipped = not stepped and rng.randf() < 0.2
	# Shingles held by stones lie flatter than tiles.
	steepness = rng.randf_range(0.66, 0.88) if gable_to_street else rng.randf_range(0.46, 0.60)


static func _pick(colors: Array[Color], rng: RandomNumberGenerator, spread: float) -> Color:
	return BuildingParts.shade(colors[rng.randi() % colors.size()], rng, spread)
