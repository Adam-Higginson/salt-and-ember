class_name BreakSounds
extends RefCounted
## What breaking things sounds like (#1209). Never the same take twice running, and a run
## of smashes climbs: each one soon after the last is a little brighter, and what pops out
## goes up a step of a five-note scale.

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
## How long a run of smashes lasts without another, in milliseconds.
const RUN_MS: int = 2200
## The five-note scale, in semitones.
const SCALE: Array[int] = [0, 2, 4, 7, 9, 12]

static var _run: int = 0
static var _last_at: int = -RUN_MS
static var _last_take: int = -1


static func smash(tree: SceneTree, at: Vector3, stuff: Breakable.Stuff) -> void:
	var now: int = Time.get_ticks_msec()
	_run = step_after(_run, now - _last_at)
	_last_at = now
	var takes: Array[String] = CLAY if stuff == Breakable.Stuff.CLAY else WOOD
	_last_take = (_last_take + randi_range(1, takes.size() - 1)) % takes.size()
	_play(tree, at, _take(takes[_last_take], PLAIN_SMASH),
			randf_range(0.97, 1.03) + 0.025 * _run, 0.0)


## Something was inside.
static func reveal(tree: SceneTree, at: Vector3) -> void:
	_play(tree, at, _take(POP, PLAIN_POP), pow(2.0, SCALE[_run] / 12.0), -4.0)


## How far up the scale the next smash is, [param gap_ms] after one on [param step].
static func step_after(step: int, gap_ms: int) -> int:
	return mini(step + 1, SCALE.size() - 1) if gap_ms < RUN_MS else 0


static func _take(path: String, plain: AudioStream) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else plain


static func _play(tree: SceneTree, at: Vector3, stream: AudioStream, pitch: float,
		level: float) -> void:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = level
	voice.unit_size = 9.0
	voice.max_distance = 45.0
	voice.finished.connect(voice.queue_free)
	(tree.current_scene if tree.current_scene != null else tree.root as Node).add_child(voice)
	voice.global_position = at
	voice.play()
