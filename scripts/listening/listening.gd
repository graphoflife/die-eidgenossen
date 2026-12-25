class_name Listening
extends Node
## Standing still opens the ears: far things become clear, and one's own steps
## and breath are quiet. Running makes deaf. Part of the player; every SoundSpot
## asks it. There is no key: one simply stands.

## Rings in the picture from where a sound comes, for people who hear badly.
## Belongs into the settings; off by default.
static var rings: bool = false

## Seconds of standing until the ears are fully open, and how fast they close again.
@export var opens_in: float = 1.8
@export var closes_in: float = 0.7
## After running the own blood beats in the ears so many seconds longer.
@export var after_running: float = 2.2
## A far sound is so much weaker for somebody who walks, dB, and from which distance on.
@export var deafness_db: float = 17.0
@export var far_from: float = 7.0
@export var far_all: float = 30.0

## 0 = walks or runs, 1 = stands and listens.
var still: float = 0.0

var _pounding: float = 0.0
@onready var _player: Player = get_parent()
@onready var _breath: Node = _player.get_node("Body/Breath")


func _ready() -> void:
	add_to_group(&"listening")


static func of(node: Node) -> Listening:
	return node.get_tree().get_first_node_in_group(&"listening")


func _process(delta: float) -> void:
	var speed: float = _player.velocity.length()
	_pounding = after_running if speed > 3.6 else maxf(_pounding - delta, 0.0)
	if speed < 0.25 and _pounding <= 0.0:
		still = minf(still + delta / opens_in, 1.0)
	else:
		still = maxf(still - delta / closes_in, 0.0)
	_breath.set("hush", still)


## What walking takes away from a sound so far away, dB.
func loss_db(metres: float) -> float:
	return deafness_db * smoothstep(far_from, far_all, metres) * (1.0 - smoothstep(0.0, 1.0, still))
