class_name DrinkSounds
extends Node
## What drinking from the flask sounds like (#950): the leather in your hand,
## the cork, the drink tipping, two gulps and a swallow, the warmth spreading,
## a contented breath, and the knife back in your hand.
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
	## The breath afterwards, wordless. It suits either twin.
	SIGH,
	## The flask put away at the hip.
	STOW,
	## The knife back in the hand: you can fight again.
	READY,
	## The cork pushed back in, when you're made to stop.
	RECORK,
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
	Cue.SIGH: [
		"res://assets/third_party/elevenlabs/flask/sigh_1.wav",
		"res://assets/third_party/elevenlabs/flask/sigh_2.wav",
		"res://assets/third_party/elevenlabs/flask/sigh_3.wav",
	],
	Cue.STOW: [
		"res://assets/third_party/elevenlabs/flask/lift_1.wav",
		"res://assets/third_party/elevenlabs/flask/lift_2.wav",
	],
	Cue.READY: [
		"res://assets/audio/combat/drawKnife1.ogg",
		"res://assets/audio/combat/drawKnife2.ogg",
		"res://assets/audio/combat/drawKnife3.ogg",
	],
	Cue.RECORK: [
		"res://assets/third_party/elevenlabs/flask/cork_home_1.wav",
		"res://assets/third_party/elevenlabs/flask/cork_home_2.wav",
	],
}
## Heard only from a flask, which has a cork.
const CORKS: Array[Cue] = [Cue.CORK_OUT, Cue.RECORK]
## Heard only with something you drink.
const RUNNY: Array[Cue] = [Cue.SLOSH, Cue.GULP]
## An [Eater] that ends this much before its time was broken off, even if the
## hearts had already come back.
const EARLY: float = 0.1

@export_group("When, in seconds from the lift")
@export var lift_at: float = 0.0
## The squeak starts here. The pop itself comes 0.08 later, at [member Eater.cork_at].
@export var cork_out_at: float = 0.18
@export var slosh_at: float = 0.4
## Each is loudest 0.05 later, as the flask tips furthest.
@export var gulps_at: Array[float] = [0.64, 0.84]
## A catch in the throat starts here. The swallow itself comes 0.14 later.
@export var swallow_at: float = 0.92
## With [member Eater.heal_at], so it lands as the hearts do.
@export var warmth_at: float = 1.0
@export var sigh_at: float = 1.28
@export var stow_at: float = 1.36
## Just after [member Eater.seconds], when the knife is back.
@export var ready_at: float = 1.48
## How long after you're made to stop: its knock then lands as the hand gets there.
@export var recork_after: float = 0.02

@export_group("How")
## Louder or quieter altogether. The recordings are already balanced.
@export_range(-24.0, 12.0, 0.5) var volume_db: float = 3.0
## The warmth against the rest: under the hearts' own sound as they refill.
@export_range(-24.0, 12.0, 0.5) var warmth_db: float = -8.0
## The last swallow against the rest: it falls as the hearts refill.
@export_range(-24.0, 12.0, 0.5) var swallow_db: float = -3.0
## The breath against the rest, so it doesn't cover the knife.
@export_range(-24.0, 12.0, 0.5) var sigh_db: float = -3.0
## The knife coming back, a quiet recording that has to be noticed.
@export_range(-24.0, 12.0, 0.5) var ready_db: float = 3.0
## How much the racing heart is hushed while you drink, so the cork is heard over it.
@export_range(-24.0, 0.0, 0.5) var heartbeat_dip: float = -10.0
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
var _is_corked: bool = false
var _heart_db: float = 0.0
var _dip: Tween = null

@onready var _player: Player3D = get_parent() as Player3D
@onready var _eater: Eater = $"../Eater"
@onready var _duellist: Duellist = $"../Duellist"
@onready var _heartbeat: AudioStreamPlayer = \
		get_node_or_null(^"../DuelSounds/Heartbeat") as AudioStreamPlayer


func _ready() -> void:
	for cue: Cue in RECORDINGS:
		_voices[cue] = _voice_for(cue)
	if _heartbeat != null:
		_heart_db = _heartbeat.volume_db
	_eater.began.connect(_on_began)
	_eater.ended.connect(_on_ended)
	# The breath outlasts the drink, so these can still cut it short.
	_duellist.hurt.connect(hush.unbind(1))
	_player.dodged.connect(_cut_short.unbind(1))
	_player.jumped.connect(_cut_short)


func _physics_process(delta: float) -> void:
	# Kept up to the very end, or a finished drink would look like one broken off.
	if _eater.is_eating():
		_gone = _eater.progress() * _eater.seconds
	if _times.is_empty():
		return
	if not _eater.is_eating():
		_gone += delta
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
	_dip_the_heart(heartbeat_dip)
	var corked: bool = _player.toolbar.top().item.vessel_shape == Item.VesselShape.FLASK
	_is_corked = corked
	var runny: bool = food.item.liquid
	_expect(lift_at, Cue.LIFT, corked, runny)
	_expect(cork_out_at, Cue.CORK_OUT, corked, runny)
	_expect(slosh_at, Cue.SLOSH, corked, runny)
	for at: float in gulps_at:
		_expect(at, Cue.GULP, corked, runny)
	_expect(swallow_at, Cue.SWALLOW, corked, runny)
	_expect(warmth_at, Cue.WARMTH, corked, runny)
	_expect(sigh_at, Cue.SIGH, corked, runny)
	_expect(stow_at, Cue.STOW, corked, runny)
	_expect(ready_at, Cue.READY, corked, runny)


# Keeps them in order, whatever order the times are set to in the editor.
func _expect(at: float, cue: Cue, corked: bool, runny: bool) -> void:
	if cue in CORKS and not corked or cue in RUNNY and not runny:
		return
	var place: int = _times.bsearch(at, false)
	_times.insert(place, at)
	_cues.insert(place, cue)


func _on_ended(finished: bool) -> void:
	_dip_the_heart(0.0)
	if finished and _gone >= _eater.seconds - EARLY:
		return
	hush()
	if _gone >= _eater.cork_at and _gone < _eater.pocket_at:
		_expect(_gone + recork_after, Cue.RECORK, _is_corked, true)


# Moving off cuts the breath short, but not the cork going back in.
func _cut_short() -> void:
	if Cue.RECORK not in _cues:
		hush()


func _dip_the_heart(by: float) -> void:
	if _heartbeat == null:
		return
	if _dip != null:
		_dip.kill()
	_dip = create_tween()
	_dip.tween_property(_heartbeat, "volume_db", _heart_db + by, 0.1)


func _play(cue: Cue) -> void:
	if cue == Cue.READY and _player.toolbar.selected_tool() == null:
		return
	_played[cue] = times_played(cue) + 1
	if _voices[cue].stream != null:
		_voices[cue].play()


func _level_of(cue: Cue) -> float:
	match cue:
		Cue.WARMTH:
			return volume_db + warmth_db
		Cue.SWALLOW:
			return volume_db + swallow_db
		Cue.SIGH:
			return volume_db + sigh_db
		Cue.READY:
			return volume_db + ready_db
	return volume_db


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
