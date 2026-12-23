extends Node3D
## Bridges, water tower, mills, churches: what everybody knows of Lucerne.

@export var great_church := Vector3(11.5, 13.0, 44.0)    ## nave: width, height, length
@export var friars_church := Vector3(10.5, 11.5, 34.0)
## The woodcut of 1507 draws a low roof on the water tower.
@export var tower_roof: float = 7.5
@export var mill_turn: float = -0.38

var _shape: Lucerne1478Shape = TerrainShape.shared()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	add_child(_body)
	WaterTower.build(_sketch, _body, Plan1478.site("wasserturm"), tower_roof)
	add_child(preload("res://scripts/lucerne1478/tower_sheds.gd").new())
	add_child(preload("res://scripts/lucerne1478/council_hall.gd").new())
	BuildingParts.add_mesh(self, _sketch)
	add_child(preload("res://scripts/lucerne/fields.gd").new())
	add_child(preload("res://scripts/lucerne1478/grounds_1478.gd").new())
	add_child(ChapelBridge.new())
	_roofed("hofbruecke", 3.0, Vector2(330, -60))
	if WorldTime.year >= Plan1478.MUSEGG_YEAR:
		_roofed("spreuerbruecke", 3.2, Vector2.INF)
	_bridge("reussbruecke", 5.0, false)
	for at: Vector2 in Plan1478.line("mills"):
		var mill := RiverMill.new()
		mill.plan = Vector3(at.x, at.y, mill_turn)
		mill.bridge = Plan1478.bridge("spreuerbruecke")
		add_child(mill)
	_church(Plan1478.site("hofkirche"), great_church, true)
	_church(Plan1478.site("franciscans"), friars_church, false)
	var chapel := Chapel.new()
	chapel.size = Vector2(7.4, 13.0)
	chapel.position = _shape.on_ground(Plan1478.site("peterskapelle"))
	chapel.rotation.y = -PI * 0.5
	add_child(chapel)


func _bridge(called: String, width: float, roofed: bool) -> void:
	var bridge := CoveredBridge.new()
	bridge.line = Plan1478.bridge(called)
	bridge.width = width
	bridge.roofed = roofed
	bridge.bank = 2.6
	add_child(bridge)


## `lake`: where the open water lies that the row of piles faces.
func _roofed(called: String, width: float, lake: Vector2) -> void:
	var bridge := TrestleBridge.new()
	bridge.line = Plan1478.bridge(called)
	bridge.width = width
	bridge.lake = lake
	add_child(bridge)


## The front looks west, the choir to the rising sun.
func _church(at: Vector2, size: Vector3, towers: bool) -> void:
	var site := SiteSketch.new(_shape.on_ground(at), _shape)
	site.rng.seed = int(at.x)
	Church.draw(site, Transform3D(Basis(Vector3.UP, -PI * 0.5), _shape.on_ground(at, 0.05)), size, towers)
	site.finish()
	for mesh: ArrayMesh in site.meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = BuildingParts.material()
		instance.position = site.origin
		instance.visibility_range_end = 110.0 if mesh == site.near_mesh else 0.0
		add_child(instance)
	for i: int in site.box_places.size():
		BuildingParts.add_box(_body, site.box_places[i].origin, site.box_sizes[i], site.box_places[i].basis)
