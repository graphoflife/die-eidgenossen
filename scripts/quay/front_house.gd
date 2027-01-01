class_name FrontHouse
extends Node3D
## One house of the first row: a wall with real openings, windows set back in
## it, shutters or balconies, shops or a hotel entrance below, and its roof.
## Styles: house, villa, hotel; classic = long and quiet with a gable over the
## middle; grand = three pavilions with domes; palace = towers at the corners
## and curved gables; casino = low with a wide dome. In their spirit only.

## Depth of the openings, metres.
const DEEP: float = 0.26
const WINDOW_GAP: float = 3.3
const DETAIL_REACH: float = 170.0
const SIGN_REACH: float = 110.0
const LIGHT: Color = Color(0.60, 0.555, 0.47, 1.0)
const SHUTTERS: Array[Color] = [Color(0.045, 0.120, 0.070, 0.3), Color(0.150, 0.075, 0.035, 0.3), Color(0.120, 0.170, 0.185, 0.3), Color(0.080, 0.160, 0.085, 0.3), Color(0.230, 0.055, 0.035, 0.3)]
const CLOTHS: Array[Color] = [Color(0.55, 0.13, 0.05, 1.0), Color(0.66, 0.50, 0.22, 1.0), Color(0.08, 0.26, 0.17, 1.0), Color(0.12, 0.22, 0.36, 1.0)]
## Trades instead of names.
const TRADES: Array[String] = ["CONFISERIE", "UHREN & BIJOUTERIE", "PHOTO", "HÜTE", "APOTHEKE", "REISEBÜRO", "PAPETERIE", "TEA-ROOM", "BUCHHANDLUNG", "COIFFEUR", "TABAK", "SOUVENIRS"]

static var _next_trade: int = 0

var high: float = 0.0

var _house: Dictionary
var _size := Vector2.ZERO
var _style: StringName
var _tint: float
var _hotel: bool
var _wall: Color
var _storey: float
var _ground: float
var _big := MeshSketch.new()
var _fine := MeshSketch.new()
var _rng := RandomNumberGenerator.new()


func _init(house: Dictionary) -> void:
	_house = house
	_size = house.size
	_style = house.style
	_tint = house.tint
	_hotel = _style in [&"hotel", &"classic", &"grand", &"palace"]
	_rng.seed = hash(house.at)
	_wall = ModernParts.WHITE if _style in [&"grand", &"casino"] else (Color(0.74, 0.60, 0.40, 1.0) if _style == &"palace" else (Color(0.76, 0.70, 0.56, 1.0) if _style == &"classic" else ModernParts.plaster(_tint)))
	# No two neighbours have their floors at the same height.
	_storey = 3.55 if _hotel else 3.05 + 0.5 * fposmod(_tint * 13.7, 1.0)
	_ground = 4.9 if _hotel else 4.1 + 0.6 * fposmod(_tint * 7.3, 1.0)
	high = _ground + (int(house.floors) - 1) * _storey
	position = Vector3(house.at.x, QuayShape.QUAY + 0.1, house.at.y)
	basis = Basis(Vector3.UP, house.facing)


func _ready() -> void:
	_block(Vector3.ZERO, _size, int(_house.floors), true)
	match _style:
		&"classic": _classic()
		&"grand": _grand()
		&"palace": _palace()
		&"casino": _casino()
		&"hotel": _plain_hotel()
		_: _town_roof()
	var body := StaticBody3D.new()
	RoofSolid.add(body, _big, Transform3D.IDENTITY, global_transform)
	add_child(body)
	ModernParts.add_mesh(self, _big)
	ModernParts.add_mesh(self, _fine, Vector3.ZERO, DETAIL_REACH, false)


## A box of wall with openings on all sides but the back.
func _block(at: Vector3, size: Vector2, floors: int, shops: bool) -> void:
	var top: float = _ground + (floors - 1) * _storey
	_big.box(at + Vector3(0, top * 0.5 - 0.6, 0), Vector3(size.x - DEEP * 2.0, top + 1.2, size.y - DEEP * 2.0), _wall)
	for side: int in 4:
		var face := Transform3D(Basis(Vector3.UP, side * PI * 0.5), at)
		var wide: float = size.x if side % 2 == 0 else size.y - DEEP * 2.0
		var out: float = (size.y if side % 2 == 0 else size.x) * 0.5
		if side == 2:
			_big.box(face * Vector3(0, top * 0.5 - 0.6, out - DEEP * 0.5), Vector3(wide, top + 1.2, DEEP), _wall, face.basis)
		else:
			_side(face, wide, out, floors, shops and side == 0, side == 0)
	# Foot, belt between shops and flats, and the cornice in two steps.
	_big.box(at + Vector3(0, 0.05, 0), Vector3(size.x + 0.16, 1.0, size.y + 0.16), ModernParts.STONE)
	_big.box(at + Vector3(0, _ground - 0.12, 0), Vector3(size.x + 0.34, 0.26, size.y + 0.34), LIGHT)
	_big.box(at + Vector3(0, top - 0.12, 0), Vector3(size.x + 0.50, 0.28, size.y + 0.50), LIGHT)
	_big.box(at + Vector3(0, top + 0.12, 0), Vector3(size.x + 1.0, 0.22, size.y + 1.0), LIGHT)


