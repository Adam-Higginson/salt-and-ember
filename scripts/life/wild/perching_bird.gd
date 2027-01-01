class_name PerchingBird
extends WildAnimal
## A bird that lives between a few perches of its own (#1238): the owl, the echo wren.
##
## Its perches are the [Marker3D]s under [code]Perches[/code]. With Editable Children on, drag
## them about: a bird sits at the marker and looks along its blue arrow's other end (-Z, as a
## camera does). They are read once as it starts, so they may travel with the scene.

enum State { PERCHED, FLYING }

const PERCHES: NodePath = ^"Perches"
## However far it is going, it drops no more than this from the perch, and keeps this far off
## the ground between, in metres.
const DROPS: float = 1.1
const CLEARS: float = 1.8
## How it slows for a perch: its speed for each metre left, and as its feet touch.
const BRAKES: float = 3.0
const TOUCHES: float = 1.6
## It comes down on to a perch, from this far above and behind it, in metres.
const COMES_DOWN: float = 0.14
const COMES_FROM: float = 0.4
## With you nearer than this it flies all the way, even off screen: you may turn to follow it.
const FOLLOWS: float = 30.0
## Half its wings, in metres: the room it wants all the way, but for this far from each perch.
const WING: float = 0.3
const LETS_GO: float = 1.2
## How far it looks ahead at a time on the way, in metres.
const STEP: float = 0.8
## Put up before it has thought, it tries this many ways and takes the best of them.
const HURRIED: int = 8
## The ways round it tries, gentlest first: to the side, up, and snaking, in metres.
const BENDS: Array[Vector3] = [
	Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 1.5, 0),
	Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2),
	Vector3(2, 2, 0), Vector3(-2, 2, 0), Vector3(0, 3.5, 0), Vector3(5, 1, 0),
	Vector3(-5, 1, 0), Vector3(0, 2, 3.5), Vector3(0, 2, -3.5), Vector3(3, 4, 0),
	Vector3(-3, 4, 0), Vector3(7, 3, 0), Vector3(-7, 3, 0), Vector3(0, 7, 0),
	Vector3(4, 7, 0), Vector3(-4, 7, 0), Vector3(0, 4, 6), Vector3(0, 4, -6),
	Vector3(8, 6, 0), Vector3(-8, 6, 0), Vector3(0, 11, 0)]
## How high somebody's eyes are, in metres: above their hair, so they don't block themselves.
const EYES_UP: float = 1.8
## How long after landing it is done turning round and shuffling its feet, in seconds.
const SETTLES: float = 1.0

## Which perch it starts on.
@export var first_perch: int = 0

## Whether it keeps up with you when nobody can see it: to a perch this many metres from you,
## least and most. Zero stays wherever it was. This is what puts an owl near every path.
@export var keeps_near: Vector2 = Vector2.ZERO

@export_group("Flight")
## Metres a second, once it is going.
@export var cruise: float = 5.0
## How far it drops away from a perch before it rises to the next, as a share of the way.
@export_range(0.0, 0.5) var dip: float = 0.14
@export var sits: StringName = &"perch"
## How it leaves and arrives, if it has clips for that, and how long each holds it, in seconds:
## before it lets go, and before its feet are down.
@export var leaves: StringName = &""
@export var leaves_after: float = 0.0
@export var arrives: StringName = &""
@export var arrives_before: float = 0.0
## Beating its wings, and not. It does one and then the other, this many seconds of each.
@export var beats: StringName = &"flap"
@export var coasts: StringName = &"glide"
@export var spells: Vector2 = Vector2(0.9, 1.4)

var state: State = State.PERCHED
## The perch it is on, or on its way to.
var on: int = 0
var perches: Array[Transform3D] = []

var _moves_in: float = 0.0
var _route: Curve3D
# How to bend on the way from one perch to another, once it is known, and the one being
# worked out.
var _ways: Dictionary[Vector2i, Vector3] = {}
var _planning := Vector2i(-1, -1)
var _tried: int = 0
var _fewest: int = 0
var _gentlest: Vector3
var _gone: float = 0.0
var _aloft: float = 0.0
var _pace: float = 0.0
var _sat: float = 0.0


func _ready() -> void:
	super()
	for child: Node in get_node(PERCHES).get_children():
		perches.append((child as Node3D).global_transform.orthonormalized())
	on = clampi(first_perch, 0, perches.size() - 1)
	_settle()


