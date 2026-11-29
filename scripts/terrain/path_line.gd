class_name PathLine
extends RefCounted
## One of the home island's paths as you walk it (#306), worked out from its
## control points ([member HomeIslandShape.paths]): a smooth line with rounded
## turns and a gentle sideways swing on long stretches, and how it climbs:
## earth ramps where it's gentle, and short flights of stone steps between
## earthen landings where it's steep, as in the painted reference. The turns
## are landings at their control point's height, so every bend (where the
## lamps stand) is a place to stop. Plain numbers, no nodes, so the terrain's
## build tool, the dressing and the tests all read the same line.

## How far before and after a turn the line starts to curve round it, in
## metres (less on short stretches).
const TURN_RADIUS: float = 1.8
## A steep stretch keeps enough length to climb at this (rise over run, the
## steepest steps with no landings), taking it from the turns either side, but
## never shrinks a turn below this share of its radius.
const CLIMBABLE: float = 0.5
const MIN_TURN: float = 0.15
## How far a long stretch swings to each side, and over how many metres a
## swing there and back runs. A stretch shorter than [constant SWING_FROM]
## stays straight; the swing grows to full by [constant SWING_FULL].
const SWING: float = 0.75
const SWING_WAVE: float = 9.0
const SWING_FROM: float = 4.5
const SWING_FULL: float = 10.0
## How far apart the line's points are, in metres.
const SPACING: float = 0.25
## Steeper than this (rise over run, 12 degrees) a stretch gets steps.
const EARTH_STEEPEST: float = 0.2126
## How steeply the earthen landings between flights climb (10 degrees).
const LANDING_GRADE: float = 0.1763
## How much of the landing length goes before the first flight and after
## the last (the turns at either end are landings already), against each
## landing between flights.
const END_LANDING: float = 0.2
## A step's rise and tread (its depth), in metres: the comfortable ones
## first, then the steepest allowed where a stretch is short.
const RISE: float = 0.15
const TREAD: float = 0.40
const STEEP_RISE: float = 0.17
const STEEP_TREAD: float = 0.34
## The tallest a step gets where a stretch is too short and steep for
## comfortable ones (the back path past the fourth cottage); past this the
## landings between flights climb more.
const TALLEST_RISE: float = 0.21
## How much of a stretch the steps may take, at most.
const STEPS_SHARE: float = 0.92
## Steps come in flights of about this many.
const FLIGHT: int = 4

## The line, every [constant SPACING] metres: x, height, z.
var points: PackedVector3Array = PackedVector3Array()
## Each step: the middle of its tread's top (x, height, z) and, in w, which
## way it climbs: a yaw in radians that turns +Z towards the climb.
var steps: PackedVector4Array = PackedVector4Array()
## Each step's rise (x) and tread (y), in metres.
var step_sizes: PackedVector2Array = PackedVector2Array()

# Scratch for [method _profile]: where its steps are along the stretch (from
# the low end), each one's top above the low end, and their size.
var _step_at: PackedFloat32Array = PackedFloat32Array()
var _step_top: PackedFloat32Array = PackedFloat32Array()
var _step_rise: float = RISE
var _step_tread: float = TREAD


## The path through [param controls] (x, height, z), which it passes at
## their heights. [param seed_value] picks which way each stretch first
## swings and how its landings vary.
static func from_controls(controls: PackedVector3Array, seed_value: int) -> PathLine:
	var line: PathLine = PathLine.new()
	line._build(controls, seed_value)
	return line


## How far the line runs in plan, in metres.
func length() -> float:
	var total: float = 0.0
	for i: int in points.size() - 1:
		total += Vector2(points[i + 1].x - points[i].x, points[i + 1].z - points[i].z).length()
	return total