## Bands of wall below and above the windows, piers between them; what is left open is the window.
func _side(face: Transform3D, wide: float, out: float, floors: int, shops: bool, front: bool) -> void:
	var count: int = maxi(int((wide - 1.0) / WINDOW_GAP), 1)
	var gap: float = wide / count
	var from: float = -1.2
	for level: int in floors:
		var shop: bool = level == 0 and shops and not _hotel and _style != &"villa"
		var tall: float = 2.9 if level == 0 else (2.25 if level < 3 else 1.8)
		var broad: float = gap - 0.55 if shop else (1.9 if level == 0 and _hotel else 1.2)
		var low: float = (0.55 if shop else 0.8) if level == 0 else _ground + (level - 1) * _storey + 0.75
		_big.box(face * Vector3(0, (from + low) * 0.5, out - DEEP * 0.5), Vector3(wide, low - from, DEEP), _wall, face.basis, MeshSketch.NO_BACK)
		from = low + tall
		for i: int in count + 1:
			var a: float = maxf((i - 0.5 - count * 0.5) * gap + broad * 0.5, -wide * 0.5)
			var b: float = minf((i + 0.5 - count * 0.5) * gap - broad * 0.5, wide * 0.5)
			_big.box(face * Vector3((a + b) * 0.5, low + tall * 0.5, out - DEEP * 0.5), Vector3(b - a, tall, DEEP), _wall, face.basis, MeshSketch.FRONT_AND_SIDES)
		for i: int in count:
			var middle := Vector3((i - (count - 1) * 0.5) * gap, low + tall * 0.5, out - DEEP)
			if shop:
				_shop_window(face, middle, Vector2(broad, tall), i % 3 == 1)
			else:
				_window(face, middle, Vector2(broad, tall), level, front, i)
	var top: float = _ground + (floors - 1) * _storey
	_big.box(face * Vector3(0, (from + top) * 0.5, out - DEEP * 0.5), Vector3(wide, top - from, DEEP), _wall, face.basis, MeshSketch.NO_BACK)
	if shops and not _hotel and _style in [&"house"]:
		_signs(face, wide, out)


func _window(face: Transform3D, middle: Vector3, size: Vector2, level: int, front: bool, i: int) -> void:
	var turn: Basis = face.basis
	ModernParts.pane(_big, face * (middle + Vector3(0, 0, 0.02)), size, turn, _rng.randf())
	# Curtains to both sides, sometimes a blind half down.
	var cloth := Color(0.52, 0.49, 0.42, 1.0) if _rng.randf() < 0.75 else Color(0.42, 0.30, 0.16, 1.0)
	if level > 0 and _rng.randf() < 0.7:
		for side: float in [-1.0, 1.0]:
			_fine.box(face * (middle + Vector3(side * size.x * 0.36, 0, 0.045)), Vector3(size.x * 0.24, size.y - 0.1, 0.01), cloth, turn, MeshSketch.FRONT_ONLY)
	elif level > 0 and _rng.randf() < 0.4:
		_fine.box(face * (middle + Vector3(0, size.y * 0.28, 0.045)), Vector3(size.x - 0.1, size.y * 0.42, 0.01), cloth, turn, MeshSketch.FRONT_ONLY)
	# Frame, two wings, a crossbar high up.
	for side: float in [-1.0, 0.0, 1.0]:
		_big.box(face * (middle + Vector3(side * (size.x * 0.5 - 0.045), 0, 0.07)), Vector3(0.09, size.y, 0.09), ModernParts.WHITE, turn, MeshSketch.FRONT_AND_SIDES)
	for y: float in [-0.5 * size.y + 0.05, 0.22 * size.y, 0.5 * size.y - 0.05]:
		_fine.box(face * (middle + Vector3(0, y, 0.075)), Vector3(size.x, 0.08, 0.08), ModernParts.WHITE, turn, MeshSketch.NO_BACK)
	# Surround and sill of stone, standing out from the wall.
	var proud: float = DEEP + 0.04
	for side: float in [-1.0, 1.0]:
		_fine.box(face * (middle + Vector3(side * (size.x * 0.5 + 0.09), 0, proud)), Vector3(0.18, size.y + 0.1, 0.09), LIGHT, turn, MeshSketch.NO_BACK)
	_big.box(face * (middle + Vector3(0, size.y * 0.5 + 0.13, proud + 0.03)), Vector3(size.x + 0.5, 0.24, 0.18), LIGHT, turn, MeshSketch.NO_BACK)
	_big.box(face * (middle + Vector3(0, -size.y * 0.5 - 0.06, proud + 0.05)), Vector3(size.x + 0.4, 0.13, 0.26), LIGHT, turn, MeshSketch.NO_BACK)
	if level == 0:
		return
	if not _hotel and _style != &"casino":
		_shutters(face, middle, size)
		if front and _rng.randf() < 0.35:
			_flower_box(face, middle + Vector3(0, -size.y * 0.5 + 0.08, proud + 0.2), size.x)
	elif front and _hotel:
		if level == 1:
			_little_gable(face, middle + Vector3(0, size.y * 0.5 + 0.25, proud), size.x + 0.5)
		if level in [2, 3] and i % 2 == 0 and _style != &"classic":
			_balcony(face, middle + Vector3(0, -size.y * 0.5 - 0.1, DEEP), size.x + 1.1)


