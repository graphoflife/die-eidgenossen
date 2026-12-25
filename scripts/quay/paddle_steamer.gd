class_name PaddleSteamer
extends Node3D
## A saloon steamer with paddle wheels, as they ran on Lake Lucerne since the
## 1900s. Sizes near those of the real ones, no ship copied, no name written.
## y = 0 is the water, the bow looks to -z.

const LONG: float = 62.0
const WIDE: float = 7.4                 ## hull; twice as wide over the paddle boxes
const DECK: float = 1.55
const UPPER: float = 4.15
const WHEEL: float = 3.5                ## radius of the paddle boxes
const WHITE := Color(0.80, 0.78, 0.73, 0.3)
const BLACK := Color(0.022, 0.022, 0.024, 0.3)
const RED := Color(0.240, 0.030, 0.020, 0.3)
const GOLD := Color(0.560, 0.360, 0.080, 0.3)
const FUNNEL := Color(0.700, 0.480, 0.180, 0.3)
const DECK_WOOD := Color(0.360, 0.235, 0.125, 0.3)
const TEAK := Color(0.200, 0.085, 0.032, 0.3)
const CANVAS := Color(0.74, 0.70, 0.60, 1.0)

@export var steams: bool = true
@export var detail_reach: float = 320.0

var _big := MeshSketch.new()
var _fine := MeshSketch.new()
var _time: float = 0.0


func _ready() -> void:
	_hull()
	_saloons()
	_paddle_boxes()
	_upper_deck()
	_funnel()
	_masts()
	ModernParts.add_mesh(self, _big)
	ModernParts.add_mesh(self, _fine, Vector3.ZERO, detail_reach, false)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	BuildingParts.add_box(body, Vector3(0, 1.2, 0), Vector3(WIDE, 6.0, LONG - 7.0))
	BuildingParts.add_box(body, Vector3(0, 1.8, 0), Vector3(WIDE * 1.95, 5.6, WHEEL * 2.0))
	if steams:
		var smoke := RoofSmoke.new()
		smoke.position = Vector3(0, 13.2, 2.0)
		add_child(smoke)


func _process(delta: float) -> void:
	_time += delta
	rotation.z = 0.006 * sin(_time * 0.7)


## Half the breadth of the deck at this share of the length, 0 = bow, 1 = stern.
static func _breadth(share: float) -> float:
	var bow: float = pow(clampf(share / 0.34, 0.0, 1.0), 0.72)
	var stern: float = pow(clampf((1.0 - share) / 0.17, 0.0, 1.0), 0.45)
	return maxf(WIDE * 0.5 * minf(bow, stern), 0.04)


## The deck rises towards both ends.
static func _sheer(share: float) -> float:
	return DECK + 1.15 * pow(maxf(0.42 - share, 0.0) / 0.42, 2.0) + 0.45 * pow(maxf(share - 0.6, 0.0) / 0.4, 2.0)


