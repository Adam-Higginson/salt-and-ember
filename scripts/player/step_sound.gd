extends RefCounted
## Short original foley. A soft sole, then the surface moving under it.
## Keep a private random sequence so footsteps never affect gameplay rolls.

const Surface = preload("res://scripts/player/step_surface.gd")
const RATE: int = 22050
const TAKES: int = 3

static var _clips: Dictionary[String, AudioStreamWAV] = {}
## Held while [member _clips] is read or written: two threads use it.
static var _lock: Mutex = Mutex.new()
## The thread pool's task making every clip, or -1.
static var _task: int = -1


## Starts making every clip on another thread. Each takes up to 9 ms, which
## used to be a hitch in your first steps on each surface. Whoever calls this
## calls [method finish] before it goes.
static func prepare() -> void:
	_lock.lock()
	var made: int = _clips.size()
	_lock.unlock()
	if _task < 0 and made < Surface.KINDS.size() * TAKES:
		# High priority: a scene loading in the background can fill the low
		# ones, and [method finish] would then wait for the scene.
		_task = WorkerThreadPool.add_task(_make_all, true, "Make footsteps")


## Waits for [method prepare]'s thread, if it's still at work.
static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func _make_all() -> void:
	for surface: StringName in Surface.KINDS:
		for take: int in TAKES:
			clip(surface, take)


## Footstep number [param take] on [param surface], made on the spot if it
## hasn't been yet.
static func clip(surface: StringName, take: int) -> AudioStreamWAV:
	var key: String = "%s%d" % [surface, take]
	_lock.lock()
	var made: AudioStreamWAV = _clips.get(key, null)
	_lock.unlock()
	if made != null:
		return made
	made = _make(surface, key)
	_lock.lock()
	if _clips.has(key):
		# The other thread got there first: everyone shares the one.
		made = _clips[key]
	else:
		_clips[key] = made
	_lock.unlock()
	return made


static func _make(surface: StringName, key: String) -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key.hash()
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(roundi(RATE * 0.29))
	var pitch: float = rng.randf_range(0.92, 1.08)
	_tone(mix, 0.0, 102.0 * pitch, 0.22, 0.025)
	_rustle(mix, rng, 0.0, 0.38, 0.032, 0.13)
	match surface:
		&"wood":
			_tone(mix, 0.002, 173.0 * pitch, 0.17, 0.042)
			_tone(mix, 0.004, 386.0 * pitch, 0.09, 0.024)
			_rustle(mix, rng, 0.002, 0.48, 0.013, 0.54)
			# A softer sole scuff follows the heel, with a slightly different gap.
			var gap: float = rng.randf_range(0.027, 0.052)
			_rustle(mix, rng, gap, 0.27, 0.036, 0.32)
			_tone(mix, gap, 141.0 * pitch, 0.095, 0.028)
		&"stone", &"wet_rock":
			_rustle(mix, rng, 0.002, 0.63, 0.012, 0.88)
			_tone(mix, 0.003, 780.0 * pitch, 0.19, 0.01)
			_rustle(mix, rng, 0.045, 0.24, 0.014, 0.59)
		&"grass":
			for i: int in 9:
				_rustle(mix, rng, rng.randf_range(0.0, 0.105), 0.14, 0.029, 0.65)
		&"shingle":
			for i: int in 19:
				var at: float = rng.randf_range(0.0, 0.13)
				_rustle(mix, rng, at, 0.34, 0.005, 0.66)
				_tone(mix, at, rng.randf_range(480.0, 2100.0), 0.095, 0.006)
		&"sand":
			_rustle(mix, rng, 0.018, 0.33, 0.059, 0.23)
		&"earth":
			_rustle(mix, rng, 0.008, 0.34, 0.042, 0.48)
			_rustle(mix, rng, 0.053, 0.21, 0.021, 0.33)
	if surface in [&"water", &"wet_rock"]:
		var gain: float = 1.0 if surface == &"water" else 0.42
		_rustle(mix, rng, 0.01, 0.47 * gain, 0.064, 0.69)
		for i: int in 11:
			_tone(mix, rng.randf_range(0.009, 0.14), rng.randf_range(270.0, 1370.0),
					0.105 * gain, 0.016, 8.0)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(mix.size() * 2)
	for i: int in mix.size():
		var fade: float = minf(1.0, float(mix.size() - i) / 300.0)
		pcm.encode_s16(i * 2, roundi(tanh(mix[i] * 1.65) * 32767.0 * fade))
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = pcm
	return sound


static func _tone(mix: PackedFloat32Array, at: float, hz: float, strength: float,
		decay: float, rise: float = 0.0) -> void:
	var start: int = roundi(at * RATE)
	for i: int in range(start, mini(mix.size(), start + int(decay * RATE * 5))):
		var t: float = float(i - start) / RATE
		mix[i] += strength * sin(TAU * hz * t * (1.0 + t * rise)) * exp(-t / decay)


static func _rustle(mix: PackedFloat32Array, rng: RandomNumberGenerator, at: float,
		strength: float, decay: float, brightness: float) -> void:
	var start: int = roundi(at * RATE)
	var filtered: float = 0.0
	for i: int in range(start, mini(mix.size(), start + int(decay * RATE * 5))):
		var t: float = float(i - start) / RATE
		filtered = lerpf(filtered, rng.randf_range(-1.0, 1.0), brightness)
		mix[i] += filtered * minf(1.0, t * 550.0) * strength * exp(-t / decay)
