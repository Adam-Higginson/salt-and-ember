class_name WalkingAnimal
extends WildAnimal
## An animal that goes about on its feet (#1239): along a way it is given, over whatever ground is
## there, turning as something with legs does and keeping out of everybody's way.
##
## It has no map. Whoever sends it somewhere gives it the way ([method walk_via]), by hand or
## from [Walkways]. What it does when it gets there, or when a clip it is playing ends, is handed
## over with it, so a kind can write its day as one thing after another.
##
## While nobody can see it, it still gets where it was going, on time and for next to nothing:
## it slides along the way with its clips held, and finds its feet again when somebody looks.

## It has come to the end of its way, or its hop.
signal arrived

const GROUP: StringName = &"walking_animals"
## Nearer a point of its way than this, it makes for the next, in metres.
const THERE: float = 0.06
## How fast its feet find a new height, in metres a second.
const RISES: float = 3.0
## Turned further from its way than this, it turns on the spot first, in degrees.
const TURNS_FIRST: float = 70.0
## How high off the ground it looks for something solid in its way, in metres.
const KNEE: float = 0.15
## How long a hop takes without the art, in seconds.
const HOP: float = 0.9

@export_group("Walking")
## The speeds its three gaits are drawn at, in metres a second. Between them the clip is played
## faster or slower, so that its feet hold the ground.
@export var pace: float = 0.25
@export var hurry_pace: float = 0.9
@export var bolt_pace: float = 1.6
@export var turn_degrees: float = 300.0
## How much room it leaves round itself, in metres.
@export var room: float = 0.25
## How much of a slope its body takes on, for something long, and how long it is, in metres.
@export_range(0.0, 1.0) var tilts: float = 0.0
@export var length: float = 0.4

@export_group("Clips")
@export var stands: StringName = &"stand"
@export var strolls: StringName = &"walk"
@export var hurries: StringName = &"hurry"
@export var bolts: StringName = &"scatter"
@export var hops: StringName = &"hop"
## When in its hop it leaves the ground, and when it is down again, as shares of the clip.
@export var hop_air: Vector2 = Vector2(0.34, 0.8)

## How fast it is going, or will, in metres a second.
var going: float = 0.25

var _route: PackedVector3Array = []
var _leg: int = 0
var _ends_facing: Vector3 = Vector3.ZERO
var _is_turning: bool = false
var _then: Callable = Callable()
var _busy: float = -1.0
var _hop_from: Vector3
var _hop_to: Vector3
var _hop_length: float = 0.0
var _hopped: float = -1.0
var _slid: bool = true


func _ready() -> void:
	super()
	add_to_group(GROUP)
	going = pace


## Sets off through [param points], in the world, to end facing [param facing] (the way it
## arrived, if it's zero), at [param speed], or a walk. Does [param then] when it is there.
func walk_via(points: PackedVector3Array, facing: Vector3 = Vector3.ZERO, speed: float = 0.0,
		then: Callable = Callable()) -> void:
	_stop_short()
	_route = points
	_ends_facing = facing
	# With nowhere to go it still turns, and still gets there.
	_is_turning = true
	going = speed if speed > 0.0 else pace
	_then = then


## Stays where it is and does nothing more.
func halt() -> void:
	_stop_short()
	_play(stands)


## Plays [param clip] where it is for [param seconds] (once through, if it's 0), then does
## [param then].
func act(clip: StringName, seconds: float = 0.0, then: Callable = Callable()) -> void:
	_stop_short()
	_play(clip, 0.25)
	_busy = seconds if seconds > 0.0 else long(clip)
	_then = then


## Hops to [param place], in the world, and then does [param then].
func hop_to(place: Vector3, then: Callable = Callable()) -> void:
	_stop_short()
	_hop_from = global_position
	_hop_to = place
	_hopped = 0.0
	_hop_length = long(hops, HOP)
	_then = then
	_play(hops, 0.1)


