extends Node
## Does the shelf know every kind of material the places use? A missing one is translated while the
## picture waits, the first time on a computer. Own shaders are found by themselves as long as
## they lie in ShaderShelf.FOLDER and a script preloads them; the built-in kinds stand in a list.

const PLACES: Array[StringName] = [&"lab", &"valley", &"lucerne_1478", &"entlebuch_1478"]

var _failed: int = 0


func _ready() -> void:
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	var known: Array[String] = []
	for kind: Dictionary in ShaderShelf.KINDS:
		known.append(_kind_of(_made(StandardMaterial3D.new(), kind)))
	for kind: Dictionary in ShaderShelf.PARTICLE_KINDS:
		known.append(_kind_of(_made(ParticleProcessMaterial.new(), kind)))
	for id: StringName in PLACES:
		# Only a journey takes the old place down before the land changes.
		if get_tree().current_scene == null:
			get_tree().change_scene_to_file(Journey.scene_of(id))
		else:
			await Journey.travel(id)
		for i: int in 40:
			await get_tree().process_frame
		var missing: Dictionary[String, String] = {}
		for node: Node in get_tree().current_scene.find_children("*", "GeometryInstance3D", true, false):
			for material: Material in _materials(node as GeometryInstance3D):
				if material is ShaderMaterial:
					var shader: Shader = (material as ShaderMaterial).shader
					if shader != null and not shader in GroundLook.Kind.values().map(GroundLook.shader) and not shader.resource_path.begins_with(ShaderShelf.FOLDER + "/"):
						missing["shader " + shader.resource_path] = str(node.get_path())
					continue
				var kind: String = _kind_of(material)
				if (material is BaseMaterial3D or material is ParticleProcessMaterial) and not kind in known:
					missing[kind] = str(node.get_path())
		_check("%s: every kind of material is on the shelf" % id, missing.is_empty(), str(missing))
	print("shader shelf test: %d failure(s)" % _failed)
	get_tree().quit(_failed)


func _made(material: Material, kind: Dictionary) -> Material:
	for id: String in kind:
		material.set(id, kind[id])
	return material


func _materials(node: GeometryInstance3D) -> Array[Material]:
	var found: Array[Material] = [node.material_override, node.material_overlay]
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	elif node is GPUParticles3D:
		mesh = (node as GPUParticles3D).draw_pass_1
		found.append((node as GPUParticles3D).process_material)
	elif node is CPUParticles3D:
		mesh = (node as CPUParticles3D).mesh
	for i: int in (mesh.get_surface_count() if mesh != null else 0):
		found.append(mesh.surface_get_material(i))
		if node is MeshInstance3D:
			found.append((node as MeshInstance3D).get_surface_override_material(i))
	return found


## Switches and choices make another shader, numbers and colours do not.
func _kind_of(material: Material) -> String:
	if material == null:
		return ""
	var words := PackedStringArray([material.get_class()])
	var usual: Object = ClassDB.instantiate(material.get_class())
	for one: Dictionary in material.get_property_list():
		if one.type in [TYPE_BOOL, TYPE_INT] and one.name != "render_priority" and material.get(one.name) != usual.get(one.name):
			words.append("%s=%s" % [one.name, material.get(one.name)])
	return " ".join(words)


func _check(what: String, is_right: bool, more: String) -> void:
	print("%s  %s%s" % ["ok   " if is_right else "FAIL ", what, "" if is_right else ": " + more])
	_failed += 0 if is_right else 1
