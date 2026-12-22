class_name PlayerVoice
extends AudioStreamPlayer
## The chain-tender's voice: wordless shouts, efforts and yelps, the boy's or
## the girl's to match [member GameState.look].
##
## It only listens: the [Player3D] and the [Duellist] say what happened with
## their signals. It's a single player, because there is one mouth: a new sound
## replaces the last, except that nothing talks over being hurt.
##
## The recordings are in the private art library. Without them the
## chain-tender is silent.

enum Cue {
	## A knife cut.
	SHOUT,
	## A jump, a dodge or a climb.
	EFFORT,
	## A blow landing.
	HURT,
}

## The cuts with real weight, which always get a shout.
const HEAVY_CUTS: Array[StringName] = [&"cleave", &"fillet"]
## The recordings for each cue. The paths are written out in full so that
## [ExportList] finds them.
##
## The values are plain arrays on purpose: Godot 4.7 crashes reading a constant
## dictionary typed to hold [PackedStringArray] when it's written with [code][...][/code].
const BOY: Dictionary[Cue, Array] = {
	Cue.SHOUT: [
		"res://assets/third_party/elevenlabs/player_voice/boy_shout1.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_shout2.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_shout3.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_shout4.wav",
	],
	Cue.EFFORT: [
		"res://assets/third_party/elevenlabs/player_voice/boy_jump1.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_jump2.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_jump3.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_jump4.wav",
	],
	Cue.HURT: [
		"res://assets/third_party/elevenlabs/player_voice/boy_hurt1.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_hurt2.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_hurt3.wav",
		"res://assets/third_party/elevenlabs/player_voice/boy_hurt4.wav",
	],
}
const GIRL: Dictionary[Cue, Array] = {
	Cue.SHOUT: [
		"res://assets/third_party/elevenlabs/player_voice/girl_shout1.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_shout2.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_shout3.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_shout4.wav",
	],
	Cue.EFFORT: [
		"res://assets/third_party/elevenlabs/player_voice/girl_jump1.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_jump2.wav",
	],
	Cue.HURT: [
		"res://assets/third_party/elevenlabs/player_voice/girl_hurt1.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_hurt2.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_hurt3.wav",
		"res://assets/third_party/elevenlabs/player_voice/girl_hurt4.wav",
	],
}

## How often a quick cut gets a shout, from 0 (never) to 1 (every time).
@export_range(0.0, 1.0, 0.05) var quick_cut_chance: float = 0.4
## How far a recording's pitch may wander each time, as a ratio (1 is not at all).
@export_range(1.0, 1.2, 0.01) var pitch_wander: float = 1.03

## The sounds to pick from for each cue. A cue with no recordings is missing.
var boy_takes: Dictionary[Cue, AudioStream] = {}
var girl_takes: Dictionary[Cue, AudioStream] = {}

var _last: Cue = Cue.EFFORT
var _said: Dictionary[Cue, int] = {}

@onready var _player: Player3D = get_parent() as Player3D
@onready var _duellist: Duellist = $"../Duellist"


func _ready() -> void:
	boy_takes = _load_takes(BOY)
	girl_takes = _load_takes(GIRL)
	_player.jumped.connect(say.bind(Cue.EFFORT))
	_player.dodged.connect(func(_move: DodgeMove) -> void: say(Cue.EFFORT))
	_player.mantle_started.connect(
			func(_seconds: float, _lip: Vector3) -> void: say(Cue.EFFORT))
	_duellist.cut_started.connect(_on_cut_started)
	_duellist.hurt.connect(func(_halves: int) -> void: say(Cue.HURT))


## Makes the sound for [param cue], unless they're still crying out from a blow.
func say(cue: Cue) -> void:
	if playing and _last == Cue.HURT and cue != Cue.HURT:
		return
	_last = cue
	_said[cue] = times_said(cue) + 1
	var takes: Dictionary[Cue, AudioStream] = takes_for(Game.look)
	stream = takes[cue] if takes.has(cue) else null
	if stream != null:
		play()


## How many times they've made the sound for [param cue].
func times_said(cue: Cue) -> int:
	return _said.get(cue, 0)


## The sounds belonging to [param body].
func takes_for(body: PlayerLook.Body) -> Dictionary[Cue, AudioStream]:
	return girl_takes if body == PlayerLook.Body.GIRL else boy_takes


func _on_cut_started(cut: KnifeCut) -> void:
	if HEAVY_CUTS.has(cut.id) or randf() < quick_cut_chance:
		say(Cue.SHOUT)


func _load_takes(paths: Dictionary[Cue, Array]) -> Dictionary[Cue, AudioStream]:
	var takes: Dictionary[Cue, AudioStream] = {}
	for cue: Cue in paths:
		var pool: AudioStreamRandomizer = AudioStreamRandomizer.new()
		pool.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		pool.random_pitch = pitch_wander
		for path: String in paths[cue]:
			if ResourceLoader.exists(path):
				pool.add_stream(-1, load(path) as AudioStream)
		if pool.streams_count > 0:
			takes[cue] = pool
	return takes
