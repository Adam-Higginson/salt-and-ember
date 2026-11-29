class_name LabPlayback
extends RefCounted
## The Animation Lab's clock (#286): which clip, how far into it, how fast,
## playing or paused. It knows nothing of nodes: the lab reads [member time]
## each frame and seeks the character's animation to it.

const MIN_SPEED: float = 0.1
const MAX_SPEED: float = 2.0

## The clip's length in seconds (0 with no clip).
var length: float = 0.0
## Seconds into the clip.
var time: float = 0.0
var playing: bool = true
## 1 is real time.
var speed: float = 1.0:
	set(value):
		speed = clampf(value, MIN_SPEED, MAX_SPEED)
## Whether the clip starts over at its end (off holds on the last moment).
var looping: bool = true


## Starts a clip [param seconds] long from its beginning.
func load_clip(seconds: float) -> void:
	length = maxf(seconds, 0.0)
	time = 0.0


## Moves [param seconds] into the clip, kept inside it (this is the scrub).
func scrub(seconds: float) -> void:
	time = clampf(seconds, 0.0, length)


## Moves on by [param delta] real seconds, if playing.
func advance(delta: float) -> void:
	if not playing or length <= 0.0:
		return
	time += delta * speed
	if time >= length:
		time = fposmod(time, length) if looping else length


## How far through the clip it is, 0 to 1.
func fraction() -> float:
	return time / length if length > 0.0 else 0.0
