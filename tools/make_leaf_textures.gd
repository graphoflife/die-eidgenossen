extends SceneTree
## Paints twigs, leaves, blossoms and herbs for the plants: assets/textures/
## sprays.png, herbs.png and clumps.png. No downloads.
## Red = something is there, green = brightness, blue = the bare twig (sprays)
## or the heart of a blossom (herbs), alpha = a random number for every leaf.
## godot --headless --path . --script res://tools/make_leaf_textures.gd

const OUTPUT: String = "res://assets/textures/"
const SIZE: int = 1024
## Everything is painted twice as large and then made smaller: soft edges.
const FINE: int = 2048
const PAINT_SEED: int = 1478
## Average number where no leaf is, so that far away nothing jumps.
const NO_LEAF: int = 128

var _bytes := PackedByteArray()
var _rng := RandomNumberGenerator.new()
## The square being painted now, in fine pixels.
var _corner := Vector2.ZERO
var _side: float = 1024.0


func _initialize() -> void:
	_rng.seed = PAINT_SEED
	_clear()
	_square(0, 0, 2)
	_spray(_oval_leaf, 0.066, 0.037, 0.0)
	_square(1, 0, 2)
	_spray(_maple_leaf, 0.104, 0.062, 0.0)
	_square(0, 1, 2)
	_spray(_willow_leaf, 0.112, 0.038, 0.55)
	_square(1, 1, 2)
	_blossom_spray()
	_save("sprays")
	_clear()
	var herbs: Array[Callable] = [_dandelion, _daisy, _clock, _buttercup, _cuckooflower, _forget_me_not, _gentian, _crocus,
		_clover_leaf, _clover_head, _panicle, _fern, _jagged_leaf, _broad_leaf, _umbel]
	for i: int in herbs.size():
		@warning_ignore("integer_division")
		_square(i % 4, i / 4, 4)
		herbs[i].call()
	# The last square holds four small ones: high_flowers.gd.
	var small: Array[Callable] = [_edelweiss, _fringed_bell, _orchid_spike, _wool]
	for i: int in small.size():
		@warning_ignore("integer_division")
		_square(6 + i % 2, 6 + i / 2, 8)
		small[i].call()
	_save("herbs")
	_rng.seed = PAINT_SEED
	_clear()
	_square(0, 0, 2)
	_clump(_oval_leaf, 0.108, 430)
	_square(1, 0, 2)
	_clump(_maple_leaf, 0.150, 300)
	_square(0, 1, 2)
	_clump(_willow_leaf, 0.175, 620)
	_square(1, 1, 2)
	_clump(_oval_leaf, 0.110, 60, 300)
	_save("clumps")
	quit()


func _clear() -> void:
	_bytes.resize(FINE * FINE * 4)
	for i: int in FINE * FINE:
		_bytes.encode_u32(i * 4, NO_LEAF << 24)


func _square(x: int, y: int, per_side: int) -> void:
	_side = float(FINE) / per_side
	_corner = Vector2(x, y) * _side


func _save(id: String) -> void:
	var image: Image = Image.create_from_data(FINE, FINE, false, Image.FORMAT_RGBA8, _bytes)
	image.shrink_x2()
	print(id, " ", error_string(image.save_png(OUTPUT + id + ".png")))


## One fine pixel; at = 0 to 1 in the current square, root at y = 0.
func _put(at: Vector2, tone: float, second: bool, luck: float) -> void:
	if at.x < 0.008 or at.y < 0.004 or at.x > 0.992 or at.y > 0.992:
		return
	var p: Vector2 = _corner + at * _side
	var i: int = (int(p.y) * FINE + int(p.x)) * 4
	_bytes[i] = 255
	_bytes[i + 1] = int(clampf(tone, 0.0, 1.0) * 255.0)
	if second:
		_bytes[i + 2] = 255
	_bytes[i + 3] = int(lerpf(8.0, 250.0, luck))


