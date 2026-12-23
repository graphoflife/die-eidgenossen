class_name LifeGroup
extends RefCounted
## Animals that belong together: a flock, a family, a shoal, a colony.

var members: Array[Animal] = []
var home := Vector3.ZERO
## Where the group moves to together.
var goal := Vector3.ZERO
var direction := Vector3.FORWARD
var left: float = 0.0
## Seconds since the last fright.
var calm: float = 100.0
var age: float = randf() * 60.0
