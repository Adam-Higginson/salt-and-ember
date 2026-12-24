class_name DrinkSounds
extends Node
## What drinking from the flask sounds like (#950): the leather in your hand,
## the cork, the drink tipping, two gulps and a swallow, the warmth spreading,
## the cork going home and a contented breath.
##
## It only listens: the [Eater] says when it begins and ends, and each sound
## waits for its moment. Breaking it off fades out whatever is sounding, and
## nothing more plays.
##
## The recordings are in the private art library. Without them it's silent.

enum Cue {
	## The flask lifted: leather in the hand.
	LIFT,
	## The cork coming out.
	CORK_OUT,
	## The drink tipping towards you.
	SLOSH,
	GULP,
	## The last, deeper swallow.
	SWALLOW,
	## The warmth spreading as the hearts come back.
	WARMTH,
	## The cork going back in.
	CORK_HOME,
	## The breath afterwards, wordless. It suits either twin.
	SIGH,
}

## The recordings for each cue. The paths are written out in full so that
## [ExportList] finds them.
const RECORDINGS: Dictionary[Cue, Array] = {
	Cue.LIFT: [
		"res://assets/third_party/elevenlabs/flask/lift_1.wav",
		"res://assets/third_party/elevenlabs/flask/lift_2.wav",
	],
	Cue.CORK_OUT: [
		"res://assets/third_party/elevenlabs/flask/cork_out_1.wav",
		"res://assets/third_party/elevenlabs/flask/cork_out_2.wav",
	],
	Cue.SLOSH: [
		"res://assets/third_party/elevenlabs/flask/slosh_1.wav",
		"res://assets/third_party/elevenlabs/flask/slosh_2.wav",
	],
	Cue.GULP: [
		"res://assets/third_party/elevenlabs/flask/gulp_1.wav",
		"res://assets/third_party/elevenlabs/flask/gulp_2.wav",
		"res://assets/third_party/elevenlabs/flask/gulp_3.wav",
		"res://assets/third_party/elevenlabs/flask/gulp_4.wav",
	],
	Cue.SWALLOW: [
		"res://assets/third_party/elevenlabs/flask/swallow_1.wav",
		"res://assets/third_party/elevenlabs/flask/swallow_2.wav",
	],
	Cue.WARMTH: [
		"res://assets/third_party/elevenlabs/flask/warmth_1.wav",
		"res://assets/third_party/elevenlabs/flask/warmth_2.wav",
	],
	Cue.CORK_HOME: [
		"res://assets/third_party/elevenlabs/flask/cork_home_1.wav",
		"res://assets/third_party/elevenlabs/flask/cork_home_2.wav",
	],
	Cue.SIGH: [
		"res://assets/third_party/elevenlabs/flask/sigh_1.wav",
		"res://assets/third_party/elevenlabs/flask/sigh_2.wav",
		"res://assets/third_party/elevenlabs/flask/sigh_3.wav",
	],
}
## Heard only from a flask, which has a cork.
const CORKS: Array[Cue] = [Cue.CORK_OUT, Cue.CORK_HOME]
## Heard only with something you drink.
const RUNNY: Array[Cue] = [Cue.SLOSH, Cue.GULP]
## An [Eater] that ends this much before its time was broken off, even if the
## hearts had already come back.
const EARLY: float = 0.1

@export_group("When, in seconds from the lift")
@export var lift_at: float = 0.0
## The squeak starts here. The pop itself comes 0.08 later.
@export var cork_out_at: float = 0.14
@export var slosh_at: float = 0.33
@export var gulps_at: Array[float] = [0.5, 0.72]
## A catch in the throat starts here. The swallow itself comes 0.14 later.
@export var swallow_at: float = 0.92
## With [member Eater.heal_at], so it lands as the hearts do.
@export var warmth_at: float = 1.0
## The cork seats 0.08 after this.
@export var cork_home_at: float = 1.24
@export var sigh_at: float = 1.32

@export_group("How")
## Louder or quieter altogether. The recordings are already balanced.
@export_range(-24.0, 12.0, 0.5) var volume_db: float = 0.0
## The warmth against the rest: under the hearts' own sound as they refill.
@export_range(-24.0, 12.0, 0.5) var warmth_db: float = -6.0
## How far a recording's pitch may wander each time, as a ratio (1 is not at all).
@export_range(1.0, 1.2, 0.01) var pitch_wander: float = 1.04
## How quickly it dies away when it's broken off, in seconds.
@export var hush_seconds: float = 0.07

