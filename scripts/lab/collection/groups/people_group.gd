extends CollectionGroup
## Every outfit of the wardrobe, worn by somebody else each time.

const FOLDER: String = "res://assets/people/"
const SKINS: Array[Color] = [Color(0.500, 0.325, 0.235), Color(0.56, 0.38, 0.28), Color(0.44, 0.28, 0.20)]
const HAIR: Array[Color] = [Color(0.170, 0.092, 0.048), Color(0.36, 0.22, 0.09), Color(0.07, 0.045, 0.03), Color(0.30, 0.11, 0.04)]


func _init() -> void:
	word = "collection.people"


func fill() -> void:
	var before: String = ""
	for piece: Dictionary in OwnPerson.all_outfits():
		if piece.time != before:
			before = piece.time
			line("collection.time_" + before)
		for woman: bool in [false, true]:
			if piece["for"] in ["both", "woman" if woman else "man"]:
				add("person.%s_%s" % [piece.id, "woman" if woman else "man"], _person.bind(piece, woman, all().size()),
						{"alive": true, "rooted": true, "turn": PI, "given": Words.of(piece, "name_woman" if woman and piece.has("name_woman") else "name")})


func _person(piece: Dictionary, woman: bool, number: int) -> Node3D:
	var look := FigureLook.new()
	look.woman = woman
	var faces: Array[String] = _faces("woman" if woman else "man")
	look.face = StringName(faces[number % faces.size()])
	look.skin = SKINS[number % SKINS.size()]
	look.hair = HAIR[number % HAIR.size()]
	if woman:
		look.stubble = 0.0
		look.hair_length = 0.3
	OwnPerson.dress(look, piece)
	var figure := Figure.new()
	figure.look = look
	figure.motion_seed = number + 1
	return figure


static func _faces(kind: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		if file.begins_with("face_%s_" % kind) and file.ends_with("_painted.res"):
			found.append(file.trim_prefix("face_").trim_suffix("_painted.res"))
	return found
