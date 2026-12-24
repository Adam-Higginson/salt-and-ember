extends Node
## The storm on the other side of Nell's walls (#834). Shut in, it is a dull
## weight on the house: the wind low, the thunder only felt. Open the door and all
## of it is in the room at once. Everything that happens out there plays through
## one audio bus of its own, so one number muffles the lot.

const Recordings = preload("res://scripts/night/night_recordings.gd")
const BUS: StringName = &"StormOutside"
const WIND: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const DOWNPOUR: String = "res://assets/third_party/audio/rain_shower.ogg"
const PANES: String = "res://assets/third_party/audio/rain_window.ogg"
## What gets through, in hertz: in the cellar, behind the door, and with it open.
const BURIED_HZ: float = 210.0
const SHUT_HZ: float = 560.0
const OPEN_HZ: float = 19000.0
## How loud each loop is shut and open, in decibels.
const WIND_DB: Vector2 = Vector2(-11.0, -4.0)
const RAIN_DB: Vector2 = Vector2(-9.0, -5.0)
const PANES_DB: Vector2 = Vector2(-19.0, -14.0)

## 0 with the door shut, 1 with it open.
var openness: float = 0.0
## 1 with a floor between you and it as well.
var buried: float = 0.0
## Turned down with the rest of the storm, in decibels.
var lull_db: float = 0.0
var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _panes: AudioStreamPlayer
var _filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
var _opening: Tween
var _burying: Tween


# Every time it comes into the tree: it moves out of the house when you do, and
# would leave its bus behind.
func _enter_tree() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var bus: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, &"Master")
		AudioServer.add_bus_effect(bus, _filter)


func _ready() -> void:
	_wind = _loop(Recordings.clip(Recordings.GALE, WIND))
	_rain = _loop(Recordings.clip(DOWNPOUR))
	_panes = _loop(Recordings.clip(PANES))
	# On the glass, so on this side of the wall.
	_panes.bus = &"Master"
	_process(0.0)


func _exit_tree() -> void:
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.remove_bus(bus)


func _process(_delta: float) -> void:
	var shut: float = lerpf(log(SHUT_HZ), log(BURIED_HZ), buried)
	_filter.cutoff_hz = exp(lerpf(shut, log(OPEN_HZ), openness * (1.0 - 0.75 * buried)))
	var under: float = lull_db - 7.0 * buried
	_wind.volume_db = lerpf(WIND_DB.x, WIND_DB.y, openness) + under
	_rain.volume_db = lerpf(RAIN_DB.x, RAIN_DB.y, openness) + under
	_panes.volume_db = lerpf(PANES_DB.x, PANES_DB.y, openness) + under - 30.0 * buried


## The front door, opening or shutting.
func open_up(open: bool, seconds: float = 0.18) -> void:
	if _opening != null:
		_opening.kill()
	_opening = create_tween()
	_opening.tween_property(self, "openness", 1.0 if open else 0.0, seconds)


## Down the cellar stairs, or up them again.
func bury(under: bool, seconds: float = 2.5) -> void:
	if _burying != null:
		_burying.kill()
	_burying = create_tween()
	_burying.tween_property(self, "buried", 1.0 if under else 0.0, seconds)


## You are out in it. It dies away as the night's own storm takes over.
func leave(seconds: float) -> void:
	open_up(true, 0.05)
	var away: Tween = create_tween()
	away.tween_property(self, "lull_db", -40.0, seconds).set_ease(Tween.EASE_IN) \
			.set_trans(Tween.TRANS_QUAD)
	away.tween_callback(queue_free)


func _loop(clip: AudioStream) -> AudioStreamPlayer:
	var bed: AudioStreamPlayer = AudioStreamPlayer.new()
	bed.stream = clip
	bed.bus = BUS
	add_child(bed)
	if clip != null:
		bed.finished.connect(bed.play)
		bed.play()
	return bed