func _hull() -> void:
	const STATIONS: int = 44
	# Red below, a white band, black rail: colour of each strip from the keel up.
	var tints: Array[Color] = [RED, RED, RED, WHITE, WHITE, WHITE, GOLD, WHITE, TEAK]
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i: int in STATIONS + 1:
			var share: float = float(i) / STATIONS
			var half: float = _breadth(share)
			var top: float = _sheer(share)
			# The stem leans forward, the round stern hangs over.
			var z: float = (share - 0.5) * LONG
			var line := PackedVector3Array()
			for p: Vector2 in [Vector2(0.05, -1.5), Vector2(0.62, -1.42), Vector2(0.90, -0.8), Vector2(0.97, 0.22), Vector2(0.985, 0.9), Vector2(0.99, -1.0), Vector2(1.0, -2.0), Vector2(1.0, -3.0), Vector2(1.0, -4.0), Vector2(1.015, -5.0)]:
				var y: float = p.y
				if y == -1.0 and p.x == 0.99: y = top - 0.42
				elif y == -2.0: y = top - 0.16
				elif y == -3.0: y = top - 0.08
				elif y == -4.0: y = top + 0.72
				elif y == -5.0: y = top + 0.80
				var lower: float = clampf((top - y) / (top + 1.5), 0.0, 1.0)
				var pull: float = 1.6 * lower * smoothstep(0.12, 0.0, share) - 3.4 * lower * smoothstep(0.86, 1.0, share)
				line.append(Vector3(side * half * p.x * lerpf(1.0, 0.86, lower * smoothstep(0.8, 1.0, share)), y, z + pull))
			rows.append(line)
		# Clockwise from outside: on the right side the rows run to the left.
		RoundShapes.skin(_big, rows, tints, Transform3D.IDENTITY, side < 0.0)
		# Inner side of the bulwark.
		var inner: Array[PackedVector3Array] = []
		for row: PackedVector3Array in rows:
			inner.append(PackedVector3Array([row[7] - Vector3(side * 0.06, 0, 0), row[9] - Vector3(side * 0.06, 0, 0)]))
		RoundShapes.skin(_big, inner, [WHITE * Color(0.85, 0.85, 0.85)] as Array[Color], Transform3D.IDENTITY, side > 0.0)
		for i: int in 34:
			var share: float = 0.12 + 0.78 * i / 33.0
			if absf(share - 0.5) * LONG > WHEEL + 0.6:
				var at := Vector3(side * (_breadth(share) + 0.0), 0.62, (share - 0.5) * LONG)
				_fine.disc(at + Vector3(side * 0.03, 0, 0), Vector3(side, 0, 0), 0.19, 10, GOLD)
				_fine.disc(at + Vector3(side * 0.045, 0, 0), Vector3(side, 0, 0), 0.14, 10, BLACK)
	# Deck.
	for i: int in STATIONS:
		var a: float = float(i) / STATIONS
		var b: float = float(i + 1) / STATIONS
		var za: float = (a - 0.5) * LONG
		var zb: float = (b - 0.5) * LONG
		_big.quad(Vector3(-_breadth(a), _sheer(a) - 0.08, za), Vector3(_breadth(a), _sheer(a) - 0.08, za), Vector3(_breadth(b), _sheer(b) - 0.08, zb), Vector3(-_breadth(b), _sheer(b) - 0.08, zb), DECK_WOOD)
	# Gold scrolls at the bow.
	for side: float in [-1.0, 1.0]:
		for k: int in 6:
			var share: float = 0.025 + k * 0.012
			_fine.box(Vector3(side * (_breadth(share) + 0.02), _sheer(share) - 0.62 + 0.10 * sin(k * 1.8), (share - 0.5) * LONG + 0.3), Vector3(0.05, 0.10, 0.62), GOLD, Basis(Vector3.UP, side * 0.30))


## Long rooms with many windows on the main deck, before and behind the engine.
func _saloons() -> void:
	const HIGH: float = UPPER - DECK - 0.1
	for part: Array in [[-17.5, -4.6, 5.3], [4.6, 24.0, 5.9], [-4.6, 4.6, 6.6]]:
		var from: float = part[0]
		var to: float = part[1]
		var wide: float = part[2]
		_big.box(Vector3(0, DECK + HIGH * 0.5, (from + to) * 0.5), Vector3(wide, HIGH, to - from), WHITE)
		if wide > 6.5:
			continue
		var count: int = roundi((to - from) / 1.45)
		for side: float in [-1.0, 1.0]:
			var face := Basis(Vector3.UP, side * PI * 0.5)
			for i: int in count:
				var z: float = from + (i + 0.5) * (to - from) / count
				ModernParts.pane(_big, Vector3(side * (wide * 0.5 + 0.02), DECK + 1.42, z), Vector2(0.98, 1.15), face, 0.3 + 0.3 * fposmod(i * 0.37, 1.0))
				_fine.box(Vector3(side * (wide * 0.5 + 0.03), DECK + 0.42, z), Vector3(0.04, 0.62, 1.05), Color(0.62, 0.60, 0.55, 0.3))
				_fine.box(Vector3(side * (wide * 0.5 + 0.05), DECK + 2.07, z), Vector3(0.06, 0.07, 1.15), GOLD)
		for end: float in [from, to]:
			var out: float = signf(end - (from + to) * 0.5)
			var face := Basis(Vector3.UP, 0.0 if out > 0.0 else PI)
			for x: float in [-1.7, 0.0, 1.7]:
				ModernParts.pane(_big, Vector3(x, DECK + (1.42 if x != 0.0 else 1.1), end + out * 0.02), Vector2(0.95, 1.2 if x != 0.0 else 2.0), face, 0.4)