## Flies to perch [param to].
func fly_to(to: int) -> void:
	if state == State.FLYING or to == on:
		return
	var pair := Vector2i(on, to)
	for i: int in HURRIED:
		if _ways.has(pair):
			break
		_plan(to)
	_route = _way_round(perches[to].origin, _ways[pair] if _ways.has(pair) else _gentlest)
	on = to
	_gone = 0.0
	_aloft = 0.0
	_pace = 0.0
	state = State.FLYING
	_on_leaving()


# Tries the next way from this perch to perch [param to], and settles on the gentlest that
# goes round whatever stands between: straight, or bowed or snaking to either side, or over
# the top. If they all meet something, on the one that meets the least. One at a time,
# because trying them all at once is a hitch you can feel.
func _plan(to: int) -> void:
	var pair := Vector2i(on, to)
	if _planning != pair:
		_planning = pair
		_tried = 0
		_fewest = 1000
	var way: Curve3D = _way_round(perches[to].origin, BENDS[_tried])
	way.bake_interval = STEP
	var met: int = _meets(way, _fewest)
	if met < _fewest:
		_fewest = met
		_gentlest = BENDS[_tried]
	_tried += 1
	if _fewest == 0 or _tried == BENDS.size():
		_ways[pair] = _gentlest


# While it sits it thinks of every way off, so that it can leave at once.
func _plan_ahead() -> void:
	for to: int in perches.size():
		if to != on and not _ways.has(Vector2i(on, to)):
			_plan(to)
			return


# A way to [param goal] that bows [param bend].x metres to one side and .y up, and snakes .z
# to one side and then the other.
func _way_round(goal: Vector3, bend: Vector3) -> Curve3D:
	var from: Vector3 = perches[on].origin
	var far: float = from.distance_to(goal)
	var drop: float = minf(far * dip, DROPS)
	var ground: Terrain3D = GroundSnap.terrain_in(get_tree())
	var side: Vector3 = (goal - from).cross(Vector3.UP).normalized()
	# A short hop bends less.
	var share: float = minf(1.0, far / 20.0)
	var through: Array[Vector3] = [from]
	# A point every few metres, each held clear of the hill.
	var steps: int = maxi(3, ceili(far / 4.0))
	for i: int in range(1, steps):
		var along: float = float(i) / steps
		var bow: float = sin(PI * along)
		var point: Vector3 = from.lerp(goal, along) + Vector3.UP * (bend.y * share - drop) * bow \
				+ side * share * (bend.x * bow + bend.z * sin(TAU * along))
		if ground != null:
			point.y = maxf(point.y, GroundSnap.height_or_sea(ground, point.x, point.z) + CLEARS
					* minf(1.0, minf(along, 1.0 - along) * 4.0))
		through.append(point)
	through.append(goal - (goal - from).slide(Vector3.UP).normalized() * COMES_FROM
			+ Vector3.UP * COMES_DOWN)
	through.append(goal)
	return smooth(through)


# How many places along [param way] something solid is in its way, giving up at
# [param enough]. The perches at either end don't count. It looks from wingtip to wingtip
# and back as it goes, which costs one ray a step and still finds a thin trunk.
func _meets(way: Curve3D, enough: int) -> int:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ask := PhysicsRayQueryParameters3D.new()
	var met: int = 0
	var tip: float = WING
	var gone: float = LETS_GO
	var last: float = way.get_baked_length() - LETS_GO
	ask.from = way.sample_baked(gone) + Vector3.UP * WING
	while gone < last and met < enough:
		gone = minf(gone + STEP, last)
		var at: Vector3 = way.sample_baked(gone)
		var aside: Vector3 = (at - ask.from).cross(Vector3.UP).normalized()
		ask.to = at + aside * tip + Vector3.UP * WING
		if not space.intersect_ray(ask).is_empty():
			met += 1
		ask.from = ask.to
		tip = -tip
	return met


func startle(from: Vector3) -> void:
	if state == State.PERCHED:
		fly_to(best_perch(from, 6.0, 22.0))


