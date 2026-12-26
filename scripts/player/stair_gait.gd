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
## How far through its step a foot can still change its mind.
const CHANGE: float = 0.5
## The least travel a whole step takes, in metres.
const HASTE: float = 0.15
## From this speed along the floor they take the stairs at a run.
const RUN_FROM: float = 1.7
## How far a stride goes up a flight, walking and running, before it's made
## into a whole number of treads.
const WALK_REACH: float = 0.3
const RUN_REACH: float = 0.52
## The longest stride there is, in metres: deeper treads are run one at a time.
const MAX_STRIDE: float = 1.0
## How many steps a second they take on a cottage's stairs, walking and running.
## It sets the rhythm on every flight: see [method pace_limit].
const WALK_RHYTHM: float = 5.2
const RUN_RHYTHM: float = 4.6
## How far a boot that's down may be left before it has to come along, and how
## far a landing may be out of the way they're going now, in metres.
const REACH: float = 0.69
const ASTRAY: float = 0.3
## Flights flatter than this, in degrees, are gentle: a step reaches far ahead
## as well as down. A cottage's and a ship's are steeper.
const GENTLE: float = 30.0


class Foot:
	## Where it was picked up, and where it's down or going down.
	var from: Vector3 = Vector3.ZERO
	var to: Vector3 = Vector3.ZERO
	## How far through its step it is: 1 is down.
	var through: float = 1.0
	## Whether it drops early, settled as it lifts: sprint can change in mid-step.
	var sooner: bool = false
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

# The foot that lands next, and the tread each goes for, whether or not it has
# left the one it's on.
var _next: int = 0
var _aim: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _stride: float = 0.4
# Whether they're sprinting, whatever the flight makes of their speed.
var _hurried: bool = false
# Whether they walked onto the stairs, and so carry on with the step they're in.
var _mid_stride: bool = false
var _body: Vector3 = Vector3.ZERO
var _way: Vector3 = Vector3.FORWARD
# Where they came to rest and which way they faced, and where the feet go for it.
var _rested: Vector3 = Vector3.INF
var _rested_way: Vector3 = Vector3.ZERO
var _home: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## Starts on [param stairs] with the body at [param body], the feet at
## [param left] and [param right], and the cycle at [param at], or below 0 if
## they were standing.
func begin(stairs: StairFlight, body: Vector3, left: Vector3, right: Vector3, at: float) -> void:
	flight = stairs
	_body = body
	striding = false
	_rested = Vector3.INF
	phase = maxf(at, 0.0)
	_mid_stride = at >= 0.0
	var spots: Array[Vector3] = [left, right]
	for side: int in 2:
		var foot: Foot = feet[side]
		foot.to = spots[side]
		foot.from = foot.to
		foot.through = 1.0
		_aim[side] = foot.to
	support = flight.line_at(body)


## Moves on by [param delta] seconds. [param body] is where they are,
## [param facing] the flat way they face, and [param motion] how they're
## moving over the stairs. [param sprinting] takes them at a run: without it
## only a speed past [constant RUN_FROM] does.
func advance(delta: float, body: Vector3, facing: Vector3, motion: Vector3,
		sprinting: bool = false) -> void:
	_hurried = sprinting
	var flat: Vector3 = Vector3(motion.x, 0.0, motion.z)
	var speed: float = flat.length()
	var moved: Vector3 = body - _body
	moved.y = 0.0
	_body = body
	if speed > STILL:
		var way: Vector3 = flat / speed
		# Turned right round: start again from where the feet are.
		if striding and way.dot(_way) <= 0.0:
			striding = false
		# Brushing a post for a moment doesn't change where the feet are going.
		if striding and way.dot(_way) > 0.0:
			way = _way.lerp(way, 1.0 - exp(-14.0 * delta)).normalized()
		_way = way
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
	var at: Vector3 = foot.from.lerp(foot.to, _over(foot))
	var hop: float = lerpf(0.035, 0.06, smoothstep(0.2, 0.55, foot.from.distance_to(foot.to)))
	at.y = lerpf(foot.from.y, foot.to.y, _rise(foot)) + hop * sin(PI * foot.through)
	# Never through a step, whatever the two were.
	var clear: float = 0.02 * sin(PI * foot.through)
	for ahead: float in [-0.03, TIP]:
		at.y = maxf(at.y, flight.top_at(at + _way * ahead) + clear)
	return at


func _over(foot: Foot) -> float:
	return smoothstep(0.0, 1.0, foot.through)


