class_name SeaAcross
extends Node
## The open sea and its wind, on their own, for the dark between two places on the water
## (#982). Each place has its own [SoundBed], which goes when it goes, so without this the
## dark is silent for as long as the next place takes to build, and sounds broken.
##
## Sound goes on playing while the game is too busy building to draw, so once it has come
## in nothing more has to be done to it until it's let go.

## What plays, and how loud: as the sound bed has them out on the water.
const LAYERS: Dictionary[String, float] = {
	"res://assets/audio/sea/open_swell.wav": -12.0,
	"res://assets/audio/sea/soft_wind.wav": -15.0,
}
## Too quiet to hear, in decibels: where it comes in from and goes out to.
const SILENT_DB: float = -50.0

## How loud it is, from 0 (silent) to 1.
var level: float = 0.0:
	set(value):
		level = clampf(value, 0.0, 1.0)
		for player: AudioStreamPlayer in _players:
			player.volume_db = maxf(_players[player] + linear_to_db(level), SILENT_DB)

var _players: Dictionary[AudioStreamPlayer, float] = {}


func _ready() -> void:
	for recording: String in LAYERS:
		if not Ambience.has_sound(recording):
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = Ambience.BUS
		player.stream = BedLoop.looping_copy(recording)
		player.volume_db = SILENT_DB
		add_child(player)
		_players[player] = LAYERS[recording]
		player.play()


## Comes in over [param seconds].
func come_in(seconds: float) -> void:
	create_tween().tween_property(self, ^"level", 1.0, seconds)


## Goes out over [param seconds], then frees itself.
func go_out(seconds: float) -> void:
	var out: Tween = create_tween()
	out.tween_property(self, ^"level", 0.0, seconds)
	out.tween_callback(queue_free)
