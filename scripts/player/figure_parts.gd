class_name FigureParts
extends Resource
## Finished faces, hair and hands for people, made from the free human base of
## MakeHuman (CC0) by tools/make_faces.py and tools/make_people.gd.
## assets/people/parts.res holds what all share; every face has its own file,
## loaded when somebody with this face appears.

## Expressions every face can make, as blend shapes.
const SHAPES: Array[StringName] = [&"blink", &"open", &"smile", &"frown", &"raise", &"sad", &"joy", &"doubt"]
## What tells two people with the same head apart, see tools/people/own_shapes.gd.
const OWN: Array[StringName] = [&"own_jaw", &"own_chin", &"own_cheeks", &"own_nose", &"own_nostrils", &"own_mouth", &"own_brows"]
## Those that a beard goes along with.
const OWN_BEARD: Array[StringName] = [&"own_jaw", &"own_chin", &"own_mouth"]
const FOLDER: String = "res://assets/people/"

## Hair by name: uvs, order, normals; "where", "shares" and "off" bind every
## point to three points of a skull.
@export var hair: Dictionary = {}
## Hands: points, normals, colors, uvs, order.
@export var hands: Dictionary = {}

static var _shared: FigureParts
static var _faces: Dictionary = {}
static var _lock := Mutex.new()


static func shared() -> FigureParts:
	_lock.lock()
	if _shared == null:
		_shared = load(FOLDER + "parts.res")
	_lock.unlock()
	return _shared


static func face(name: StringName) -> FigureFace:
	_lock.lock()
	if not _faces.has(name):
		_faces[name] = load(FOLDER + "face_%s.res" % name)
	var found: FigureFace = _faces[name]
	_lock.unlock()
	return found