# Up first and then over when climbing, over first and then down when not.
func _rise(foot: Foot) -> float:
	if foot.to.y > foot.from.y:
		return smoothstep(0.0, 0.7, foot.through)
	return smoothstep(0.1 if foot.sooner else 0.3, 1.0, foot.through)


# Running down a gentle flight a boot drops sooner, or it passes under the hips
# folded right up and the knee whips it out to land.
func _drops_sooner() -> bool:
	return _hurried and flight.steepness() < GENTLE


func _go(moved: float, facing: Vector3, speed: float) -> void:
	if not striding:
		_set_off(facing, speed)
	# Turned since they were planned: go for treads on the way they're going now.
	for side: int in 2:
		if (feet[side].down or feet[side].through < CHANGE) \
				and _off_line(_aim[side], side, facing) > 0.09:
			_aim[side] = _tread(_left(_aim[side]), side, facing)
			if not feet[side].down:
				_send(feet[side], _aim[side])
	for side: int in 2:
		_keep_up(side, facing)
	var left: float = _left(_aim[_next]) - _lead()
	_carry_on(_next, left, moved)
	# The foot behind leaves before the leading one lands, if they're running.
	_carry_on(1 - _next, _left(_aim[1 - _next]) - _lead(), moved)
	if left <= 0.004 and feet[_next].through > 0.97:
		feet[_next].through = 1.0
		_next = 1 - _next
		_stride = maxf(0.12, (_aim[_next] - feet[1 - _next].to).dot(_way))
		_plan(facing, speed)
	left = maxf(0.0, _left(_aim[_next]) - _lead())
	var landing: float = 0.25 if _next == 0 else 0.75
	phase = fposmod(landing - 0.5 * clampf(left / _stride, 0.0, 1.0), 1.0)


# Brings along a foot that a turn would leave behind.
func _keep_up(side: int, facing: Vector3) -> void:
	var foot: Foot = feet[side]
	if _astray(_aim[side], side, facing):
		_aim[side] = _tread(clampf(_left(_aim[side]), 0.0, _lead() + _stride), side, facing)
	if foot.down:
		if _apart(foot.to) > REACH:
			_send(foot, _aim[side])
	elif _astray(foot.to, side, facing):
		# Too late in its step to bend it, so it's a new one from here.
		foot.from = spot(side)
		foot.through = 0.0
		foot.sooner = _drops_sooner()
		foot.to = _aim[side]


# Whether a landing planned before a turn is no longer on their way.
func _astray(at: Vector3, side: int, facing: Vector3) -> bool:
	var ahead: float = _left(at)
	return ahead < -ASTRAY or ahead > _lead() + 2.0 * _stride + ASTRAY \
			or _off_line(at, side, facing) > ASTRAY


# Moves a foot on towards its landing [param left] metres of travel away,
# lifting it when it's time.
func _carry_on(side: int, left: float, moved: float) -> void:
	var foot: Foot = feet[side]
	if foot.down:
		if left > _airborne() * 2.0 * _stride:
			return
		_send(foot, _aim[side])
	if moved > 0.0:
		# One that's late still steps there, quickly, rather than jumping.
		var share: float = (1.0 - foot.through) * minf(moved / maxf(left + moved, 0.001), 1.0)
		foot.through = minf(foot.through + minf(share, moved / HASTE), 0.999)


# The first step from standing, or from the way they were walking before.
func _set_off(facing: Vector3, speed: float) -> void:
	striding = true
	_rested = Vector3.INF
	_stride = _wanted(speed)
	var ahead: float = 0.0
	if _mid_stride:
		_next = 0 if fposmod(phase - 0.75, 1.0) < 0.5 else 1
		ahead = _lead() + _stride * 2.0 * fposmod((0.25 if _next == 0 else 0.75) - phase, 1.0)
	else:
		# Whichever foot is behind goes first, or the one that's already off.
		_next = 0 if _left(feet[0].to) < _left(feet[1].to) else 1
		if feet[0].down != feet[1].down:
			_next = 0 if not feet[0].down else 1
		ahead = maxf(_lead() + 0.25 * _stride, _left(feet[1 - _next].to) + _stride)
	_mid_stride = false
	_aim[_next] = _tread(minf(ahead, _lead() + _stride), _next, facing)
	_send(feet[_next], _aim[_next])
	_plan(facing, speed)


# Lifts a foot towards [param goal], or turns one that's in the air towards it
# from wherever it has got to.
func _send(foot: Foot, goal: Vector3) -> void:
	if foot.down:
		foot.from = foot.to
		foot.through = 0.0
		foot.sooner = _drops_sooner()
	else:
		var over: float = _over(foot)
		var rise: float = minf(_rise(foot), 0.9)
		var now: Vector3 = foot.from.lerp(foot.to, over)
		now.y = lerpf(foot.from.y, foot.to.y, rise)
		foot.from = (now - goal * over) / (1.0 - over)
		foot.from.y = (now.y - goal.y * rise) / (1.0 - rise)
	foot.to = goal


