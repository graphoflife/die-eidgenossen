class_name Patterns
extends RefCounted
## The painted surface patterns from tools/make_textures.gd
## and tools/make_leaf_textures.gd, stacked into one
## texture. Layer numbers are the same in shaders/include/patterns.gdshaderinc.

const FOLDER: String = "res://assets/textures/"
const NAMES: Array[String] = ["grass", "soil", "slabs", "rock", "wood", "plaster",
	"paving", "gravel", "masonry", "tiles", "bark", "needles", "leaves", "sprays", "herbs"]

static var _stack: Texture2DArray


static func stack() -> Texture2DArray:
	if _stack == null:
		var images: Array[Image] = []
		for id: String in NAMES:
			var image: Image = (load(FOLDER + id + ".png") as Texture2D).get_image()
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
			image.generate_mipmaps()
			images.append(image)
		_stack = Texture2DArray.new()
		_stack.create_from_images(images)
	return _stack


## Called when the world leaves, so nothing is left over at the end.
static func forget() -> void:
	_stack = null
