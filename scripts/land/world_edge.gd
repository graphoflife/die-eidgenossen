class_name WorldEdge
extends Node
## Lets one go on when a square of the big map ends, or where the square of a modelled region
## begins, without a break however one moves, see WorldStream. Whoever hangs on a ladder or a rope or
## talks goes over a little later. Only where the stream is switched off a short cloud comes.

@export var border: float = 34.0        ## metres before the end of the square
@export var region_inside: float = 90.0 ## so deep inside a region it takes over
## So near the end the map of the whole country is read, for places that have only a small one.
@export var reads_within: float = 450.0
@export var checks_per_second: float = 4.0

## Whoever has just arrived looks around first, and the computer has enough to do, seconds.
@export var rests: float = 5.0
## The land beyond the end gets fine sooner: that is little work.
@export var settles: float = 1.5

## A road may arrive close to the border: whoever begins there has to come
## further in first, or go on to the very end.
@export var very_end: float = 10.0

var _wait: float = 1.0
var _arrived_for: float = 0.0
var _has_been_inside: bool = false


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / checks_per_second
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	if player == null or shape == null or Journey.stream.is_away() and not Journey.stream.is_setting_out():
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	var here: Vector2 = shape.to_swiss(at.x, at.y)
	var to_end: float = TerrainShape.HALF - maxf(absf(at.x), absf(at.y))
	_has_been_inside = _has_been_inside or to_end > border
	var who := player as Player
	# An aeroplane too, also while it still rolls.
	var flies: bool = who.other_way is Flying or who.other_way is Piloting
	if to_end < reads_within:
		Journey.stream.prepare()
	_arrived_for += 1.0 / checks_per_second
	var quick: float = SettingOut.towards_end(who.global_position, who.velocity)
	var is_due: bool = not flies and SettingOut.is_due(who.global_position, who.velocity, TerrainShape.HALF, Journey.stream.takes())
	# Who stands or goes along the end stays where they are: the land beyond gets fine, but no place is built.
	var rested: bool = SettingOut.has_rested(_arrived_for, rests, who.global_position, who.velocity, TerrainShape.HALF, Journey.stream.takes())
	# Who has just come in over this very end goes on inwards.
	if Journey.stream.is_setting_out():
		pass
	elif to_end < SettingOut.AT_THE_END and (_has_been_inside or quick > SettingOut.WANTS_FROM) or rested and is_due or (rested or _arrived_for >= settles) and to_end < SettingOut.SURROUND:
		if Journey.stream.leave():
			return
		if not Journey.stream.is_on and to_end < (border if _has_been_inside else very_end):
			Journey.walk_on(here)
			return
	if TerrainShape.place != &"open" or not rested or Vector2(who.velocity.x, who.velocity.z).length() <= SettingOut.WANTS_FROM:
		return
	var region: Dictionary = Regions.at(here, region_inside) if flies or not Journey.stream.is_on else _region_ahead(here, who.velocity)
	if flies and region.is_empty():
		region = Journey.stream.region_to_set_out_for(who, shape)
	if not region.is_empty() and not Journey.stream.leave(region) and not Journey.stream.is_on:
		Journey.walk_on(here)


## The modelled region one gets into while it is built. At its very end its ground is that of the open land,
## further in it lies some metres higher or lower: the change has to be ready there.
func _region_ahead(here: Vector2, velocity: Vector3) -> Dictionary:
	var region: Dictionary = Regions.at(here, Journey.stream.into_inside)
	if not region.is_empty():
		return region
	# North is -z.
	var way: Vector2 = Vector2(velocity.x, -velocity.z)
	way = way.normalized() * clampf(way.length() * Journey.stream.takes(), SettingOut.EARLY.x, SettingOut.EARLY.y)
	for share: float in [0.34, 0.67, 1.0]:
		region = Regions.at(here + way * share, Journey.stream.into_inside)
		if not region.is_empty():
			return region
	return {}
