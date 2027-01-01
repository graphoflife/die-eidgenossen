class_name LandRelief
extends RefCounted
## Lets the graphics card carve gullies into the real slopes, once, and keeps the
## picture with smaller copies, so that far slopes never flicker.
##
## Opened directly it happens in one frame, as always. While a journey flies over
## the land it is painted in strips and brought back without waiting for the
## graphics card. The two pictures of the whole country are the same for every
## place: they are kept for the next one.

const SHADER: Shader = preload("res://shaders/land_relief.gdshader")
const STRIPS: int = 24

## true while a journey is under way.
static var softly: bool = false
## Pictures in work. The game must not end before: the graphics card still answers, and another core
## still writes, see Farewell.
static var working: int = 0
## What it does just now, for tests.
static var stage: String = ""
static var _kept: Dictionary[StringName, ImageTexture] = {}
## The land (its year) for which they were painted.
static var _kept_for: int = 0


## The kept pictures of the whole country, empty if there are none for this land.
static func kept(land: SwissLand) -> Dictionary[StringName, ImageTexture]:
	if _kept_for != land.get_instance_id():
		_kept = {}
		_kept_for = land.get_instance_id()
	return _kept


## wide_frame: where the heights every 100 metres lie; they go on where the first ones end.
## layers: the measured heights below a flier, or null; they count wherever they are there.
## host: a node in the scene. done: gets the finished picture. In one frame it also gets the raw one first.
static func paint(host: Node, land: SwissLand, id: StringName, keep: bool, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float, pattern_zero: Vector2, done: Callable, wide_frame := Vector4.ZERO, layers: TrueLayers = null) -> void:
	working += 1
	await _paint(host, land, id, keep, square, pixels, heights, frame, spacing, pattern_zero, done, wide_frame, layers)
	working -= 1


static func _paint(host: Node, land: SwissLand, id: StringName, keep: bool, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float, pattern_zero: Vector2, done: Callable, wide_frame := Vector4.ZERO, layers: TrueLayers = null) -> void:
	if keep and kept(land).has(id):
		done.call(_kept[id])
		return
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"heights", heights)
	material.set_shader_parameter(&"square", square)
	material.set_shader_parameter(&"frame", frame)
	material.set_shader_parameter(&"spacing", spacing)
	material.set_shader_parameter(&"pattern_zero", pattern_zero)
	if wide_frame != Vector4.ZERO:
		material.set_shader_parameter(&"wide_heights", land.wide_heights)
		material.set_shader_parameter(&"wide_frame", wide_frame)
		material.set_shader_parameter(&"has_wide", true)
		AlpsLand.give(material, Vector2(660000.0 + pattern_zero.x, 200000.0 - pattern_zero.y))
	if layers != null:
		layers.serve(material, Vector2(660000.0 + pattern_zero.x, 200000.0 - pattern_zero.y))
	var canvas := ColorRect.new()
	canvas.size = Vector2(pixels)
	canvas.material = material
	var view := SubViewport.new()
	# While one flies the viewport is only as high as a strip: a whole one takes 200 MB of the
	# graphics memory in one picture.
	view.size = Vector2i(pixels.x, ceili(float(pixels.y) / STRIPS)) if softly else pixels
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var image: Image
	var gently: bool = softly
	if not gently:
		view.add_child(canvas)
		host.add_child(view)
		done.call(view.get_texture())
		await RenderingServer.frame_post_draw
		image = view.get_texture().get_image()
		if image != null:
			image.generate_mipmaps()
	else:
		view.add_child(canvas)
		image = await _in_strips(host, view, canvas, pixels, id)
	if image == null:
		if is_instance_valid(view):
			view.queue_free()
		return
	var picture: ImageTexture
	if gently:
		stage = "%s goes to the graphics card" % id
		var made: Array = []
		await _on_another_core(func() -> void: made.append(ImageTexture.create_from_image(image)))
		picture = made[0]
	else:
		picture = ImageTexture.create_from_image(image)
	stage = ""
	if keep:
		kept(land)[id] = picture
	if done.is_valid():
		done.call(picture)
	if is_instance_valid(view):
		view.queue_free()
	if is_instance_valid(layers):
		layers.leave_out(material)


## Paints one strip per frame, all in the same small viewport, and brings each back some frames
## later, so that nothing waits for the graphics card.
static func _in_strips(host: Node, view: SubViewport, canvas: Control, pixels: Vector2i, id: StringName) -> Image:
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	if device == null:
		return null
	host.add_child(view)
	var answers: Dictionary[int, PackedByteArray] = {}
	var pieces: Array[RID] = []
	var is_whole: bool = true
	var strip: int = view.size.y
	var count: int = ceili(float(pixels.y) / strip)
	for i: int in count:
		stage = "%s strip %d" % [id, i]
		canvas.position.y = -i * strip
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_instance_valid(view):
			is_whole = false
			break
		# A copy: the next strip is painted over this one.
		var source: RID = RenderingServer.texture_get_rd_texture(view.get_texture().get_rid())
		var format: RDTextureFormat = device.texture_get_format(source)
		format.usage_bits = RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		format.height = mini(strip, pixels.y - i * strip)
		var piece: RID = device.texture_create(format, RDTextureView.new())
		pieces.append(piece)
		device.texture_copy(source, piece, Vector3.ZERO, Vector3.ZERO, Vector3(pixels.x, format.height, 1), 0, 0, 0, 0)
		if device.texture_get_data_async(piece, 0, func(bytes: PackedByteArray) -> void: answers[i] = bytes) != OK:
			device.free_rid(pieces.pop_back())
			is_whole = false
			break
	stage = "%s comes back" % id
	while answers.size() < pieces.size():
		await RenderingServer.frame_post_draw
	for piece: RID in pieces:
		device.free_rid(piece)
	if not is_whole or not is_instance_valid(view):
		return null
	stage = "smaller copies"
	var made: Array = []
	await _on_another_core(func() -> void:
		var all := PackedByteArray()
		for i: int in count:
			all.append_array(answers[i])
		var image: Image = Image.create_from_data(pixels.x, pixels.y, false, Image.FORMAT_RGBA8, all)
		image.generate_mipmaps()
		made.append(image))
	return made[0]


static func _on_another_core(work: Callable) -> void:
	var task: int = WorkerThreadPool.add_task(work)
	while not WorkerThreadPool.is_task_completed(task):
		await RenderingServer.frame_post_draw
	WorkerThreadPool.wait_for_task_completion(task)
