extends RefCounted
## A small struck bell. Bake the partials once, before combat. The audio clock
## carries the tail across hitstop even when the world is almost still.

const RATE: int = 22050
const ROOT: float = 587.33

static var _notes: Dictionary[StringName, AudioStreamWAV] = {}


static func note(cue: StringName) -> AudioStreamWAV:
	if _notes.has(cue):
		return _notes[cue]
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(RATE)
	_partial(mix, ROOT, 0.0, 0.43, 0.16)
	_partial(mix, ROOT * 2.002, 0.0, 0.19, 0.09)
	_partial(mix, ROOT * 3.98, 0.0, 0.09, 0.04)
	_partial(mix, ROOT * 5.47, 0.0, 0.05, 0.018)
	if cue == &"Resolve":
		_partial(mix, ROOT * 0.5, 0.0, 0.2, 0.22)
		_partial(mix, ROOT * 1.5, 0.19, 0.24, 0.17)
		_partial(mix, ROOT * 2.0, 0.23, 0.15, 0.12)
	elif cue == &"Chime":
		_partial(mix, ROOT * 1.5, 0.034, 0.3, 0.21)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(mix.size() * 2)
	for i: int in mix.size():
		pcm.encode_s16(i * 2, roundi(clampf(mix[i], -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	_notes[cue] = stream
	return stream


static func _partial(mix: PackedFloat32Array, hz: float, delay: float, gain: float,
		decay: float) -> void:
	var start: int = roundi(delay * RATE)
	for i: int in range(start, mix.size()):
		var t: float = float(i - start) / RATE
		var envelope: float = minf(t / 0.002, 1.0) * exp(-t / decay)
		mix[i] += gain * sin(TAU * hz * t) * envelope * minf((mix.size() - i) / 300.0, 1.0)
