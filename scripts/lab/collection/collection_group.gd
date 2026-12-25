class_name CollectionGroup
extends RefCounted
## One group of the collection. It reads the lists of the game, so what is new
## there also stands here. A new group: a script in groups/ and a line in
## CollectionHall.GROUPS.

## Id of its name in data/words/.
var word: String
## {word, things: Array[Exhibit]}: each begins a new row.
var lines: Array[Dictionary] = []


## Fills `lines`. Only reads lists; nothing is made yet.
func fill() -> void:
	pass


## Something that belongs to the whole group, null = nothing.
func extra() -> Node3D:
	return null


func line(name_of: String) -> void:
	var things: Array[Exhibit] = []
	lines.append({"word": name_of, "things": things})


func add(id: String, how: Callable, values: Dictionary = {}) -> void:
	(lines[-1].things as Array[Exhibit]).append(Exhibit.new(id, how).with(values))


func all() -> Array[Exhibit]:
	var found: Array[Exhibit] = []
	for one: Dictionary in lines:
		found.append_array(one.things)
	return found


# --- Lists that are only written down in the scripts themselves ----------------------

## All named classes below this one that can be made without any values.
static func heirs(base: StringName) -> Array[GDScript]:
	var parents: Dictionary = {}
	var paths: Dictionary = {}
	for one: Dictionary in ProjectSettings.get_global_class_list():
		parents[one["class"]] = one["base"]
		paths[one["class"]] = one["path"]
	var found: Array[GDScript] = []
	for one: StringName in parents:
		var above: StringName = parents[one]
		while parents.has(above) and above != base:
			above = parents[above]
		if above != base:
			continue
		var script: GDScript = load(paths[one])
		if not needs_values(script):
			found.append(script)
	return found


static func needs_values(script: Script) -> bool:
	for method: Dictionary in script.get_script_method_list():
		if method.name == "_init":
			return (method.args as Array).size() > (method.default_args as Array).size()
	return false


static func has_value(script: Script, name_of: String) -> bool:
	while script != null:
		if script.get_script_property_list().any(func(one: Dictionary) -> bool: return one.name == name_of):
			return true
		script = script.get_base_script()
	return false


## Names of the static functions that others may call and that take just these arguments.
static func makers(script: Script, arguments: Array[String], gives: StringName) -> Array[String]:
	var found: Array[String] = []
	for method: Dictionary in script.get_script_method_list():
		if not (int(method.flags) & METHOD_FLAG_STATIC) or (method.name as String).begins_with("_"):
			continue
		var needed: Array = (method.args as Array).slice(0, (method.args as Array).size() - (method.default_args as Array).size())
		var names: Array = needed.map(func(one: Dictionary) -> String: return one.name)
		if names == arguments and (method["return"] as Dictionary)["class_name"] == gives:
			found.append(method.name)
	return found


# --- Often used ---------------------------------------------------------------------

## A plant as the wild land shows it. shade: see plant_seasons.gdshaderinc.
static func plant(mesh: Mesh, shade: int, material: Material) -> Node3D:
	var places: Array[Transform3D] = [Transform3D.IDENTITY]
	var customs: Array[Color] = [Color(1.0, 1.0, 0.5, shade)]
	return Planting.make(mesh, places, customs, Vector3.ZERO, material)


## A sketch of a household thing or part of a house, as a thing of its own.
static func drawn(draw: Callable) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sketch := MeshSketch.new()
	draw.call(sketch, rng)
	var made := Node3D.new()
	BuildingParts.add_mesh(made, sketch)
	return made
