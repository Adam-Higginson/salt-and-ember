class_name GraveSwim
extends Node
## The swim up out of the Grave, towards the light on the surface. Push
## forward to kick for it and steer against the water, which carries you from
## side to side. There's no failing: left alone you still float up, only
## slowly. After [member seconds] it's over wherever you've got to, and
## [signal time_up] says so. Swim hard and by then you're nearly there.
##
## It only works out where you are, along the lane [DeepSea] keeps clear
## ([constant DeepSea.LANE_END]). Whoever runs it shows you there.

## You've had all the time there is.
signal time_up

## How long the swim is yours, in seconds, before the film goes on by itself.
@export var seconds: float = 18.0
## How far down the lane you begin, and the nearest you can get to the top, in
## metres. Any nearer than this and the giant passes through you (#1059).
@export var from: float = 25.0
@export var nearest: float = 6.5
## How fast you go kicking, and left alone, in metres a second.
@export var kick_speed: float = 1.62
@export var float_speed: float = 0.35
## What's left of your kick by the end, as a share of what it was.
@export_range(0.0, 1.0) var tired_kick: float = 0.62
## How fast you steer, in metres a second, and how far from the lane's middle.
@export var steer_speed: float = 1.5
@export var room: float = 2.3
## How hard the water carries you sideways, in metres a second.
@export var current: float = 0.45
## How quickly the water lets you change your pace: higher is snappier.
@export var response: float = 2.2
## How long a stroke of the clip takes, and how much it surges.
@export var stroke_seconds: float = 2.0
@export_range(0.0, 1.0) var surge: float = 0.55

var swimming: bool = false
## Where you are: across the lane, and how far down it.
var across: Vector2 = Vector2.ZERO
var along: float = 0.0
var pace: float = 0.0
## How long you've been swimming.
var elapsed: float = 0.0
var kicking: bool = false
var _drift: Vector2 = Vector2.ZERO
var _stroke: float = 0.0


func start(at: Vector2 = Vector2.ZERO) -> void:
	swimming = true
	along = from
	across = at
	elapsed = 0.0
	pace = float_speed
	_drift = Vector2.ZERO
	_stroke = 0.0


## How much of your time is gone, 0 to 1.
func progress() -> float:
	return clampf(elapsed / seconds, 0.0, 1.0)


## Whether the top is near enough to reach for.
func is_near() -> bool:
	return along < nearest + 3.0


## Moves you on by [param delta], with the stick at [param wish] (x right, y
## down as the game's own movement has it).
func swim(wish: Vector2, delta: float) -> void:
	if not swimming:
		return
	elapsed += delta
	kicking = wish.y < -0.1 or wish.length() > 0.3
	_stroke = fmod(_stroke + delta / stroke_seconds, 1.0) if kicking else 0.0
	var push: float = clampf(maxf(-wish.y, absf(wish.x) * 0.6), 0.0, 1.0)
	# The kick comes a little past half way through the stroke, then you glide.
	var beat: float = 1.0 + surge * sin((_stroke - 0.42) * TAU)
	var strength: float = lerpf(1.0, tired_kick, progress())
	var wanted: float = lerpf(float_speed, kick_speed * beat * strength, push)
	pace = lerpf(pace, maxf(wanted, 0.0), 1.0 - exp(-response * delta))
	_drift = _drift.lerp(Vector2(wish.x * steer_speed + sin(elapsed * 0.7) * current, 0.0),
			1.0 - exp(-response * delta))
	across = (across + _drift * delta).limit_length(room)
	along = maxf(along - pace * delta, nearest)
	if elapsed >= seconds:
		swimming = false
		time_up.emit()


## Which way across you're moving, for leaning the body.
func drift() -> Vector2:
	return _drift


## A place in the deep: [param side] across the lane, right being your
## right as you look up it, and [param metres] down it.
static func in_the_deep(side: Vector2, metres: float) -> Vector3:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	return way * metres + Vector3.LEFT * side.x + Vector3.RIGHT.cross(way) * side.y
