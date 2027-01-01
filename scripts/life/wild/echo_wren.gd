class_name EchoWren
extends PerchingBird
## A tiny bird that can't leave a tune alone (#1238). It practises whatever tune is played near
## it: the start of it at first, then all of it with a note wrong, then right, and it knows
## which each time. It only ever gets better in front of you, so the day it gets it is yours.
##
## Give it its [member tunes]. What it has learnt is kept by the [Tune].

## It has sung [param tune] right, to you, for the first time.
signal learnt(tune: Tune)
## It has finished a try at [param version] of [param tune].
signal sang(tune: Tune, version: int)

enum Mood { IDLE, LISTENING, SINGING, KNOWING }

## How near you must be for a try to count as heard, and for it to sing it right, in metres.
const HEARD: float = 24.0
const TRUSTS: float = 9.0
## Slower than this is keeping still, in metres a second.
const STILL: float = 0.3
## It comes a perch nearer, but never this near.
const ARMS_LENGTH: float = 2.0
## How much sooner it tries again with you sitting quietly by.
const KEEN: float = 0.4
## Its recorded note is an F and its crack lower still: these bring them to the A the bell is in.
const IN_KEY: float = 1.244
const CRACK_IN_KEY: float = 1.6
const NOTE_OPENS: float = 0.05

## What it knows of, in the order it takes them up.
@export var tunes: Array[Tune] = []
## Seconds between tries, least and most.
@export var practises: Vector2 = Vector2(30.0, 60.0)

var mood: Mood = Mood.IDLE

var _wait: float = 0.0
var _time: float = 0.0
var _tune: Tune = null
var _version: int = 0
var _pitches: PackedFloat32Array = []
var _next: int = 0
var _still: float = 0.0
var _flutter_at: float = 0.0

@onready var _note: WildVoice = $Note
@onready var _crack: WildVoice = $Crack
@onready var _chirp: WildVoice = $Chirp
@onready var _tick: WildVoice = $Tick
@onready var _flutter: WildVoice = $Flutter


func _ready() -> void:
	super()
	add_to_group(Tune.MIMICS)
	_wait = _random.randf_range(4.0, practises.x)


## A tune has been played where it could hear it ([method Tune.sound]).
func hear_tune(tune: Tune) -> void:
	if not tune in tunes or not is_up:
		return
	tune.study()
	if mood == Mood.IDLE and state == State.PERCHED:
		mood = Mood.LISTENING
		_time = 0.0
		_play(&"listen", 0.1)
		_wait = minf(_wait, 6.0)


func startle(from: Vector3) -> void:
	if state != State.PERCHED or not is_up:
		return
	# It had sung it, and you had heard it, however the moment ended.
	var was_over: bool = mood == Mood.KNOWING
	mood = Mood.IDLE
	if was_over:
		_learn(from.distance_to(global_position))
	_note.cut_off()
	_tick.call_out()
	_wait = maxf(_wait, 8.0)
	fly_to(best_perch(from, 7.0, 20.0))


## Has a try now, at the best it could do with somebody [param near] metres off who has kept
## still for [param still] seconds.
func practise(near: float, still: float) -> void:
	_tune = _pick()
	if _tune == null:
		return
	var best: int = mini(_tune.learnt() + 1, _tune.ready_for())
	# It wants to be listened to before it will get it right.
	if best == Tune.WHOLE and (near > TRUSTS or still < 1.0):
		best = Tune.WRONG
	_version = maxi(best, Tune.START)
	_pitches = _tune.sung(_version)
	_next = 0
	_time = 0.0
	mood = Mood.SINGING


# A tune has to keep time.
func _idles() -> bool:
	return super() and mood == Mood.IDLE


func _think(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	visible = is_up
	if not is_up:
		mood = Mood.IDLE
		return
	if state == State.FLYING:
		_flutter_at -= delta
		if _flutter_at <= 0.0:
			_flutter_at = 1.1
			_flutter.call_out()
		return
	_still = _still + delta if speed < STILL else 0.0
	_time += delta
	var away: float = at.distance_to(global_position)
	match mood:
		Mood.IDLE:
			_wait -= delta
			if _wait <= 0.0:
				practise(away, _still)
			elif _chirp.is_due(delta):
				_chirp.call_out()
		Mood.LISTENING:
			if _time > 3.0:
				mood = Mood.IDLE
		Mood.SINGING:
			_sing()
		Mood.KNOWING:
			if _time > 2.6:
				_finish(at, away)


func _live(delta: float, at: Vector3, speed: float) -> void:
	if state != State.PERCHED or not is_up:
		return
	var away: float = at.distance_to(global_position)
	look_at_this(at + Vector3.UP * 1.2,
			away < TRUSTS and mood == Mood.IDLE and _wait < practises.x * 0.3)
	if minds(away, speed, nerve):
		startle(at)
	elif _clips == null or not _clips.is_playing():
		_play(&"perch", 0.15)
	_face(-perches[on].basis.z, delta, 6.0)


func _on_leaving() -> void:
	look_at_this(Vector3.ZERO, false)
	_flutter_at = 0.0


func _sing() -> void:
	if _next < _pitches.size():
		if _time < 0.0 or (_next > 0 and _time < _tune.gap_after(_next - 1)):
			return
		var is_slip: bool = _version == Tune.WRONG and _next == _tune.slips_on
		var is_last: bool = _version == Tune.WHOLE and _next == _pitches.size() - 1
		(_crack if is_slip else _note).call_out(NOTE_OPENS,
				_pitches[_next] * (CRACK_IN_KEY if is_slip else IN_KEY))
		_restart(&"last" if is_last else &"note")
		_next += 1
		_time = 0.0
	elif _time > (1.3 if _version == Tune.WHOLE else 0.7):
		mood = Mood.KNOWING
		_time = 0.0
		_restart(&"proud" if _version == Tune.WHOLE else &"wrong")


# It is over, and it has shaken itself out.
func _finish(at: Vector3, away: float) -> void:
	mood = Mood.IDLE
	_wait = _random.randf_range(practises.x, practises.y)
	# Somebody keeping it company hears more of it.
	if away < TRUSTS and _still > 3.0:
		_wait *= KEEN
	_learn(away)
	if away < TRUSTS and _still > 3.0:
		_come_nearer(at, away)


func _learn(away: float) -> void:
	sang.emit(_tune, _version)
	if away <= HEARD and _tune.perform(_version):
		learnt.emit(_tune)


func _come_nearer(at: Vector3, away: float) -> void:
	var best: int = on
	var nearest: float = away - 0.5
	for i: int in perches.size():
		var far: float = perches[i].origin.distance_to(at)
		if far > ARMS_LENGTH and far < nearest:
			nearest = far
			best = i
	fly_to(best)


# The one it is part way through first, and after that whichever it knows, by turns.
func _pick() -> Tune:
	for tune: Tune in tunes:
		if tune.learnt() < Tune.WHOLE and (tune == tunes[0] or tune.ready_for() > Tune.START):
			return tune
	return tunes[_random.randi() % tunes.size()] if not tunes.is_empty() else null


func _restart(clip: StringName) -> void:
	if _clips != null:
		_clips.stop(true)
		_clips.play(clip, 0.05)