## Is at [param place] at once, with its clip [param clip]: for a loaded voyage or a sleep, and
## never in sight.
func stand_at(place: Transform3D, clip: StringName = &"") -> void:
	_stop_short()
	global_position = place.origin
	rotation = Vector3(0.0, atan2(place.basis.z.x, place.basis.z.z), 0.0)
	_slid = false
	_play(clip if clip != &"" else stands, 0.0)
	reset_physics_interpolation()


func is_walking() -> bool:
	return _leg < _route.size() or _is_turning


func is_hopping() -> bool:
	return _hopped >= 0.0


## Runs from [param from], about [param metres], to somewhere it can get to. Returns whether there
## was anywhere.
func bolt(from: Vector3, metres: float, then: Callable = Callable()) -> bool:
	var away: Vector3 = global_position - from
	away.y = 0.0
	away = Vector3.BACK.rotated(Vector3.UP, _random.randf() * TAU) if away.length() < 0.01 \
			else away.normalized()
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var to: Vector3 = global_position \
				+ away.rotated(Vector3.UP, turn + _random.randf_range(-0.2, 0.2)) * metres
		if can_walk_to(to):
			walk_via(PackedVector3Array([to]), Vector3.ZERO, bolt_pace, then)
			return true
	return false


## Whether nothing solid, no drop and no bank is in a straight line from it to [param to].
func can_walk_to(to: Vector3) -> bool:
	return can_walk_between(global_position, to)


## The same, from [param here].
func can_walk_between(here: Vector3, to: Vector3) -> bool:
	to.y = here.y
	var steps: int = maxi(ceili(here.distance_to(to) / 0.5), 1)
	var was: float = here.y
	for i: int in range(1, steps + 1):
		var spot: Vector3 = here.lerp(to, float(i) / steps)
		spot.y = was
		var height: float = Footing.under(self, spot)
		if absf(height - was) > 0.3:
			return false
		was = height
	var up: Vector3 = Vector3.UP * KNEE
	to.y = was
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(here + up, to + up)).is_empty()


## How long [param clip] is, in seconds, or [param without] the art.
func long(clip: StringName, without: float = 1.0) -> float:
	return _clips.get_animation(clip).length \
			if _clips != null and _clips.has_animation(clip) else without


func _idles() -> bool:
	return not is_walking() and not is_hopping()


func _think(delta: float, _at: Vector3, _speed: float) -> void:
	if _busy >= 0.0:
		_busy -= delta
		if _busy < 0.0:
			_done()
	if is_resting():
		_slid = true
		if is_hopping():
			global_position = _hop_to
			_hopped = -1.0
			_done()
		elif is_walking():
			_slide(delta)


func _live(delta: float, at: Vector3, _speed: float) -> void:
	if _slid:
		_slid = false
		if is_walking():
			global_position.y = _height()
	if is_hopping():
		_hop(delta)
	elif is_walking():
		_walk(delta, at)


# Unseen: along the way at its own speed, as the crow flies between the points.
func _slide(delta: float) -> void:
	var far: float = going * delta
	while _leg < _route.size():
		var gap: float = global_position.distance_to(_route[_leg])
		if gap > far:
			_face(_route[_leg] - global_position, INF)
			global_position = global_position.move_toward(_route[_leg], far)
			return
		global_position = _route[_leg]
		far -= gap
		_leg += 1
	if _ends_facing != Vector3.ZERO:
		_face(_ends_facing, INF)
	_arrive()


