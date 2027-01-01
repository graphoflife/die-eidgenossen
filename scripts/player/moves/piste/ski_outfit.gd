class_name SkiOutfit
extends RefCounted
## Helmet, goggles, gloves, boots and a suit over any figure, woman or man, for
## as long as they ski. The figure's own clothes only wait, hidden; take_off()
## gives them back. Skinned to the same bones, so every movement fits.

enum Kind {
	## Own clothes, only boots and skis.
	OWN,
	## Tight race suit.
	RACE,
	## Warm jacket and trousers.
	JACKET,
}

## Main, second, accent, trousers, helmet, glass of the goggles.
const COLORS: Dictionary = {
	Kind.RACE: [Color(0.030, 0.150, 0.180), Color(0.700, 0.680, 0.620), Color(0.700, 0.130, 0.035), Color(0.030, 0.150, 0.180), Color(0.700, 0.690, 0.650), Color(0.30, 0.10, 0.03)],
	Kind.JACKET: [Color(0.560, 0.270, 0.030), Color(0.050, 0.070, 0.090), Color(0.640, 0.600, 0.500), Color(0.050, 0.072, 0.095), Color(0.060, 0.090, 0.110), Color(0.05, 0.12, 0.16)],
}
const EYES: float = 1.682
## Lower and upper edge of the light band of the race suit, metres.
const STRIPE := Vector2(1.225, 1.345)
## Height of the coloured edge at the hem of the warm jacket, metres.
const JACKET_HEM: float = 0.070

var kind: Kind = Kind.RACE

var _figure: Figure
var _bones: Skeleton3D
var _suit: MeshInstance3D
## What was visible before: node -> bool.
var _hidden: Dictionary = {}
var _s := BodySketch.new()
var _woman: bool = false
var _w: float = 1.0


## The race suit as clothes one walks about in, in the colours of this look.
static func draw_suit(sketch: BodySketch, look: FigureLook) -> void:
	var one := SkiOutfit.new()
	one._s = sketch
	one._woman = look.woman
	one._w = clampf(look.stoutness, 0.85, 1.5)
	for side: float in [-1.0, 1.0]:
		one._boot(side, look.leather, look.trim_color)
		one._leg(side, look.hose_left, look.second_color)
		one._arm(side, look.main_color, look.second_color)
		one._glove(side)
	one._trunk(look.main_color, look.second_color, look.trim_color)
	one._neck(look.main_color)


static func draw_helmet(sketch: BodySketch, shell: Color, accent: Color) -> void:
	var one := SkiOutfit.new()
	one._s = sketch
	one._helmet(shell, accent)
	one._goggles(COLORS[Kind.RACE][5], accent)


func put_on(figure: Figure, p_kind: Kind) -> void:
	kind = p_kind
	_figure = figure
	for child: Node in figure.get_children():
		if child is Skeleton3D:
			_bones = child
	_woman = figure.look.woman
	_w = clampf(figure.look.stoutness, 0.85, 1.5)
	_draw()
	_suit = MeshInstance3D.new()
	_suit.mesh = _s.commit(false)
	var body: MeshInstance3D = _bones.get_child(0)
	_suit.material_override = body.material_override
	_bones.add_child(_suit)
	_suit.skin = body.skin
	_suit.skeleton = _suit.get_path_to(_bones)
	keep_on()


## Every frame: seasons and capes may switch their own parts on again.
func keep_on() -> void:
	if kind == Kind.OWN or not is_instance_valid(_figure):
		return
	for part: Node in _bones.get_children() + _figure.get_children():
		var shown := part as MeshInstance3D
		# The face stays: it is the only part that can blink.
		if shown == null or shown == _suit or shown.find_blend_shape_by_name(&"blink") >= 0:
			continue
		if not _hidden.has(shown):
			_hidden[shown] = shown.visible
		shown.visible = false


func take_off() -> void:
	if is_instance_valid(_suit):
		_suit.queue_free()
	for part: Variant in _hidden:
		if is_instance_valid(part):
			(part as MeshInstance3D).visible = _hidden[part]
	_hidden.clear()
	if is_instance_valid(_figure):
		# Cloak and fur follow the season as before.
		_figure._dress_for(Season.current)


# --- Drawing -------------------------------------------------------------------------

