class_name LastingPicture
## Pictures that all shaders read (global shader values) and that stay the same object from place
## to place; only what is painted on them changes. Giving all shaders another picture makes the
## engine go through every material that reads it: two standstills of 40 ms at each arrival.

static var _given: Dictionary[StringName, Texture2D] = {}
static var _canvases: Dictionary[StringName, SubViewport] = {}


## Whoever sets one of these pictures does it here, or nobody knows what the shaders have.
static func give(id: StringName, picture: Texture2D) -> void:
	if _given.get(id) == picture:
		return
	_given[id] = picture
	RenderingServer.global_shader_parameter_set(id, picture)


## Do the shaders look at this very picture?
static func shows(id: StringName, picture: Texture2D) -> bool:
	return _given.get(id) == picture


## Heights and the like, painted once per place.
static func give_image(id: StringName, image: Image) -> void:
	var now := _given.get(id) as ImageTexture
	if now != null and Vector2i(now.get_size()) == image.get_size() and now.get_format() == image.get_format():
		now.update(image)
	else:
		give(id, ImageTexture.create_from_image(image))


## A canvas painted with this material from now on. It hangs below the root and outlives the place.
static func canvas(id: StringName, tree: SceneTree, size: Vector2i, paint: ShaderMaterial) -> SubViewport:
	var found: SubViewport = _canvases.get(id)
	if not is_instance_valid(found):
		found = SubViewport.new()
		found.name = String(id).to_pascal_case()
		found.disable_3d = true
		found.use_hdr_2d = true
		found.add_child(ColorRect.new())
		_canvases[id] = found
		tree.root.add_child.call_deferred(found)
	if found.size != size:
		found.size = size
	var sheet: ColorRect = found.get_child(0)
	sheet.size = Vector2(size)
	sheet.material = paint
	return found


## Do the shaders look at this canvas already?
static func is_given(id: StringName) -> bool:
	var of: SubViewport = _canvases.get(id)
	return is_instance_valid(of) and _given.get(id) == of.get_texture()
