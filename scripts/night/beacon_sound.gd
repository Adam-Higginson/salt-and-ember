extends Node
## The harbour falls silent in stages. Only the island's own rain and wind
## players are ducked, so the twins' footfalls and voices stay close.

const Recordings = preload("res://scripts/night/night_recordings.gd")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const WIND: AudioStream = preload("res://assets/audio/sea/soft_wind.wav")
const DIP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const LINK: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")
const RATE: int = 16000

var _wind: BedLoop
var _wind_db: float
var _ambience: Ambience
var _rain: AudioStreamPlayer
var _rain_pitch: float
var _rain_drop: float = 0.0
var _active: bool = false
var _sequence: Tween
var _peal: Tween
var _gale: AudioStreamPlayer
var _surf: AudioStreamPlayer
var _walker: Player3D
var _cry: AudioStream
var _pant: AudioStream
var _surge: AudioStream
var _breath: AudioStreamWAV
var _steam: AudioStreamWAV


func setup(storm: IslandStorm) -> void:
	_wind = storm.get_node_or_null(^"../SoundBed/Wind") as BedLoop
	_ambience = storm.weather.get_node(^"Ambience") as Ambience
	_rain = _ambience.get_node(^"Rain") as AudioStreamPlayer
	process_priority = _ambience.process_priority + 1
	set_process(false)


func _process(delta: float) -> void:
	# Ambience writes the rain level every frame, including changes of shelter.
	_rain.volume_db = _ambience.mix.rain_volume_db(_ambience.weather.intensity) + _rain_drop
	if _walker != null:
		# Wind funnels over the exposed mill bridge and falls away under the trees.
		var pos: Vector3 = _walker.global_position
		var cover: float = smoothstep(47., 69., pos.z)
		var ridge: float = 1.0 - smoothstep(2., 12., absf(pos.x + 12.0))
		var gust: float = -10.0 + 4.0 * ridge - 14.0 * cover
		_ride(_gale, gust, delta)
		_ride(_surf, -14.0 - 12.0 * smoothstep(14., 26., pos.y), delta)


func _ride(sound: AudioStreamPlayer, db: float, delta: float) -> void:
	if is_instance_valid(sound):
		sound.volume_db = move_toward(sound.volume_db, db, 14.0 * delta)


func _bed(path: String, db: float) -> AudioStreamPlayer:
	var stream: AudioStream = Recordings.clip(path)
	if stream == null:
		return null
	var sound: AudioStreamPlayer = _play(stream, -30.0)
	create_tween().tween_property(sound, "volume_db", db, .85)
	return sound


func _exit_tree() -> void:
	release()


func start() -> void:
	_active = true
	set_process(true)
	_sequence = create_tween().set_parallel()
	if _wind != null:
		_wind_db = _wind.max_db
		_sequence.tween_property(_wind, "max_db", -60.0, 1.5)
	if _rain != null:
		_rain_pitch = _rain.pitch_scale
	_gale = _bed(Recordings.GALE, -9.0)
	_surf = _bed(Recordings.SEA, -12.0)
	_pant = Recordings.clip(Recordings.PANT)
	_surge = Recordings.clip(Recordings.SURGE)
	_sequence.tween_property(self, "_rain_drop", 1.5, 1.8)
	_sequence.tween_callback(_play.bind(LINK, -19.0, 0.42)).set_delay(1.6)
	var strain: AudioStream = Recordings.clip(Recordings.CHAIN)
	if strain != null:
		_sequence.tween_callback(_play.bind(strain, -9.0, 1.0)).set_delay(1.45)
	else:
		_sequence.tween_callback(_play.bind(_voice(false), -19.0, 1.0)).set_delay(1.75)
	_peal = create_tween().set_loops()
	_peal.tween_callback(_play.bind(BELL, -10.0, 0.74))
	_peal.tween_interval(0.68)
	_peal.tween_callback(_play.bind(BELL, -13.0, 0.79))
	_peal.tween_interval(3.7)
	# Prepare the other sounds on separate frames, before the first close-up.
	_cry = Recordings.clip(Recordings.CRY)
	if _cry == null:
		_sequence.tween_callback(func() -> void: _cry = _voice(true)).set_delay(0.3)
	_sequence.tween_callback(func() -> void: _breath = _air(false)).set_delay(0.6)
	_sequence.tween_callback(func() -> void: _steam = _air(true)).set_delay(0.9)


## The storm as it is once the bells are cut off, for starting from the climb.
func start_after_the_bells() -> void:
	start()
	_sequence.kill()
	_peal.kill()
	if _wind != null:
		_wind.max_db = -60.0


func dead_light() -> void:
	_play(_steam, -26.0)


func offshore() -> void:
	if _surf != null:
		create_tween().tween_property(_surf, "volume_db", -7.0, 3.0)


func climb(player: Player3D) -> void:
	_walker = player
	if _rain != null:
		create_tween().tween_property(_rain, "pitch_scale", _rain_pitch, 1.15)
	create_tween().tween_property(self, "_rain_drop", -1.0, 1.2)


func trees() -> void:
	var roll: AudioStream = Recordings.clip(Recordings.ROLL)
	if roll != null:
		_play(roll, -11.0, 0.86)