func _walk(delta: float, at: Vector3) -> void:
	var way: Vector3 = _ends_facing
	if _leg < _route.size():
		way = _route[_leg] - global_position
		way.y = 0.0
		if way.length() <= maxf(THERE, going * delta):
			_leg += 1
			return
	if way == Vector3.ZERO:
		_arrive()
		return
	var turn: float = wrapf(atan2(way.x, way.z) - rotation.y, -PI, PI)
	var most: float = deg_to_rad(turn_degrees) * delta
	rotation.y += clampf(turn, -most, most)
	if _leg >= _route.size():
		_step_out(pace)
		if absf(turn) <= most:
			_arrive()
		return
	_step_out(going)
	var on: float = 1.0 - smoothstep(0.35, deg_to_rad(TURNS_FIRST), absf(turn))
	var step: Vector3 = way.limit_length(going * delta * on)
	global_position += step + _room_from_others(at) * delta * on
	_find_feet(delta, way)


# The gait for [param speed], played as fast as its feet need.
func _step_out(speed: float) -> void:
	var clip: StringName = strolls
	var drawn: float = pace
	if speed > (pace + hurry_pace) * 0.5:
		clip = hurries
		drawn = hurry_pace
	if speed > (hurry_pace + bolt_pace) * 0.5:
		clip = bolts
		drawn = bolt_pace
	_play(clip, 0.12)
	if _clips != null:
		_clips.speed_scale = clampf(speed / drawn, 0.5, 1.7)


# A sidestep round anybody close ahead, in metres a second.
func _room_from_others(at: Vector3) -> Vector3:
	var push: Vector3 = _push_from(at, room + 0.3)
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: WalkingAnimal = node as WalkingAnimal
		if other != self and other != null and other.is_present():
			push += _push_from(other.global_position, room + other.room)
	return push.limit_length(going * 0.8)


func _push_from(where: Vector3, wanted: float) -> Vector3:
	var gap: Vector3 = global_position - where
	if absf(gap.y) > 1.0:
		return Vector3.ZERO
	gap.y = 0.0
	var away: float = gap.length()
	if away >= wanted or away < 0.001:
		return Vector3.ZERO
	# Round it rather than back from it.
	var side: Vector3 = basis.x * (1.0 if gap.dot(basis.x) >= 0.0 else -1.0)
	return (gap / away * 0.4 + side) * going * (1.0 - away / wanted) * 1.5


func _find_feet(delta: float, way: Vector3) -> void:
	global_position.y = move_toward(global_position.y, _height(way), RISES * delta)
	if tilts <= 0.0:
		return
	var half: Vector3 = basis.z.slide(Vector3.UP).normalized() * length * 0.5
	var ahead: float = Footing.under(self, global_position + half)
	var behind: float = Footing.under(self, global_position - half)
	var lean: float = -atan2(ahead - behind, length) * tilts
	rotation.x = lerp_angle(rotation.x, lean, 1.0 - exp(-6.0 * delta))


func _height(way: Vector3 = Vector3.ZERO) -> float:
	var spot: Vector3 = global_position
	spot.y = Footing.under(self, spot)
	return spot.y + Footing.stones(self, spot, way)


func _hop(delta: float) -> void:
	_hopped += delta / _hop_length
	var way: Vector3 = _hop_to - _hop_from
	_face(way, delta, 14.0)
	var along: float = clampf((_hopped - hop_air.x) / (hop_air.y - hop_air.x), 0.0, 1.0)
	global_position = arc(_hop_from, _hop_to, maxf(0.06, absf(way.y) * 0.5), along)
	if _hopped >= 1.0:
		_hopped = -1.0
		_done()
		arrived.emit()


func _arrive() -> void:
	_route = []
	_leg = 0
	_is_turning = false
	_play(stands, 0.2)
	_done()
	arrived.emit()


func _done() -> void:
	var then: Callable = _then
	_then = Callable()
	if then.is_valid():
		then.call()


func _stop_short() -> void:
	_route = []
	_leg = 0
	_is_turning = false
	_busy = -1.0
	_hopped = -1.0
	_then = Callable()


func _play(clip: StringName, blend: float = 0.16, pace_of: float = 1.0) -> void:
	if _clips != null and not (clip in [strolls, hurries, bolts]):
		_clips.speed_scale = 1.0
	super(clip, blend, pace_of)
