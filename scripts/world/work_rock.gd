class_name WorkRock
extends RefCounted
## Single rocks and pieces with the look of the rocks of the land.

static var _skin: ShaderMaterial
## The same, with beds that lie as each block fell.
static var _fallen_skin: ShaderMaterial
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## A mesh with the look of the rocks of the land; fresh = just broken.
static func draw(mesh: Mesh, fresh: bool, luck: float = 0.4) -> MultiMeshInstance3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.mesh = mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	one.set_instance_custom_data(0, Color(1.75, 0.0, luck, 0.0) if fresh else Color(1.0, 0.20, luck, 0.7))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = one
	instance.material_override = _material()
	return instance


static func _material() -> ShaderMaterial:
	Ahead.take(_lock)
	if _skin == null:
		_skin = _new_material(preload("res://shaders/boulder.gdshader"))
	var found: ShaderMaterial = _skin
	_lock.unlock()
	return found


## For blocks of a rockfall, in place of the usual look.
static func fallen_look() -> ShaderMaterial:
	Ahead.take(_lock)
	if _fallen_skin == null:
		_fallen_skin = _new_material(preload("res://shaders/boulder.gdshader"))
		_fallen_skin.set_shader_parameter(&"tumbled", 1.0)
	var found: ShaderMaterial = _fallen_skin
	_lock.unlock()
	return found


static func _new_material(shader: Shader) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = shader
	it.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	it.set_shader_parameter(&"pattern_tex", Patterns.stack())
	it.set_shader_parameter(&"height_tex", TerrainShape.shared().height_texture)
	it.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	return it


## The land may have been changed: draw new next time.
static func forget() -> void:
	_skin = null
	_fallen_skin = null