func _line(from: Vector2, to: Vector2, wide_from: float, wide_to: float, tone: float, second: bool = true) -> void:
	var steps: int = int(from.distance_to(to) * _side * 1.5) + 1
	var across: Vector2 = (to - from).orthogonal().normalized()
	for k: int in steps:
		var t: float = float(k) / steps
		var wide: float = lerpf(wide_from, wide_to, t)
		var half: int = maxi(int(wide * _side * 0.75), 0)
		for w: int in range(-half, half + 1):
			_put(from.lerp(to, t) + across * w / (_side * 1.5), tone * (1.0 + 0.35 * w / maxf(half, 1.0)), second, 0.5)


## width: half width of the shape for along 0 to 1. Paints midrib and veins.
func _shape(root: Vector2, angle: float, long: float, width: Callable, shade: float, luck: float, veins: float = 0.020) -> void:
	var ahead := Vector2.from_angle(angle)
	var beside: Vector2 = ahead.orthogonal()
	var steps: int = int(long * _side * 1.5)
	var fold: float = _rng.randf_range(-1.0, 1.0)
	for k: int in steps:
		var along: float = (k + 0.5) / steps
		var wide: float = width.call(along) * long
		var half: int = int(wide * _side * 1.5)
		for w: int in range(-half, half + 1):
			var across: float = w / (_side * 1.5)
			var vein: float = absf(fposmod(along * long - absf(across) * 0.8, veins) / veins - 0.5)
			var tone: float = shade * (0.80 + 0.28 * along) * (1.0 + 0.13 * fold * signf(across))
			tone *= 0.80 if absf(across) < long * 0.017 else (0.92 if vein < 0.07 else 1.0)
			_put(root + ahead * along * long + beside * across, tone, false, luck)


func _oval_leaf(root: Vector2, angle: float, long: float, shade: float, luck: float) -> void:
	_shape(root, angle, long, func(t: float) -> float: return 0.33 * pow(sin(PI * pow(t, 0.82)), 0.75), shade, luck)


func _willow_leaf(root: Vector2, angle: float, long: float, shade: float, luck: float) -> void:
	_shape(root, angle, long, func(t: float) -> float: return 0.105 * pow(sin(PI * pow(t, 0.75)), 0.7), shade, luck)


## Five pointed lobes around the end of the stem.
func _maple_leaf(root: Vector2, angle: float, long: float, shade: float, luck: float) -> void:
	var middle: Vector2 = root + Vector2.from_angle(angle) * long * 0.30
	_line(root, middle, 0.004, 0.003, shade * 0.6, false)
	var reach: int = int(long * _side * 0.72)
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var p: Vector2 = Vector2(x, y) / _side
			var turn: float = wrapf(p.angle() - angle, -PI, PI)
			var lobe: float = absf(wrapf(turn, -0.42, 0.42)) / 0.42
			var size: float = 0.68 if absf(turn) < 0.42 else (0.60 if absf(turn) < 1.26 else 0.42)
			var edge: float = long * size * (1.0 - 0.46 * pow(lobe, 0.9) + 0.045 * cos(lobe * 14.0)) * smoothstep(PI, 2.5, absf(turn))
			if p.length() < edge:
				var rib: float = 0.80 if lobe * p.length() < long * 0.035 else 1.0
				_put(middle + p, shade * rib * (0.82 + 0.3 * p.length() / long) * (1.06 if wrapf(turn, -0.42, 0.42) > 0.0 else 0.94), false, luck)


## A twig with side twigs. Deep leaves are dark, the last ones light.
func _spray(leaf: Callable, long: float, apart: float, hang: float) -> void:
	var spots: Array[Array] = []
	_twig(Vector2(0.5, 0.0), PI * 0.5, 0.82, 0.0095, 0, apart, hang, spots)
	_shuffle(spots)
	for i: int in spots.size():
		var layer: float = float(i) / spots.size()
		leaf.call(spots[i][0], spots[i][1], long * _rng.randf_range(0.70, 1.15), lerpf(0.24, 0.90, pow(layer, 0.8)) * _rng.randf_range(0.78, 1.14), _rng.randf())


