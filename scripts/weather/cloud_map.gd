class_name CloudMap
extends RefCounted
## Where heaped clouds stand and how high they grow, seen from above, seamless,
## made once. Each cloud is a big dome with smaller ones around it, so tops
## are round. The lower side is made in clouds_march.glsl. Values are kilometres above the base at full
## growth, negative in the open sky; see cloud_field.gdshaderinc.

const PIXELS: int = 256
## Side of one repetition, kilometres. Also in cloud_field.gdshaderinc.
const SPAN: float = 26.0
const CLOUDS: int = 105
const OPEN_SKY: float = -0.5
const CLOUD_SEED: int = 11

static var _texture: ImageTexture


static func shared() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(
				Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RF, _heights().to_byte_array()))
	return _texture


static func _heights() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = CLOUD_SEED
	var tops := PackedFloat32Array()
	tops.resize(PIXELS * PIXELS)
	tops.fill(OPEN_SKY)
	# Clouds gather in loose streets with wide gaps between them.
	var streets := FastNoiseLite.new()
	streets.seed = CLOUD_SEED
	streets.frequency = 0.09
	for i: int in CLOUDS:
		var at := Vector2.ZERO
		for attempt: int in 8:
			at = Vector2(rng.randf(), rng.randf()) * SPAN
			if streets.get_noise_2d(at.x, at.y) > rng.randf_range(-0.25, 0.25):
				break
		# Many small ones, few giants.
		var size: float = lerpf(0.30, 1.55, pow(rng.randf(), 2.0))
		_dome(tops, at, size, size * rng.randf_range(0.66, 0.90))
		var along: float = rng.randf() * TAU
		for k: int in rng.randi_range(4, 9):
			var side: float = along + rng.randfn(0.0, 0.7) + (PI if rng.randf() < 0.5 else 0.0)
			var small: float = size * rng.randf_range(0.30, 0.68)
			_dome(tops, at + Vector2(cos(side), sin(side)) * size * rng.randf_range(0.55, 1.35), small, small * rng.randf_range(0.9, 1.5))
	return tops


static func _dome(tops: PackedFloat32Array, at: Vector2, radius: float, height: float) -> void:
	var per_km: float = PIXELS / SPAN
	var reach: int = ceili(radius * 1.35 * per_km) + 1
	var middle := Vector2i((at * per_km).round())
	for z: int in range(middle.y - reach, middle.y + reach + 1):
		for x: int in range(middle.x - reach, middle.x + reach + 1):
			var away: float = (Vector2(x + 0.5, z + 0.5) / per_km - at).length() / radius
			var top: float = height * (1.0 - pow(away, 2.4))
			var i: int = posmod(z, PIXELS) * PIXELS + posmod(x, PIXELS)
			# Where two domes meet they flow into each other a little.
			var before: float = tops[i]
			var blend: float = maxf(0.12 - absf(before - top), 0.0)
			tops[i] = maxf(before, top) + (blend * blend / 0.48 if before > OPEN_SKY else 0.0)