func cry() -> void:
	_play(_cry, -8.0)


func warning() -> void:
	_peal.kill()
	_play(BELL, -10.0, 0.72)
	_sequence = create_tween()
	_sequence.tween_interval(0.53)
	_sequence.tween_callback(_cut_bells)


func _cut_bells() -> void:
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.stream == BELL:
			player.queue_free()


func impact() -> void:
	if _surge != null:
		_play(_surge, -8.0)
	var gust: AudioStreamPlayer = _play(WIND, -18.0, 1.52)
	_sequence = create_tween().set_parallel()
	_sequence.tween_property(gust, "volume_db", -3.0, 0.32)
	_sequence.tween_property(gust, "volume_db", -60.0, 0.63).set_delay(0.35)
	_sequence.tween_callback(gust.queue_free).set_delay(1.05)
	for bed: AudioStreamPlayer in [_surf, _gale]:
		if bed != null:
			_sequence.tween_property(bed, "volume_db", -34.0, .35).set_delay(.38)
	_sequence.tween_property(self, "_rain_drop", -18.0, 0.48).set_delay(0.42)
	if _rain != null:
		_sequence.tween_property(_rain, "pitch_scale", _rain_pitch * 0.56, 0.6).set_delay(0.42)
	if _pant != null:
		_sequence.tween_callback(_play.bind(_pant, -9.0)).set_delay(1.04)
	else:
		_sequence.tween_callback(_play.bind(_breath, -15.0, 1.1)).set_delay(1.04)
		_sequence.tween_callback(_play.bind(_breath, -18.0, 0.87)).set_delay(2.12)
	_sequence.tween_callback(_play.bind(DIP, -28.0, 0.68)).set_delay(3.42)


func wrong_song() -> void:
	# Keep the original recording and tuning intact for the shrine.
	var song: AudioStreamPlayer = _play(Hum.recording(), -18.0)
	var turn: float = Hum.LENGTHS[0] + Hum.LENGTHS[1]
	var wrong: float = Hum.pitch(Hum.MELODY[2] - 1) / Hum.pitch(Hum.MELODY[2])
	_sequence = create_tween()
	_sequence.tween_interval(turn)
	_sequence.tween_property(song, "pitch_scale", wrong, 0.12)
	_sequence.tween_property(song, "volume_db", -34.0, 1.1)


func release() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	_sequence.kill()
	_peal.kill()
	if is_instance_valid(_wind):
		_wind.max_db = _wind_db
	if is_instance_valid(_rain):
		_rain.pitch_scale = _rain_pitch
	_rain_drop = 0.0
	for child: Node in get_children():
		child.queue_free()


func _play(clip: AudioStream, db: float, pitch: float = 1.0) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = clip
	player.volume_db = db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


# A strained rising vowel far out at sea, cut short. The chain answers
# much lower, with beating, inharmonic overtones as its links take the load.
func _voice(cry: bool) -> AudioStreamWAV:
	# These pitches, including their overtones, stay below 1.7 kHz.
	const VOICE_RATE: int = 6000
	var count: int = roundi(VOICE_RATE * (0.73 if cry else 2.6))
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / VOICE_RATE
		var u: float = float(i) / count
		var height: float = sin(PI * pow(u, 0.72))
		var hz: float = 82.0 + 16.0 * height + sin(17.0 * t)
		if cry:
			hz = 348.0 + 168.0 * height + 12.0 * sin(t * 39.0) + 5.0 * sin(t * 71.0)
		phase += TAU * hz / VOICE_RATE
		var tone: float = sin(phase) * 0.46
		if cry:
			tone += 0.32 * sin(2.0 * phase) + 0.15 * sin(3.0 * phase)
			tone *= smoothstep(0.0, 0.19, u) * (1.0 - smoothstep(0.86, 1.0, u))
		else:
			tone += 0.27 * sin(phase * 2.08) + 0.24 * sin(phase * 3.13)
			tone *= height * (0.72 + 0.23 * sin(phase * 0.046))
		data.encode_s16(i * 2, roundi(32767 * tone))
	return _clip(data, VOICE_RATE)


func _air(steam: bool) -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 771
	var count: int = roundi(RATE * (1.8 if steam else 0.91))
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var low: float = 0.0
	var mid: float = 0.0
	for i: int in count:
		var t: float = float(i) / RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.16)
		mid = lerpf(mid, noise, 0.57 if t < 0.3 else 0.32)
		var sound: float = (mid - low) * 1.5
		if steam:
			sound = (noise - mid) * smoothstep(0.0, 0.05, t) * exp(-2.9 * t)
		else:
			var inhale: float = smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.21, 0.31, t))
			var exhale: float = smoothstep(0.4, 0.49, t) * (1.0 - smoothstep(0.49, 0.9, t))
			sound *= inhale + exhale
		data.encode_s16(i * 2, roundi(32767 * tanh(sound)))
	return _clip(data)


func _clip(data: PackedByteArray, rate: int = RATE) -> AudioStreamWAV:
	var clip: AudioStreamWAV = AudioStreamWAV.new()
	clip.mix_rate = rate
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.data = data
	return clip