## Round bunch of leaves seen from outside: full in the middle, single leaves at
## the rim, all pointing outwards. The twigs behind them are what winter leaves.
func _clump(leaf: Callable, long: float, count: int, blossoms: int = 0) -> void:
	var middle := Vector2(0.5, 0.5)
	for i: int in 9:
		var angle: float = i * 2.4 + _rng.randf_range(-0.3, 0.3)
		var end: Vector2 = middle + Vector2.from_angle(angle) * _rng.randf_range(0.28, 0.44)
		var knee: Vector2 = middle.lerp(end, 0.5) + Vector2(_rng.randfn(), _rng.randfn()) * 0.025
		_line(middle, knee, 0.0075, 0.0050, 0.42)
		_line(knee, end, 0.0050, 0.0020, 0.42)
		_line(knee, knee + (end - knee).rotated(0.7) * 0.8, 0.0035, 0.0015, 0.42)
	for i: int in count + blossoms:
		var layer: float = float(i) / (count + blossoms)
		var out := Vector2.from_angle(_rng.randf() * TAU)
		# The deep ones lie at the rim, the light ones on top near the middle.
		var away: float = sqrt(_rng.randf()) * lerpf(0.33, 0.26, layer)
		if i % 4 == 0:
			# Single leaves stand out of the rim.
			away = _rng.randf_range(0.29, 0.43)
		# Not a round disc: three deep and some shallow bays.
		away *= 0.84 + 0.20 * sin(out.angle() * 3.0 + 0.8) + 0.10 * sin(out.angle() * 7.0 + 2.0)
		var angle: float = out.angle() + _rng.randfn(0.0, 1.05)
		var tone: float = lerpf(0.46, 0.84, pow(layer, 0.8)) * _rng.randf_range(0.86, 1.12)
		if i >= count:
			_flower(middle + out * away * 1.15, _rng.randf_range(0.026, 0.036), tone)
		else:
			var size: float = long * _rng.randf_range(0.75, 1.1)
			leaf.call(middle + out * minf(away, 0.485 - size * 0.9) - Vector2.from_angle(angle) * size * 0.35, angle, size, tone, _rng.randf())


## Five white petals.
func _flower(at: Vector2, size: float, tone: float) -> void:
	var luck: float = _rng.randf()
	var reach: int = int(size * _side)
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var p: Vector2 = Vector2(x, y) / _side
			if p.length() < size * (0.72 + 0.28 * absf(cos(p.angle() * 2.5 + luck * TAU))):
				_put(at + p, tone * (0.75 if p.length() < size * 0.22 else 1.1), false, luck)


## Draws the twig and collects where leaves sit: [place, angle].
func _twig(root: Vector2, angle: float, long: float, thick: float, level: int, apart: float, hang: float, spots: Array[Array]) -> void:
	var at: Vector2 = root
	var steps: int = maxi(int(long / 0.028), 3)
	var curl: float = _rng.randf_range(-0.10, 0.10)
	var next_leaf: float = apart * 1.5
	for k: int in steps:
		var t: float = float(k) / steps
		angle += curl * 0.4 + _rng.randfn(0.0, 0.055) - wrapf(angle - PI * 0.5, -PI, PI) * (0.05 if level > 0 else 0.22)
		var to: Vector2 = at + Vector2.from_angle(angle) * long / steps
		_line(at, to, thick * (1.0 - 0.65 * t), thick * (1.0 - 0.65 * (t + 1.0 / steps)), 0.42)
		if level < 2 and k > 1 and k < steps - 1 and (k % 2 == 0 if level == 0 else k % 3 == 1):
			var side: float = -1.0 if (k >> 1) % 2 == 0 else 1.0
			var share: float = (0.78 if level == 0 else 0.45) * (1.0 - 0.62 * t) * _rng.randf_range(0.34, 1.20)
			if level == 0 and k < 5:
				share *= 0.55
			_twig(to, angle + side * _rng.randf_range(0.70, 1.20) * (1.0 - hang * 0.5), long * share, thick * 0.62, level + 1, apart, hang, spots)
		next_leaf -= long / steps
		if next_leaf < 0.0 and (level > 0 and (t > 0.25 or level == 2) or t > 0.55):
			next_leaf += apart * _rng.randf_range(0.8, 1.3)
			for side: float in [-1.0, 1.0]:
				if _rng.randf() < 0.70:
					spots.append([to, angle + side * _rng.randf_range(0.45, 1.10) * (1.0 - hang * 0.4)])
		at = to
	spots.append([at, angle])


