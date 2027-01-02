class_name GulletVoice
extends Node3D
## Everything the Gullet's fight sounds like (#1180): a recording for each of its cues, the long
## breath it draws, and the drums, which stop dead when it goes under.
## A warning is played dry and a blow in the cavern, so that what matters is never lost in echo.

const Sounds = preload("res://scripts/great_mooring/sounds.gd")
const CAVERN: StringName = &"MooringCavern"
const WARNINGS: Array[StringName] = [&"torrent_warns", &"slam_warns", &"sweep_warns", &"suction_warns", &"inhales"]
## The sound, how loud in decibels, and its pitch.
const SAYS: Dictionary[StringName, Array] = {
	&"water_turns": [&"gullet_drinks_warn", -8.0, 0.6],
	&"pebbles": [&"stone_drags", -15.0, 1.5],
	&"eye_opens": [&"gullet_eye", 0.0, 0.9],
	&"heaves_up": [&"gullet_heave", 3.0, 1.0],
	&"comes_up": [&"gullet_surface", 12.0, 1.0],
	&"goes_down": [&"gullet_sink", -2.0, 1.1],
	&"first_roar": [&"gullet_roar", 10.0, 1.0],
	&"gate_rises": [&"gate_rises", 6.0, 1.0],
	&"gate_falls": [&"gate_rises", 8.0, 0.85],
	&"torrent_warns": [&"gullet_jet_warn", 9.0, 1.0],
	&"torrent_hits": [&"maw_bursts", 3.0, 0.86],
	&"slam_warns": [&"gullet_slam_warn", 0.0, 1.0],
	&"slams": [&"gullet_slam", 6.0, 1.0],
	&"sweep_warns": [&"gullet_sweep_warn", 9.0, 1.0],
	&"sweeps": [&"gullet_sweep", 17.0, 1.0],
	&"suction_warns": [&"gullet_drinks_warn", 5.0, 1.0],
	&"inhales": [&"gullet_drinks_warn", 8.0, 0.84],
	&"gasps": [&"gullet_gasp", 2.0, 1.0],
	&"slackens": [&"gullet_gasp", 3.0, 0.88],
	&"shuts": [&"teeth_rise", -2.0, 0.8],
	&"chain_takes": [&"gullet_strain", 2.0, 1.2],
	&"strains": [&"gullet_strain", 0.0, 1.0],
	&"struggles": [&"gullet_hurt_2", -8.0, 1.3],
	&"stone_cracks": [&"gullet_crack_1", 10.0, 1.0],
	&"anchor_gives": [&"gullet_crack_2", 3.0, 0.8],
	&"plate_tears": [&"gullet_plate_tears", 9.0, 1.0],
	&"falls_in": [&"gullet_splash", 2.0, 0.8],
	&"great_wave": [&"gullet_wave", 3.0, 0.9],
	&"pillar_goes": [&"bridge_falls", 8.0, 0.66],
	&"hurt_roar": [&"gullet_hurt", 5.0, 1.0],
	&"cut": [&"gullet_cut", 2.0, 1.0],
	&"slips_off": [&"gullet_sink", -11.0, 1.35],
	&"pulls_free": [&"gullet_sweep_warn", -7.0, 0.8],
	&"last_call": [&"gullet_hurt", 5.0, 0.72],
}
## Taken off everything it says, so that the blows have somewhere to go before the ceiling.
const TRIM: float = -9.0
## And off a warning, which has to carry.
const TRIM_WARNING: float = -6.0
## How far the drums drop under a warning, in decibels.
const DUCKS: float = -6.0
const LOUD: float = -15.0
## How much louder the iron comes away than an armour plate.
const LAST_TEAR: float = 4.0
## The first roar starts to die down after this long, to be out of the way of the first warning.
const ROARS: float = 3.0
const HUSH: float = -60.0
## How hard the drums drive in each of its three parts.
const HEAT: Array[float] = [0.25, 0.6, 1.0]

var gullet: Gullet
var _music: DuelMusic
var _breath: AudioStreamPlayer3D
var _loosens: AudioStreamPlayer3D
## What is still sounding and has to make way: the heave for the roar, and the roar for the first warning.
var _long: AudioStreamPlayer3D
## The groan of the arm that is stuck, which makes way for the knife.
var _groan: AudioStreamPlayer3D
## The chain taking the weight of a plate, for as long as it has hold of it.
var _strain: AudioStreamPlayer3D
var _hurts: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_music = DuelMusic.new()
	# At its own pitch: the knife's notes are played over it.
	_music.loud = LOUD
	add_child(_music)
	_breath = _speaker(Sounds.loop(&"gullet_drinks"), HUSH, 1.0)
	_breath.play()
	_loosens = _speaker(Sounds.loop(&"gullet_loosens"), HUSH, 1.0)
	gullet.cue.connect(hear)
	gullet.part_begun.connect(_on_part)
	gullet.tried_again.connect(_strike_up)
	for plate: GulletPlate in gullet.body.all_plates():
		plate.lost_grip.connect(_ease)
		plate.torn.connect(_ease)