## The perch to go to from something at [param from]: one you can see, between
## [param near] and [param far] metres from it, with nothing in the way. Failing that
## one you would see if you turned round, then the nearest that far off, which can be followed
## by ear, then one a little too near, and only then the furthest.
func best_perch(from: Vector3, near: float, far: float) -> int:
	var seen: int = -1
	var open: int = -1
	var close: int = -1
	var tight: int = -1
	var furthest: int = on
	for i: int in perches.size():
		if i == on:
			continue
		var away: float = perches[i].origin.distance_to(from)
		if furthest == on or away > perches[furthest].origin.distance_to(from):
			furthest = i
		if away > far or away < near * 0.5:
			continue
		if away < near:
			if tight < 0 or away > perches[tight].origin.distance_to(from):
				tight = i
			continue
		if close < 0 or away < perches[close].origin.distance_to(from):
			close = i
		if (open < 0 or away < perches[open].origin.distance_to(from)) and _is_clear(
				from + Vector3.UP * EYES_UP, perches[i].origin):
			open = i
		if _shows(perches[i].origin) and (
				seen < 0 or away < perches[seen].origin.distance_to(from)):
			seen = i
	if seen >= 0:
		return seen
	if open >= 0:
		return open
	if close >= 0:
		return close
	return tight if tight >= 0 else furthest


func _idles() -> bool:
	return state == State.PERCHED and _sat > SETTLES


func _think(delta: float, at: Vector3, _speed: float) -> void:
	_sat = _sat + delta if state == State.PERCHED else 0.0
	# With nobody to see it, it is simply there.
	if state == State.FLYING and is_resting():
		_settle()
		_on_landed()
	elif state == State.FLYING:
		_travel(delta)
	elif not is_resting():
		_plan_ahead()
	if state == State.PERCHED and keeps_near != Vector2.ZERO:
		_moves_in -= delta
		if _moves_in <= 0.0:
			_moves_in = _random.randf_range(8.0, 14.0)
			_keep_near(at)


## It has let go of its perch.
func _on_leaving() -> void:
	pass


## Its feet are down.
func _on_landed() -> void:
	pass


func _rests(away: float) -> bool:
	return super(away) and (state != State.FLYING
			or (away > FOLLOWS and not _shows(perches[on].origin)))


# Only from where you can't see it, to where you can't see it.
func _keep_near(at: Vector3) -> void:
	if global_position.distance_to(at) <= keeps_near.y or _shows(global_position):
		return
	for i: int in perches.size():
		var away: float = perches[i].origin.distance_to(at)
		if away >= keeps_near.x and away <= keeps_near.y and not _shows(perches[i].origin):
			on = i
			_settle()
			return


func _settle() -> void:
	state = State.PERCHED
	global_position = perches[on].origin
	global_rotation = Vector3(0, _heading(on), 0)
	if _clips == null or _clips.assigned_animation != arrives:
		_play(sits, 0.15)


func _travel(delta: float) -> void:
	_aloft += delta
	if _aloft < leaves_after:
		_play(leaves, 0.06)
		# Its head goes first. It can't turn with its feet still holding on.
		look_at_this(perches[on].origin)
		return
	look_at_this(Vector3.ZERO, false)
	var left: float = _route.get_baked_length() - _gone
	# It gathers way, and brakes over the last of it.
	_pace = move_toward(_pace, minf(cruise, maxf(left * BRAKES, TOUCHES)), cruise * 2.2 * delta)
	_gone += _pace * delta
	if left < 0.03:
		_settle()
		_on_landed()
		return
	var at: Vector3 = _route.sample_baked(_gone)
	var way: Vector3 = _route.sample_baked(_gone + 0.25) - at
	global_position = at
	var nearly: bool = left < cruise * 0.5
	_face(-perches[on].basis.z if nearly else way, delta, 12.0)
	if arrives != &"" and _until_down(left) <= arrives_before:
		# Once: it can be over a moment before its feet are down.
		if _clips != null and _clips.assigned_animation != arrives:
			_play(arrives, 0.1)
	elif leaves == &"" or _clips == null or _clips.current_animation != leaves \
			or not _clips.is_playing():
		var turn: float = fmod(_aloft, spells.x + spells.y)
		# It beats to climb, whatever turn it is.
		_play(beats if turn < spells.x or way.y > 0.1 else coasts, 0.18)


# How long the last [param left] metres take, braking, in seconds.
static func _until_down(left: float) -> float:
	var slow: float = TOUCHES / BRAKES
	return minf(left, slow) / TOUCHES + log(maxf(left, slow) / slow) / BRAKES


func _heading(perch: int) -> float:
	var way: Vector3 = -perches[perch].basis.z
	return atan2(way.x, way.z)


# Whether somebody at the camera could see [param spot]: in the picture, and nothing solid
# between.
func _shows(spot: Vector3) -> bool:
	var eye: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye == null or not eye.is_position_in_frustum(spot):
		return false
	return _is_clear(eye.global_position, spot)


func _is_clear(eye: Vector3, spot: Vector3) -> bool:
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			eye, spot.lerp(eye, 0.03) + Vector3.UP * 0.15)
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()
