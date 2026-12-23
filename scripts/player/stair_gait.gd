extends RefCounted
## Plans where each boot lands on a staircase, and when. It has no nodes: it's
## told how the body moves over a [StairFlight], in the flight's own space
## (so a rocking ship makes no difference), and says where the feet are.
##
## A boot that's down stays put until its next step. The next landing is
## always on a real tread, near where the stride would put it, and comes as
## the body gets there rather than after a time: so any size of step, any
## speed, up, down, slantwise or stopping halfway all come out in step.
##
## Side 0 is the left foot and 1 the right.

## Slower than this, they're standing (metres a second along the floor).
const STILL: float = 0.25
## How far either side of the middle a foot goes.
const APART: float = 0.075
## The boot about its ball: how far back the heel is and how far on the tip.
const HEEL: float = 0.12
const TIP: float = 0.06
## How far from where the stride would put it a boot will go for a good tread.
const SEARCH: float = 0.24
## How long a shuffle takes as they come to rest, in seconds.
const SETTLE: float = 0.17


class Foot:
	## Where it was picked up, and where it's down or going down.
	var from: Vector3 = Vector3.ZERO
	var to: Vector3 = Vector3.ZERO
	## How far through its step it is: 1 is down.
	var through: float = 1.0
	var down: bool:
		get:
			return through >= 1.0


var flight: StairFlight
var feet: Array[Foot] = [Foot.new(), Foot.new()]
## How far through the two-step cycle: the left lands at 0.25, the right at 0.75.
var phase: float = 0.0
var striding: bool = false
## The height the body is carried at, from the treads it's stepping between.
var support: float = 0.0

# The foot that lands next, and the tread the other goes for after that.
var _next: int = 0
var _after: Vector3 = Vector3.ZERO
var _stride: float = 0.4
var _body: Vector3 = Vector3.ZERO
var _way: Vector3 = Vector3.FORWARD
# Where they came to rest and which way they faced, and where the feet go for it.
var _rested: Vector3 = Vector3.INF
var _rested_way: Vector3 = Vector3.ZERO
var _home: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## Starts on [param stairs] with the body at [param body], the feet at
## [param left] and [param right], and the cycle at [param at].
func begin(stairs: StairFlight, body: Vector3, left: Vector3, right: Vector3, at: float) -> void:
	flight = stairs
	_body = body
	striding = false
	_rested = Vector3.INF
	phase = at
	var spots: Array[Vector3] = [left, right]
	for side: int in 2:
		var foot: Foot = feet[side]
		foot.to = spots[side]
		foot.from = foot.to
		foot.through = 1.0
	support = flight.line_at(body)


## Moves on by [param delta] seconds. [param body] is where they are,
## [param facing] the flat way they face, and [param motion] how they're
## moving over the stairs.
func advance(delta: float, body: Vector3, facing: Vector3, motion: Vector3) -> void:
	var flat: Vector3 = Vector3(motion.x, 0.0, motion.z)
	var speed: float = flat.length()
	var moved: Vector3 = body - _body
	moved.y = 0.0
	_body = body
	if speed > STILL:
		_way = flat / speed
		_go(moved.dot(_way), facing, speed)
	else:
		_settle(delta, facing)
	support = lerpf(support, _carried(), 1.0 - exp(-18.0 * delta))


## Where the ball of a foot is now, as the ground under it: on its tread, or
## on its way over to the next.
func spot(side: int) -> Vector3:
	var foot: Foot = feet[side]
	if foot.down:
		return foot.to
	var over: float = smoothstep(0.0, 1.0, foot.through)
	var at: Vector3 = foot.from.lerp(foot.to, over)
	# Up first and then over when climbing, over first and then down when not.
	var rise: float = smoothstep(0.0, 0.7, foot.through) if foot.to.y > foot.from.y \
			else smoothstep(0.3, 1.0, foot.through)
	var hop: float = lerpf(0.035, 0.06, smoothstep(0.2, 0.55, foot.from.distance_to(foot.to)))
	at.y = lerpf(foot.from.y, foot.to.y, rise) + hop * sin(PI * foot.through)
	# Never through a step, whatever the two were.
	var clear: float = 0.02 * sin(PI * foot.through)
	for ahead: float in [-0.03, TIP]:
		at.y = maxf(at.y, flight.top_at(at + _way * ahead) + clear)
	return at


func _go(moved: float, facing: Vector3, speed: float) -> void:
	if not striding:
		_set_off(facing, speed)
	var other: int = 1 - _next
	var leading: Foot = feet[_next]
	# Turned since it was planned: go for a tread on the way they're going now.
	if leading.through < 0.65 and _off_line(leading.to, _next, facing) > 0.09:
		leading.to = _tread(_left(leading.to), _next, facing)
	var left: float = _left(leading.to) - _lead()
	_carry_on(leading, left, moved, 0.0)
	if left <= 0.004:
		leading.through = 1.0
		_next = other
		_stride = maxf(0.12, (_after - feet[1 - other].to).dot(_way))
		_plan(facing, speed)
	else:
		if feet[other].down and _off_line(_after, other, facing) > 0.09:
			_after = _tread(_left(_after), other, facing)
		# The foot behind leaves before the leading one lands, if they're running.
		_carry_on(feet[other], _left(_after) - _lead(), moved, 1.0)
	left = maxf(0.0, _left(feet[_next].to) - _lead())
	var landing: float = 0.25 if _next == 0 else 0.75
	phase = fposmod(landing - 0.5 * clampf(left / _stride, 0.0, 1.0), 1.0)