func _shuffle(list: Array[Array]) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var other: int = _rng.randi_range(0, i)
		var kept: Array = list[i]
		list[i] = list[other]
		list[other] = kept


## Fruit tree in April: bunches of white flowers along every twig.
func _blossom_spray() -> void:
	var spots: Array[Array] = []
	_twig(Vector2(0.5, 0.0), PI * 0.5, 0.84, 0.0100, 0, 0.040, 0.0, spots)
	_shuffle(spots)
	for i: int in spots.size():
		var layer: float = float(i) / spots.size()
		if i % 9 == 0:
			_oval_leaf(spots[i][0], spots[i][1], 0.06, 0.34, 0.02)
			continue
		for n: int in 2:
			var at: Vector2 = spots[i][0] + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 0.030)
			_blossom(at, 0.026 * _rng.randf_range(0.8, 1.15), 5, 0.80, lerpf(0.55, 1.0, layer) * _rng.randf_range(0.9, 1.05), 0.0, _rng.randf_range(0.3, 1.0))


## Round flower from above. pointed 0 = round petals, 1 = pointed ones.
func _blossom(middle: Vector2, radius: float, petals: int, fill: float, shade: float, heart: float, luck: float, pointed: float = 0.0) -> void:
	var turn: float = _rng.randf() * TAU
	var reach: int = int(radius * _side) + 1
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var p: Vector2 = Vector2(x, y) / _side / radius
			var away: float = p.length()
			var part: float = fposmod((p.angle() - turn) / TAU * petals, 1.0)
			var off: float = absf(part - 0.5) * 2.0
			var number: int = int(fposmod((p.angle() - turn) / TAU, 1.0) * petals)
			var rim: float = lerpf(1.0 - pow(off, 3.0) * fill * 0.55, 1.0 - off * 0.62, pointed) * (0.93 + 0.07 * sin(number * 2.7))
			if away > rim:
				continue
			var middle_here: bool = away < heart
			var tone: float = shade * (0.74 + 0.28 * away) * (1.0 - 0.22 * pow(off, 4.0)) * (0.95 + 0.05 * cos(off * 9.0))
			if middle_here:
				tone = shade * (0.72 + 0.28 * _rng.randf()) * (1.0 - 0.3 * away / heart)
			_put(middle + p * radius, tone, middle_here, luck)