func _shutters(face: Transform3D, middle: Vector3, size: Vector2) -> void:
	var paint: Color = SHUTTERS[int(_tint * 97.0) % SHUTTERS.size()]
	var wide: float = size.x * 0.5
	var shut: bool = _rng.randf() < 0.08
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = middle + Vector3(side * (wide * 0.5 if shut else size.x * 0.5 + 0.2 + wide * 0.5), 0, DEEP + (0.0 if shut else 0.05))
		_big.box(face * at, Vector3(wide - 0.02, size.y, 0.05), paint, face.basis, MeshSketch.NO_BACK)
		for k: int in 9:
			_fine.box(face * (at + Vector3(0, (k - 4) * size.y * 0.1, 0.035)), Vector3(wide - 0.14, 0.045, 0.03), paint * Color(1.5, 1.5, 1.5), face.basis, MeshSketch.NO_BACK)


func _flower_box(face: Transform3D, at: Vector3, wide: float) -> void:
	_fine.box(face * at, Vector3(wide, 0.18, 0.20), Color(0.20, 0.10, 0.05, 0.3), face.basis)
	for k: int in 11:
		var spot: Vector3 = face * (at + Vector3((k / 10.0 - 0.5) * wide * 0.94, 0.16 + 0.05 * sin(k * 2.1), 0.03 + 0.05 * cos(k * 3.7)))
		_fine.box(spot - Vector3.UP * 0.05, Vector3(0.16, 0.16, 0.16), Color(0.055, 0.130, 0.030, 1.0), Basis(Vector3(0.6, 0.8, 0), k * 1.7))
		_fine.box(spot + Vector3.UP * 0.05, Vector3(0.11, 0.09, 0.11), Color(0.66, 0.035, 0.030, 1.0), Basis(Vector3(0.8, 0.6, 0), k * 2.3))


func _little_gable(face: Transform3D, at: Vector3, wide: float) -> void:
	for side: float in [-1.0, 1.0]:
		_fine.box(face * (at + Vector3(side * wide * 0.24, 0.20, 0.06)), Vector3(wide * 0.54, 0.12, 0.24), LIGHT, face.basis * Basis(Vector3.BACK, -side * 0.42), MeshSketch.NO_BACK)


func _balcony(face: Transform3D, at: Vector3, wide: float) -> void:
	const OUT: float = 1.0
	_big.box(face * (at + Vector3(0, 0, OUT * 0.5)), Vector3(wide, 0.16, OUT), LIGHT, face.basis)
	for side: float in [-1.0, 1.0]:
		_fine.box(face * (at + Vector3(side * wide * 0.36, -0.28, OUT * 0.3)), Vector3(0.16, 0.42, 0.55), LIGHT, face.basis)
	var corners: Array[Vector3] = [Vector3(-wide * 0.5, 0.08, 0.05), Vector3(-wide * 0.5, 0.08, OUT - 0.05), Vector3(wide * 0.5, 0.08, OUT - 0.05), Vector3(wide * 0.5, 0.08, 0.05)]
	for k: int in 3:
		StreetParts.railing(_fine, face * (at + corners[k]), face * (at + corners[k + 1]), 0.95, ModernParts.IRON, 0.16)


