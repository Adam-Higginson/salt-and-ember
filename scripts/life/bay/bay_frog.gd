class_name BayFrog
extends BayCreature
## A frog on its stone. It croaks to itself, leaps into the water with a plop when you come
## near, and climbs back out when you have gone.

enum State { SITTING, LEAPING, UNDER, CLIMBING }

const LEAP_SECONDS: float = 0.62

var state: State = State.SITTING

var _stone: Vector3
var _water: Vector3
var _time: float = 0.0
var _next: float = 4.0
var _plop: OptionalSound3D
var _calls: Array[OptionalSound3D] = []


## Sits it at [param stone]; it leaps to [param water], at the surface.
func settle(stone: Vector3, water: Vector3) -> void:
	_stone = stone
	_water = water
	position = stone
	rotation.y = atan2(water.x - stone.x, water.z - stone.z)
	_calls = [speak_with("res://assets/third_party/elevenlabs/woodland_bay/frog_1.ogg", 26.0, -5.0),
		speak_with("res://assets/third_party/elevenlabs/woodland_bay/frog_2.ogg", 26.0, -5.0)]
	_plop = speak_with("res://assets/third_party/elevenlabs/woodland_bay/plop.ogg", 26.0)
	_play(&"sit", 0.0)


func startle(_from: Vector3) -> void:
	if state == State.SITTING:
		_go(State.LEAPING)
		_play(&"leap", 0.05, 1.1)


func _live(delta: float, at: Vector3, speed: float) -> void:
	_time += delta
	match state:
		State.SITTING:
			if minds(at.distance_to(position), speed, nerve):
				startle(at)
			elif _time > _next:
				_go(State.SITTING)
				_next = _random.randf_range(5.0, 12.0)
				_play(&"croak", 0.1)
				_say(_calls[_random.randi() % _calls.size()])
			elif not _clips.is_playing():
				_play(&"sit", 0.2)
		State.LEAPING:
			position = arc(_stone, _water, 0.55, minf(_time / LEAP_SECONDS, 1.0))
			if _time > LEAP_SECONDS:
				_go(State.UNDER)
				hide()
				_say(_plop)
				WaterSplash.make(get_parent(), _water, 0.42, true, false)
		State.UNDER:
			if at.distance_to(_stone) < nerve * 1.8:
				_time = 0.0
			elif _time > 5.0:
				_go(State.CLIMBING)
				show()
				_play(&"leap", 0.0, 1.1)
				WaterSplash.make(get_parent(), _water, 0.3, false)
		State.CLIMBING:
			position = arc(_water, _stone, 0.35, minf(_time / LEAP_SECONDS, 1.0))
			_face(_stone - _water, delta, 20.0)
			if _time > LEAP_SECONDS:
				_go(State.SITTING)
				_play(&"sit", 0.15)


func _go(to: State) -> void:
	state = to
	_time = 0.0
