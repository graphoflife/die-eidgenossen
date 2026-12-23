class_name CloudBillows
extends RefCounted
## Round lumps in space, seamless, made once. They turn smooth cloud shapes
## into heaps.

const SIZE: int = 40
## Lumps across one repetition of the texture, roughly.
const LUMPS: float = 4.0

static var _texture: ImageTexture3D


static func shared() -> ImageTexture3D:
	if _texture == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		noise.seed = 4
		noise.frequency = LUMPS / SIZE
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 3
		noise.fractal_gain = 0.45
		var layers: Array[Image] = noise.get_seamless_image_3d(SIZE, SIZE, SIZE)
		_texture = ImageTexture3D.new()
		_texture.create(layers[0].get_format(), SIZE, SIZE, SIZE, false, layers)
	return _texture
