extends CollectionGroup
## Every shape a rock can have, each half sunk into the ground elsewhere.

const MOSS: Array[float] = [0.0, 0.35, 0.8]

var _material: ShaderMaterial


func _init() -> void:
	word = "collection.rocks"


func fill() -> void:
	for kind: String in RockShapes.Kind:
		line("rock." + kind.to_lower())
		for number: int in RockShapes.PER_KIND:
			add("rock." + kind.to_lower(), _rock.bind(RockShapes.Kind[kind], number))


func _rock(kind: RockShapes.Kind, number: int) -> Node3D:
	if _material == null:
		var land: TerrainShape = TerrainShape.shared()
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/boulder.gdshader")
		_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
		_material.set_shader_parameter(&"height_tex", land.height_texture)
		_material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
		_material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	var places: Array[Transform3D] = [Transform3D.IDENTITY]
	var customs: Array[Color] = [Color(0.95, MOSS[number % MOSS.size()], 0.2 + number * 0.3, 0.4)]
	return Planting.make(RockShapes.mesh(kind, number, 2), places, customs, Vector3.ZERO, _material)
