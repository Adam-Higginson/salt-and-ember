class_name BreakSounds
extends RefCounted
## What breaking things sounds like (#1209). Never the same take twice running, and a run
## of smashes climbs: each one soon after the last is a little brighter, and what pops out
## goes up a step of a five-note scale. Things broken by one swing are heard just after
## each other and quieter, so they ripple instead of piling up into one clipped bang.

const CLAY: Array[String] = [
	"res://assets/third_party/elevenlabs/breakables/pot_smash_1.wav",
	"res://assets/third_party/elevenlabs/breakables/pot_smash_2.wav",
	"res://assets/third_party/elevenlabs/breakables/pot_smash_3.wav",
	"res://assets/third_party/elevenlabs/breakables/pot_smash_4.wav",
]
const WOOD: Array[String] = [
	"res://assets/third_party/elevenlabs/breakables/wood_smash_1.wav",
	"res://assets/third_party/elevenlabs/breakables/wood_smash_2.wav",
	"res://assets/third_party/elevenlabs/breakables/wood_smash_3.wav",
]
const POP: String = "res://assets/third_party/elevenlabs/breakables/loot_pop.wav"
## What's heard without the private recordings.
const PLAIN_SMASH: AudioStream = preload("res://assets/audio/ui/wood.wav")
const PLAIN_POP: AudioStream = preload("res://assets/audio/ui/reply.wav")
## How long a run of smashes lasts without another, in physics ticks.
const RUN_TICKS: int = 132
## How far apart the smashes, and what pops out, of one swing are heard, in seconds.
const SMASH_APART: float = 0.045
const POP_APART: float = 0.075
## How loud the first smash of a swing is, and how much quieter each after it, in dB.
const LEVEL: float = -5.0
const WOOD_LEVEL: float = -8.0
const QUIETER: float = 5.0
const POP_LEVEL: float = -12.0
## The five-note scale, in semitones.
const SCALE: Array[int] = [0, 2, 4, 7, 9, 12]

static var _run: int = 0
static var _last_at: int = -RUN_TICKS
# How many this same swing had already broken.
static var _before: int = 0
static var _last_take: int = -1
# The pop still to come from this swing, if anything broken so far had something inside.
static var _pop: AudioStreamPlayer3D = null
static var _pop_swing: int = -1


static func smash(tree: SceneTree, at: Vector3, stuff: Breakable.Stuff) -> void:
	var now: int = Engine.get_physics_frames()
	_before = _before + 1 if now == _last_at else 0
	_run = step_after(_run, now - _last_at)
	_last_at = now
	var takes: Array[String] = CLAY if stuff == Breakable.Stuff.CLAY else WOOD
	_last_take = (_last_take + randi_range(1, takes.size() - 1)) % takes.size()
	var voice: AudioStreamPlayer3D = _voice(tree, at, _take(takes[_last_take], PLAIN_SMASH),
			randf_range(0.97, 1.03) + 0.025 * _run,
			(LEVEL if stuff == Breakable.Stuff.CLAY else WOOD_LEVEL) - QUIETER * mini(_before, 3))
	if _before == 0:
		voice.play()
	else:
		# Through the freeze: waiting for it would make a second blow of it.
		tree.create_timer(SMASH_APART * _before, false, false, true).timeout.connect(voice.play)


## How much later than the first what's inside this one pops out, in seconds.
static func pop_delay() -> float:
	return POP_APART * _before


## Something was inside, and pops out in [param after] seconds.
static func reveal(tree: SceneTree, at: Vector3, after: float) -> void:
	var pitch: float = pow(2.0, SCALE[_run] / 12.0)
	# One pop a swing, at the highest step it reached: several at once only jangle.
	if _pop_swing == _last_at and is_instance_valid(_pop):
		_pop.pitch_scale = pitch
		return
	_pop_swing = _last_at
	_pop = _voice(tree, at, _take(POP, PLAIN_POP), pitch, POP_LEVEL)
	tree.create_timer(after, false).timeout.connect(_pop.play)


## How far up the scale the next smash is, [param gap] ticks after one on [param step].
static func step_after(step: int, gap: int) -> int:
	return mini(step + 1, SCALE.size() - 1) if gap < RUN_TICKS else 0


static func _take(path: String, plain: AudioStream) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else plain


static func _voice(tree: SceneTree, at: Vector3, stream: AudioStream, pitch: float,
		level: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = level
	voice.unit_size = 9.0
	voice.max_distance = 45.0
	voice.finished.connect(voice.queue_free)
	(tree.current_scene if tree.current_scene != null else tree.root as Node).add_child(voice)
	voice.global_position = at
	return voice