## Round boxes over the wheels, with rays and a gilded star; dark slits below where the wheel turns.
func _paddle_boxes() -> void:
	const PARTS: int = 18
	var middle := Vector3(0, 0.75, 0)
	for side: float in [-1.0, 1.0]:
		var near: float = side * WIDE * 0.5
		var far: float = side * WIDE * 0.97
		for i: int in PARTS:
			var a: float = PI * i / PARTS
			var b: float = PI * (i + 1) / PARTS
			var pa: Vector3 = middle + Vector3(0, sin(a), -cos(a)) * WHEEL
			var pb: Vector3 = middle + Vector3(0, sin(b), -cos(b)) * WHEEL
			var p: Array[Vector3] = [Vector3(near, pa.y, pa.z), Vector3(far, pa.y, pa.z), Vector3(far, pb.y, pb.z), Vector3(near, pb.y, pb.z)]
			if side > 0.0:
				p.reverse()
			_big.quad(p[0], p[1], p[2], p[3], WHITE)
			var out: Array[Vector3] = [Vector3(side, 0, 0), Vector3(side, 0, 0), Vector3(side, 0, 0)]
			var hub := Vector3(far, middle.y, middle.z)
			var tone: Color = WHITE if i % 2 == 0 else WHITE * Color(0.80, 0.82, 0.84)
			if side > 0.0:
				_big.triangle(hub, Vector3(far, pa.y, pa.z), Vector3(far, pb.y, pb.z), out, [tone, tone, tone])
			else:
				_big.triangle(hub, Vector3(far, pb.y, pb.z), Vector3(far, pa.y, pa.z), out, [tone, tone, tone])
			_big.stick(Vector3(far + side * 0.02, pa.y, pa.z), Vector3(far + side * 0.02, pb.y, pb.z), 0.07, 0.07, 5, GOLD)
			if i % 2 == 0 and i > 0:
				_fine.stick(hub + Vector3(side * 0.02, 0, 0) + (pa - middle) * 0.34, hub + Vector3(side * 0.02, 0, 0) + (pa - middle) * 0.93, 0.03, 0.05, 4, GOLD)
		_big.disc(Vector3(far + side * 0.03, middle.y + 0.55, 0), Vector3(side, 0, 0), 1.02, 18, Color(0.55, 0.03, 0.025, 0.3))
		RoundShapes.ring(_big, Vector3(far + side * 0.04, middle.y + 0.55, 0), Vector3.RIGHT, 1.02, 0.07, GOLD, 18)
		for k: int in 8:
			var ray := Vector3(0, sin(TAU * k / 8.0), cos(TAU * k / 8.0))
			_fine.stick(Vector3(far + side * 0.05, middle.y + 0.55, 0) + ray * 0.12, Vector3(far + side * 0.05, middle.y + 0.55, 0) + ray * 0.80, 0.09, 0.012, 4, GOLD)
		# Below the box the wheel itself.
		_big.box(Vector3((near + far) * 0.5, 0.40, 0), Vector3(absf(far - near) - 0.1, 0.72, WHEEL * 2.0 - 0.2), BLACK)
		for k: int in 9:
			_big.box(Vector3((near + far) * 0.5, 0.05, (k - 4) * 0.72), Vector3(absf(far - near) - 0.04, 0.9, 0.10), RED, Basis(Vector3.RIGHT, (k - 4) * 0.16))
		# Sponsons: the deck beside the boxes runs out to them in a curve.
		for end: float in [-1.0, 1.0]:
			for k: int in 5:
				var t: float = (k + 0.5) / 5.0
				_big.box(Vector3(side * (WIDE * 0.5 + WIDE * 0.47 * (1.0 - t) * 0.5), DECK - 0.12, end * (WHEEL + t * 3.4)), Vector3(WIDE * 0.47 * (1.0 - t) + 0.1, 0.2, 0.70), WHITE)


