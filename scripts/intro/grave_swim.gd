class_name GraveSwim
extends Node
## The swim down through the Grave after the lantern's sinking light. Push
## forward to kick after him and steer to follow as he drifts from side to
## side. There's no failing and no hurry: left alone you still sink, only
## slowly, and he never gets out of sight. Swim well and you come within an
## arm's length of him; then the deep takes him, and [signal slipped_away].
##
## It only works out where you both are, along the lane [DeepSea] keeps clear
## ([constant DeepSea.LANE_END]). Whoever runs it shows them there.

## He's gone out of reach, at the bottom of the swim.
signal slipped_away

## Where along the lane the swim begins and ends, in metres.
@export var from: float = 6.0
@export var to: float = 32.0
## How fast you go kicking straight at him, and left alone, in metres a second.
@export var kick_speed: float = 1.75
@export var sink_speed: float = 0.42
## How fast you steer, in metres a second, and how far from the lane's middle.
@export var steer_speed: float = 1.7
@export var room: float = 2.3
## How quickly the water lets you change your pace: higher is snappier.
@export var response: float = 2.2
## How far ahead of you he is at first, and at the closest you ever get.
@export var gap_from: float = 6.5
@export var gap_to: float = 1.35
## How long a stroke of the clip takes, and how much it surges.
@export var stroke_seconds: float = 2.0
@export_range(0.0, 1.0) var surge: float = 0.55

var swimming: bool = false
## Where you are: across the lane, and along it.
var across: Vector2 = Vector2.ZERO
var along: float = 0.0
var pace: float = 0.0
## How far ahead he is, in metres.
var gap: float = 6.5
## Whether you're kicking, and whether you're near enough to reach for him.
var kicking: bool = false
var _drift: Vector2 = Vector2.ZERO
var _stroke: float = 0.0


func start(at: Vector2 = Vector2.ZERO) -> void:
	swimming = true
	along = from
	across = at
	gap = gap_from
	pace = sink_speed
	_stroke = 0.0


## How much of the swim is behind you, 0 to 1.
func progress() -> float:
	return clampf(inverse_lerp(from, to, along), 0.0, 1.0)


func is_near() -> bool:
	return gap < gap_to + 0.9


## Where he is across the lane when he's [param metres] along it: he sinks the
## way a leaf does.
static func his_line(metres: float) -> Vector2:
	var ease_in: float = smoothstep(6.0, 13.0, metres)
	return Vector2(sin(metres * 0.36) * 1.6, sin(metres * 0.23 + 1.0) * 0.6) * ease_in


## Moves you on by [param delta], with the stick at [param wish] (x right, y
## down as the game's own movement has it).
func swim(wish: Vector2, delta: float) -> void:
	if not swimming:
		return
	kicking = wish.y < -0.1 or wish.length() > 0.3
	_stroke = fmod(_stroke + delta / stroke_seconds, 1.0) if kicking else 0.0
	var push: float = clampf(maxf(-wish.y, absf(wish.x) * 0.6), 0.0, 1.0)
	# The kick comes a little past half way through the stroke, then you glide.
	var beat: float = 1.0 + surge * sin((_stroke - 0.42) * TAU)
	var wanted: float = lerpf(sink_speed, kick_speed * beat, push)
	pace = lerpf(pace, wanted, 1.0 - exp(-response * delta))
	_drift = _drift.lerp(Vector2(wish.x, 0.0) * steer_speed, 1.0 - exp(-response * delta))
	# Up and down the picture you follow him by yourself: one thing to steer.
	var his: Vector2 = his_line(along + gap)
	across.y = lerpf(across.y, his.y, 1.0 - exp(-0.8 * delta))
	across = (across + _drift * delta).limit_length(room)
	along += pace * delta
	# You gain on him by swimming, and faster if you're following his line.
	var straight: float = 1.0 - clampf(absf(across.x - his.x) / 2.4, 0.0, 0.75)
	var nearest: float = lerpf(gap_from, gap_to, smoothstep(0.0, 0.92, progress()))
	var close: float = lerpf(gap_from * 0.85, nearest, straight)
	gap = lerpf(gap, close, 1.0 - exp(-0.9 * delta))
	if along >= to:
		swimming = false
		slipped_away.emit()


## Which way across you're moving, for leaning the body.
func drift() -> Vector2:
	return _drift


## A place in the deep: [param side] across the lane and [param metres] along it.
static func in_the_deep(side: Vector2, metres: float) -> Vector3:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	return way * metres + Vector3.RIGHT * side.x + Vector3.RIGHT.cross(way) * side.y
