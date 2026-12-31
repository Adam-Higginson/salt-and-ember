class_name BayKingfisher
extends BayCreature
## A kingfisher on a jetty post. It dives for fish while it's left alone, and goes off low
## across the water, whistling, to another post when it isn't.

enum State { PERCHED, FLYING }

const SPEED: float = 8.0
const FISHING_SPEED: float = 6.5

var state: State = State.PERCHED

var _perches: Array[Vector3] = []
var _pool: Vector3
var _on: int = 0
var _route: Curve3D
var _gone: float = 0.0
var _dives_at: float = -1.0
var _next: float = 9.0


## [param perches] are where it may sit, the first its favourite. It fishes at [param pool],
## on the surface.
func settle(perches: Array[Vector3], pool: Vector3) -> void:
	_perches = perches
	_pool = pool
	position = perches[0]
	rotation.y = atan2(pool.x - position.x, pool.z - position.z)
	speak_with("res://assets/third_party/elevenlabs/woodland_bay/kingfisher.ogg", 45.0)
	_play(&"perch", 0.0)


func startle(from: Vector3) -> void:
	if state != State.PERCHED:
		return
	var best: int = _on
	for i: int in _perches.size():
		if i != _on and (best == _on \
				or _perches[i].distance_to(from) > _perches[best].distance_to(from)):
			best = i
	var away: Vector3 = _pool + (_pool - from).slide(Vector3.UP).normalized() * 5.0
	_say(_voice)
	_fly([_low(_perches[_on].lerp(away, 0.5)), _low(away),
			_low(_perches[best].lerp(away, 0.35))], best)


## A smooth way through [param points], for something that flies.
static func smooth(points: Array[Vector3]) -> Curve3D:
	var curve: Curve3D = Curve3D.new()
	for i: int in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -along, along)
	return curve


func _live(delta: float, at: Vector3, speed: float) -> void:
	if state == State.FLYING:
		_travel(delta)
		return
	_next -= delta
	if minds(at.distance_to(position), speed, nerve):
		startle(at)
	elif _next < 0.0:
		_next = _random.randf_range(12.0, 22.0)
		var out: Vector3 = (_pool - position).slide(Vector3.UP) * 0.7
		_fly([position + out + Vector3.UP * 1.3, _pool,
				_pool + out * 0.35 + Vector3.UP * 1.0,
				_perches[_on] - out * 0.1 + Vector3.UP * 0.7], _on)
		_dives_at = _route.get_closest_offset(_pool)


func _fly(through: Array[Vector3], to: int) -> void:
	var points: Array[Vector3] = [position]
	points.append_array(through)
	points.append(_perches[to])
	_route = smooth(points)
	_on = to
	_gone = 0.0
	_dives_at = -1.0
	state = State.FLYING
	_play(&"fly", 0.08)


func _travel(delta: float) -> void:
	var long: float = _route.get_baked_length()
	var was: float = _gone
	# It brakes to land.
	var pace: float = SPEED if _dives_at < 0.0 else FISHING_SPEED
	_gone += pace * delta * clampf((long - _gone) / 1.6, 0.25, 1.0)
	if _gone >= long - 0.02:
		position = _perches[_on]
		rotation = Vector3(0, atan2(_pool.x - position.x, _pool.z - position.z), 0)
		state = State.PERCHED
		_play(&"perch", 0.18)
		return
	position = _route.sample_baked(_gone)
	var way: Vector3 = _route.sample_baked(minf(_gone + 0.3, long)) - position
	_face(way, delta, 14.0)
	if _dives_at < 0.0:
		return
	if was < _dives_at and _gone >= _dives_at:
		WaterSplash.make(get_parent(), _pool, 0.4, true, false)
	var diving: bool = _gone > _dives_at - 1.7 and _gone < _dives_at
	_play(&"dive" if diving else &"fly", 0.12)


func _low(at: Vector3) -> Vector3:
	return Vector3(at.x, _pool.y + 0.6, at.z)
