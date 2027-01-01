class_name WayNet
extends Resource
## The roads and paths of the whole country in one time, laid out once by tools/make_ways.tscn:
## waypoints, and between neighbours the finished way over the real heights. WayFinder reads it.

## Swiss coordinates (LV03).
@export var nodes := PackedVector2Array()
## Two waypoints for each way.
@export var ends := PackedInt32Array()
## What each way costs: metres, more where it is steep, high or bad.
@export var costs := PackedFloat32Array()
## Where each way begins in `points`; one more at the end.
@export var firsts := PackedInt32Array()
@export var points := PackedVector2Array()
