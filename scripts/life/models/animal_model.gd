class_name AnimalModel
extends Resource
## A finished animal: a fine mesh for near by, a simple one for further away,
## and the places of its joints for animal.gdshader. Made by
## tools/make_animals.gd, stored in assets/life.

const FOLDER: String = "res://assets/life/"
## Measures only the scripts need. reach_down: head down, breast up and body
## lowered (radians, radians, metres) so that the mouth touches the ground. belly: its height, metres.
const NOT_FOR_THE_SHADER: Array[StringName] = [&"reach_down", &"belly"]

@export var near: ArrayMesh
@export var far: ArrayMesh
## Uniform name -> value.
@export var rig: Dictionary = {}


static func open(id: StringName) -> AnimalModel:
	return load(FOLDER + id + ".res")


## Finds the pose in which `mouth` (up, along) touches the ground, or stops at
## `height` above it: the grass has a depth, too. First the
## head goes down, then the body tips over, at last the legs bend.
static func find_reach_down(set_up: Dictionary, mouth: Vector2, nod_least: float, nod_most: float, lean_most: float, height: float = 0.004) -> Vector3:
	var hip: Vector2 = set_up[&"hip_pivot"]
	var neck: Vector2 = set_up[&"neck_joint"]
	var skull: Vector2 = set_up[&"skull_joint"]
	var bends: float = set_up.get(&"neck_bends", 0.5)
	var stretch: float = set_up.get(&"neck_stretch", 0.0)
	var pose := Vector3.ZERO
	for i: int in 41:
		var share: float = i / 40.0
		var nod: float = lerpf(nod_least, nod_most, minf(share * 1.5, 1.0))
		var lean: float = -lean_most * share
		var at: Vector2 = skull + (mouth - skull).rotated(-lean - nod * (1.0 - bends))
		at.y -= stretch * clampf(nod, 0.0, 1.0)
		at = neck + (at - neck).rotated(-nod * bends)
		at = hip + (at - hip).rotated(lean)
		pose = Vector3(nod, lean, maxf(at.x - height, 0.0))
		if at.x <= height:
			break
	return pose