func _upper_deck() -> void:
	# The deck, wide in the middle, with rails all round.
	var outline: Array[Vector2] = [Vector2(2.6, -19.5), Vector2(3.4, -15.0), Vector2(3.6, -4.4), Vector2(WIDE * 0.97, -3.2), Vector2(WIDE * 0.97, 3.2), Vector2(3.6, 4.4), Vector2(3.6, 21.0), Vector2(2.7, 25.5)]
	for i: int in outline.size() - 1:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[i + 1]
		_big.quad(Vector3(-a.x, UPPER, a.y), Vector3(a.x, UPPER, a.y), Vector3(b.x, UPPER, b.y), Vector3(-b.x, UPPER, b.y), DECK_WOOD)
		_big.quad(Vector3(-b.x, UPPER - 0.2, b.y), Vector3(b.x, UPPER - 0.2, b.y), Vector3(a.x, UPPER - 0.2, a.y), Vector3(-a.x, UPPER - 0.2, a.y), WHITE)
		for side: float in [-1.0, 1.0]:
			var from := Vector3(side * a.x, UPPER, a.y)
			var to := Vector3(side * b.x, UPPER, b.y)
			var way: Vector3 = to - from
			_big.box((from + to) * 0.5 - Vector3.UP * 0.1, Vector3(0.10, 0.24, way.length()), WHITE, Basis.looking_at(way))
			var posts: int = maxi(roundi(way.length() / 1.6), 1)
			for k: int in posts:
				StreetParts.railing(_fine, from.lerp(to, float(k) / posts), from.lerp(to, float(k + 1) / posts), 1.0, WHITE, 0.4)
	for end: Vector2 in [outline[0], outline[-1]]:
		StreetParts.railing(_fine, Vector3(-end.x, UPPER, end.y), Vector3(end.x, UPPER, end.y), 1.0, WHITE, 0.4)
	# Posts below the parts that hang over.
	for i: int in 7:
		for side: float in [-1.0, 1.0]:
			_fine.stick(Vector3(side * 3.4, DECK, 6.0 + i * 2.6), Vector3(side * 3.4, UPPER, 6.0 + i * 2.6), 0.05, 0.05, 6, WHITE)
	# First-class room behind the funnel, wheelhouse before it.
	_big.box(Vector3(0, UPPER + 1.15, 9.0), Vector3(4.6, 2.3, 9.0), TEAK)
	_big.box(Vector3(0, UPPER + 2.36, 9.0), Vector3(5.2, 0.14, 9.8), WHITE)
	for side: float in [-1.0, 1.0]:
		for i: int in 6:
			ModernParts.pane(_big, Vector3(side * 2.32, UPPER + 1.35, 5.4 + i * 1.44), Vector2(1.05, 1.15), Basis(Vector3.UP, side * PI * 0.5), 0.5)
	_big.box(Vector3(0, UPPER + 1.25, -6.4), Vector3(2.7, 2.5, 2.3), TEAK)
	_big.box(Vector3(0, UPPER + 2.58, -6.4), Vector3(3.3, 0.16, 3.0), WHITE)
	for x: float in [-0.85, 0.0, 0.85]:
		ModernParts.pane(_big, Vector3(x, UPPER + 1.70, -7.57), Vector2(0.72, 0.95), Basis(Vector3.UP, PI), 0.2)
	for side: float in [-1.0, 1.0]:
		ModernParts.pane(_big, Vector3(side * 1.37, UPPER + 1.70, -6.4), Vector2(1.5, 0.95), Basis(Vector3.UP, side * PI * 0.5), 0.2)
	# Sun roof of cloth over the stern and before the wheelhouse.
	for part: Vector2 in [Vector2(14.2, 25.0), Vector2(-18.8, -9.0)]:
		var from: float = part.x
		var to: float = part.y
		var steps: int = 5
		for i: int in steps:
			var a: float = lerpf(from, to, float(i) / steps)
			var b: float = lerpf(from, to, float(i + 1) / steps)
			for side: float in [-1.0, 1.0]:
				var p: Array[Vector3] = [Vector3(side * 3.1, UPPER + 2.25, a), Vector3(0, UPPER + 2.55, a), Vector3(0, UPPER + 2.55, b), Vector3(side * 3.1, UPPER + 2.25, b)]
				if side < 0.0:
					p.reverse()
				p.reverse()
				_big.quad(p[0], p[1], p[2], p[3], CANVAS)
				_big.quad(p[3] - Vector3.UP * 0.03, p[2] - Vector3.UP * 0.03, p[1] - Vector3.UP * 0.03, p[0] - Vector3.UP * 0.03, CANVAS * Color(0.6, 0.6, 0.6))
				_big.box(Vector3(side * 3.1, UPPER + 2.14, (a + b) * 0.5), Vector3(0.03, 0.24, b - a), CANVAS if i % 2 == 0 else Color(0.55, 0.13, 0.05, 1.0))
				_fine.stick(Vector3(side * 3.1, UPPER, a), Vector3(side * 3.1, UPPER + 2.26, a), 0.035, 0.035, 5, WHITE)
	# Benches back to back.
	for i: int in 5:
		for turn: float in [0.0, PI]:
			StreetParts.bench(_fine, Transform3D(Basis(Vector3.UP, turn), Vector3(-1.2 if i % 2 == 0 else 1.2, UPPER, 15.6 + i * 1.8 + (0.32 if turn == 0.0 else -0.32))))
	# Two boats in their davits.
	for side: float in [-1.0, 1.0]:
		RoundShapes.body(_big, [Vector4(-2.4, 0.4, 0.02, 0.05), Vector4(-1.7, 0.22, 0.55, 0.32), Vector4(0.0, 0.15, 0.78, 0.40), Vector4(1.6, 0.22, 0.60, 0.32), Vector4(2.2, 0.38, 0.03, 0.08)] as Array[Vector4], 2.2, WHITE, Transform3D(Basis.IDENTITY, Vector3(side * 5.4, UPPER + 1.5, 0.0)), 12)
		_big.box(Vector3(side * 5.4, UPPER + 1.80, 0), Vector3(1.0, 0.12, 3.4), CANVAS)
		for z: float in [-1.6, 1.6]:
			_fine.stick(Vector3(side * 4.4, UPPER, z), Vector3(side * 4.5, UPPER + 2.4, z), 0.06, 0.05, 6, WHITE)
			_fine.stick(Vector3(side * 4.5, UPPER + 2.4, z), Vector3(side * 5.4, UPPER + 2.5, z), 0.05, 0.04, 6, WHITE)


