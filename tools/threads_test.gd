extends Node
## May several cores make things for the graphics card at once? Eight threads and
## the main thread make and throw away meshes, materials, pictures, crowds and
## skinned parts, as the building of a place does. In a real window they do it side
## by side. Headless the engine's stand-in for the graphics card cannot bear that
## and crashes, so Ahead has it done by the main thread: see docs/JOURNEY.md.

@export var seconds: float = 12.0
@export var threads: int = 8

var _errors := ErrorCount.new()
var _made: int = 0
var _until: int = 0
var _elsewhere: int = 0
var _lock := Mutex.new()


func _ready() -> void:
	OS.add_logger(_errors)
	if not Ahead.side_by_side:
		seconds = minf(seconds, 3.0)
	_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	var task: int = Ahead.add_group(_work, threads, true)
	while not WorkerThreadPool.is_group_task_completed(task):
		for i: int in 3:
			_make(i, self)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in 3:
		await get_tree().process_frame
	var found: Array[String] = _errors.take()
	if _errors.of_stand_in() > 0:
		found.append("%d errors of the stand-in: something was made on two cores at once" % _errors.of_stand_in())
	print("%s  threads make things for the graphics card: %d rounds on the main thread and %d on others, %d errors, %d of the stand-in" % ["ok  " if found.is_empty() else "FAIL", _made, _elsewhere, found.size(), _errors.of_stand_in()])
	for i: int in mini(found.size(), 6):
		print("      " + found[i])
	print("threads test: %d failure(s)" % mini(found.size(), 1))
	get_tree().quit(mini(found.size(), 1))


func _work(number: int) -> void:
	var done: int = 0
	while Time.get_ticks_msec() < _until:
		_make(number, null)
		done += 1
	_lock.lock()
	_elsewhere += done
	_lock.unlock()


func _make(number: int, under: Node) -> void:
	var sketch := MeshSketch.new()
	for i: int in 12:
		sketch.box(Vector3(i, number, 0), Vector3.ONE, Color(0.5, 0.4, 0.3))
	var bones := Skeleton3D.new()
	bones.add_bone("one")
	var part := MeshInstance3D.new()
	part.mesh = sketch.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/figure.gdshader")
	paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	part.material_override = paint
	bones.add_child(part)
	part.skin = bones.create_skin_from_rest_transforms()
	part.skeleton = part.get_path_to(bones)
	part.set_instance_shader_parameter(&"skin_color", Vector3.ONE)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = part.mesh
	many.instance_count = 20
	for i: int in 20:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(i, 0, 0)))
	var picture: ImageTexture = ImageTexture.create_from_image(Image.create_empty(16, 16, true, Image.FORMAT_RGBA8))
	paint.set_shader_parameter(&"hand_paint", picture)
	if under != null:
		under.add_child(bones)
		_made += 1
	bones.free()
