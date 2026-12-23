class_name NoiseTextures
extends RefCounted
## Small seamless noise textures, made once and shared by all materials.

const SIZE: int = 256
const GRAIN_SIZE: int = 64

static var _soft: ImageTexture
static var _grain: ImageTexture


## Cloudy noise for sky, fog, gusts and large ground patches.
static func soft() -> ImageTexture:
	if _soft == null:
		_soft = _make(SIZE, 0.016, 5, 11)
	return _soft


## Coarse, low-resolution grain for ground, wood and stone.
static func grain() -> ImageTexture:
	if _grain == null:
		_grain = _make(GRAIN_SIZE, 0.11, 3, 23)
	return _grain


static func _make(size: int, frequency: float, octaves: int, noise_seed: int) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image: Image = noise.get_seamless_image(size, size)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
