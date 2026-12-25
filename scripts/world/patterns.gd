class_name Patterns
extends RefCounted
## The painted surface patterns from tools/make_textures.gd
## and tools/make_leaf_textures.gd, stacked into one
## texture. Layer numbers are the same in shaders/include/patterns.gdshaderinc.

const FOLDER: String = "res://assets/textures/"
const NAMES: Array[String] = ["grass", "soil", "slabs", "rock", "wood", "plaster",
	"paving", "gravel", "masonry", "tiles", "bark", "needles", "leaves", "sprays", "herbs", "clumps"]

## So many cores unpack the pictures; it is the slowest part of opening a place.
const HELPERS: int = 4
## Tries for a picture that does not come.
const TRIES: int = 5
const SIDE: int = 1024

static var _stack: Texture2DArray
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## Between take() and unlock() stands one call: an error inside it ends only that
## call, never this function, so the lock is always given back.
static func stack() -> Texture2DArray:
	Ahead.take(_lock)
	if _stack == null:
		_stack = _make()
	var found: Texture2DArray = _stack
	_lock.unlock()
	return found


## The files are imported as Image, not as texture: the renderer has no part in
## it, so nothing has to be read back from it and nobody waits for the main thread.
static func _make() -> Texture2DArray:
	var images: Array[Image] = []
	images.resize(NAMES.size())
	var helpers: Array[Thread] = []
	for i: int in HELPERS:
		helpers.append(Thread.new())
		helpers[i].start(_read_every.bind(images, i))
	for helper: Thread in helpers:
		helper.wait_to_finish()
	for i: int in NAMES.size():
		if images[i] == null:
			push_error("Pattern %s cannot be read, plain grey instead" % NAMES[i])
			images[i] = Image.create_empty(SIDE, SIDE, true, Image.FORMAT_RGBA8)
			images[i].fill(Color(0.5, 0.5, 0.5))
			images[i].generate_mipmaps()
	var made := Texture2DArray.new()
	made.create_from_images(images)
	return made


static func _read_every(images: Array[Image], first: int) -> void:
	for i: int in range(first, NAMES.size(), HELPERS):
		images[i] = _read(FOLDER + NAMES[i] + ".png")


static func _read(path: String) -> Image:
	for i: int in TRIES:
		var file := load(path) as Image
		if file != null and not file.is_empty():
			# The loader may give the same one to others.
			var image := file.duplicate() as Image
			image.convert(Image.FORMAT_RGBA8)
			image.fix_alpha_edges()
			image.generate_mipmaps()
			return image
		OS.delay_msec(20)
	return null


## Called when the world leaves, so nothing is left over at the end.
static func forget() -> void:
	_stack = null