## Star of woolly leaves, long and short in turn, around small yellow-grey heads.
func _edelweiss() -> void:
	var middle := Vector2(0.5, 0.5)
	for layer: int in 2:
		for i: int in 8:
			var long: float = (0.47 if layer == 0 else 0.35) * _rng.randf_range(0.80, 1.03)
			var shade: float = (0.62 if layer == 0 else 0.86) * _rng.randf_range(0.93, 1.07)
			var angle: float = TAU * (i + layer * 0.5 + _rng.randf_range(-0.13, 0.13)) / 8.0
			_shape(middle, angle, long, func(t: float) -> float: return 0.150 * pow(sin(PI * pow(t, 0.80)), 0.8) + 0.03 * (1.0 - t), shade, 0.5, 9.0)
			# Wool: fine pale hairs across the leaf and over its edge.
			for hair: int in 42:
				var from: Vector2 = middle + Vector2.from_angle(angle + _rng.randfn(0.0, 0.10)) * long * _rng.randf_range(0.25, 0.97)
				_line(from, from + Vector2.from_angle(angle + _rng.randf_range(-1.0, 1.0)) * 0.040, 0.004, 0.003, minf(shade * _rng.randf_range(0.95, 1.28), 1.0), false)
	for i: int in 7:
		var at: Vector2 = middle + (Vector2.from_angle(TAU * i / 6.0 + 0.3) * 0.100 if i < 6 else Vector2.ZERO)
		_blossom(at, 0.062, 1, 0.0, _rng.randf_range(0.80, 0.98), 0.62, 0.5)


## Soldanella from the side, hanging: the rim is torn into fine strips.
func _fringed_bell() -> void:
	_line(Vector2(0.5, 0.0), Vector2(0.5, 0.22), 0.020, 0.030, 0.40, false)
	for i: int in 19:
		var side: float = (i - 9) / 9.0
		var root := Vector2(0.5 + side * 0.10, 0.16 + 0.05 * side * side)
		var tip := Vector2(0.5 + side * 0.40, 0.92 - 0.10 * side * side + (0.05 if i % 2 == 0 else -0.04))
		var knee: Vector2 = root.lerp(tip, 0.62) + Vector2(side * 0.05, 0.0)
		var tone: float = lerpf(0.95, 0.62, absf(side)) * _rng.randf_range(0.9, 1.05)
		_line(root, knee, 0.022, 0.046, tone * 0.85, false)
		_line(knee, tip, 0.036 if i % 2 == 0 else 0.024, 0.006, tone, false)


## Dense head of small lipped flowers, dark leaves between them.
func _orchid_spike() -> void:
	_stalk(Vector2(0.5, 0.94), 0.05)
	for i: int in 34:
		var t: float = i / 34.0
		var wide: float = 0.34 * pow(sin(PI * lerpf(0.16, 0.93, t)), 0.7)
		var at := Vector2(0.5 + sin(i * 2.4) * wide * 0.72, 0.10 + 0.80 * t)
		_shape(at, PI * 0.5 + sin(i * 2.4) * 0.7, 0.15, func(s: float) -> float: return 0.18 * sin(PI * s), 0.35, 0.5, 9.0)
		for lobe: int in 3:
			_shape(at, -PI * 0.5 + (lobe - 1) * 0.9 + sin(i * 2.4) * 0.3, _rng.randf_range(0.10, 0.14), func(s: float) -> float: return 0.36 * pow(sin(PI * pow(s, 1.3)), 0.7), lerpf(0.66, 1.0, _rng.randf()), 0.5, 9.0)
		_blossom(at, 0.050, 1, 0.0, 0.62, 0.0, 0.5)


## White tuft of cotton grass, blown to one side.
func _wool() -> void:
	_stalk(Vector2(0.5, 0.22), 0.03)
	for i: int in 420:
		var from := Vector2(0.5 + _rng.randfn(0.0, 0.05), 0.20 + 0.10 * _rng.randf())
		var angle: float = PI * 0.5 + _rng.randfn(-0.12, 0.42)
		var long: float = _rng.randf_range(0.28, 0.66) * (1.0 - 0.45 * absf(angle - PI * 0.5))
		_line(from, from + Vector2.from_angle(angle) * long, 0.012, 0.004, lerpf(0.60, 1.0, float(i) / 420.0) * _rng.randf_range(0.9, 1.05), false)


func _stalk(top: Vector2, wide: float = 0.018) -> void:
	_line(Vector2(0.5, 0.0), top, wide, wide * 0.7, 0.45, false)


