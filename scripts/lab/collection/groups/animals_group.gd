extends CollectionGroup
## Every model of the animal catalogue, and the fish one can catch.

## They look to the left, a little towards whoever comes.
const SIDE: float = PI * 0.5 + 0.35


func _init() -> void:
	word = "collection.animals"


func fill() -> void:
	line("collection.animals")
	for id: StringName in AnimalCatalogue.makers():
		var model: AnimalModel = AnimalModel.open(id)
		if model != null:
			add("animal." + id, func() -> Node3D: return OneAnimal.new(id), {"alive": true, "turn": SIDE, "box": model.near.get_aabb()})
	line("collection.fish")
	for kind: FishKind in FishKind.all():
		add("fish." + kind.id, func() -> Node3D: return FishModel.new(kind, kind.most), {"alive": true, "turn": SIDE})
