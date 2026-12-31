class_name BayCrab
extends BayCreature
## A hermit crab pottering about the sand. It shuts itself in its shell when you come near,
## then peeps out to see whether you have gone.

enum State { WALKING, RESTING, HIDING, PEEPING }

## Its feet press into the sand.
const SUNK: float = 0.02
const PACE: float = 0.32

var state: State = State.RESTING

var _beat: Array[Vector3] = []
var _ground: Callable
var _to: Vector3
var _time: float = 0.0


## It wanders between the places of [param beat]. [param ground] gives a place's height.
func settle(beat: Array[Vector3], ground: Callable) -> void:
	_beat = beat
	_ground = ground
	position = beat[0]
	_to = position
	rotation.y = _random.randf() * TAU
	_time = _random.randf_range(0.5, 3.0)
	speak_with("res://assets/third_party/elevenlabs/woodland_bay/crab.ogg", 9.0, -4.0)
	_play(&"idle", 0.0)


func startle(_from: Vector3) -> void:
	if state == State.WALKING or state == State.RESTING:
		_say(_voice)
	if state != State.HIDING:
		_play(&"hide", 0.08)
	state = State.HIDING
	_time = _random.randf_range(2.2, 3.6)


func _live(delta: float, at: Vector3, speed: float) -> void:
	_time -= delta
	if minds(at.distance_to(position), speed, nerve):
		startle(at)
		return
	match state:
		State.HIDING:
			if _time < 0.0:
				state = State.PEEPING
				_time = _clips.get_animation(&"peek").length
				_play(&"peek", 0.05)
		State.PEEPING:
			if _time < 0.0:
				_rest(1.0)
		State.RESTING:
			if _time < 0.0:
				_to = _beat[_random.randi() % _beat.size()]
				state = State.WALKING
				_play(&"walk", 0.15)
		State.WALKING:
			var way: Vector3 = (_to - position).slide(Vector3.UP)
			if way.length() < 0.1:
				_rest(_random.randf_range(1.5, 5.0))
				return
			_face(way, delta, 3.0)
			position += global_basis.z.normalized() * PACE * delta
			position.y = _ground.call(position) - SUNK


func _rest(seconds: float) -> void:
	state = State.RESTING
	_time = seconds
	_play(&"idle", 0.2)
