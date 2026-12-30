extends Node
## The air of the place, under everything: hollow in the hall, lower and darker
## the deeper you go, with drips where it's wet. Each fades into the next.

const Sounds = preload("res://scripts/great_mooring/sounds.gd")
const SILENT: float = -60.0
## Decibels a second. A long way down takes about as long as the stairs.
const EASE: float = 26.0
## Where each belongs: how loud in the high rooms, and in the deep ones.
const LEVELS: Dictionary[StringName, Vector2] = {
	&"hall_tone": Vector2(-4.0, SILENT),
	&"deep_tone": Vector2(SILENT, -6.0),
	&"drips": Vector2(-14.0, -3.0),
}

var _ceiling: AudioEffectHardLimiter
var _layers: Dictionary[StringName, AudioStreamPlayer] = {}


func _ready() -> void:
	# The jaws and a launcher together would clip. Only while the dungeon is open.
	_ceiling = AudioEffectHardLimiter.new()
	_ceiling.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, _ceiling)
	for title: StringName in LEVELS:
		var stream: AudioStream = Sounds.loop(title)
		if stream == null:
			continue
		var layer: AudioStreamPlayer = AudioStreamPlayer.new()
		layer.stream = stream
		layer.bus = &"Ambience"
		layer.volume_db = SILENT
		add_child(layer)
		layer.play()
		_layers[title] = layer


func _exit_tree() -> void:
	for i: int in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == _ceiling:
			AudioServer.remove_bus_effect(0, i)


## [param deep] is 0 in the high rooms and 1 at the bottom. A [param hushed]
## room holds its breath.
func breathe(delta: float, deep: float, hushed: bool) -> void:
	for title: StringName in _layers:
		var levels: Vector2 = LEVELS[title]
		var goal: float = SILENT if hushed else linear_to_db(
				lerpf(db_to_linear(levels.x), db_to_linear(levels.y), deep))
		var pace: float = EASE * (5.0 if hushed else 1.0)
		var layer: AudioStreamPlayer = _layers[title]
		layer.volume_db = move_toward(layer.volume_db, goal, pace * delta)
