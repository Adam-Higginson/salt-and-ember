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
	# A short hollow tap under the note. Keep the resonances out of the
	# sustained part so fast successive hits still have a clear pitch.
	# Leave the first beat to the shell crack and thud on a finish.
	var onset: float = 0.055 if cue == &"Resolve" else 0.0
	_partial(mix, ROOT * 0.5, onset, 0.34, 0.062)
	_partial(mix, ROOT * 1.39, onset, 0.19, 0.018)
	_partial(mix, ROOT * 2.71, onset, 0.11, 0.009)
	_partial(mix, ROOT, onset + 0.005, 0.42, 0.21)
	_partial(mix, ROOT * 2.003, onset + 0.008, 0.13, 0.12)
	_partial(mix, ROOT * 4.02, onset + 0.006, 0.065, 0.052)
	if cue == &"Resolve":
		# Land on A, then answer with a lower D and its octave.
		_partial(mix, ROOT * 1.5, onset + 0.014, 0.25, 0.23)
		_partial(mix, ROOT * 0.5, 0.145, 0.38, 0.25)
		_partial(mix, ROOT, 0.154, 0.24, 0.24)
		_partial(mix, ROOT * 2.0, 0.215, 0.14, 0.18)
	elif cue == &"Chime":
		_partial(mix, ROOT * 1.5, 0.045, 0.32, 0.25)
		_partial(mix, ROOT * 2.0, 0.105, 0.16, 0.18)
	else:
		_partial(mix, ROOT * 2.0, 0.09, 0.13, 0.095)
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