## Plays the sound for [param title] from [param at].
func hear(title: StringName, at: Vector3) -> void:
	_lead(title)
	if not SAYS.has(title):
		return
	var line: Array = SAYS[title]
	var what: StringName = line[0]
	var loud: float = line[1] + (TRIM_WARNING if title in WARNINGS else TRIM)
	var pitch: float = line[2]
	var clip: AudioStream = Sounds.clip(what)
	if clip == null:
		return
	if title == &"stone_cracks":
		# Each crack is lower than the last, until the whole thing goes.
		pitch = 1.14 - 0.1 * _most_cracked()
	elif title == &"hurt_roar":
		_hurts += 1
		if _hurts % 2 == 0:
			clip = Sounds.clip(&"gullet_hurt_2")
		pitch *= _rng.randf_range(0.94, 1.05)
	elif title == &"plate_tears" and gullet.body.iron.is_torn:
		loud += LAST_TEAR
	elif title == &"torrent_warns":
		# It stops just as the water comes, however long the warning is.
		pitch = clip.get_length() / gullet.jet_tell
	elif title not in WARNINGS:
		pitch *= _rng.randf_range(0.96, 1.04)
	var voice: AudioStreamPlayer3D = _speaker(clip, loud, pitch)
	if title in WARNINGS:
		voice.bus = &"Master"
	voice.global_position = at
	voice.play()
	if title in [&"first_roar", &"torrent_warns"] and is_instance_valid(_long):
		_fade_out(_long, 0.4)
	if title == &"cut" and is_instance_valid(_groan):
		_fade_out(_groan, 0.15)
		_groan = null
	if title == &"chain_takes":
		_strain = voice
	if title == &"struggles":
		_groan = voice
	if title in [&"heaves_up", &"first_roar"]:
		_long = voice
	if title == &"first_roar":
		# Its own, so that it goes with it if something else has cut it short.
		var ends: Tween = voice.create_tween()
		ends.tween_interval(ROARS)
		ends.tween_callback(_fade_out.bind(voice, 1.0))
	voice.finished.connect(voice.queue_free)


func _process(delta: float) -> void:
	var drawn: float = gullet.draws() / Gullet.STRONG
	var goal: float = linear_to_db(maxf(drawn, 0.001)) - 5.0
	_breath.volume_db = move_toward(_breath.volume_db, maxf(goal, HUSH), 90.0 * delta)
	_breath.pitch_scale = 0.8 + 0.25 * drawn
	if _music.playing:
		_music.volume_db = move_toward(_music.volume_db, LOUD + (DUCKS if _music.wary else 0.0), 40.0 * delta)
	# The ring working loose climbs in pitch and loudness, so that you can hear how long is left.
	var worn: float = gullet.wear()
	if worn > 0.02 and not _loosens.playing:
		_loosens.play()
	elif worn <= 0.0 and _loosens.playing:
		_loosens.stop()
	_loosens.volume_db = lerpf(-18.0, 1.0, worn)
	_loosens.pitch_scale = lerpf(0.9, 1.35, worn)
	_loosens.global_position = gullet.player.global_position
	if gullet.body != null:
		_breath.global_position = gullet.body.mouth()


func _most_cracked() -> int:
	var most: int = 1
	for plate: GulletPlate in gullet.body.all_plates():
		if plate.is_gripped:
			most = plate.times_cracked()
	return most


func _ease() -> void:
	if is_instance_valid(_strain):
		_fade_out(_strain, 0.12)
	_strain = null


func _fade_out(voice: AudioStreamPlayer3D, seconds: float) -> void:
	var fades: Tween = voice.create_tween()
	fades.tween_property(voice, "volume_db", HUSH, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fades.tween_callback(voice.queue_free)


# What the drums do about it.
func _lead(title: StringName) -> void:
	match title:
		&"first_roar":
			# It has the hall to itself before the drums come in.
			get_tree().create_timer(1.5, false).timeout.connect(_strike_up)
		&"comes_up":
			if gullet.part == 2 and not _music.playing:
				_strike_up()
		&"silence", &"last_call":
			_music.leave_off(0.25, true)
			_breath.volume_db = HUSH
		&"stone_cracks", &"plate_tears", &"cut":
			_music.step_back()
	if title in WARNINGS:
		_music.wary = true
	elif title in [&"torrent_hits", &"slams", &"sweeps", &"slackens", &"gasps"]:
		_music.wary = false


func _on_part(part: int) -> void:
	if part == 3 and not _music.playing:
		_strike_up()
	_music.heat = HEAT[part - 1]


func _strike_up() -> void:
	if not gullet.is_on() or gullet.step in [Gullet.Step.DIVING, Gullet.Step.UNDER]:
		return
	_music.strike_up()
	_music.heat = HEAT[gullet.part - 1]


func _speaker(clip: AudioStream, loud: float, pitch: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = clip
	voice.volume_db = loud
	voice.pitch_scale = pitch
	# It fills the hall: from across the water it is hardly quieter.
	voice.unit_size = 16.0
	voice.max_db = 6.0
	voice.attenuation_filter_cutoff_hz = 20500.0
	if AudioServer.get_bus_index(CAVERN) >= 0:
		voice.bus = CAVERN
	add_child(voice)
	return voice
