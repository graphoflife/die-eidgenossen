class_name CloudCells
extends RefCounted
## Round cells side by side, seen from below, seamless, made once: 1 in the
## middle of a cell, 0 in the gap between two. Fleecy rows, layers and the
## pouches under a storm are cut from it, see cloud_sheets.gdshaderinc.

const PIXELS: int = 512
## Cells across one repetition. Also in cloud_sheets.gdshaderinc.
const CELLS: float = 28.0

static var _texture: ImageTexture


static func shared() -> ImageTexture:
	if _texture == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		noise.cellular_jitter = 0.85
		noise.seed = 21
		noise.frequency = CELLS / PIXELS
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 7.0
		noise.domain_warp_frequency = 0.045
		var image: Image = noise.get_seamless_image(PIXELS, PIXELS, true)
		image.generate_mipmaps()
		_texture = ImageTexture.create_from_image(image)
	return _texture
