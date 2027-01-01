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
	var from: Vector3 = global_position
	var goal: Vector3 = perches[to].origin
	var far: float = from.distance_to(goal)
	var drop: float = minf(far * dip, DROPS)
	var ground: Terrain3D = GroundSnap.terrain_in(get_tree())
	var through: Array[Vector3] = [from]
	# A point every few metres, each held clear of the hill.
	var steps: int = maxi(3, ceili(far / 4.0))
	for i: int in range(1, steps):
		var along: float = float(i) / steps
		var point: Vector3 = from.lerp(goal, along) + Vector3.DOWN * drop * sin(PI * along)
		if ground != null:
			point.y = maxf(point.y, GroundSnap.height_or_sea(ground, point.x, point.z) + CLEARS
					* minf(1.0, minf(along, 1.0 - along) * 4.0))
		through.append(point)
	through.append(goal - (goal - from).slide(Vector3.UP).normalized() * COMES_FROM
			+ Vector3.UP * COMES_DOWN)
	through.append(goal)
	_route = smooth(through)
	on = to
	_gone = 0.0
	_aloft = 0.0
	_pace = 0.0
	state = State.FLYING
	_on_leaving()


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
	elif keeps_near != Vector2.ZERO:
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
