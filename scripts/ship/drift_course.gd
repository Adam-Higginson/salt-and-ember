class_name DriftCourse
extends RefCounted
## Where an upturned boat goes when somebody in the water kicks it along: slowly, in
## surges, with a heavy bow. It always gets there. The water only turns it back while
## it's pointing somewhere else, and carries it in if they're lost or have given up.

## One whole kick, both legs, in seconds.
const KICK_SECONDS: float = 1.25
## How hard the kicks push and how quickly the water takes it off again.
const PUSH: float = 3.0
const DRAG: float = 1.2
## How fast the bow comes round, in radians a second, and how quickly it starts to.
const TURN: float = 0.62
const TURN_EASE: float = 2.2
## Pointing further off than this, the water eases the bow back, this fast.
const OFF_COURSE: float = PI / 7.0
const WATER_TURN: float = 0.17
## How far to one side the kicks begin to count for less, in metres.
const WIDE: float = 12.0
## How fast the water carries it in: while they stray, and once they're lost, in metres
## a second.
const STRAY_CARRY: float = 0.6
const LOST_CARRY: float = 0.95
## How long without getting nearer is lost, and how long the whole of it may take, in
## seconds.
const LOST_AFTER: float = 15.0
const LONGEST: float = 80.0
## Near enough: it comes round too slowly to hit a point. Within [constant DRAWS_IN] the
## water helps, at [constant DRAW] metres a second.
const NEAR_ENOUGH: float = 3.5
const DRAWS_IN: float = 14.0
const DRAW: float = 0.3

var at: Vector2
## Which way the bow points, as [member Rowboat.heading] has it.
var heading: float
var goal: Vector2
var speed: float = 0.0
## How far through a kick it is, 0 to 1, and whether they're kicking at all.
var phase: float = 0.0
var kicking: bool = false
var seconds: float = 0.0
## Seconds since it was last any nearer.
var lost_for: float = 0.0
## Whether the water has it: once they're lost, until they kick again.
var carried: bool = false

var _from: Vector2
var _nearest: float
var _turning: float = 0.0


func _init(from: Vector2, bow: float, to: Vector2) -> void:
	at = from
	_from = from
	heading = bow
	goal = to
	_nearest = to_go()


func to_go() -> float:
	return at.distance_to(goal)


func has_arrived() -> bool:
	return to_go() < NEAR_ENOUGH


## How far of the way there it is, 0 to 1.
func share() -> float:
	return clampf(1.0 - to_go() / maxf(_from.distance_to(goal), 0.01), 0.0, 1.0)


## How far round the bow is from where it should point, in radians. Above zero, the goal
## is to port.
func off_by() -> float:
	return angle_difference(heading, bearing(goal - at))


## One tick of it, pushed towards [param push] (flat, in the world, no longer than 1).
func step(push: Vector2, delta: float) -> void:
	seconds += delta
	var trying: bool = push.length() > 0.25
	if trying and not kicking:
		phase = 0.0
		carried = false
		lost_for = 0.0
	# Nobody stops with a leg in the air.
	kicking = trying or (kicking and phase > 0.04)
	var wanted: float = 0.0
	if trying:
		wanted = clampf(angle_difference(heading, bearing(push)) * 2.5, -TURN, TURN)
	if absf(off_by()) > OFF_COURSE:
		wanted += signf(off_by()) * WATER_TURN
	_turning = lerpf(_turning, wanted, 1.0 - exp(-TURN_EASE * delta))
	heading = wrapf(heading + _turning * delta, -PI, PI)
	if kicking:
		phase = fposmod(phase + delta / KICK_SECONDS, 1.0)
		speed += PUSH * pow(sin(PI * phase), 2.0) * delta
	speed *= exp(-DRAG * delta)
	var stray: float = maxf(smoothstep(WIDE, WIDE * 1.5, _aside()),
			smoothstep(PI * 0.5, PI * 0.75, absf(off_by())))
	var bow: Vector2 = Rowboat.forward_of(heading)
	at += bow * speed * lerpf(1.0, 0.25, stray) * delta
	var carry: float = maxf(STRAY_CARRY * stray, DRAW if to_go() < DRAWS_IN else 0.0)
	carried = carried or lost_for > LOST_AFTER
	if carried or seconds > LONGEST:
		carry = LOST_CARRY
	at += (goal - at).limit_length(1.0) * carry * delta
	if to_go() < _nearest - 0.4:
		_nearest = to_go()
		lost_for = 0.0
	else:
		lost_for += delta


## The heading that points along [param way].
static func bearing(way: Vector2) -> float:
	return atan2(-way.x, -way.y)


# How far it is from the straight line there, in metres.
func _aside() -> float:
	var line: Vector2 = (goal - _from).normalized()
	return absf((at - _from).cross(line))
