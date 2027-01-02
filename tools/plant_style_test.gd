extends Node
## Open tools/plant_style_test.tscn and press F6, works headless. Travels between places
## with painted plants and places without, and checks trees, grass and ground in each.

## One journey after the other: &"clouds" to and from the valley, else a flight.
@export var ways: Array[StringName] = [&"entlebuch_1478", &"ranft_1478", &"valley", &"lab_meadow", &"entlebuch_1478"]
@export var from: StringName = &"valley"

## Kind of a round bunch of leaves, see plant_sketch.gd.
const CLUMP: float = 7.0

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(1478)
	DayClock.set_hours(9.0)
	get_tree().change_scene_to_file(Journey.scene_of(from))
	await get_tree().create_timer(1.5).timeout
	_look(from, "opened")
	for to: StringName in ways:
		Journey.travel(to)
		while Journey.is_busy():
			await get_tree().process_frame
		await get_tree().create_timer(0.5).timeout
		_check(TerrainShape.place == to, "%s: arrived, by %s" % [to, Journey.last_way])
		_look(to, String(Journey.last_way))
	print("plant style test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _look(place: StringName, how: String) -> void:
	var painted: bool = PlantStyle.PAINTED_PLACES.has(place)
	var where: String = "%s (%s), %s plants" % [place, how, "painted" if painted else "old"]
	var world: Node = get_tree().current_scene.get_node(^"World")
	var round_trees: bool = painted or PlantStyle.PAINTED_TREES_EVERYWHERE
	var bunches: int = 0
	var leafy: int = 0
	for node: Node in world.get_node(^"Forest").find_children("*", "MultiMeshInstance3D", true, false):
		var mesh: Mesh = (node as MultiMeshInstance3D).multimesh.mesh
		for kind: String in LeafTrees.KINDS:
			if TreeKinds.near(kind) == mesh:
				leafy += 1
				bunches += int(_has_bunches(mesh.surface_get_arrays(0)))
	_check(leafy > 0 and bunches == (leafy if round_trees else 0), "%s: crowns of %d of %d leafy groups are round clouds" % [where, bunches, leafy])
	_check(_has_bunches(TreeKinds.near_arrays("beech")) == round_trees, "%s: a tree that is cut looks like the one that stood" % where)
	var grass: Node = world.get_node(^"Grass")
	_check(is_equal_approx(grass.get(&"blade_width"), PlantStyle.BLADE.y) == painted, "%s: blades of grass" % where)
	var ground: ShaderMaterial = null
	for node: Node in world.get_node(^"Terrain").find_children("*", "GeometryInstance3D", true, false):
		var material := (node as GeometryInstance3D).material_override as ShaderMaterial
		if material != null and material.shader in GroundLook.Kind.values().map(GroundLook.shader):
			ground = material
	_check(ground != null and (float(ground.get_shader_parameter(&"painted_look")) > 0.5) == painted, "%s: paths" % where)
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [where, "" if found.is_empty() else ", first " + found[0]])


func _has_bunches(arrays: Array) -> bool:
	for kind: Vector2 in arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array:
		if is_equal_approx(kind.x, CLUMP):
			return true
	return false


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
