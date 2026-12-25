class_name Plants
extends RefCounted
## Plants worth knowing, each with its bad double, and how they look and
## smell. The texts are what a person of 1478 notices, never real medicine.

const KINDS: Dictionary = {
	&"ramsons": {name = "Bärlauch (ramsons)", good = true, seen = "Broad leaves, each on its own stalk.", smell = "Smells of garlic, strongly.", does = "tasty, warms the stomach", seasons = [&"spring"]},
	&"lily": {name = "Maieglöggli (lily of the valley)", good = false, twin = &"ramsons", seen = "Broad leaves, two on one stalk.", smell = "Smells of nothing. Sweet, if anything.", effect = &"ill", seasons = [&"spring", &"summer"]},
	&"yarrow": {name = "Schafgarbe (yarrow)", good = true, seen = "Flat white head, leaves like fine feathers.", smell = "Bitter and fresh.", does = "stops small bleeding", seasons = [&"summer", &"autumn", &"spring"]},
	&"hemlock": {name = "Schierlig (hemlock)", good = false, twin = &"yarrow", seen = "White umbels. Red spots on a smooth stalk.", smell = "Smells of mice.", effect = &"numb", seasons = [&"summer", &"spring", &"autumn"]},
	&"bilberry": {name = "Heiti (bilberry)", good = true, seen = "Low bush. Berries with a little crown.", smell = "Smells of forest.", does = "food, blue teeth", seasons = [&"summer", &"spring", &"autumn"]},
	&"nightshade": {name = "Tollchirsche (deadly nightshade)", good = false, twin = &"bilberry", seen = "Tall. One black shining berry in a green star.", smell = "Smells unpleasant when rubbed.", effect = &"dream", seasons = [&"summer", &"spring", &"autumn"]},
}

const GREEN := Color(0.130, 0.300, 0.050)
const STALK := Color(0.210, 0.340, 0.085)

static var _paint: StandardMaterial3D
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func draw(kind: StringName, luck: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = luck
	var sketch := MeshSketch.new()
	match kind:
		&"ramsons", &"lily":
			for k: int in 5 if kind == &"ramsons" else 4:
				var turn: float = k * 2.4 + rng.randf()
				if kind == &"lily":
					turn = floorf(k * 0.5) * 2.2 + (k % 2) * PI
				var foot := Vector3(cos(turn), 0, sin(turn)) * (0.05 if kind == &"ramsons" else 0.012)
				_leaf(sketch, foot, turn, 0.24, 0.052, GREEN * rng.randf_range(0.85, 1.25))
			sketch.stick(Vector3.ZERO, Vector3(0.02, 0.27, 0.01), 0.004, 0.003, 5, STALK)
			for k: int in 9 if kind == &"ramsons" else 6:
				var at: Vector3 = Vector3(0.02, 0.28, 0.01) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized() * 0.028
				if kind == &"lily":
					at = Vector3(0.02 + 0.016 * (1 if k % 2 else -1), 0.14 + 0.022 * k, 0.012)
				sketch.box(at, Vector3.ONE * 0.012, Color(0.86, 0.86, 0.80, 0.4), Basis(Vector3.UP, k))
		&"yarrow", &"hemlock":
			var high: float = 0.42 if kind == &"yarrow" else 0.85
			sketch.stick(Vector3.ZERO, Vector3(0, high, 0), 0.006, 0.0035, 6, STALK)
			if kind == &"hemlock":
				for k: int in 16:
					var y: float = rng.randf_range(0.03, high * 0.8)
					var a: float = rng.randf() * TAU
					sketch.box(Vector3(cos(a) * 0.0052, y, sin(a) * 0.0052), Vector3(0.004, 0.012, 0.004), Color(0.28, 0.02, 0.05, 0.0))
			for k: int in 7:
				_leaf(sketch, Vector3(0, 0.05 + k * high * 0.11, 0), k * 2.4, 0.12 if kind == &"yarrow" else 0.20, 0.012 if kind == &"yarrow" else 0.05, GREEN)
			var umbels: int = 1 if kind == &"yarrow" else 4
			for u: int in umbels:
				var middle: Vector3 = Vector3(0, high, 0) if u == 0 else Vector3(cos(u * 2.1), 0, sin(u * 2.1)) * 0.11 + Vector3.UP * (high - 0.10)
				sketch.stick(Vector3(0, high - 0.16, 0), middle, 0.003, 0.002, 4, STALK)
				for k: int in 26:
					var a: float = k * 2.4
					var r: float = sqrt(k / 26.0) * (0.055 if kind == &"yarrow" else 0.050)
					sketch.box(middle + Vector3(cos(a) * r, -r * (0.05 if kind == &"yarrow" else 0.35), sin(a) * r), Vector3(0.011, 0.006, 0.011), Color(0.84, 0.82, 0.74, 0.4))
		_:
			var tall: float = 0.24 if kind == &"bilberry" else 0.80
			for k: int in 7 if kind == &"bilberry" else 5:
				var a: float = k * 2.4 + rng.randf() * 0.5
				var tip := Vector3(cos(a) * tall * 0.42, tall * rng.randf_range(0.7, 1.0), sin(a) * tall * 0.42)
				sketch.stick(Vector3.ZERO, tip, 0.005, 0.0025, 5, STALK)
				for l: int in 6:
					var at: Vector3 = tip * ((l + 2.0) / 8.0)
					_leaf(sketch, at, a + l * 2.0, 0.035 if kind == &"bilberry" else 0.13, 0.018 if kind == &"bilberry" else 0.055, GREEN * rng.randf_range(0.8, 1.2))
					if l % 2 == 0:
						var berry: Vector3 = at + Vector3(cos(a + l), -0.6, sin(a + l)) * 0.018
						var size: float = 0.011 if kind == &"bilberry" else 0.019
						for turn: int in 2:
							sketch.box(berry, Vector3.ONE * size, Color(0.035, 0.045, 0.14, 0.5) if kind == &"bilberry" else Color(0.012, 0.010, 0.014, 0.0), Basis(Vector3(1, 1, 0).normalized(), turn * 0.8))
						if kind == &"nightshade":
							for s: int in 5:
								_leaf(sketch, berry + Vector3.UP * 0.010, s * TAU / 5.0, 0.028, 0.010, STALK)
	var node := Node3D.new()
	var leaves := MeshInstance3D.new()
	leaves.mesh = sketch.commit()
	leaves.material_override = _material()
	node.add_child(leaves)
	return node


## Thin leaves: light shines through them.
static func _material() -> StandardMaterial3D:
	_lock.lock()
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.7
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.backlight_enabled = true
		_paint.backlight = Color(0.16, 0.22, 0.05)
	var found: StandardMaterial3D = _paint
	_lock.unlock()
	return found


## A bent leaf seen from both sides.
static func _leaf(sketch: MeshSketch, foot: Vector3, turn: float, long: float, wide: float, color: Color) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x) * wide * 0.5
	var middle: Vector3 = foot + out * long * 0.35 + Vector3.UP * long * 0.62
	var tip: Vector3 = foot + out * long * 0.85 + Vector3.UP * long * 0.70
	color.a = 0.0
	sketch.quad(foot, middle - side, tip, middle + side, color)
	sketch.quad(foot, middle + side, tip, middle - side, color * 0.8)
