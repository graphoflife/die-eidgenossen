extends Node3D
## What one sees from the promenade beyond the houses: the great church, the
## towers of the Musegg, the chapel bridge with its tower.

@export var church := Vector3(13.0, 15.0, 46.0)
@export var tower_roof: float = 11.8
@export var musegg_wall := Vector2(2.0, 9.0)

var _shape: QuayShape = TerrainShape.shared()
var _body := StaticBody3D.new()


func _ready() -> void:
	add_child(_body)
	_great_church()
	_musegg()
	var tower := MeshSketch.new()
	WaterTower.build(tower, _body, QuayPlan.water_tower(), tower_roof)
	RoofSolid.add(_body, tower)
	BuildingParts.add_mesh(self, tower)
	var bridge := ChapelBridge.new()
	bridge.line = QuayPlan.chapel_bridge()
	bridge.pier_top = QuayShape.QUAY + 0.06
	add_child(bridge)


func _great_church() -> void:
	var at: Vector2 = QuayPlan.great_church()
	var site := SiteSketch.new(_shape.on_ground(at), _shape)
	site.rng.seed = 1633
	Church.draw(site, Transform3D(Basis(Vector3.UP, -PI * 0.5), _shape.on_ground(at, 0.05)), church, true)
	site.finish()
	for mesh: ArrayMesh in site.meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = BuildingParts.material()
		instance.position = site.origin
		instance.visibility_range_end = 110.0 if mesh == site.near_mesh else 0.0
		add_child(instance)
	site.add_solids(_body)


## Nine towers on the hill, most of them outside the square: simple shapes.
func _musegg() -> void:
	var sketch := MeshSketch.new()
	var shift: Vector2 = QuayPlan.great_church() - Plan1478.site("hofkirche")
	var before := Vector3.INF
	for tower: Array in Plan1478.PLAN.data.musegg:
		var at: Vector2 = Vector2(tower[1], tower[2]) + shift
		var foot := Vector3(at.x, _shape.compute_height(at.x, at.y), at.y)
		if before != Vector3.INF:
			var turn := Basis(Vector3.UP, atan2(-(foot.z - before.z), foot.x - before.x))
			var long: float = Vector2(foot.x - before.x, foot.z - before.z).length()
			sketch.box((foot + before) * 0.5 + Vector3.UP * (musegg_wall.y * 0.5 - 3.0), Vector3(long, musegg_wall.y + 6.0, musegg_wall.x), TownParts.STONE * 1.25, turn)
			BuildingParts.add_box(_body, (foot + before) * 0.5 + Vector3.UP * (musegg_wall.y * 0.5 - 3.0), Vector3(long, musegg_wall.y + 6.0, musegg_wall.x), turn)
		before = foot
		var high: float = tower[3]
		if high < 8.0:
			continue
		sketch.box(foot + Vector3.UP * (high * 0.5 - 2.0), Vector3(8.6, high + 4.0, 8.6), TownParts.STONE * 1.35)
		BuildingParts.add_box(_body, foot + Vector3.UP * (high * 0.5 - 2.0), Vector3(8.6, high + 4.0, 8.6))
		TownParts.spire(sketch, foot + Vector3.UP * high, 6.6, 15.0 if tower[4] == "spire" else 7.5, 4, TownParts.TILE, PI * 0.25)
	RoofSolid.add(_body, sketch)
	BuildingParts.add_mesh(self, sketch)
