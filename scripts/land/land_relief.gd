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
static var _kept: Dictionary[StringName, ImageTexture] = {}
## The land (its year) for which they were painted.
static var _kept_for: int = 0


## The kept pictures of the whole country, empty if there are none for this land.
static func kept(land: SwissLand) -> Dictionary[StringName, ImageTexture]:
	if _kept_for != land.get_instance_id():
		_kept = {}
		_kept_for = land.get_instance_id()
	return _kept


## host: a node in the scene. done: gets the finished picture. In one frame it also gets the raw one first.
static func paint(host: Node, land: SwissLand, id: StringName, keep: bool, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float, pattern_zero: Vector2, done: Callable) -> void:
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
	var canvas := ColorRect.new()
	canvas.size = Vector2(pixels)
	canvas.material = material
	var view := SubViewport.new()
	view.size = pixels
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
		var window := Control.new()
		window.clip_contents = true
		var high: int = ceili(float(pixels.y) / STRIPS)
		window.size = Vector2(pixels.x, high)
		window.add_child(canvas)
		view.add_child(window)
		host.add_child(view)
		view.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
		for i: int in STRIPS:
			window.position.y = i * high
			canvas.position.y = -i * high
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if not is_instance_valid(view):
				return
			view.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		image = await _fetch(view, pixels)
	if image == null:
		return
	var picture: ImageTexture
	if gently:
		var made: Array = []
		await _on_another_core(func() -> void: made.append(ImageTexture.create_from_image(image)))
		picture = made[0]
	else:
		picture = ImageTexture.create_from_image(image)
	if keep:
		kept(land)[id] = picture
	if done.is_valid():
		done.call(picture)
	if is_instance_valid(view):
		view.queue_free()


## Brings the picture back some frames later, so that nothing waits for the graphics card.
static func _fetch(view: SubViewport, pixels: Vector2i) -> Image:
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	if device == null:
		return null
	var source: RID = RenderingServer.texture_get_rd_texture(view.get_texture().get_rid())
	var answer: Array = []
	if device.texture_get_data_async(source, 0, func(bytes: PackedByteArray) -> void: answer.append(bytes)) != OK:
		return null
	while answer.is_empty():
		await RenderingServer.frame_post_draw
	var made: Array = []
	await _on_another_core(func() -> void:
		var image: Image = Image.create_from_data(pixels.x, pixels.y, false, Image.FORMAT_RGBA8, answer[0])
		image.generate_mipmaps()
		made.append(image))
	return made[0]


static func _on_another_core(work: Callable) -> void:
	var task: int = WorkerThreadPool.add_task(work)
	while not WorkerThreadPool.is_task_completed(task):
		await RenderingServer.frame_post_draw
	WorkerThreadPool.wait_for_task_completion(task)
