class_name DuelSounds
extends Node
## What the player's side of a duel sounds like. It only listens: the
## [Duellist] says what happened with its signals, and this plays the sound
## for it.
##
## Each recorded sound has a named player. The public fallback is
## an [AudioStreamRandomizer] in [code]assets/audio/combat/[/code]: a few
## recordings, one picked at random each time (never the same twice running)
## at a slightly different pitch, so a repeated sound doesn't feel stamped
## out. The recordings are Kenney's (CC0); their licences are beside them.

## The orchestra's answer to a cut, a finish and a perfect parry (tools/audio/orchestra_hits.py).
## Two takes of each, and never off the note: they play the lantern's tune.
const HITS: Array[Array] = [
	[preload("res://assets/audio/combat/orchestra/hit_a_1.ogg"),
			preload("res://assets/audio/combat/orchestra/hit_a_2.ogg")],
	[preload("res://assets/audio/combat/orchestra/hit_c_1.ogg"),
			preload("res://assets/audio/combat/orchestra/hit_c_2.ogg")],
	[preload("res://assets/audio/combat/orchestra/hit_b_1.ogg"),
			preload("res://assets/audio/combat/orchestra/hit_b_2.ogg")],
]
const FINISHES: Array[AudioStream] = [
	preload("res://assets/audio/combat/orchestra/finish_1.ogg"),
	preload("res://assets/audio/combat/orchestra/finish_2.ogg"),
]
const PARRIES: Array[AudioStream] = [
	preload("res://assets/audio/combat/orchestra/parry_1.ogg"),
	preload("res://assets/audio/combat/orchestra/parry_2.ogg"),
]
const NOTE: StringName = &"Note"
## How loud an orchestra hit is, and how quickly it makes way for the next note of the tune.
const HIT_VOLUME: float = -7.0
const MAKES_WAY: float = 0.35
const RESOLVE: StringName = &"Resolve"
const CHIME: StringName = &"Chime"

## The knife sweeping through the air, as a cut starts (each [KnifeCut]
## names its own swing sound; this is the plain one).
const SWING: StringName = &"Swing"
## The knife landing a strike that counts.
const SLICE: StringName = &"Slice"
## The knife glancing off a creature that isn't open.
const TINK: StringName = &"Tink"
## The pan going up.
const PAN_UP: StringName = &"PanUp"
## The pan turning a blow away.
const CLANG: StringName = &"Clang"
## A blow landing on the player.
const HURT: StringName = &"Hurt"
## The player's heart thumping while they're down to their last one: the
## punch recordings, an octave down.
const HEARTBEAT: StringName = &"Heartbeat"
## The cleave's heavier swing.
const SWING_HEAVY: StringName = &"SwingHeavy"
## The fillet's spin (and the weak one's): a swish of cloth, low.
const SPIN: StringName = &"Spin"
## A charge starting: a swish that rises in pitch as the charge fills.
const CHARGE: StringName = &"Charge"
## The charge full: a glassy glint.
const CHARGED: StringName = &"Charged"
## A dodge taking off: belt and cloth.
const DODGE: StringName = &"Dodge"
## A dodge landing: a footstep.
const LAND: StringName = &"Land"

## Seconds from one heartbeat to the next.
@export var heartbeat_seconds: float = 0.9
## Seconds between the two thumps of a beat ("lub" and "dub").
@export var heartbeat_gap: float = 0.22
## The charge's pitch as it starts, and when it's full.
@export var charge_pitch_start: float = 0.8
@export var charge_pitch_full: float = 1.5

## How many times each sound has played, by name.
var _played: Dictionary[StringName, int] = {}
## Seconds into the current heartbeat, or below 0 while the heart is calm.
var _beat_time: float = -1.0
## Whether the player was mid-dodge last frame, to hear them land.
var _was_dodging: bool = false
var _finish: bool = false
## Which of the tune's notes the next cut to land plays.
var note: int = 0
## The three notes. Each has a player of its own, because giving a player another sound stops it.
var _notes: Array[AudioStreamPlayer] = []
var _ringing: Dictionary[AudioStreamPlayer, Tween] = {}

@onready var _duellist: Duellist = $"../Duellist"
@onready var _player: Player3D = get_parent() as Player3D
@onready var _charge: AudioStreamPlayer = get_node_or_null(NodePath(CHARGE)) as AudioStreamPlayer


