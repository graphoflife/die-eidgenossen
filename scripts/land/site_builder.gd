class_name SiteBuilder
extends Node3D
## Base for everything small that people put around their houses. Draws into
## one SiteSketch per cell, so that small things vanish with distance.

@export var cell_size: float = 64.0
@export var reach: float = 900.0
@export var detail_reach: float = 85.0

var _shape: TerrainShape = TerrainShape.shared()
var _sites: Dictionary[Vector2i, SiteSketch] = {}


## The sketch that holds this spot, x and z.
func at(spot: Vector2) -> SiteSketch:
	var key := Vector2i((spot / cell_size).floor())
	if not _sites.has(key):
		var site := SiteSketch.new(_shape.on_ground((Vector2(key) + Vector2.ONE * 0.5) * cell_size), _shape)
		site.rng.seed = key.x * 71 + key.y * 1009 + 14
		_sites[key] = site
	return _sites[key]


## Call this when all is drawn.
func show_all() -> void:
	for site: SiteSketch in _sites.values():
		site.finish()
		for mesh: ArrayMesh in site.meshes:
			var instance := MeshInstance3D.new()
			instance.mesh = mesh
			instance.material_override = BuildingParts.material()
			instance.position = site.origin
			instance.visibility_range_end = detail_reach if mesh == site.near_mesh else reach
			add_child(instance)
		if site.leaf_mesh != null:
			add_child(BuildingParts.leaf_instance(site.leaf_mesh, site.origin, detail_reach))
		if not site.box_places.is_empty():
			var body := StaticBody3D.new()
			body.set_meta(&"pile_tops", site.pile_tops)
			for i: int in site.box_places.size():
				BuildingParts.add_box(body, site.box_places[i].origin, site.box_sizes[i], site.box_places[i].basis)
			add_child(body)
	_sites.clear()
