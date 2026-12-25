class_name FightWeapon
extends RefCounted
## What a weapon can do: reach, speed, what it costs and how it guards. The
## four that a fencing master of 1485 names, too: sword, knife, dagger, halberd.

enum Kind {LONG_SWORD, SWORD_BUCKLER, HALBERD, DAGGER}

var kind: Kind
## Distance between two bodies at which a blow lands, and below which only the shaft meets.
var reach: float = 2.15
var nearest: float = 0.0
## Seconds of lifting, falling and coming back.
var light := Vector3(0.24, 0.17, 0.34)
var heavy := Vector3(0.40, 0.19, 0.56)
## Share of all strength that a cut, a heavy cut and a stopped cut cost.
var effort: float = 0.065
var heavy_effort: float = 0.14
var guard_effort: float = 0.07
## A guard begun this shortly before the blow throws it back, seconds.
var parry_seconds: float = 0.26
## A small shield covers every side.
var covers_all: bool = false
var two_handed: bool = true
## Place of the left hand along the weapon.
var left_hand: float = -0.13
## Moves in its own way: quick stabs from low, high and above, or chops from far
## over the head down to the ground, or long thrusts, the shaft sliding through the front hand.
var stabs: bool = false
var chops: bool = false
var thrusts: bool = false
## Short blows from behind the shoulder that spring back from what they meet.
var bashes: bool = false
## Too heavy to stop: a swing goes on over the head into the next, the last one once round.
var whirls: bool = false


static func make(which: Kind) -> FightWeapon:
	var it := FightWeapon.new()
	it.kind = which
	match which:
		Kind.SWORD_BUCKLER:
			it.reach = 2.0
			it.light = Vector3(0.21, 0.15, 0.30)
			it.heavy = Vector3(0.36, 0.17, 0.48)
			it.effort = 0.06
			it.guard_effort = 0.10
			it.parry_seconds = 0.32
			it.covers_all = true
			it.two_handed = false
		Kind.HALBERD:
			it.reach = 2.85
			it.nearest = 1.35
			it.light = Vector3(0.36, 0.20, 0.46)
			it.heavy = Vector3(0.56, 0.22, 0.72)
			it.effort = 0.085
			it.heavy_effort = 0.17
			it.guard_effort = 0.06
			it.parry_seconds = 0.22
			it.left_hand = 0.52
		Kind.DAGGER:
			it.reach = 1.5
			it.light = Vector3(0.13, 0.11, 0.20)
			it.heavy = Vector3(0.28, 0.13, 0.36)
			it.effort = 0.035
			it.heavy_effort = 0.09
			it.guard_effort = 0.16
			it.parry_seconds = 0.20
			it.two_handed = false
	return it


func is_pole() -> bool:
	return kind == Kind.HALBERD


func title() -> String:
	return ["Long sword", "Sword and buckler", "Halberd", "Dagger"][kind]


## For practice everything is made of wood; only the buckler is a real one.
func draw() -> Node3D:
	match kind:
		Kind.HALBERD:
			return FightTools.halberd()
		Kind.DAGGER:
			return FightTools.dagger()
	return Tools.sword(true)