func _ready() -> void:
	_use_take(SWING, FoleyPreview.variations(["knife1", "knife2", "knife3"]))
	_use_take(SWING_HEAVY, FoleyPreview.recording("cleave"))
	_use_take(SPIN, FoleyPreview.recording("spin"))
	_use_take(SLICE, FoleyPreview.recording("hit"))
	_use_take(TINK, FoleyPreview.recording("deflect"))
	_use_take(CLANG, FoleyPreview.recording("pan"))
	_use_take(DODGE, FoleyPreview.recording("dodge"))
	_duellist.combo.charge_started.connect(play.bind(CHARGE))
	_duellist.combo.charge_filled.connect(play.bind(CHARGED))
	_duellist.combo.charge_cancelled.connect(_stop_charge)
	_player.dodged.connect(func(_move: DodgeMove) -> void: play(DODGE))
	_duellist.cut_started.connect(func(cut: KnifeCut) -> void: play(cut.sound))
	for cue: StringName in [NOTE, &"NoteC", &"NoteB", RESOLVE, CHIME] as Array[StringName]:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = cue
		voice.volume_db = -9.0 if cue == CHIME else HIT_VOLUME
		voice.bus = ($Slice as AudioStreamPlayer).bus
		add_child(voice)
	_notes = [$Note as AudioStreamPlayer, $NoteC as AudioStreamPlayer, $NoteB as AudioStreamPlayer]
	for i: int in HITS.size():
		var both: Array[AudioStream] = []
		both.assign(HITS[i])
		_notes[i].stream = _either(both)
	($Resolve as AudioStreamPlayer).stream = _either(FINISHES)
	($Chime as AudioStreamPlayer).stream = _either(PARRIES)
	_duellist.parried_perfectly.connect(play.bind(CHIME))
	_duellist.slipped.connect(play.bind(CHARGED))
	_duellist.strike_landed.connect(_on_contact)
	_duellist.struck.connect(_on_struck)
	_duellist.glanced.connect(play.bind(TINK).unbind(1))
	_duellist.pan_raised.connect(play.bind(PAN_UP))
	_duellist.parried.connect(play.bind(CLANG))
	_duellist.hurt.connect(_on_hurt)
	_player.landed.connect(_on_landed)


func _process(delta: float) -> void:
	_beat(delta)
	if _charge != null and _duellist.is_charging():
		_charge.pitch_scale = lerpf(charge_pitch_start, charge_pitch_full,
				_duellist.combo.charge())
	if _was_dodging and not _player.is_dodging():
		_on_landed(0.0, Vector3.ZERO)
	_was_dodging = _player.is_dodging()


## Plays the sound called [param sound] (one of the names above), from the start.
func play(sound: StringName) -> void:
	var player: AudioStreamPlayer = get_node_or_null(NodePath(sound)) as AudioStreamPlayer
	if player == null:
		push_error("DuelSounds: no sound called %s" % sound)
		return
	_played[sound] = times_played(sound) + 1
	player.play()


## How many times the sound called [param sound] has played.
func times_played(sound: StringName) -> int:
	return _played.get(sound, 0)


# The scene compensates for the old recordings. These takes are already mixed.
func _use_take(cue: StringName, stream: AudioStream) -> void:
	if stream == null:
		return
	var voice: AudioStreamPlayer = get_node(NodePath(cue)) as AudioStreamPlayer
	voice.stream = stream
	voice.pitch_scale = 1.0
	voice.volume_db = 0.0


# One take or the other, exactly as it was played.
func _either(takes: Array[AudioStream]) -> AudioStreamRandomizer:
	var pick: AudioStreamRandomizer = AudioStreamRandomizer.new()
	pick.random_pitch = 1.0
	for take: AudioStream in takes:
		pick.add_stream(-1, take)
	return pick


# There can be many contacts before one struck signal. A kill anywhere
# in the arc wins, regardless of the order the creatures were found in.
func _on_contact(_foe: Node3D, killed: bool, cut: KnifeCut) -> void:
	_finish = _finish or killed
	match cut.id:
		&"slice":
			note = 1 # C
		&"cleave", &"fillet":
			note = 2 # B
		_:
			note = 0 # A


func _on_struck(hit: bool) -> void:
	if hit:
		play(SLICE)
		_make_way(null if _finish else _notes[note])
		if _finish:
			play(RESOLVE)
		else:
			_played[NOTE] = times_played(NOTE) + 1
			_notes[note].play()
	_finish = false


# The last note dies away under the one that follows it, so the chords never pile up.
func _make_way(next: AudioStreamPlayer) -> void:
	for voice: AudioStreamPlayer in _notes:
		if _ringing.has(voice):
			_ringing[voice].kill()
			_ringing.erase(voice)
		if voice == next:
			voice.volume_db = HIT_VOLUME
		elif voice.playing:
			var fade: Tween = create_tween()
			fade.tween_property(voice, "volume_db", HIT_VOLUME - 40.0, MAKES_WAY)
			fade.tween_callback(voice.stop)
			_ringing[voice] = fade


func _on_hurt(_halves: int) -> void:
	if not _duellist.hurt_by_water:
		play(HURT)


func _stop_charge() -> void:
	if _charge != null:
		_charge.stop()


# Thumps "lub-dub" once a beat while the player is on their last heart.
func _beat(delta: float) -> void:
	if not _duellist.hearts.is_last_heart():
		_beat_time = -1.0
		return
	if _beat_time < 0.0:
		_beat_time = 0.0
		play(HEARTBEAT)
		return
	var before: float = _beat_time
	_beat_time += delta
	if before < heartbeat_gap and _beat_time >= heartbeat_gap:
		play(HEARTBEAT)
	if _beat_time >= heartbeat_seconds:
		_beat_time -= heartbeat_seconds
		play(HEARTBEAT)


func _on_landed(drop: float, _takeoff: Vector3) -> void:
	if drop > 18.0:
		return
	var landing: AudioStreamPlayer = get_node_or_null("Land") as AudioStreamPlayer
	if landing == null:
		return
	var weight: float = clampf(drop / 8.0, 0.0, 1.0)
	landing.pitch_scale = lerpf(1.0, 0.67, weight)
	landing.volume_db = lerpf(-8.0, -2.0, weight)
	play(LAND)
