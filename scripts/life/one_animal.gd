class_name OneAnimal
extends Node3D
## A single animal that belongs to a story or a game and not to the wild life
## around the player: the node says where it is, `animal` how it stands.

var animal := Animal.new()
var model: AnimalModel

## A lying animal rolled up like a sleeping cat, radians per metre; 0 = straight.
var curl: float = 0.0:
	set(value):
		curl = value
		_material.set_shader_parameter(&"curl", value)
		_material.set_shader_parameter(&"tail_raised", 0.0)

var _crowd: LifeCrowd
var _material := ShaderMaterial.new()


func _init(id: StringName, size: float = 1.0) -> void:
	model = AnimalModel.open(id)
	animal.size = size
	_material.shader = LifeKind.SHADER
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	for key: StringName in model.rig:
		if not key in AnimalModel.NOT_FOR_THE_SHADER:
			_material.set_shader_parameter(key, model.rig[key])
	_crowd = LifeCrowd.new(model.near, _material, 1, model.far)


func _ready() -> void:
	_crowd.top_level = true
	add_child(_crowd)
	_crowd.global_transform = Transform3D.IDENTITY
	_crowd.take_in(animal)


func measure(what: StringName, otherwise: float) -> float:
	return model.rig.get(what, otherwise)


func _process(delta: float) -> void:
	animal.clock += delta
	animal.at = global_position
	animal.drawn = global_transform.scaled_local(Vector3.ONE * animal.size)
	_crowd.visible = is_visible_in_tree()
	_crowd.draw(animal)
	_crowd.measure()


func _exit_tree() -> void:
	_crowd.let_go(animal)
