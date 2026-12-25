class_name NoiseTextures
extends RefCounted
## Small seamless noise textures, made once and shared by all materials.

const SIZE: int = 256
const GRAIN_SIZE: int = 64

static var _soft: ImageTexture
static var _soft_image: Image
static var _grain: ImageTexture
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## Cloudy noise for sky, fog, gusts and large ground patches.
static func soft() -> ImageTexture:
	_lock.lock()
	if _soft == null:
		_make_soft()
	var found: ImageTexture = _soft
	_lock.unlock()
	return found


## The same as numbers, only to be read. Never ask the texture for it: that
## needs the renderer, see docs/JOURNEY.md.
static func soft_image() -> Image:
	soft()
	return _soft_image


## Coarse, low-resolution grain for ground, wood and stone.
static func grain() -> ImageTexture:
	_lock.lock()
	if _grain == null:
		_grain = ImageTexture.create_from_image(_make(GRAIN_SIZE, 0.11, 3, 23))
	var found: ImageTexture = _grain
	_lock.unlock()
	return found


static func _make_soft() -> void:
	_soft_image = _make(SIZE, 0.016, 5, 11)
	_soft = ImageTexture.create_from_image(_soft_image)


static func _make(size: int, frequency: float, octaves: int, noise_seed: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image: Image = noise.get_seamless_image(size, size)
	image.generate_mipmaps()
	return image
