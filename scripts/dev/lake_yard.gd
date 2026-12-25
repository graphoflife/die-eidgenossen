class_name LakeYard
extends Node3D
## The jetty at the lake of the test world, with the stations for diving and boats.

const JETTY := Vector2(194.0, 60.0)
const JETTY_LONG: float = 16.0
const BERTH := Vector3(JETTY.x + 4.5, LakeBay.LEVEL, JETTY.y + 3.2)

var ground: PracticeGround
var bed := LakeBed.new()
var ship := Nauen.new()


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	add_child(LakeWater.new())
	add_child(bed)
	_build_jetty()
	_moor()
	ground.add_station(&"diving", JETTY + Vector2(-8.0, -4.5), -90.0, "Diving", "How it works", HowTo.show.bind(&"swimming"))


## The ship at the jetty, and everything lost on the bed again.
func make_ready() -> void:
	ship.velocity = Vector3.ZERO
	ship.moored = true
	ship.sail.wanted = 0.0
	ship.position = BERTH
	ship.rotation = Vector3(0, -PI * 0.5, 0)
	bed.lose_again()


func _moor() -> void:
	ship.position = BERTH
	ship.rotation.y = -PI * 0.5
	add_child(ship)
	var small := RowingBoat.new()
	small.position = Vector3(JETTY.x + 3.0, LakeBay.LEVEL, JETTY.y - 2.6)
	small.rotation.y = -PI * 0.5
	add_child(small)
	var aboard := Interactable.new()
	aboard.text = "Take the helm of the Nauen"
	aboard.radius = 4.2
	aboard.position = Vector3(0, 0.6, 3.0)
	ship.add_child(aboard)
	ground.only_on_foot(aboard)
	aboard.used.connect(func() -> void:
		var helm := Helm.new(ship)
		ground.player().go_by(helm)
		Lesson.start(helm, "boat"))


## Runs from the shore to the east, into deep water.
func _build_jetty() -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var top: float = LakeBay.LEVEL + 0.55
	var from: float = JETTY.x - 7.5
	for i: int in int(JETTY_LONG / 0.24):
		sketch.box(Vector3(from + i * 0.24, top - 0.03, JETTY.y), Vector3(0.215, 0.055, 2.3 + rng.randf_range(-0.07, 0.07)), BuildingParts.shade(BuildingParts.PLANK, rng))
	for side: float in [-1.02, 1.02]:
		sketch.stick(Vector3(from, top - 0.13, JETTY.y + side * 0.85), Vector3(from + JETTY_LONG, top - 0.13, JETTY.y + side * 0.85), 0.085, 0.075, 7, BuildingParts.OLD_LOG)
		for k: int in 5:
			var x: float = from + 1.2 + k * 2.9
			sketch.stick(Vector3(x, top - 8.0, JETTY.y + side), Vector3(x, top + (0.75 if k == 4 else 0.28), JETTY.y + side), 0.12, 0.10, 8, BuildingParts.OLD_LOG, true)
	BuildingParts.add_box(body, Vector3(from + JETTY_LONG * 0.5, top - 0.15, JETTY.y), Vector3(JETTY_LONG, 0.3, 2.3))
	BuildingParts.add_mesh(self, sketch)