## Large panes over a low sill, goods behind them; every third opening is the door.
func _shop_window(face: Transform3D, middle: Vector3, size: Vector2, door: bool) -> void:
	var wood: Color = SHUTTERS[int(_tint * 53.0) % SHUTTERS.size()] * Color(1.2, 1.2, 1.2)
	ModernParts.pane(_big, face * (middle + Vector3(0, 0, 0.02)), size, face.basis, 0.02 + 0.07 * _rng.randf())
	var posts: Array[float] = [-0.5, 0.5]
	posts.append_array([-0.2, 0.2] if door else [0.0])
	for x: float in posts:
		_big.box(face * (middle + Vector3(x * (size.x - 0.1), 0, 0.08)), Vector3(0.10, size.y, 0.12), wood, face.basis, MeshSketch.FRONT_AND_SIDES)
	for y: float in [-0.5, 0.24, 0.5]:
		_big.box(face * (middle + Vector3(0, y * (size.y - 0.1), 0.08)), Vector3(size.x, 0.10, 0.12), wood, face.basis, MeshSketch.NO_BACK)
	if door:
		_big.box(face * (middle + Vector3(0, -size.y * 0.5 + 0.35, 0.06)), Vector3(size.x * 0.4, 0.7, 0.08), wood, face.basis, MeshSketch.NO_BACK)
		_fine.box(face * (middle + Vector3(size.x * 0.13, -0.35, 0.13)), Vector3(0.05, 0.30, 0.06), StreetParts.CHROME, face.basis)
		return
	for k: int in 7:
		var tall: float = _rng.randf_range(0.2, 0.75)
		var tone: Color = CLOTHS[_rng.randi() % CLOTHS.size()] * Color(0.8, 0.8, 0.8)
		_fine.box(face * (middle + Vector3((k - 3) * size.x * 0.13, -size.y * 0.5 + 0.1 + tall * 0.5, 0.045)), Vector3(_rng.randf_range(0.12, 0.3), tall, 0.02), tone, face.basis, MeshSketch.FRONT_ONLY)


## A board with the trade over each shop, half of them with a blind of striped cloth.
func _signs(face: Transform3D, wide: float, out: float) -> void:
	var shops: int = maxi(roundi(wide / 13.0), 1)
	for i: int in shops:
		var x: float = (i - (shops - 1) * 0.5) * wide / shops
		var long: float = wide / shops - 0.8
		_big.box(face * Vector3(x, _ground - 0.44, out + 0.04), Vector3(long, 0.44, 0.10), SHUTTERS[(i + int(_tint * 31.0)) % SHUTTERS.size()] * Color(0.7, 0.7, 0.7), face.basis, MeshSketch.NO_BACK)
		_letters(face * Vector3(x, _ground - 0.44, out + 0.11), face.basis, TRADES[_next_trade % TRADES.size()], 0.30)
		_next_trade += 1
		if (i + int(_tint * 10.0)) % 2 == 0:
			awning(_big, face, Vector3(x, 3.35, out), long, CLOTHS[(i + int(_tint * 17.0)) % CLOTHS.size()])