## Many narrow rays, the inner ones on top.
func _dandelion() -> void:
	for ring: int in 6:
		var radius: float = lerpf(0.48, 0.12, ring / 5.0)
		for i: int in int(lerpf(52.0, 16.0, ring / 5.0)):
			var angle: float = _rng.randf() * TAU
			_shape(Vector2(0.5, 0.5), angle, radius * _rng.randf_range(0.86, 1.03), func(t: float) -> float: return 0.062 * minf(t * 3.0, 1.0),
					lerpf(0.66, 0.96, ring / 5.0) * _rng.randf_range(0.88, 1.1), 0.5, 9.0)
	_blossom(Vector2(0.5, 0.5), 0.10, 9, 1.0, 0.80, 1.0, 0.5)


func _daisy() -> void:
	for layer: int in 2:
		for i: int in 13:
			_shape(Vector2(0.5, 0.5), TAU * (i + layer * 0.5 + _rng.randf_range(-0.2, 0.2)) / 13.0, _rng.randf_range(0.43, 0.48),
					func(t: float) -> float: return 0.115 * pow(sin(PI * minf(pow(t, 0.6) * 0.86 + 0.02, 1.0)), 0.5), (0.72 + 0.22 * layer) * _rng.randf_range(0.94, 1.05), 0.5, 9.0)
	_blossom(Vector2(0.5, 0.5), 0.155, 1, 0.0, 0.95, 1.1, 0.5)


## The seed ball of a dandelion: fine rays with small umbrellas.
func _clock() -> void:
	for i: int in 95:
		var way := Vector2.from_angle(_rng.randf() * TAU)
		var far: float = 0.40 * pow(_rng.randf(), 0.42)
		var tip: Vector2 = Vector2(0.5, 0.5) + way * far
		_line(Vector2(0.5, 0.5), tip, 0.003, 0.003, 0.62, false)
		for k: int in 7:
			_line(tip, tip + Vector2.from_angle(way.angle() + _rng.randf_range(-1.5, 1.5)) * 0.065, 0.004, 0.002, _rng.randf_range(0.75, 1.0), false)
	_blossom(Vector2(0.5, 0.5), 0.05, 1, 0.0, 0.5, 1.1, 0.5)


func _buttercup() -> void:
	_blossom(Vector2(0.5, 0.5), 0.48, 5, 0.9, 0.95, 0.20, 0.5)


func _cuckooflower() -> void:
	_blossom(Vector2(0.5, 0.5), 0.48, 4, 1.1, 0.95, 0.13, 0.5)


func _forget_me_not() -> void:
	_blossom(Vector2(0.5, 0.5), 0.48, 5, 0.75, 0.95, 0.17, 0.5)


func _gentian() -> void:
	_blossom(Vector2(0.5, 0.5), 0.48, 5, 0.5, 0.90, 0.10, 0.5, 0.75)


func _crocus() -> void:
	_blossom(Vector2(0.5, 0.5), 0.48, 6, 0.5, 0.95, 0.14, 0.5, 0.50)


## Three round leaflets, each with a pale mark.
func _clover_leaf() -> void:
	for i: int in 3:
		var angle: float = PI * 0.5 + (i - 1) * 2.05
		_shape(Vector2(0.5, 0.46), angle, 0.45, func(t: float) -> float: return 0.44 * pow(sin(PI * minf(pow(t, 0.75) * 0.93, 1.0)), 0.6), _rng.randf_range(0.68, 0.80), 0.5, 0.05)
		for w: int in range(-60, 61):
			for k: int in 14:
				var bow: float = 0.27 - absf(w) * 0.0013 + k * 0.0022
				_put(Vector2(0.5, 0.46) + Vector2.from_angle(angle) * bow + Vector2.from_angle(angle).orthogonal() * w * 0.0021, 0.96, false, 0.5)


