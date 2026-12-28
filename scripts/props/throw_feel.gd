@tool
class_name ThrowFeel
extends Resource
## Every number behind throwing (#1142), in one file to tune: [code]data/throwing.tres[/code].
## An [Item] says which weight and which landing it is; this says what those do.

## Let go sooner than this and it's a quick short toss: no arc, and the camera stays.
@export_range(0.05, 0.5, 0.01) var tap_seconds: float = 0.18
## The toss: how fast, in metres a second, and how steeply, in degrees.
@export_range(1.0, 10.0, 0.1) var toss_speed: float = 4.5
@export_range(0.0, 60.0, 1.0) var toss_degrees: float = 35.0
## The camera's tilt to the throw's angle, both in degrees: x is where you look (below
## nothing is down), y is how steeply it's thrown. In order of x.
@export var aim: PackedVector2Array = PackedVector2Array([Vector2(-70, -60),
		Vector2(-45, -20), Vector2(-12, 24), Vector2(0, 34), Vector2(70, 70)])
## End over end, in radians a second.
@export_range(0.0, 20.0, 0.1) var tumble: float = 7.0

@export_group("Weights")
@export var light: ThrowHeft = null
@export var medium: ThrowHeft = null
@export var heavy: ThrowHeft = null
@export_group("Landings")
@export var limp: ThrowLanding = null
@export var round_firm: ThrowLanding = null
@export var soft: ThrowLanding = null
@export var leafy: ThrowLanding = null
@export var hard: ThrowLanding = null


## What [param what]'s weight does. Anything without one is medium.
func heft(what: Item) -> ThrowHeft:
	match what.throw_weight:
		Item.ThrowWeight.LIGHT:
			return light
		Item.ThrowWeight.HEAVY:
			return heavy
	return medium


## What [param what] does where it comes down. Anything without a kind is limp.
func landing(what: Item) -> ThrowLanding:
	match what.landing:
		Item.Landing.ROUND:
			return round_firm
		Item.Landing.SOFT:
			return soft
		Item.Landing.LEAFY:
			return leafy
		Item.Landing.HARD:
			return hard
	return limp


## How much the air slows [param what] in flight.
func drag(what: Item) -> float:
	return heft(what).drag + landing(what).drag


## How steeply [param what] is thrown, in radians, looking [param look] radians up or down.
func angle(what: Item, look: float) -> float:
	var degrees: float = rad_to_deg(look)
	var out: float = aim[aim.size() - 1].y
	if degrees <= aim[0].x:
		out = aim[0].y
	else:
		for i: int in range(1, aim.size()):
			if degrees <= aim[i].x:
				out = lerpf(aim[i - 1].y, aim[i].y,
						inverse_lerp(aim[i - 1].x, aim[i].x, degrees))
				break
	if out > 0.0:
		out *= heft(what).arc
	return deg_to_rad(out)