func _draw() -> void:
	var c: Array = COLORS.get(kind, COLORS[Kind.RACE])
	for side: float in [-1.0, 1.0]:
		_boot(side, Color(0.085, 0.090, 0.100) if kind == Kind.RACE else Color(0.42, 0.41, 0.38), c[2])
		if kind != Kind.OWN:
			_leg(side, c[3], c[1])
			_arm(side, c[0], c[1])
			_glove(side)
	if kind == Kind.OWN:
		return
	_trunk(c[0], c[1], c[2])
	_neck(c[1] if kind == Kind.JACKET else c[0])
	_helmet(c[4], c[2])
	_goggles(c[5], c[1])


static func _ring(y: float, wide: float, front: float, back: float, color: Color, x: float = 0.0, z: float = 0.0) -> BodySketch.Ring:
	return BodySketch.ring(y, wide, front, back, color, 0.0, x, z)


## Stiff shells: they turn with foot and shin and do not bend like shoes.
func _boot(side: float, c: Color, dark: Color) -> void:
	var x: float = side * 0.098
	var foot: int = FigureRig.FOOT_L if side < 0.0 else FigureRig.FOOT_R
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	_s.part = foot
	_s.boxy = 2.7
	var shell: Array[BodySketch.Ring] = []
	for p: Array in [[0.074, 0.022, 0.032, 0.036], [0.062, 0.037, 0.043, 0.066], [0.018, 0.041, 0.045, 0.092], [-0.040, 0.043, 0.045, 0.082], [-0.090, 0.046, 0.045, 0.054], [-0.145, 0.045, 0.044, 0.036], [-0.188, 0.036, 0.042, 0.027], [-0.207, 0.022, 0.038, 0.016]]:
		shell.append(BodySketch.Ring.new(Vector3(x, 0.040, p[0]), p[1], p[2], p[3], c, 0.0, turn))
	_s.loft(shell, 18, BodySketch.Stuff.LEATHER, true, 2)
	for z: float in [-0.090]:  # one large buckle
		_s.rope([Vector3(x - 0.044, 0.070, z), Vector3(x - 0.026, 0.098 + (z + 0.125) * 0.35, z), Vector3(x + 0.026, 0.098 + (z + 0.125) * 0.35, z), Vector3(x + 0.044, 0.070, z)], [0.013, 0.013, 0.013, 0.013], 6, BodySketch.Stuff.METAL, Color(0.35, 0.36, 0.38), 0.6)
	_s.part = foot - 1
	_s.boxy = 2.2
	_s.loft([_ring(0.085, 0.045, 0.055, 0.054, c * 0.9, x, 0.012), _ring(0.140, 0.046, 0.053, 0.055, c * 0.95, x, 0.010), _ring(0.230, 0.052, 0.055, 0.064, c, x, 0.006), _ring(0.315, 0.062, 0.064, 0.074, c, x, 0.004),
			_ring(0.340, 0.061, 0.064, 0.073, dark, x, 0.004), _ring(0.345, 0.053, 0.056, 0.064, dark * 0.4, x, 0.004)], 20, BodySketch.Stuff.LEATHER, false, 2)
	for y: float in [0.245]:
		_s.rope([Vector3(x - 0.054, y, -0.026), Vector3(x - 0.028, y + 0.004, -0.056), Vector3(x + 0.028, y + 0.004, -0.056), Vector3(x + 0.054, y, -0.026)], [0.013, 0.013, 0.013, 0.013], 6, BodySketch.Stuff.METAL, Color(0.35, 0.36, 0.38), 0.6)
	_s.boxy = 2.0


func _leg(side: float, c: Color, band: Color) -> void:
	_s.part = FigureRig.Part.LEG
	var slim: float = 0.94 if _woman else 1.0
	var t: float = 0.004 if kind == Kind.RACE else 0.021
	var x: float = side * 0.097
	var rings: Array[BodySketch.Ring] = [
		_ring(0.300 if kind == Kind.RACE else 0.225, 0.062 * slim + t, 0.058 + t, 0.070 + t, c * 0.8, x, 0.006),
		_ring(0.385, 0.060 * slim + t, 0.054 + t, 0.068 + t, c, x, 0.004),
		_ring(0.450, 0.055 * slim + t, 0.056 + t, 0.055 + t, c, x, 0.0),
		_ring(0.505, 0.057 * slim + t, 0.064 + t, 0.052 + t, c * 1.05, x, -0.004),
		_ring(0.560, 0.063 * slim + t, 0.066 + t, 0.061 + t, c, x, 0.0),
		_ring(0.650, 0.074 + t, 0.083 + t, 0.074 + t, c, side * 0.095, 0.0),
		_ring(0.760, 0.086 * _w + t, 0.093 * _w + t, 0.086 + t, c, side * 0.093, 0.002),
		_ring(0.850, 0.093 * _w + t * 0.7, 0.093 * _w + t, 0.099 * _w + t, c, side * 0.090, 0.008),
		_ring(0.920, 0.092 * _w + t * 0.5, 0.089 * _w + t, 0.121 * _w + t, c, side * 0.080, 0.010),
		_ring(0.985, 0.082 * _w + t * 0.4, 0.083 * _w + t, 0.108 * _w + t, c, side * 0.070, 0.008)]
	if kind == Kind.JACKET:  # the waistband lies flat under the jacket
		rings[8].back -= 0.012
		rings[9].back -= 0.045
	_s.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)
	if kind == Kind.RACE:  # a light stripe down the outside
		var stripe: Array[Vector3] = []
		for r: BodySketch.Ring in rings.slice(1, 8):
			stripe.append(Vector3(r.at.x + side * (r.wide + 0.002), r.at.y, r.at.z))
		_s.rope(stripe, [0.004, 0.006, 0.006, 0.007, 0.007, 0.007, 0.006], 8, BodySketch.Stuff.FELT, band, 3.6, 2)


