class_name OwnJet
extends OwnPlane
## The jet, for the whistle too: it comes in low and fast and brakes on the nearest flat free land.


static func of(player: Player) -> OwnPlane:
	return player.get_node_or_null("OwnJet")


func _init() -> void:
	super()
	name = "OwnJet"
	way_in = 210.0
	height = 42.0
	seconds = 4.6
	room = 7.0


func _make() -> Aircraft:
	return Jet.new()


func is_kind(what: Vehicle) -> bool:
	return what is Jet


func _card() -> StringName:
	return &"jet"


func _name_of() -> String:
	return "Alpine Swift"
