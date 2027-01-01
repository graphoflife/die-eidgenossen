extends SceneTree
## Gives the finished faces in assets/people the size of FaceSize, without the prepared
## heads that tools/make_people.gd needs. A second run changes nothing.
## godot --headless --path . --script res://tools/resize_faces.gd

const FOLDER: String = "res://assets/people/"


func _init() -> void:
	for file: String in DirAccess.get_files_at(FOLDER):
		if not file.begins_with("face_") or not file.ends_with(".res"):
			continue
		var name: String = file.trim_prefix("face_").trim_suffix(".res")
		var face: FigureFace = load(FOLDER + file)
		var before: float = face.face_size
		var size: AABB = face.near.get_aabb()
		FaceSize.apply(face, name)
		if face.face_size == before:
			continue
		print("%s: %.2f to %.2f, %s, box %s to %s, %s" % [name, before, face.face_size, face.near.get_blend_shape_count(), size, face.near.get_aabb(), error_string(ResourceSaver.save(face, FOLDER + file, ResourceSaver.FLAG_COMPRESS))])
	quit()