func _trunk(c: Color, second: Color, accent: Color) -> void:
	var bust: float = 0.024 if _woman else 0.0
	var n: float = 0.88 if _woman else 1.0
	var t: float = 0.004 if kind == Kind.RACE else 0.026
	var low: float = 0.955 if kind == Kind.RACE else 0.865
	var hem: Color = c if kind == Kind.RACE else second
	_s.part = FigureRig.Part.TORSO
	_s.boxy = 2.3
	var hips: float = 1.08 if _woman else 1.0
	var rings: Array[BodySketch.Ring] = [
		_ring(low, 0.160 * _w * hips + t, 0.110 * _w + t, 0.126 * _w + t, hem * 0.9),
		_ring(low + 0.03, 0.160 * _w * hips + t, 0.110 * _w + t, 0.124 * _w + t, hem),
		_ring(1.055, 0.141 * _w * n + t, 0.106 * _w + t, 0.101 * _w + t, c),
		_ring(1.110, (0.139 if not _woman else 0.122) * _w + t, 0.108 * _w + t, 0.097 * _w + t, c),
		_ring(1.180, 0.150 * n * lerpf(1.0, _w, 0.7) + t, 0.114 * _w + bust * 0.3 + t, 0.104 + t, c),
		_ring(1.255, 0.166 * n + t, 0.118 + bust + t, 0.117 + t, c),
		_ring(1.320, 0.177 * n + t, 0.116 + bust * 0.75 + t, 0.126 + t, c),
		_ring(1.375, 0.181 * n + t, 0.105 + bust * 0.2 + t, 0.128 + t, c),
		_ring(1.415, 0.171 * n + t, 0.089 + t, 0.122 + t, c),
		_ring(1.447, 0.147 * n + t, 0.076 + t, 0.108 + t, c),
		_ring(1.474, 0.109 + t * 0.6, 0.062 + t, 0.092 + t, c),
		_ring(1.500, 0.074 + t * 0.4, 0.060 + t * 0.6, 0.074 + t * 0.6, c)]
	if kind == Kind.JACKET:  # it hangs loosely over the seat of the trousers
		for i: int in 3:
			rings[i].back += 0.020
	for r: BodySketch.Ring in rings:
		r.at.z = 0.012 * smoothstep(1.2, 1.45, r.at.y)
	if kind == Kind.RACE:
		_stripe(rings, c, second)
	else:  # a clear broad edge
		FigureClothesToday.split(rings, low + JACKET_HEM, hem, c)
	_s.loft(rings, 40, BodySketch.Stuff.CLOTH, false, 3)
	_s.boxy = 2.0
	# Zip, or a thin accent line, down the front.
	var zip: Array[Vector3] = []
	var wide: Array[float] = []
	for p: Vector2 in [Vector2(low + 0.02, 0.110 * _w), Vector2(1.055, 0.106 * _w), Vector2(1.18, 0.114 * _w + bust * 0.3), Vector2(1.255, 0.118 + bust), Vector2(1.32, 0.116 + bust * 0.75), Vector2(1.375, 0.105 + bust * 0.2 - 0.008), Vector2(1.447, 0.066), Vector2(1.49, 0.050)]:
		zip.append(Vector3(0, p.x, -p.y - t))
		wide.append(0.011)
	_s.rope(zip, wide, 6, BodySketch.Stuff.FELT, accent, 0.5, 2)


## A band of the second colour round chest and arms, with clean edges.
static func _stripe(rings: Array[BodySketch.Ring], c: Color, second: Color) -> void:
	FigureClothesToday.split(rings, STRIPE.x, c, second)
	FigureClothesToday.split(rings, STRIPE.y, second, c)