# Chooses the tread after the one the leading foot is going for.
func _plan(facing: Vector3, speed: float) -> void:
	var other: int = 1 - _next
	var from: float = _left(_aim[_next])
	_aim[other] = _tread(from + _wanted(speed), other, facing)
	if _left(_aim[other]) - from < 0.12:
		_aim[other] = _tread(from + _wanted(speed) + 0.14, other, facing)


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
			if foot.through < CHANGE and not foot.to.is_equal_approx(_home[side]):
				_send(foot, _home[side])
			foot.through = minf(1.0, foot.through + step)
			return
	# One at a time, the one further from home first.
	var far: int = 0 if feet[0].to.distance_to(_home[0]) > feet[1].to.distance_to(_home[1]) else 1
	if feet[far].to.distance_to(_home[far]) > 0.07:
		_send(feet[far], _home[far])


# How far a boot is ahead of the body, the way they're going.
func _left(at: Vector3) -> float:
	return (at - _body).dot(_way)


func _apart(at: Vector3) -> float:
	return Vector2(at.x - _body.x, at.z - _body.z).length()


# How far out of the line of its foot a planned tread has become.
func _off_line(at: Vector3, side: int, facing: Vector3) -> float:
	var across: Vector3 = _way.cross(Vector3.UP)
	var middle: Vector3 = _beside(side, facing)
	return absf((at - _body - middle).dot(across))


func _beside(side: int, facing: Vector3) -> Vector3:
	return facing.cross(Vector3.UP) * (APART if side == 1 else -APART)


# How far ahead of the body a boot lands.
func _lead() -> float:
	# Further ahead for the longest strides, or the boot behind is left out of reach.
	return clampf(_stride * 0.46, 0.08, maxf(0.26, _stride - 0.6))


# The share of the cycle a foot is off the treads: over half of it at a run.
func _airborne() -> float:
	return lerpf(0.42, 0.6, smoothstep(0.3, 0.48, _stride))


## How far one step goes along [param stairs]: always a whole number of treads,
## one walking and two running where a leg can manage them.
static func stride_for(stairs: StairFlight, running: bool) -> float:
	var reach: float = RUN_REACH if running else WALK_REACH
	# A run is two at the least: one at a time at a sprint is a scurry.
	var treads: int = maxi(2 if running else 1, roundi(reach / stairs.step_depth))
	return clampi(treads, 1, maxi(1, floori(MAX_STRIDE / stairs.step_depth))) * stairs.step_depth


## The fastest they go over the floor on [param stairs], in metres a second.
## The speed that suits the flat takes deep, gentle treads in a quick floating
## patter, so the steps come no faster than on a cottage's stairs, and a little
## slower the longer each one is. A long flight is let off some of it.
static func pace_limit(stairs: StairFlight, running: bool) -> float:
	var stride: float = stride_for(stairs, running)
	# The stride on a cottage's treads, which keeps to the rhythm as it stands.
	var usual: float = 0.52 if running else 0.26
	var rhythm: float = (RUN_RHYTHM if running else WALK_RHYTHM) \
			* minf(1.0, pow(usual / stride, 0.25))
	return rhythm * stride * lerpf(1.0, 1.2, smoothstep(24.0, 40.0, float(stairs.steps)))


# How long the next step is. Up or down a flight it is a whole number of treads,
# one walking and two running, so their steps come evenly: a length taken from
# the speed alone takes one tread and then two, and reads as a limp. Going along
# a tread it is as long as a step on the flat.
func _wanted(speed: float) -> float:
	var slant: float = absf(_way.z)
	if slant < 0.5:
		return clampf(0.24 + 0.115 * speed, 0.26, 0.6)
	var stride: float = stride_for(flight, _hurried or speed > RUN_FROM)
	# Going slantwise makes it longer, but only so far.
	return clampf(stride / slant, 0.2, maxf(0.8, stride))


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
	if not striding:
		return (feet[0].to.y + feet[1].to.y) * 0.5
	var one: Vector3 = feet[1 - _next].to
	var two: Vector3 = _aim[_next]
	var apart: float = (two - one).dot(_way)
	if apart < 0.08:
		return flight.line_at(_body)
	return lerpf(one.y, two.y, clampf(-_left(one) / apart, -0.6, 1.6))
