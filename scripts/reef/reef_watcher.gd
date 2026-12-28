class_name ReefWatcher
extends RefCounted
## What the reef's creatures see of the swimmer (#1143): where, how fast, and how long
## they've kept still. [ReefLife] fills it from the real [ReefSwimmer] each tick; a test
## fills it by hand.

## Slower than this is keeping still, in metres a second.
const STILL_SPEED: float = 0.35

## The middle of their body.
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
## Whether they're in the water at all, and whether under it.
var in_water: bool = false
var under: bool = false
## How long they have kept still in the water, in seconds.
var still_for: float = 0.0


## Takes this tick's news.
func see(delta: float, where: Vector3, moving: Vector3, wet: bool, sunk: bool) -> void:
	position = where
	velocity = moving
	in_water = wet
	under = sunk
	still_for = still_for + delta if wet and moving.length() < STILL_SPEED else 0.0