func _funnel() -> void:
	var foot := Vector3(0, UPPER, 1.5)
	var lean := Vector3(0, 1.0, 0.07)
	_big.stick(foot, foot + lean * 0.8, 1.05, 0.85, 18, WHITE)
	_big.stick(foot + lean * 0.8, foot + lean * 7.0, 0.80, 0.76, 18, FUNNEL)
	_big.stick(foot + lean * 7.0, foot + lean * 8.7, 0.78, 0.78, 18, BLACK)
	for up: float in [2.6, 6.9]:
		_big.stick(foot + lean * up, foot + lean * (up + 0.12), 0.84, 0.84, 18, BLACK)
	_big.disc(foot + lean * 8.6, Vector3.UP, 0.76, 18, Color(0.004, 0.004, 0.004, 0.3))
	_big.stick(foot + Vector3(0, 0.6, -1.0), foot + Vector3(0, 6.4, -0.72), 0.09, 0.07, 8, GOLD)
	_big.stick(foot + Vector3(0, 6.4, -0.72), foot + Vector3(0, 6.9, -0.70), 0.14, 0.12, 8, GOLD, true)
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.6, 3.8]:
			_fine.stick(foot + lean * 6.8 + Vector3(side * 0.7, 0, 0), foot + Vector3(side * 3.2, 0.1, z), 0.014, 0.014, 4, BLACK)
		_big.stick(Vector3(side * 1.7, UPPER, -3.2), Vector3(side * 1.7, UPPER + 1.5, -3.2), 0.24, 0.24, 10, WHITE)
		_big.stick(Vector3(side * 1.7, UPPER + 1.45, -3.1), Vector3(side * 1.7, UPPER + 1.75, -3.75), 0.26, 0.42, 10, WHITE)


func _masts() -> void:
	_big.stick(Vector3(0, DECK, -20.5), Vector3(0, 13.0, -19.7), 0.14, 0.06, 8, TEAK)
	_fine.stick(Vector3(0, 12.6, -19.7), Vector3(0, _sheer(0.0) + 0.8, -30.8), 0.012, 0.012, 3, BLACK)
	_fine.stick(Vector3(0, 12.6, -19.7), Vector3(0, UPPER + 8.0, 1.5), 0.012, 0.012, 3, BLACK)
	_big.stick(Vector3(0, _sheer(1.0), 29.6), Vector3(0, 6.6, 31.6), 0.07, 0.035, 6, TEAK)
	FrontHouse.swiss_flag(_big, Vector3(0, 5.6, 31.4), Basis(Vector3.UP, -PI * 0.5), 1.9)
	_big.stick(Vector3(0, _sheer(0.0), -30.4), Vector3(0, 5.2, -30.8), 0.05, 0.03, 6, TEAK)
	FrontHouse.swiss_flag(_big, Vector3(0, 4.7, -30.7), Basis(Vector3.UP, -PI * 0.5), 0.8)