# Moves a foot on towards a landing [param left] metres of travel away, lifting
# it when it's time. [param later] is 1 for the foot that lands second.
func _carry_on(foot: Foot, left: float, moved: float, later: float) -> void:
	if foot.down:
		var up_for: float = _airborne() * 2.0 * _stride
		if left > up_for or (later == 0.0 and left <= 0.004):
			return
		foot.from = foot.to
		foot.through = 0.0
		if later > 0.0:
			foot.to = _after
	elif later > 0.0:
		foot.to = _after
	if left + moved > 0.0001 and moved > 0.0:
		foot.through += (1.0 - foot.through) * clampf(moved / (left + moved), 0.0, 1.0)
		foot.through = minf(foot.through, 0.999)


# The first step from standing, or from the way they were walking before.
func _set_off(facing: Vector3, speed: float) -> void:
	striding = true
	_rested = Vector3.INF
	# Whichever foot is behind goes first, or the one that's already off.
	_next = 0 if _left(feet[0].to) < _left(feet[1].to) else 1
	if feet[0].down != feet[1].down:
		_next = 0 if not feet[0].down else 1
	_stride = _wanted(speed)
	var ahead: float = maxf(_lead() + 0.25 * _stride, _left(feet[1 - _next].to) + _stride)
	feet[_next].to = _from_here(feet[_next], _tread(minf(ahead, _lead() + _stride), _next, facing))
	_plan(facing, speed)


# Re-aims a foot at [param goal], from wherever it is now.
func _from_here(foot: Foot, goal: Vector3) -> Vector3:
	if foot.down:
		foot.from = foot.to
		foot.through = 0.0
	return goal


# Chooses the tread after the one the leading foot is going for.
func _plan(facing: Vector3, speed: float) -> void:
	var landing: Vector3 = feet[_next].to
	_after = _tread(_left(landing) + _wanted(speed), 1 - _next, facing)


# Lets whatever is in the air down beside the body, then stands on two feet.
func _settle(delta: float, facing: Vector3) -> void:
	striding = false
	var step: float = delta / SETTLE
	if _rested.distance_squared_to(_body) > 0.0004 or absf(_rested_way.dot(facing)) < 0.985:
		_rested = _body
		_rested_way = facing
		_home = [_tread(0.015, 0, facing, facing), _tread(-0.015, 1, facing, facing)]
	for side: int in 2:
		var foot: Foot = feet[side]
		if not foot.down:
			foot.to = _home[side]
			foot.through = minf(1.0, foot.through + step)
			if foot.down:
				foot.from = foot.to
			return
	# One at a time, the one further from home first.
	var far: int = 0 if feet[0].to.distance_to(_home[0]) > feet[1].to.distance_to(_home[1]) else 1
	if feet[far].to.distance_to(_home[far]) > 0.07:
		feet[far].to = _from_here(feet[far], _home[far])


# How far a boot is ahead of the body, the way they're going.
func _left(at: Vector3) -> float:
	return (at - _body).dot(_way)


# How far out of the line of its foot a planned tread has become.
func _off_line(at: Vector3, side: int, facing: Vector3) -> float:
	var across: Vector3 = _way.cross(Vector3.UP)
	var middle: Vector3 = _beside(side, facing)
	return absf((at - _body - middle).dot(across))


func _beside(side: int, facing: Vector3) -> Vector3:
	return facing.cross(Vector3.UP) * (APART if side == 1 else -APART)


# How far ahead of the body a boot lands.
func _lead() -> float:
	return clampf(_stride * 0.46, 0.08, 0.26)


# The share of the cycle a foot is off the treads: over half of it at a run.
func _airborne() -> float:
	return lerpf(0.42, 0.6, smoothstep(0.3, 0.48, _stride))


# How long a step they'd take on the flat.
static func _wanted(speed: float) -> float:
	return clampf(0.24 + 0.115 * speed, 0.26, 0.6)


# The best place for a boot near [param ahead] metres on: flat under the whole
# sole if there is one, and never with a step's edge through it.
func _tread(ahead: float, side: int, facing: Vector3, along: Vector3 = _way) -> Vector3:
	var ideal: Vector3 = _body + _beside(side, facing) + along * ahead
	var best: Vector3 = ideal
	var least: float = INF
	const TRIES: int = 12
	for i: int in range(-TRIES, TRIES + 1):
		var off: float = SEARCH * i / TRIES
		var at: Vector3 = ideal + Vector3(0.0, 0.0, off)
		var top: float = flight.top_at(at)
		var tip: float = flight.top_at(at + facing * TIP) - top
		var heel: float = flight.top_at(at - facing * HEEL) - top
		var cost: float = absf(off) + 6.0 * (maxf(tip, 0.0) + maxf(heel, 0.0))
		# A heel over the edge is how stairs are climbed; toes over it less so.
		cost += (0.03 if heel < -0.02 else 0.0) + (0.1 if tip < -0.02 else 0.0)
		if cost < least:
			least = cost
			best = Vector3(at.x, top, at.z)
	return best


# The height of the line between the last tread and the next, under the body.
func _carried() -> float:
	var one: Vector3 = feet[1 - _next].to
	var two: Vector3 = feet[_next].to
	if not striding:
		return (one.y + two.y) * 0.5
	var apart: float = (two - one).dot(_way)
	if apart < 0.08:
		return flight.line_at(_body)
	return lerpf(one.y, two.y, clampf(-_left(one) / apart, -0.6, 1.6))
