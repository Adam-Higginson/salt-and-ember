class_name ZoneLoop
extends AudioStreamPlayer
## One looping layer of an [AmbienceZone] (#630): wind in leaves, dusk insects,
## birdsong. Make it a child of the zone. It is only heard in the zone, blending
## in and out with the zone's weight, and falls under a near-silence like the
## rest of the bed unless [member survives_silence] is set. With no recording
## it stays silent.

## The recording to loop.
@export_file("*.ogg", "*.wav", "*.mp3") var recording: String = ""
## The volume at full weight, in decibels.
@export_range(-60.0, 6.0) var max_db: float = -12.0
## Whether the bed's wind scales it (see [member SoundBed.wind]).
@export var follows_wind: bool = false
## How much is left in a dead calm, when [member follows_wind].
@export_range(0.0, 1.0) var wind_floor: float = 0.3
## Set for the zone's own room tone, which is what is left when the clearing
## goes near-silent.
@export var survives_silence: bool = false
## Playback pitch.
@export_range(0.25, 2.0) var pitch: float = 1.0

## Whether something alive makes it, so that it goes quiet with the place it is in ([Hush]).
@export var living: bool = false

## Turned down from outside, 0 to 1, for the time of day (see [SoundHours]).
var gain: float = 1.0
## Its level now, 0 to 1, for inspection.
var level: float = 0.0

var _zone: AmbienceZone = null
var _hush: Hush = null


func _ready() -> void:
	bus = Ambience.BUS
	pitch_scale = pitch
	_zone = get_parent() as AmbienceZone
	_hush = Hush.of(_zone)
	if _zone == null or not Ambience.has_sound(recording):
		set_process(false)
		return
	var looping: AudioStream = BedLoop.looping_copy(recording)
	if looping == null:
		set_process(false)
		return
	stream = looping
	play()
	_apply()


func _process(_delta: float) -> void:
	_apply()


## The level, 0 to 1, for a zone at [param weight], the wind at [param wind] and
## [param quiet] of the sound left by any silence.
func level_for(weight: float, wind: float, quiet: float) -> float:
	var out: float = weight
	if follows_wind:
		out *= BedMix.wind_gain(wind, wind_floor)
	return out if survives_silence else out * quiet


func _apply() -> void:
	var wind: float = 0.0
	var bed: SoundBed = _bed()
	if bed != null:
		wind = bed.wind
	level = level_for(_zone.weight, wind, AmbienceZone.quiet_factor(get_tree())) * gain
	if living and _hush != null:
		level *= 1.0 - _hush.amount
	volume_db = BedMix.to_db(level, max_db)
	stream_paused = level <= 0.001


func _bed() -> SoundBed:
	return get_tree().get_first_node_in_group(SoundBed.GROUP) as SoundBed
