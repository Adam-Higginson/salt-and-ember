extends RefCounted
## Somewhere to hide in Nell's house (#834), and everything about it that
## differs from the others. All places are in the cottage's own space.

const Cellar = preload("res://scripts/night/night_cellar.gd")
const UPSTAIRS: float = 3.645
## The bedroom door, seen from the beds, and the way up to it from the kitchen.
const BEDROOM_DOOR: Vector3 = Vector3(-1.55, UPSTAIRS, -1.0)

## What you do there, and where you stand to do it.
var words: String
var at: Vector3
var size: Vector3
## Where you look out from, and at what.
var eye: Vector3
var aim: Vector3
## The candle, on the floor beside you.
var candle: Vector3
## The way it comes in, the last of them as near as the flame draws it.
var way_in: PackedVector3Array
## The way it goes on past you.
var way_on: PackedVector3Array
## Where it stands when you find it never left.
var found: Vector3
## Where the light is behind it.
var behind: Vector3
## Where the frost creeps in from.
var frost: Vector3
## Where you come out, and where the others are.
var out: Vector3
var beside: Vector3
## Whether there is a floor between you and the kitchen, and which way.
var below: bool = false


## Under the table in the cellar. It comes down the stairs, feet first.
func in_cellar(cellar: Cellar) -> void:
	below = true
	words = "Hide under the table"
	var table: Vector3 = Cellar.TABLE_AT
	at = cellar.up(table + Vector3(-0.1, 0.7, 0.5))
	size = Vector3(1.3, 1.5, 2.0)
	eye = cellar.up(table + Vector3(0.05, 0.34, 0.12))
	aim = cellar.up(Vector3(-0.95, 0.6, 0.0))
	candle = cellar.up(table + Vector3(-0.42, 0.012, 0.22))
	way_in = [Vector3(-3.25, -0.2, 0.7), Vector3(-3.25, Cellar.PLACE.y, -2.35),
			cellar.up(Vector3(-1.3, 0, 0.1)), cellar.up(Vector3(-0.7, 0, -1.25)),
			cellar.up(Vector3(0.05, 0, -1.75))]
	way_on = [cellar.up(Vector3(-0.35, 0, -2.4)), cellar.up(Vector3(-0.5, 0, -4.3)),
			cellar.up(Vector3(0.2, 0, -5.4))]
	found = cellar.up(Vector3(0.35, 0, -1.75))
	behind = cellar.up(Vector3(-1.3, 1.7, 0.5))
	frost = cellar.up(Vector3(0.45, 0.02, -2.2))
	out = cellar.up(Vector3(0.0, 0.02, -2.5))
	beside = cellar.up(Vector3(-0.75, 0.02, -3.3))


## Under one of the beds, looking out from [param from] at the bedroom door.
func under_bed(from: Vector3, use_at: Vector3, use_size: Vector3) -> void:
	words = "Hide under the bed"
	at = use_at
	size = use_size
	eye = from
	aim = BEDROOM_DOOR + Vector3(0, 0.42, 0)
	var along: Vector3 = (BEDROOM_DOOR - from) * Vector3(1, 0, 1)
	var ahead: Vector3 = along.normalized()
	var side: Vector3 = ahead.cross(Vector3.UP)
	var floor_here: Vector3 = Vector3(from.x, UPSTAIRS, from.z)
	candle = floor_here + ahead * 0.34 - side * 0.3
	found = floor_here + ahead * 1.68
	way_in = [Vector3(-3.1, 2.4, 1.2), Vector3(-2.6, UPSTAIRS, 2.9), Vector3(-1.56, UPSTAIRS, 2.7),
			Vector3(-1.56, UPSTAIRS, 0.2), BEDROOM_DOOR, floor_here + ahead * 1.85]
	# Round the room and out of what you can see.
	way_on = [Vector3(-1.6, UPSTAIRS, -2.0), Vector3(-1.45, UPSTAIRS, -2.6)]
	behind = Vector3(-1.62, UPSTAIRS + 1.5, 0.9)
	frost = floor_here + ahead * 1.15 + Vector3.UP * 0.02
	out = floor_here + ahead * 0.75
	beside = BEDROOM_DOOR + Vector3(0.05, 0, -0.5)