## Height of the letters in metres.
func _letters(at: Vector3, turn: Basis, text: String, tall: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = tall / 46.0
	label.modulate = Color(0.94, 0.84, 0.58)
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.transform = Transform3D(turn, at)
	label.visibility_range_end = SIGN_REACH
	add_child(label)


## Blind of cloth with light stripes; `at` = its upper edge at the wall.
static func awning(sketch: MeshSketch, face: Transform3D, at: Vector3, wide: float, cloth: Color) -> void:
	const OUT: float = 1.7
	const FALL: float = 0.75
	var stripes: int = maxi(int(wide / 0.55), 1)
	var pale := Color(0.72, 0.67, 0.55, 1.0)
	for i: int in stripes:
		var a: float = (float(i) / stripes - 0.5) * wide
		var b: float = (float(i + 1) / stripes - 0.5) * wide
		var tone: Color = cloth if i % 2 == 0 else pale
		var p: Array[Vector3] = [face * (at + Vector3(a, -FALL, OUT)), face * (at + Vector3(a, 0, 0.03)), face * (at + Vector3(b, 0, 0.03)), face * (at + Vector3(b, -FALL, OUT))]
		sketch.quad(p[0], p[1], p[2], p[3], tone)
		sketch.quad(p[3] - Vector3.UP * 0.02, p[2] - Vector3.UP * 0.02, p[1] - Vector3.UP * 0.02, p[0] - Vector3.UP * 0.02, tone * Color(0.55, 0.55, 0.55))
		sketch.box(face * (at + Vector3((a + b) * 0.5, -FALL - 0.11, OUT)), Vector3(b - a, 0.24, 0.02), tone, face.basis)


## Tiles, slate or a gable to the street, by chance of the house.
func _town_roof() -> void:
	var half: Vector2 = _size * 0.5 + Vector2(0.55, 0.55)
	var kind: int = int(_tint * 29.0) % 3
	var foot: float = high + 0.2
	if _style == &"villa":
		ModernParts.hipped(_big, Basis.IDENTITY, foot, half + Vector2(0.4, 0.4), Vector2(maxf(half.x - half.y, 0.4), 0.2), half.y * 0.62, ModernParts.SLATE if kind == 0 else ModernParts.TILES)
		_chimneys(high + half.y * 0.62, 2)
		return
	var color: Color = ModernParts.SLATE if kind == 1 else ModernParts.TILES
	if kind == 1:
		var up: Vector2 = half - Vector2(1.7, 1.7)
		ModernParts.hipped(_big, Basis.IDENTITY, foot, half, up, 3.6, color)
		ModernParts.hipped(_big, Basis.IDENTITY, foot + 3.6, up, Vector2(maxf(up.x - up.y, 0.3), 0.15), up.y * 0.35, color)
		_dormers(high + 1.55, half.y - 1.25, color)
	else:
		ModernParts.hipped(_big, Basis.IDENTITY, foot, half, Vector2(maxf(half.x - half.y * 0.8, 0.3), 0.15), half.y * 0.82, color)
		if kind == 2:
			_front_gable(Vector3(0, high + 0.1, half.y - 0.5), minf(_size.x * 0.42, 9.0), 4.6, half.y * 0.8, color)
		else:
			_dormers(high + 1.7, half.y - 2.4, color)
	_chimneys(high + half.y * 0.82, maxi(int(_size.x / 11.0), 1))


func _dormers(y: float, z: float, color: Color) -> void:
	var count: int = maxi(int(_size.x / 5.0), 1)
	for i: int in count:
		for side: int in [0, 2]:
			var face := Basis(Vector3.UP, side * PI * 0.5)
			var at := Vector3((i - (count - 1) * 0.5) * _size.x / count * 0.9, y, z)
			_big.box(face * at, Vector3(1.5, 2.0, 2.2), LIGHT, face)
			ModernParts.pane(_big, face * (at + Vector3(0, -0.05, 1.12)), Vector2(1.0, 1.35), face, _rng.randf())
			_fine.box(face * (at + Vector3(0, -0.05, 1.15)), Vector3(0.07, 1.35, 0.05), ModernParts.WHITE, face)
			for slope: float in [-1.0, 1.0]:
				_big.box(face * (at + Vector3(slope * 0.45, 1.2, 0.0)), Vector3(1.10, 0.12, 2.7), color, face * Basis(Vector3.BACK, -slope * 0.5))


## Triangle of wall with two slopes of roof behind it; at = middle of its foot.
func _front_gable(at: Vector3, wide: float, tall: float, back: float, color: Color) -> void:
	var a: Vector3 = at + Vector3(-wide * 0.5, 0, 0)
	var b: Vector3 = at + Vector3(0, tall, 0)
	var c: Vector3 = at + Vector3(wide * 0.5, 0, 0)
	var n: Array[Vector3] = [Vector3.BACK, Vector3.BACK, Vector3.BACK]
	_big.triangle(a, b, c, n, [_wall, _wall, _wall])
	var over := Vector3(0, 0.12, 0.4)
	var deep := Vector3(0, 0, -back)
	_big.quad(a + over + Vector3(-0.4, -0.3, 0), a + deep + Vector3(-0.4, -0.2, 0), b + deep + Vector3.UP * 0.12, b + over, color)
	_big.quad(b + over, b + deep + Vector3.UP * 0.12, c + deep + Vector3(0.4, -0.2, 0), c + over + Vector3(0.4, -0.3, 0), color)
	for side: float in [-1.0, 1.0]:
		var way: Vector3 = b - (a if side < 0.0 else c)
		_big.box(at + Vector3(side * wide * 0.25, tall * 0.5, 0.14), Vector3(way.length(), 0.26, 0.34), LIGHT, Basis(Vector3.BACK, -side * atan2(tall, wide * 0.5)))
	ModernParts.pane(_big, at + Vector3(0, tall * 0.36, 0.05), Vector2(1.3, 1.5), Basis.IDENTITY, _rng.randf())
	_big.box(at + Vector3(0, tall * 0.36, 0.06), Vector3(0.08, 1.5, 0.06), ModernParts.WHITE)
	_big.box(at + Vector3(0, tall * 0.36 - 0.8, 0.1), Vector3(1.7, 0.12, 0.2), LIGHT)


func _chimneys(top: float, count: int) -> void:
	for i: int in count:
		var at := Vector3((i + 0.5 - count * 0.5) * _size.x / count * 0.8, top - 0.4, _rng.randf_range(-0.12, 0.05) * _size.y)
		_big.box(at, Vector3(1.3, 2.8, 0.7), ModernParts.STONE)
		_big.box(at + Vector3.UP * 1.45, Vector3(1.5, 0.16, 0.9), LIGHT)
		for pot: float in [-0.35, 0.35]:
			_big.stick(at + Vector3(pot, 1.5, 0), at + Vector3(pot, 2.0, 0), 0.14, 0.11, 7, ModernParts.TILES)


## Steep roof of slate with dormers, flat on top.
func _mansard(tall: float) -> void:
	var half: Vector2 = _size * 0.5 + Vector2(0.3, 0.3)
	var up: Vector2 = half - Vector2(2.0, 2.0)
	ModernParts.hipped(_big, Basis.IDENTITY, high + 0.2, half, up, tall, ModernParts.SLATE)
	ModernParts.hipped(_big, Basis.IDENTITY, high + 0.2 + tall, up, Vector2(up.x * 0.8, 0.3), 1.2, ModernParts.SLATE)
	_big.box(Vector3(0, high + 0.2 + tall, 0), Vector3(up.x * 2.0 + 0.4, 0.22, up.y * 2.0 + 0.4), LIGHT)
	_dormers(high + 1.75, half.y - 1.35, ModernParts.SLATE)
	_chimneys(high + tall + 1.2, maxi(int(_size.x / 14.0), 2))


## Roof of glass and iron over the door, steps, and the word HOTEL over it.
func _entrance(z: float, wide: float) -> void:
	_big.box(Vector3(0, 3.95, z + 1.5), Vector3(wide, 0.12, 3.0), StreetParts.GLASS)
	_big.box(Vector3(0, 3.95, z + 3.0), Vector3(wide + 0.1, 0.34, 0.12), ModernParts.IRON)
	for side: float in [-1.0, 1.0]:
		_big.box(Vector3(side * wide * 0.5, 3.95, z + 1.5), Vector3(0.12, 0.34, 3.0), ModernParts.IRON)
		_big.stick(Vector3(side * (wide * 0.5 - 0.1), 0, z + 2.9), Vector3(side * (wide * 0.5 - 0.1), 3.9, z + 2.9), 0.08, 0.06, 8, ModernParts.IRON)
		_fine.stick(Vector3(side * (wide * 0.5 + 0.7), 0.1, z + 1.0), Vector3(side * (wide * 0.5 + 0.7), 0.75, z + 1.0), 0.32, 0.42, 10, ModernParts.STONE)
		for k: int in 14:
			var turn := Basis(Vector3(0.6, 0.8, 0), k * 1.9)
			_fine.box(Vector3(side * (wide * 0.5 + 0.7), 1.15 + 0.10 * (k % 5), z + 1.0) + turn.x * 0.22, Vector3(0.36, 0.36, 0.36), Color(0.040, 0.105, 0.035, 1.0), turn)
	for k: int in 2:
		_big.box(Vector3(0, 0.06 + k * 0.13, z + 1.3 - k * 0.35), Vector3(wide - 0.4, 0.14, 1.6 - k * 0.35), ModernParts.GRANITE * Color(1.4, 1.4, 1.35))


## Stone posts and a rail along the edge of a flat roof.
func _balustrade(y: float, half: Vector2) -> void:
	for side: int in 4:
		var face := Basis(Vector3.UP, side * PI * 0.5)
		var wide: float = (half.x if side % 2 == 0 else half.y) * 2.0
		var out: float = half.y if side % 2 == 0 else half.x
		_big.box(face * Vector3(0, y + 0.95, out), Vector3(wide, 0.16, 0.34), LIGHT, face)
		_big.box(face * Vector3(0, y + 0.10, out), Vector3(wide, 0.2, 0.34), LIGHT, face)
		var count: int = int(wide / 0.55)
		for i: int in count + 1:
			var post: bool = i % 8 == 0
			_big.box(face * Vector3((float(i) / count - 0.5) * wide, y + 0.5, out), Vector3(0.42 if post else 0.16, 0.85, 0.36 if post else 0.16), LIGHT, face, MeshSketch.FRONT_AND_SIDES)


func _flag(foot: Vector3) -> void:
	_big.stick(foot, foot + Vector3.UP * 6.0, 0.06, 0.03, 6, ModernParts.WHITE)
	swiss_flag(_big, foot + Vector3(0.05, 5.0, 0), Basis.IDENTITY, 1.5)


## A square red cloth with an upright white cross, in soft waves; `at` = middle of the edge at the pole.
static func swiss_flag(sketch: MeshSketch, at: Vector3, turn: Basis, size: float) -> void:
	const PARTS: int = 8
	var red := Color(0.62, 0.016, 0.016, 1.0)
	var white := Color(0.80, 0.78, 0.74, 1.0)
	for i: int in PARTS:
		for k: int in PARTS:
			var p: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
				var x: float = float(corner.x) / PARTS
				p.append(at + turn * Vector3(x * size, (float(corner.y) / PARTS - 0.5) * size - x * x * 0.12, sin(x * 5.0) * 0.12 * x))
			var cross: bool = (i in [3, 4] and k > 0 and k < 7) or (k in [3, 4] and i > 0 and i < 7)
			sketch.quad(p[0], p[1], p[2], p[3], white if cross else red)
			sketch.quad(p[3], p[2], p[1], p[0], white if cross else red)


## Long and calm: the middle steps forward under a wide gable, one balcony runs along the first floor.
func _classic() -> void:
	var middle: float = 21.0
	var z: float = _size.y * 0.5
	_block(Vector3(0, 0, z), Vector2(middle, 2.4), int(_house.floors), false)
	_front_gable(Vector3(0, high + 0.25, z + 1.2), middle + 0.6, 4.4, 14.0, ModernParts.SLATE)
	for i: int in 7:
		# Flat columns through three floors.
		_big.box(Vector3((i - 3) * middle / 6.0 * 0.985, (_ground + high) * 0.5, z + 1.26), Vector3(0.55, high - _ground - 0.3, 0.22), LIGHT)
	for i: int in 6:
		_big.stick(Vector3((i - 2.5) * 3.4, 0.1, z + 4.0), Vector3((i - 2.5) * 3.4, _ground - 0.25, z + 4.0), 0.30, 0.25, 12, LIGHT)
	_big.box(Vector3(0, _ground - 0.10, z + 2.75), Vector3(18.6, 0.34, 3.2), LIGHT)
	for part: Array in [[Vector3(-9.2, _ground + 0.07, z + 4.2), Vector3(9.2, _ground + 0.07, z + 4.2)], [Vector3(9.2, _ground + 0.07, z + 1.3), Vector3(9.2, _ground + 0.07, z + 4.2)], [Vector3(-9.2, _ground + 0.07, z + 1.3), Vector3(-9.2, _ground + 0.07, z + 4.2)]]:
		StreetParts.railing(_fine, part[0], part[1], 0.95, ModernParts.IRON, 0.2)
	for side: float in [-1.0, 1.0]:
		var from: float = middle * 0.5 + 0.4
		var to: float = _size.x * 0.5 - 1.0
		_big.box(Vector3(side * (from + to) * 0.5, _ground - 0.02, z + 0.6), Vector3(to - from, 0.18, 1.2), LIGHT)
		StreetParts.railing(_fine, Vector3(side * from, _ground + 0.07, z + 1.1), Vector3(side * to, _ground + 0.07, z + 1.1), 0.95, ModernParts.IRON, 0.2)
		for i: int in 5:
			awning(_big, Transform3D.IDENTITY, Vector3(side * lerpf(from + 3.0, to - 3.0, i / 4.0), 3.9, z), 5.4, CLOTHS[1])
		_flag(Vector3(side * 7.5, high + 0.3, z - 1.0))
	ModernParts.hipped(_big, Basis.IDENTITY, high + 0.2, _size * 0.5 - Vector2(0.6, 0.6), Vector2(_size.x * 0.5 - 9.0, 0.4), 4.6, ModernParts.SLATE)
	_balustrade(high + 0.2, _size * 0.5 + Vector2(0.2, 0.2))
	_chimneys(high + 4.4, 6)
	_letters(Vector3(0, high + 1.55, z + 1.36), Basis.IDENTITY, "HOTEL", 1.1)


## Three pavilions with domes of slate over a steep roof.
func _grand() -> void:
	_mansard(4.2)
	var z: float = _size.y * 0.5
	for x: float in [-1.0, 0.0, 1.0]:
		var wide: float = 13.0 if x == 0.0 else 10.0
		var at := Vector3(x * (_size.x * 0.5 - wide * 0.5 - 0.02), 0, z - wide * 0.5 + 1.4)
		_block(at, Vector2(wide, wide), int(_house.floors) + 1, false)
		var top: float = high + _storey
		_dome(at + Vector3.UP * (top + 0.25), wide * 0.54, 7.4 if x == 0.0 else 5.4)
		if x == 0.0:
			_flag(at + Vector3.UP * (top + 7.2))
	_entrance(z + 1.4, 7.0)
	for i: int in 4:
		for side: float in [-1.0, 1.0]:
			awning(_big, Transform3D.IDENTITY, Vector3(side * (11.0 + i * 7.4), 3.9, z), 6.4, CLOTHS[0])
	_letters(Vector3(0, _ground + 0.5, z + 1.5), Basis.IDENTITY, "GRAND HOTEL", 0.75)


## Taller than its neighbours: towers with pointed caps at the corners, curved gables between them.
func _palace() -> void:
	_mansard(4.6)
	var z: float = _size.y * 0.5
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (_size.x * 0.5 - 4.2), 0, z - 3.4)
		_block(at, Vector2(9.0, 9.0), int(_house.floors) + 1, false)
		var top: float = high + _storey + 0.25
		_dome(at + Vector3.UP * top, 4.9, 3.6)
		_big.stick(at + Vector3.UP * (top + 3.2), at + Vector3.UP * (top + 5.0), 1.5, 1.4, 8, LIGHT)
		_dome(at + Vector3.UP * (top + 5.0), 1.9, 2.4)
	for i: int in 3:
		var x: float = (i - 1) * 25.0
		var wide: float = 13.0 if i == 1 else 9.0
		# A gable in steps that follow a curve.
		for k: int in 8:
			var t: float = (k + 0.5) / 8.0
			_big.box(Vector3(x, high + 0.2 + k * 0.8 + 0.4, z - 0.2), Vector3(wide * sqrt(1.0 - t * t * 0.92), 0.81, 0.7), _wall)
			_big.box(Vector3(x, high + 0.2 + k * 0.8 + 0.8, z - 0.2), Vector3(wide * sqrt(1.0 - t * t * 0.92) + 0.3, 0.12, 0.9), LIGHT)
		for w: float in [-0.22, 0.0, 0.22]:
			ModernParts.pane(_big, Vector3(x + w * wide, high + 2.4, z + 0.17), Vector2(1.2, 2.2), Basis.IDENTITY, _rng.randf())
	_entrance(z, 8.0)
	_balcony(Transform3D.IDENTITY, Vector3(0, _ground + 0.1, z), 22.0)
	_letters(Vector3(0, high + 5.0, z + 0.2), Basis.IDENTITY, "PALACE", 0.8)