## Red clover from the side: a ball of small tubes.
func _clover_head() -> void:
	_stalk(Vector2(0.5, 0.35), 0.03)
	for i: int in 170:
		var layer: float = i / 170.0
		var out: float = _rng.randf_range(-0.7, PI + 0.7)
		_shape(Vector2(0.5, 0.42), out, _rng.randf_range(0.26, 0.42) * lerpf(1.1, 0.75, layer), func(t: float) -> float: return 0.07 * sin(PI * pow(t, 1.6)) + 0.012,
				lerpf(0.45, 1.0, layer) * _rng.randf_range(0.85, 1.1), 0.5, 9.0)


## Flowering grass: a loose plume.
func _panicle() -> void:
	_line(Vector2(0.5, 0.0), Vector2(0.52, 0.97), 0.016, 0.006, 0.5, false)
	for i: int in 26:
		var t: float = i / 26.0
		var root := Vector2(0.5 + 0.02 * t, 0.12 + 0.80 * t)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var long: float = lerpf(0.30, 0.08, t) * _rng.randf_range(0.7, 1.1)
		var angle: float = PI * 0.5 - side * _rng.randf_range(0.45, 0.85)
		var tip: Vector2 = root + Vector2.from_angle(angle) * long
		_line(root, tip, 0.006, 0.005, 0.55, false)
		for k: int in int(long / 0.028) + 1:
			_shape(root.lerp(tip, 0.25 + 0.75 * _rng.randf()), angle + _rng.randf_range(-0.5, 0.5), 0.062, func(s: float) -> float: return 0.20 * sin(PI * s), _rng.randf_range(0.6, 1.0), 0.5, 9.0)


## One frond: leaflets with teeth on both sides, long in the lower middle.
func _fern() -> void:
	_line(Vector2(0.5, 0.0), Vector2(0.5, 0.985), 0.016, 0.004, 0.55, false)
	for i: int in 30:
		var t: float = i / 30.0
		for side: float in [-1.0, 1.0]:
			var long: float = 0.47 * pow(sin(PI * pow(lerpf(0.10, 0.985, t), 0.62)), 0.85) * _rng.randf_range(0.90, 1.06)
			var angle: float = PI * 0.5 - side * lerpf(1.35, 0.75, t)
			_shape(Vector2(0.5, 0.05 + t * 0.92), angle, maxf(long, 0.03), func(s: float) -> float: return (0.062 + 0.030 * absf(sin(s * 34.0))) * (1.0 - pow(s, 2.5)), _rng.randf_range(0.66, 0.86), 0.5, 9.0)


## Dandelion leaf: teeth that point back to the root.
func _jagged_leaf() -> void:
	_shape(Vector2(0.5, 0.0), PI * 0.5, 0.98, func(t: float) -> float: return 0.025 + 0.17 * pow(t, 0.8) * (1.0 - pow(t, 7.0)) * (1.0 - 0.72 * fposmod(t * 6.0, 1.0) * (1.0 - t * 0.6)), 0.74, 0.5, 0.09)


func _broad_leaf() -> void:
	_shape(Vector2(0.5, 0.0), PI * 0.5, 0.98, func(t: float) -> float: return 0.012 + 0.235 * pow(sin(PI * pow(t, 0.85)), 1.15), 0.76, 0.5, 9.0)


## Umbel of cow parsley from the side.
func _umbel() -> void:
	for i: int in 13:
		var tip := Vector2(0.5 + (i - 6) * 0.068, 0.80 - 0.0040 * (i - 6) * (i - 6) + _rng.randf_range(-0.02, 0.02))
		_line(Vector2(0.5, 0.25), tip, 0.008, 0.006, 0.42, false)
		for n: int in 16:
			_blossom(tip + Vector2(_rng.randf_range(-0.055, 0.055), _rng.randf_range(-0.01, 0.055)), 0.021, 5, 0.8, _rng.randf_range(0.72, 1.0), 0.0, 0.9)
	_line(Vector2(0.5, 0.0), Vector2(0.5, 0.26), 0.016, 0.012, 0.42, false)
