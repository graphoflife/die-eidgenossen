class_name Signs
extends Node3D
## Puts up the signposts of this place that stand in data/signs.json: where they
## stand (x, z), which way they point (degrees, 0 = north, 90 = west) and where they
## lead. Their words stand in data/words/signs.json under "sign." and the id.

const FILE: String = "res://data/signs.json"
const POST: Script = preload("res://scripts/travel/signpost.gd")


func _ready() -> void:
	for sign_data: Dictionary in (load(FILE) as JSON).data:
		if sign_data.place != String(TerrainShape.place):
			continue
		var post := POST.new() as Node3D
		post.name = String(sign_data.id).to_pascal_case()
		post.set(&"leads_to", StringName(sign_data.leads_to))
		post.set(&"text", "sign.%s" % sign_data.id)
		post.set(&"points_to", float(sign_data.points_to))
		post.set(&"beside_road", 0.9)
		post.position = Vector3(sign_data.at[0], 0.0, sign_data.at[1])
		add_child(post)