func _plain_hotel() -> void:
	_mansard(3.8)
	_entrance(_size.y * 0.5, 5.0)
	var count: int = int(_size.x / 7.0)
	for i: int in count:
		var x: float = (i - (count - 1) * 0.5) * _size.x / count
		if absf(x) > 4.6:
			awning(_big, Transform3D.IDENTITY, Vector3(x, 3.9, _size.y * 0.5), 5.0, CLOTHS[int(_tint * 19.0) % CLOTHS.size()])
	_letters(Vector3(0, high - 0.75, _size.y * 0.5 + 0.12), Basis.IDENTITY, "HOTEL", 0.75)


## Low, with a hall under a wide dome and a terrace with columns towards the lake.
func _casino() -> void:
	var z: float = _size.y * 0.5
	_block(Vector3(0, 0, z - 6.0), Vector2(19.0, 15.0), int(_house.floors) + 1, false)
	_dome(Vector3(0, high + _storey + 0.3, z - 6.0), 9.2, 7.6, ModernParts.COPPER)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (_size.x * 0.5 - 5.0), 0, z - 4.6)
		_block(at, Vector2(10.4, 10.4), int(_house.floors) + 1, false)
		_dome(at + Vector3.UP * (high + _storey + 0.25), 5.4, 3.8, ModernParts.COPPER)
	ModernParts.hipped(_big, Basis.IDENTITY, high + 0.2, _size * 0.5 - Vector2(1, 1), Vector2(_size.x * 0.5 - 8.0, 1.0), 2.6, ModernParts.SLATE)
	_balustrade(high + 0.2, _size * 0.5 + Vector2(0.2, 0.2))
	_entrance(z + 1.5, 8.0)
	_letters(Vector3(0, high + 1.4, z + 1.62), Basis.IDENTITY, "KURSAAL", 0.9)


func _dome(foot: Vector3, radius: float, tall: float, color: Color = ModernParts.SLATE) -> void:
	const STEPS: int = 7
	for step: int in STEPS:
		var from: float = float(step) / STEPS
		var to: float = float(step + 1) / STEPS
		ModernParts.ring(_big, Basis.IDENTITY, foot + Vector3.UP * from * tall, radius * sqrt(1.0 - from * from * 0.96), radius * sqrt(1.0 - to * to * 0.96), (to - from) * tall, 12, color)
	_big.stick(foot + Vector3.UP * tall, foot + Vector3.UP * (tall + 1.0), radius * 0.17, radius * 0.14, 8, LIGHT)
	_big.stick(foot + Vector3.UP * (tall + 1.0), foot + Vector3.UP * (tall + 2.6), radius * 0.17, 0.02, 8, color)