var _voices: Dictionary[Cue, AudioStreamPlayer] = {}
var _played: Dictionary[Cue, int] = {}
## What's still to come, soonest first: the moments and, beside them, the cues.
var _times: Array[float] = []
var _cues: Array[Cue] = []
var _gone: float = 0.0
var _fade: Tween = null

@onready var _player: Player3D = get_parent() as Player3D
@onready var _eater: Eater = $"../Eater"
@onready var _duellist: Duellist = $"../Duellist"


func _ready() -> void:
	for cue: Cue in RECORDINGS:
		_voices[cue] = _voice_for(cue)
	_eater.began.connect(_on_began)
	_eater.ended.connect(_on_ended)
	# The breath outlasts the drink, so these can still cut it short.
	_duellist.hurt.connect(hush.unbind(1))
	_player.dodged.connect(hush.unbind(1))
	_player.jumped.connect(hush)


func _physics_process(delta: float) -> void:
	if _times.is_empty():
		return
	_gone = _eater.progress() * _eater.seconds if _eater.is_eating() else _gone + delta
	while not _times.is_empty() and _times[0] <= _gone:
		var cue: Cue = _cues[0]
		_times.remove_at(0)
		_cues.remove_at(0)
		_play(cue)


## Fades out what's sounding and drops what was still to come.
func hush() -> void:
	_times.clear()
	_cues.clear()
	if _fade != null and _fade.is_running():
		return
	var sounding: Array[AudioStreamPlayer] = []
	for cue: Cue in _voices:
		if _voices[cue].playing:
			sounding.append(_voices[cue])
	if sounding.is_empty():
		return
	_fade = create_tween().set_parallel()
	for voice: AudioStreamPlayer in sounding:
		_fade.tween_property(voice, "volume_db", volume_db - 50.0, hush_seconds)
		_fade.tween_callback(voice.stop).set_delay(hush_seconds)


## How many times the sound for [param cue] has come round, recordings or not.
func times_played(cue: Cue) -> int:
	return _played.get(cue, 0)


## Whether anything is still to come.
func is_waiting() -> bool:
	return not _times.is_empty()


func _on_began(food: ItemInstance) -> void:
	if _fade != null:
		_fade.kill()
	for cue: Cue in _voices:
		_voices[cue].stop()
		_voices[cue].volume_db = _level_of(cue)
	_times.clear()
	_cues.clear()
	_gone = 0.0
	var corked: bool = _player.toolbar.top().item.vessel_shape == Item.VesselShape.FLASK
	var runny: bool = food.item.liquid
	_expect(lift_at, Cue.LIFT, corked, runny)
	_expect(cork_out_at, Cue.CORK_OUT, corked, runny)
	_expect(slosh_at, Cue.SLOSH, corked, runny)
	for at: float in gulps_at:
		_expect(at, Cue.GULP, corked, runny)
	_expect(swallow_at, Cue.SWALLOW, corked, runny)
	_expect(warmth_at, Cue.WARMTH, corked, runny)
	_expect(cork_home_at, Cue.CORK_HOME, corked, runny)
	_expect(sigh_at, Cue.SIGH, corked, runny)


# Keeps them in order, whatever order the times are set to in the editor.
func _expect(at: float, cue: Cue, corked: bool, runny: bool) -> void:
	if cue in CORKS and not corked or cue in RUNNY and not runny:
		return
	var place: int = _times.bsearch(at, false)
	_times.insert(place, at)
	_cues.insert(place, cue)


func _on_ended(finished: bool) -> void:
	if not finished or _gone < _eater.seconds - EARLY:
		hush()


func _play(cue: Cue) -> void:
	_played[cue] = times_played(cue) + 1
	if _voices[cue].stream != null:
		_voices[cue].play()


func _level_of(cue: Cue) -> float:
	return volume_db + (warmth_db if cue == Cue.WARMTH else 0.0)


func _voice_for(cue: Cue) -> AudioStreamPlayer:
	var pool: AudioStreamRandomizer = AudioStreamRandomizer.new()
	pool.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	# The warmth is a chord, in tune with the kitchen's chime.
	pool.random_pitch = 1.0 if cue == Cue.WARMTH else pitch_wander
	for path: String in RECORDINGS[cue]:
		if ResourceLoader.exists(path):
			pool.add_stream(-1, load(path) as AudioStream)
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.name = str(Cue.find_key(cue)).to_pascal_case()
	voice.stream = pool if pool.streams_count > 0 else null
	voice.volume_db = _level_of(cue)
	voice.max_polyphony = 2
	add_child(voice)
	return voice