func _arm(side: float, c: Color, second: Color) -> void:
	_s.part = FigureRig.Part.ARM
	var slim: float = 0.78 if _woman else 0.94
	var t: float = 0.003 if kind == Kind.RACE else 0.016
	var in_: float = 0.012 if _woman else 0.0
	var way: Array[Vector3] = [Vector3(0.112 - in_, 1.408, 0.010), Vector3(0.137 - in_, 1.402, 0.010), Vector3(0.166 - in_, 1.380, 0.010), Vector3(0.186 - in_ * 0.7, 1.336, 0.011), Vector3(0.194, 1.280, 0.013), Vector3(0.200, 1.210, 0.016), Vector3(0.204, 1.147, 0.018), Vector3(0.209, 1.085, 0.016), Vector3(0.214, 1.020, 0.012), Vector3(0.219, 0.950, 0.007), Vector3(0.222, 0.905, 0.004)]
	var size: Array[Vector2] = [Vector2(0.050, 0.062), Vector2(0.060, 0.070), Vector2(0.066, 0.072), Vector2(0.061, 0.067), Vector2(0.055, 0.061), Vector2(0.049, 0.055), Vector2(0.047, 0.052), Vector2(0.046, 0.051), Vector2(0.041, 0.045), Vector2(0.035, 0.038), Vector2(0.032, 0.035)]
	var rings: Array[BodySketch.Ring] = []
	for i: int in way.size():
		var ahead: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) * Vector3(side, 1, 1)
		var y: Vector3 = ahead.normalized()
		var x: Vector3 = y.cross(Vector3.BACK).normalized()
		var color: Color = c
		rings.append(BodySketch.Ring.new(way[i] * Vector3(side, 1, 1), size[i].x * slim + t, size[i].y * slim + t, size[i].y * slim + t, color, 0.0, Basis(x, y, x.cross(y))))
	if kind == Kind.RACE:
		_stripe(rings, c, second)
	_s.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)


## A padded fist-shaped glove: palm and fingers bend with the hand.
func _glove(side: float) -> void:
	_s.part = FigureRig.Part.HAND
	_s.boxy = 2.6
	var g := Color(0.045, 0.045, 0.050)
	var k: float = 0.90 if _woman else 1.0
	var rows: Array[BodySketch.Ring] = []
	for p: Array in [[0.930, 0.040, 0.046, 0.222, 1.6], [0.905, 0.038, 0.044, 0.222, 1.6], [0.880, 0.029, 0.042, 0.223, 1.0], [0.850, 0.027, 0.049, 0.224, 1.0], [0.820, 0.027, 0.051, 0.225, 1.0], [0.795, 0.025, 0.049, 0.225, 1.1], [0.770, 0.022, 0.045, 0.224, 1.0], [0.745, 0.018, 0.038, 0.223, 1.0], [0.728, 0.010, 0.024, 0.222, 0.9]]:
		rows.append(BodySketch.Ring.new(Vector3(side * p[3], p[0], 0.0), p[1] * k, p[2] * k, p[2] * k, g * p[4], 0.0, Basis.IDENTITY))
	rows.reverse()
	_s.loft(rows, 16, BodySketch.Stuff.LEATHER, true, 2)
	_s.boxy = 2.0
	_s.part = FigureRig.Part.THUMB
	_s.rope([Vector3(side * 0.214, 0.872, -0.024), Vector3(side * 0.208, 0.838, -0.044), Vector3(side * 0.206, 0.806, -0.050)], [0.017, 0.017, 0.012], 10, BodySketch.Stuff.LEATHER, g, 1.0, 2)


func _neck(c: Color) -> void:
	_s.part = FigureRig.Part.NECKLINE
	var t: float = 0.0 if kind == Kind.RACE else 0.012
	# A man's nape is broader.
	var nape: float = t + (0.0 if _woman else 0.020)
	_s.loft([_ring(1.468, 0.076 + t, 0.062 + t, 0.080 + nape, c, 0.0, 0.012), _ring(1.500, 0.068 + t, 0.062 + t, 0.070 + nape, c, 0.0, 0.010), _ring(1.545, 0.066 + t, 0.066 + t, 0.066 + nape, c, 0.0, 0.004),
			_ring(1.543, 0.060 + t, 0.060 + t, 0.060 + nape, c * 0.4, 0.0, 0.004), _ring(1.500, 0.058, 0.054, 0.060, c * 0.3, 0.0, 0.010)], 24, BodySketch.Stuff.FELT, false, 2)


