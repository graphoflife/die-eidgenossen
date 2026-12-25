class_name CaveMouth
extends Node3D
## What makes an opening in the rock look broken instead of sawn: blocks along its edge,
## fallen ones in front of it, and dark streaks where water runs down.

@export var edge_count: int = 30
@export var edge_size := Vector2(0.45, 1.35)
@export var fallen_count: int = 11
@export var fallen_size := Vector2(0.3, 1.5)
@export var brightness := Vector2(0.75, 1.15)
@export var streak_dark: float = 0.62

## So far the opening goes on under water, metres.
var deep: float = 0.0
var _rng := RandomNumberGenerator.new()


## at = middle of the opening on its floor, out = away from the rock, size = half width and height.
func fit(shape: ValleyShape, at: Vector3, out: Vector2, size: Vector2, material: ShaderMaterial) -> void:
	_rng.seed = int(at.x * 100.0)
	var aside := Vector2(-out.y, out.x)
	var share: float = clampf(size.x / 4.5, 0.55, 1.35)
	var places: Dictionary[int, Array] = {}
	for i: int in edge_count:
		# From one foot over the top to the other.
		var angle: float = lerpf(-0.12, PI + 0.12, (i + 0.5) / edge_count) + _rng.randf_range(-0.05, 0.05)
		var big: float = lerpf(edge_size.x, edge_size.y, pow(_rng.randf(), 1.7)) * share
		var across: float = cos(angle) * (size.x + big * 0.75)
		var up: float = maxf(sin(angle), 0.0)
		var spot: Vector2 = Vector2(at.x, at.z) + aside * across
		var high: float = at.y + pow(up, 0.75) * (size.y + big * 0.55)
		# Set back until the old wall holds it.
		for step: int in 16:
			if shape.ground_before(spot) > high - big * 0.2:
				break
			spot -= out * 0.5
		_add(places, spot, high, big, 0.35)
	# Beside the feet larger ones, so that no gap is left between rock and wall.
	for i: int in 12:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var big: float = _rng.randf_range(1.5, 2.0) * maxf(share, 0.8)
		var spot: Vector2 = Vector2(at.x, at.z) + aside * side * (size.x + _rng.randf_range(1.3, 2.3)) - out * _rng.randf_range(0.0, 0.8)
		_add(places, spot, at.y - 0.6 + size.y * 0.8 * floorf(i / 2.0) / 5.0, big, 0.3)
	# Under water the same down to the bed of the lake.
	for i: int in (28 if deep > 1.0 else 0):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var big: float = _rng.randf_range(1.2, 2.6)
		var spot: Vector2 = Vector2(at.x, at.z) + aside * side * (size.x + _rng.randf_range(0.6, 4.2)) + out * _rng.randf_range(-0.6, 1.6)
		_add(places, spot, at.y - deep * (floorf(i / 2.0) + 0.5) / 14.0, big, 0.6)
	for i: int in fallen_count:
		var big: float = lerpf(fallen_size.x, fallen_size.y, pow(_rng.randf(), 2.2)) * share
		# At both sides, the way in stays free.
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var spot: Vector2 = Vector2(at.x, at.z) + aside * side * (size.x + _rng.randf_range(-0.2, 2.4)) + out * _rng.randf_range(0.6, 5.0)
		_add(places, spot, shape.height_at(spot.x, spot.y) + big * 0.35, big, 0.6)
	for number: int in places:
		var customs: Array[Color] = []
		for place: Transform3D in places[number]:
			customs.append(Color(_rng.randf_range(brightness.x, brightness.y), 0.25, _rng.randf(), 0.5))
		var stones: MultiMeshInstance3D = Planting.make(RockShapes.mesh(RockShapes.Kind.BLOCK if number < 3 else RockShapes.Kind.SPLINTER, number % 3, 1), places[number], customs, at, material)
		stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(stones)
	_add_streaks(at, out, size)


func _add(places: Dictionary[int, Array], spot: Vector2, high: float, big: float, tilt: float) -> void:
	var number: int = _rng.randi() % 6
	var turn := Basis.from_euler(Vector3(_rng.randfn(0.0, tilt), _rng.randf() * TAU, _rng.randfn(0.0, tilt)))
	(places.get_or_add(number, [] as Array[Transform3D]) as Array[Transform3D]).append(Transform3D(turn.scaled_local(Vector3.ONE * big), Vector3(spot.x, high, spot.y)))


func _add_streaks(at: Vector3, out: Vector2, size: Vector2) -> void:
	var decal := Decal.new()
	decal.texture_albedo = _streaks()
	decal.size = Vector3(size.x * 2.0 + 7.0, 14.0, size.y + 13.0)
	decal.modulate = Color(0.10, 0.10, 0.095)
	decal.albedo_mix = streak_dark
	decal.normal_fade = 0.0
	decal.upper_fade = 0.6
	decal.lower_fade = 0.6
	# Looks at the wall from outside: its y points out of the rock, its z down.
	var away := Vector3(out.x, 0.0, out.y)
	decal.transform = Transform3D(Basis(Vector3.DOWN.cross(away) * -1.0, away, Vector3.DOWN), at + Vector3.UP * (size.y * 0.5 + 4.5))
	add_child(decal)


static var _painted: ImageTexture


## Thin at the top, gathering downwards.
static func _streaks() -> ImageTexture:
	if _painted != null:
		return _painted
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	for x: int in 128:
		var from: float = 0.10 + 0.55 * absf(noise.get_noise_1d(x * 1.7))
		var dark: float = smoothstep(-0.05, 0.45, noise.get_noise_1d(x * 3.1 + 500.0)) * smoothstep(0.0, 14.0, minf(x, 127 - x))
		for y: int in 128:
			var down: float = y / 127.0
			image.set_pixel(x, y, Color(1, 1, 1, dark * smoothstep(from, from + 0.25, down) * smoothstep(1.0, 0.86, down) * (0.75 + 0.5 * noise.get_noise_2d(x * 4.0, y * 0.8))))
	image.generate_mipmaps()
	_painted = ImageTexture.create_from_image(image)
	return _painted
