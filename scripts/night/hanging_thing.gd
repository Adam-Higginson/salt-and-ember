extends RefCounted
## Something hanging from a hook (#834): a ham, a string of garlic. Walk into it
## and it swings away, comes back and settles. Only the sums, seen from above.

## How far over it will go, in metres to the side for each metre it hangs.
const FURTHEST: float = 0.75
const GRAVITY: float = 9.8

## From the hook to the middle of its weight, and how wide it is there.
var drop: float
var girth: float
## From the hook to the lowest of it.
var reach: float
## How quickly it settles.
var drag: float
## The way out from the wall it hangs against, or nothing if it hangs free.
var wall: Vector2 = Vector2.ZERO
## Where its weight is, to the side of its hook, in metres.
var offset: Vector2 = Vector2.ZERO
var speed: Vector2 = Vector2.ZERO


func _init(hangs: float, wide: float, settles: float = 0.55) -> void:
	drop = hangs
	girth = wide
	reach = hangs + wide
	drag = settles


func advance(delta: float) -> void:
	# Small steps, or a slow frame would wind it up.
	var steps: int = maxi(1, ceili(delta / 0.01))
	for i: int in steps:
		speed += (-offset * GRAVITY / drop - speed * drag) * (delta / steps)
		offset += speed * (delta / steps)
	_hold()


## Somebody [param at] this far from its hook, [param wide] and moving at
## [param pace], is in its way or walking into it. Says how hard they met, in
## metres a second, or 0 if they didn't.
func meet(at: Vector2, wide: float, pace: Vector2) -> float:
	var gap: Vector2 = offset - at
	var room: float = girth + wide
	if gap.length() >= room:
		return 0.0
	var away: Vector2 = gap.normalized() if gap.length() > 0.001 else Vector2.RIGHT
	# It can't go into the wall behind it, so it slides out of the way along it.
	if away.dot(wall) < 0.0:
		var along: Vector2 = wall.orthogonal()
		var way: float = pace.dot(along) if absf(pace.dot(along)) > 0.05 else gap.dot(along)
		away = along if way >= 0.0 else -along
	offset = at + away * room
	_hold()
	var closing: float = (pace - speed).dot(away)
	if closing <= 0.0:
		return 0.0
	speed += away * closing * 1.15
	return closing


## How far it is turned about X and about Z, for the node that hangs it.
func lean() -> Vector2:
	return Vector2(-asin(clampf(offset.y / drop, -1.0, 1.0)), asin(clampf(offset.x / drop, -1.0, 1.0)))


func _hold() -> void:
	var into: float = minf(offset.dot(wall), 0.0)
	if into < 0.0:
		offset -= wall * into
		speed -= wall * minf(speed.dot(wall), 0.0) * 1.3
	offset = offset.limit_length(drop * FURTHEST)
