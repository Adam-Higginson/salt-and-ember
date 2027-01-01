class_name RopeLeap
extends RefCounted
## What a body does after it leaves a rope (#1204): which of the poses made by
## tools/anim/rope_leap.py it is in, timed from the real flight, and when it is handed back
## to whatever the character would be doing anyway. Only for show: it reads the flight and
## never changes it.

enum Phase { NONE, FLIGHT, LANDING, LEAVING }

## The two files of poses: the whole big leap, and the still ones for other ways of leaving.
enum Clip { LEAP, ELSE }

## The poses, by frame in those files.
const LATE: float = 27.0 / 30.0
const REACH: float = 34.0 / 30.0
const TOUCH: float = 40.0 / 30.0
const DEEP: float = 45.0 / 30.0
const UP: float = 58.0 / 30.0
const HOP: float = 0.0
const BACK: float = 10.0 / 30.0
const FALL: float = 20.0 / 30.0
## Flat speeds, in metres a second, of a hop and of a full leap.
const SMALL: float = 2.5
const BIG: float = 4.8
## The feet start to reach this long before they land, and are there by this.
const REACH_FROM: float = 0.3
const REACHED: float = 0.06
## How long the knees take to give, and to come up again standing still.
const GIVE: float = 0.1
const DOWN: float = 0.16
const RISE: float = 0.34
## How long a settle is held before it is handed back, and how long handing back takes,
## running on and standing.
const SETTLED: float = 0.4
const RUN_ON: float = 0.2
const HAND_BACK: float = 0.2
## How long the hands take to come off the rope, and how far the second is behind.
const LET_GO: float = 0.14
const SECOND: float = 0.07

var phase: Phase = Phase.NONE
## How much of the body this has, from 1 to 0 as it is handed back.
var amount: float = 0.0
## How big a leap it is, from a hop (0) to a full one (1).
var size: float = 0.0
var backwards: bool = false
## False for a drop.
var leapt: bool = false
## Seconds in the phase it is in.
var time: float = 0.0
## How far the feet have reached for the ground, 0 to 1.
var reach: float = 0.0


## Off the rope at [param speed], [param back] if flying the way they aren't facing.
func start(speed: Vector3, back: bool, is_leap: bool) -> void:
	phase = Phase.FLIGHT
	amount = 1.0
	time = 0.0
	reach = 0.0
	leapt = is_leap
	backwards = back
	size = smoothstep(SMALL, BIG, speed.slide(Vector3.UP).length())


## Something else has the body now: give it back quickly, with no landing.
func leave() -> void:
	if phase != Phase.NONE and phase != Phase.LEAVING:
		phase = Phase.LEAVING


## Forgets it at once, as when the rope has them again.
func clear() -> void:
	phase = Phase.NONE
	amount = 0.0


## One tick. [param to_land] is how long until the feet meet dry ground, [param grounded]
## whether they are on it, and [param moving] whether the stick is held.
func step(delta: float, to_land: float, grounded: bool, moving: bool) -> void:
	if phase == Phase.NONE:
		return
	time += delta
	match phase:
		Phase.FLIGHT:
			if grounded and time > 0.1:
				phase = Phase.LANDING
				time = 0.0
			else:
				var near: float = 1.0 - smoothstep(REACHED, REACH_FROM, to_land)
				reach = move_toward(reach, near, delta / 0.08)
		Phase.LANDING:
			# The knees give first, then moving off carries straight on, even from the bottom
			# of a settle.
			if moving and time > GIVE:
				amount = move_toward(amount, 0.0, delta / RUN_ON)
			elif time > SETTLED:
				amount = move_toward(amount, 0.0, delta / HAND_BACK)
		Phase.LEAVING:
			amount = move_toward(amount, 0.0, delta / HAND_BACK)
	if amount <= 0.0:
		phase = Phase.NONE


## How much each hand, right then left, still has of the rope.
func held() -> Array[float]:
	if phase != Phase.FLIGHT:
		return [0.0, 0.0]
	return [1.0 - clampf((time - SECOND) / LET_GO, 0.0, 1.0),
			1.0 - clampf(time / LET_GO, 0.0, 1.0)]


## How much the feet are to be kept on the floor.
func on_feet() -> float:
	return smoothstep(0.0, 0.04, time) if phase == Phase.LANDING else 0.0


## The poses to mix, in order: each is a [enum Clip], a time in it, and how much of it to
## lay over the ones before.
func layers() -> Array[Vector3]:
	if phase == Phase.LANDING:
		# A small hop barely gives at the knees.
		var depth: float = lerpf(0.35, 1.0, size) if leapt else 0.5
		var give: float = smoothstep(0.0, GIVE, time)
		var rise: float = smoothstep(DOWN, DOWN + RISE, time)
		return [Vector3(Clip.LEAP, REACH, 1.0), Vector3(Clip.LEAP, TOUCH, smoothstep(0.0, 0.05, time)),
				Vector3(Clip.LEAP, DEEP, give * depth), Vector3(Clip.LEAP, UP, rise)]
	var out: Array[Vector3] = []
	if not leapt:
		out.append(Vector3(Clip.ELSE, FALL, 1.0))
	else:
		# Open at once, then on through the top without ever quite stopping.
		out.append(Vector3(Clip.LEAP, minf(time, LATE), 1.0))
		var other: float = smoothstep(0.05, 0.25, time)
		if backwards:
			out.append(Vector3(Clip.ELSE, BACK, other))
		else:
			out.append(Vector3(Clip.ELSE, HOP, other * (1.0 - size) * 0.9))
	# A small hop reaches less grandly.
	out.append(Vector3(Clip.LEAP, REACH, reach * lerpf(0.65, 1.0, size)))
	return out