## A smooth shell that leaves the face free and covers the ears.
func _helmet(c: Color, accent: Color) -> void:
	_s.part = FigureRig.HEAD
	const AROUND: int = 44
	const LEVELS: int = 16
	for layer: int in 2:
		var rows: Array[PackedVector3Array] = []
		var tints: Array[PackedColorArray] = []
		for y: int in LEVELS + 1:
			var row := PackedVector3Array()
			var tint := PackedColorArray()
			for i: int in AROUND + 1:
				var a: float = TAU * (i % AROUND) / AROUND
				var face: float = -cos(a)  # 1 = face, -1 = back
				# Edge: over the brow, down over the ears, deep at the back.
				var edge: float = lerpf(-0.092, 0.046, smoothstep(0.50, 0.72, face))
				edge = lerpf(edge, -0.108, smoothstep(0.1, -0.8, face))
				var t: float = float(y) / LEVELS
				var up: float = lerpf(edge, 0.158, 1.0 - pow(1.0 - t, 1.5)) if layer == 0 else lerpf(edge, edge + 0.03, t)
				var round_: float = sqrt(maxf(1.0 - pow(clampf((up - 0.010) / 0.150, 0.0, 1.0), 2.3), 0.0))
				var narrow: float = lerpf(1.0, 0.93, smoothstep(0.0, -0.10, up))
				var inner: float = 1.0 if layer == 0 else lerpf(0.88, 0.99, 0.0 if y == 0 else 0.5)
				row.append(Vector3(sin(a) * (0.101 * narrow) * round_ * inner, EYES + up, (cos(a) * (0.142 if cos(a) > 0.0 else 0.118) * narrow * round_) * inner + 0.004))
				var stripe: bool = layer == 0 and absf(sin(a)) * round_ < 0.17 and up > 0.05
				tint.append(accent if stripe else c if layer == 0 else Color(0.03, 0.03, 0.035))
			rows.append(row)
			tints.append(tint)
		if layer == 1:
			for r: PackedVector3Array in rows:
				r.reverse()
			_s.surface(rows, tints, BodySketch.Stuff.FELT, true)
		else:
			_s.surface(rows, tints, BodySketch.Stuff.LEATHER, true)


func _goggles(glass: Color, strap: Color) -> void:
	_s.part = FigureRig.HEAD
	# Frame and curved glass over the eyes.
	for layer: int in 2:
		var rows: Array[PackedVector3Array] = []
		var tints: Array[PackedColorArray] = []
		var out: float = 0.0 if layer == 0 else 0.006
		var high: float = 0.043 if layer == 0 else 0.034
		for y: int in 9:
			var v: float = y / 4.0 - 1.0
			var row := PackedVector3Array()
			var tint := PackedColorArray()
			for i: int in 19:
				var u: float = i / 9.0 - 1.0
				var a: float = u * (1.12 if layer == 0 else 1.0)
				var bulge: float = (1.0 - pow(absf(v), 4.0)) * (1.0 - pow(absf(u), 6.0))
				var nose: float = 0.014 * exp(-pow(u / 0.16, 2.0)) * clampf(-v, 0.0, 1.0)
				row.append(Vector3(-sin(a) * 0.086, EYES + 0.004 + v * high * (1.0 - 0.18 * pow(absf(u), 3.0)) + nose, -(0.068 + 0.045 * cos(a)) - 0.016 * bulge - out * bulge))
				tint.append(glass if layer == 1 else Color(0.035, 0.035, 0.04))
			row.reverse()
			rows.append(row)
			tints.append(tint)
		_s.surface(rows, tints, BodySketch.Stuff.METAL if layer == 1 else BodySketch.Stuff.LEATHER, false)
	# Strap around the shell.
	var band: Array[Vector3] = []
	var wide: Array[float] = []
	for i: int in 15:
		var a: float = lerpf(-2.15, 2.15, i / 14.0)
		band.append(Vector3(sin(a) * 0.1025, EYES + 0.012 + 0.010 * cos(a), cos(a) * (0.144 if cos(a) > 0.0 else 0.120) + 0.004))
		wide.append(0.017)
	for i: int in band.size() - 1:
		var up := Vector3(0, 0.016, 0)
		var piece: Array[PackedVector3Array] = [PackedVector3Array([band[i] - up, band[i + 1] - up]), PackedVector3Array([band[i] + up, band[i + 1] + up])]
		var color := PackedColorArray([strap * 0.6, strap * 0.6])
		_s.surface(piece, [color, color] as Array[PackedColorArray], BodySketch.Stuff.FELT, false)