func _build(controls: PackedVector3Array, seed_value: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var count: int = controls.size()
	if count < 2:
		points = controls.duplicate()
		return
	# How far each turn reaches along the stretches either side: less where a
	# stretch is short, and less again where a steep one needs its length for
	# steps (a turn is level, so it takes none of the climb).
	var radii: PackedFloat32Array = PackedFloat32Array()
	radii.resize(count)
	for i: int in range(1, count - 1):
		radii[i] = minf(TURN_RADIUS, minf(_run(controls, i - 1), _run(controls, i)) * 0.4)
	for i: int in count - 1:
		var run: float = _run(controls, i)
		var needs: float = absf(controls[i + 1].y - controls[i].y) / CLIMBABLE
		var turns: float = radii[i] + radii[i + 1]
		if turns > 0.0 and run - turns < needs:
			var keep: float = clampf((run - needs) / turns, MIN_TURN, 1.0)
			radii[i] *= keep
			radii[i + 1] *= keep
	# Where each turn's curve starts and ends.
	var arrive: PackedVector2Array = PackedVector2Array()
	var leave: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var here: Vector2 = Vector2(controls[i].x, controls[i].z)
		if i == 0 or i == count - 1:
			arrive.append(here)
			leave.append(here)
			continue
		var before: Vector2 = Vector2(controls[i - 1].x, controls[i - 1].z)
		var after: Vector2 = Vector2(controls[i + 1].x, controls[i + 1].z)
		var radius: float = radii[i]
		arrive.append(here + (before - here).normalized() * radius)
		leave.append(here + (after - here).normalized() * radius)
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	points.append(controls[0])
	for i: int in count - 1:
		# The stretch from turn i to turn i + 1.
		var start: Vector2 = leave[i]
		var end: Vector2 = arrive[i + 1]
		var plan: PackedVector2Array = _stretch(start, end, side)
		side = -side
		_climb(plan, controls[i].y, controls[i + 1].y, rng)
		# Then round the next turn, at its own height (a landing).
		if i + 1 < count - 1:
			var corner: Vector2 = Vector2(controls[i + 1].x, controls[i + 1].z)
			var exit: Vector2 = leave[i + 1]
			var arc: float = end.distance_to(corner) + corner.distance_to(exit)
			var pieces: int = maxi(ceili(arc / SPACING), 2)
			for k: int in range(1, pieces + 1):
				var t: float = float(k) / pieces
				var at: Vector2 = end.lerp(corner, t).lerp(corner.lerp(exit, t), t)
				points.append(Vector3(at.x, controls[i + 1].y, at.y))


## How far control [param i] is from the next, in plan.
static func _run(controls: PackedVector3Array, i: int) -> float:
	return Vector2(controls[i + 1].x - controls[i].x, controls[i + 1].z - controls[i].z).length()


## The points of a stretch in plan, from [param start] (not included) to
## [param end], swinging to [param side] first.
func _stretch(start: Vector2, end: Vector2, side: float) -> PackedVector2Array:
	var plan: PackedVector2Array = PackedVector2Array()
	var run: float = start.distance_to(end)
	var pieces: int = maxi(ceili(run / SPACING), 1)
	var across: Vector2 = (end - start).normalized().orthogonal() if run > 0.001 else Vector2.ZERO
	var swing: float = SWING * clampf((run - SWING_FROM) / (SWING_FULL - SWING_FROM), 0.0, 1.0)
	swing = minf(swing, run / 8.0)
	# A whole number of half swings, so it meets both turns square.
	var halves: int = maxi(roundi(run / (SWING_WAVE * 0.5)), 1)
	for k: int in range(1, pieces + 1):
		var t: float = float(k) / pieces
		var offset: float = swing * side * sin(PI * halves * t)
		plan.append(start.lerp(end, t) + across * offset)
	return plan


## Lays [param plan] (the stretch after the last point so far) from
## [param from] to [param to] in height: one ramp if it's gentle, otherwise
## flights of steps between landings. Appends its points and steps.
func _climb(plan: PackedVector2Array, from: float, to: float, rng: RandomNumberGenerator) -> void:
	var first: Vector3 = points[points.size() - 1]
	var along: PackedFloat32Array = PackedFloat32Array()
	var run: float = 0.0
	var last: Vector2 = Vector2(first.x, first.z)
	for at: Vector2 in plan:
		run += last.distance_to(at)
		along.append(run)
		last = at
	var climb: float = absf(to - from)
	var profile: Curve = _profile(run, climb, rng)
	# The profile climbs from 0; a stretch going down is laid from its far end.
	var down: bool = to < from
	for k: int in plan.size():
		var s: float = along[k] if not down else run - along[k]
		var rise: float = profile.sample_baked(s / maxf(run, 0.001)) if profile != null \
				else climb * s / maxf(run, 0.001)
		var height: float = minf(from, to) + rise
		points.append(Vector3(plan[k].x, height, plan[k].y))
	if profile == null:
		return
	# The steps themselves, where the profile laid them.
	for i: int in _step_at.size():
		var s: float = _step_at[i] if not down else run - _step_at[i]
		var at: Vector3 = _point_along(first, plan, along, s)
		var ahead: Vector3 = _point_along(first, plan, along, clampf(s + (0.1 if not down else -0.1),
				0.0, run))
		var behind: Vector3 = _point_along(first, plan, along, clampf(s - (0.1 if not down else -0.1),
				0.0, run))
		var climb_dir: Vector2 = Vector2(ahead.x - behind.x, ahead.z - behind.z)
		var yaw: float = atan2(climb_dir.x, climb_dir.y)
		steps.append(Vector4(at.x, minf(from, to) + _step_top[i], at.z, yaw))
		step_sizes.append(Vector2(_step_rise, _step_tread))
	_step_at.clear()
	_step_top.clear()


## How a stretch [param run] metres long climbs [param climb] metres, from
## its low end: a curve of height (0 to [param climb]) over 0 to 1 along it,
## or null for one plain ramp. Fills the step scratch.
func _profile(run: float, climb: float, rng: RandomNumberGenerator) -> Curve:
	if run < 0.5 or climb <= EARTH_STEEPEST * run:
		return null
	var rise: float = RISE
	var tread: float = TREAD
	var count: int = ceili((climb - LANDING_GRADE * run) / (rise - LANDING_GRADE * tread))
	if count * tread > 0.75 * run:
		rise = STEEP_RISE
		tread = STEEP_TREAD
		count = ceili((climb - LANDING_GRADE * run) / (rise - LANDING_GRADE * tread))
	count = clampi(count, 1, maxi(floori(STEPS_SHARE * run / tread), 1))
	var landing: float = run - count * tread
	# The landings climb gently; the steps take the rest, evenly.
	var landing_climb: float = clampf(climb - count * rise, 0.0, LANDING_GRADE * landing)
	if climb - landing_climb > count * TALLEST_RISE:
		# Too short a stretch for comfortable steps: the landings climb more.
		landing_climb = climb - count * TALLEST_RISE
	_step_rise = (climb - landing_climb) / count
	_step_tread = tread
	var flights: int = maxi(roundi(float(count) / FLIGHT), 1)
	# Landings before, between and after the flights, a little uneven.
	var gaps: PackedFloat32Array = PackedFloat32Array()
	var weights: float = 0.0
	for i: int in flights + 1:
		var weight: float = rng.randf_range(0.75, 1.25)
		if flights > 1 and (i == 0 or i == flights):
			weight *= END_LANDING
		gaps.append(weight)
		weights += weight
	var curve: Curve = Curve.new()
	curve.max_value = maxf(climb, 0.001)
	curve.add_point(Vector2(0.0, 0.0))
	var s: float = 0.0
	var h: float = 0.0
	var left: int = count
	for f: int in flights + 1:
		var gap: float = landing * gaps[f] / weights
		s += gap
		h += landing_climb * gaps[f] / weights
		curve.add_point(Vector2(s / run, h))
		if f == flights:
			break
		var in_flight: int = ceili(float(left) / (flights - f))
		left -= in_flight
		for k: int in in_flight:
			_step_at.append(s + tread * 0.5)
			_step_top.append(h + _step_rise)
			s += tread
			h += _step_rise
		curve.add_point(Vector2(minf(s / run, 1.0), h))
	for i: int in curve.point_count:
		curve.set_point_left_mode(i, Curve.TANGENT_LINEAR)
		curve.set_point_right_mode(i, Curve.TANGENT_LINEAR)
	curve.bake_resolution = maxi(ceili(run / 0.05), 32)
	curve.bake()
	return curve


func _point_along(first: Vector3, plan: PackedVector2Array, along: PackedFloat32Array,
		s: float) -> Vector3:
	var previous: Vector2 = Vector2(first.x, first.z)
	var previous_s: float = 0.0
	for k: int in plan.size():
		if along[k] >= s:
			var t: float = (s - previous_s) / maxf(along[k] - previous_s, 0.0001)
			var at: Vector2 = previous.lerp(plan[k], t)
			return Vector3(at.x, 0.0, at.y)
		previous = plan[k]
		previous_s = along[k]
	return Vector3(previous.x, 0.0, previous.y)
