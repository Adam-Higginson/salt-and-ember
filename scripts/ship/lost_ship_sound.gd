class_name LostShipSound
extends Node3D
## Everything the lost Salt and Ember sounds like. Lost: the fog's own drone,
## timber, a bell nobody rings, and a captain murmuring behind a door. Lit: open
## sea, wind, sails and the tune's last note. The beds follow the great lantern
## ([GreatLanternRelit]) and the few values below, never a timer, so a skipped
## scene or a loaded voyage sounds right at once.
##
## The sounds are made by tools/audio/ship_sounds.py. The arrival and the music
## after it are placeholders.

const FOLDER: String = "res://assets/audio/ship/"
const FOG: String = "res://assets/audio/grave/fog_dread.ogg"
const DEEP: String = "res://assets/audio/grave/deep_dread.ogg"
const SWELL: String = "res://assets/audio/sea/open_swell.wav"
const WIND: String = "res://assets/audio/sea/soft_wind.wav"
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const FLARE: AudioStream = preload("res://assets/audio/grave/flare.ogg")
## Made while she's in the scene, and taken away with her.
const OUTSIDE_BUS: StringName = &"ShipOutside"
const INSIDE_BUS: StringName = &"ShipInside"
const MURMUR_BUS: StringName = &"ShipMurmur"
const SILENT_DB: float = -60.0
const CREAKS: Array[StringName] = [&"hull_creak_1", &"hull_creak_2", &"hull_creak_3",
		&"hull_creak_4"]
const MURMURS: Array[StringName] = [&"captain_murmur_1", &"captain_murmur_2",
		&"captain_murmur_3"]
const KNOCKS: Array[StringName] = [&"door_knock_1", &"door_knock_2"]
## How long in the fog before its drone draws back, in seconds: the calls in it
## come round at the same times, and would be learned.
const LEARNED_AFTER: float = 90.0

@export var relit: GreatLanternRelit
@export var player: Player3D
@export var storm: StormWall
@export_group("Where from")
@export var bell_at: Vector3 = Vector3(2.95, 8.0, 5.93)
## The captain's voice comes from the door until it's open.
@export var door_at: Vector3 = Vector3(1.9, 7.6, 6.3)
@export var captain_at: Vector3 = Vector3(1.9, 7.6, 8.4)
@export var stove_at: Vector3 = Vector3(0.0, 1.66, 3.16)
@export_group("Gaps, in seconds")
@export var bell_gap: Vector2 = Vector2(18.0, 30.0)
@export var murmur_gap: Vector2 = Vector2(7.0, 12.0)
@export var creak_gap: Vector2 = Vector2(9.0, 21.0)
@export var knock_gap: Vector2 = Vector2(9.0, 18.0)

## 1 on deck, 0 below it or behind a wall.
var outside: float = 1.0
## 1 in the captain's cabin, with the door open.
var cabin: float = 0.0
var captain_murmurs: bool = false
var door_knocks: bool = false
## How well the furnace burns, 0 to 1.
var stove: float = 0.0
## How much of the fog's drone there is, 0 to 1. Drop it for a quiet line.
var dread: float = 1.0
## Out on the water with nothing near you: only the sea, the wind and the fog, or her
## timbers and her bell would give her away.
var alone: bool = false
## Whether the music under way may play. False fades it out quickly.
var music: bool = true

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _beds: Dictionary[StringName, AudioStreamPlayer] = {}
var _fire: AudioStreamPlayer3D
var _murmur: AudioStreamPlayer3D
var _bell: AudioStreamPlayer3D
var _music: AudioStreamPlayer
var _arrival: AudioStream
var _made: Array[StringName] = []
var _outside_filter: AudioEffectLowPassFilter
var _murmur_filter: AudioEffectLowPassFilter
var _bell_in: float = 9.0
var _murmur_in: float = 3.0
var _creak_in: float = 5.0
var _knock_in: float = 2.0
var _lost_for: float = 0.0
var _flame_was: float = 0.0
var _clearing_was: float = 0.0
# Whether the flame has caught, and not yet flared: when it sinks, all goes quiet.
var _caught: bool = false
var _hush: float = 0.0
var _flashes: int = 0
var _ready_to_mix: bool = false
var _ducked: float = 0.0
var _ducking: Tween
var _shut: float = 0.0


func _ready() -> void:
	Seeding.apply(_rng, self, &"lost_ship_sound")
	_outside_filter = _make_bus(OUTSIDE_BUS, Ambience.BUS)
	_murmur_filter = _make_bus(MURMUR_BUS, &"Master")
	_make_bus(INSIDE_BUS, &"Master")
	var space: AudioEffectReverb = AudioEffectReverb.new()
	space.room_size = 0.25
	space.damping = 0.8
	space.wet = 0.1
	var inside: int = AudioServer.get_bus_index(INSIDE_BUS)
	AudioServer.add_bus_effect(inside, space)
	for bed: Array in [[&"fog", FOG], [&"deep", DEEP], [&"swell", SWELL], [&"wind", WIND],
			[&"air", FOLDER + "sea_air.ogg"], [&"under_way", FOLDER + "under_way.ogg"]]:
		var bed_name: StringName = bed[0]
		var path: String = bed[1]
		_beds[bed_name] = _make_bed(path, &"Master" if bed_name == &"under_way" else OUTSIDE_BUS)
	_fire = _make_spot(stove_at, INSIDE_BUS, 3.0, 18.0)
	_fire.stream = _looping("stove_fire")
	_murmur = _make_spot(door_at, MURMUR_BUS, 3.0, 16.0)
	_murmur.max_db = -4.0  # it carries across the deck, and never shouts in the room
	_bell = _make_spot(bell_at, OUTSIDE_BUS, 7.0, 60.0)
	_bell.stream = BELL
	_arrival = _sound(&"arrival")  # ready before the flame is
	_music = AudioStreamPlayer.new()
	add_child(_music)
	if storm != null and storm.has_signal(&"struck"):
		storm.connect(&"struck", _on_struck)
	_flame_was = _flame()
	_clearing_was = _clearing()


func _exit_tree() -> void:
	for bus: StringName in _made:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.remove_bus(index)
	_made.clear()


func _process(delta: float) -> void:
	_follow_the_flame(delta)
	_mix(delta)
	_call_out(delta)


## Plays the sound called [param sound] (a file in [constant FOLDER], without its
## ending) at [param where] in the world, never louder than [param loudest] however
## near the camera is. Nothing if there isn't one.
func play_at(sound: StringName, where: Vector3, db: float = 0.0, loudest: float = 3.0) -> void:
	var stream: AudioStream = _sound(sound)
	if stream == null:
		return
	var spot: AudioStreamPlayer3D = _make_spot(where, _bus_at(where), 6.0, 45.0)
	spot.stream = stream
	spot.volume_db = db
	spot.max_db = loudest
	spot.finished.connect(spot.queue_free)
	spot.play()


## Plays the sound called [param sound] close to, from nowhere in particular.
func play(sound: StringName, db: float = 0.0) -> void:
	_play_stream(_sound(sound), db)


func _play_stream(stream: AudioStream, db: float, bus: StringName = &"Master") -> void:
	if stream == null:
		return
	var once: AudioStreamPlayer = AudioStreamPlayer.new()
	once.stream = stream
	once.volume_db = db
	once.bus = bus
	add_child(once)
	once.finished.connect(once.queue_free)
	once.play()


## The thunder of a bolt close by, hard on its light.
func thunder_close() -> void:
	await get_tree().create_timer(0.45, false).timeout
	_play_stream(_sound(&"thunder_far"), -2.0)


## Somebody rings the bell: louder and clearer than the swell does it.
func ring() -> void:
	_bell_in = maxf(_bell_in, bell_gap.x)
	_ring(0.8, -3.0)


## Everything outside drops by [param db] for [param seconds], so something else is heard.
func duck(db: float, seconds: float) -> void:
	if _ducking != null:
		_ducking.kill()
	_ducking = create_tween()
	_ducking.tween_property(self, ^"_ducked", db, 0.12)
	_ducking.tween_interval(seconds)
	_ducking.tween_property(self, ^"_ducked", 0.0, 0.8)


## Out of silence, and out of the water: dull and then clear, over [param seconds].
func open_up(seconds: float) -> void:
	_shut = 1.0
	create_tween().tween_property(self, ^"_shut", 0.0, seconds)


## Nothing at all until [method open_up].
func shut() -> void:
	_shut = 1.0


## Whether the great lantern has the ship back.
func is_lit() -> bool:
	return _spread() > 0.02


# The flame catches, sinks until it's nearly gone, and flares. In the sinking
# every sound there is stops. A skip goes past it all and none of this plays.
func _follow_the_flame(delta: float) -> void:
	var flame: float = _flame()
	var spread: float = _spread()
	if flame > 0.18 and spread < 0.01:
		_caught = true
	var sinking: bool = _caught and flame < 0.12 and spread < 0.01
	if flame > 0.5 and _flame_was <= 0.5 and spread < 0.3 and _caught:
		_caught = false
		_play_stream(FLARE, -2.0)
		_music.stream = _arrival
		_music.volume_db = -5.0
		if _music.stream != null:
			_music.play()
	if flame <= 0.0:
		_caught = false
	_hush = move_toward(_hush, 1.0 if sinking else 0.0, delta / (0.35 if sinking else 1.2))
	_flame_was = flame
	var clearing: float = _clearing()
	# Not on a jump: a skip has no sails filling in it.
	if clearing - _clearing_was < 0.1:
		for sail: Array in [[0.12, &"sail_1"], [0.38, &"sail_2"], [0.72, &"sail_1"]]:
			var at: float = sail[0]
			var sound: StringName = sail[1]
			if _clearing_was < at and clearing >= at:
				# From everywhere: the camera is off in the fog as she fills them.
				play(sound, -9.0)
		if _clearing_was < 0.3 and clearing >= 0.3:
			_play_stream(BELL, -12.0)
	_clearing_was = clearing


func _mix(delta: float) -> void:
	var clearing: float = _clearing()
	var lost: float = 1.0 - smoothstep(0.0, 0.55, _spread())
	var walls: float = clampf(1.0 - outside, 0.0, 1.0)
	_lost_for += delta * lost * outside
	var learned: float = db_to_linear(-6.0 * smoothstep(LEARNED_AFTER, LEARNED_AFTER + 20.0,
			_lost_for))
	# How much of the fog is with you: all of it on deck, hardly any below.
	var fog: float = lerpf(lerpf(0.1, 0.45, cabin), 1.0, outside)
	var loud: float = 1.0 - _hush
	_glide(&"fog", -14.0, lost * fog * dread * learned * loud, delta)
	_glide(&"deep", -20.0, lost * walls * (1.0 - stove) * dread * loud, delta)
	_glide(&"swell", lerpf(-20.0, -9.0, clearing), loud, delta)
	_glide(&"wind", lerpf(-25.0, -7.0, clearing), loud * lerpf(0.35, 1.0, outside), delta)
	_glide(&"air", -26.0, clearing * loud * outside, delta)
	var going: float = smoothstep(0.5, 1.0, clearing) if music else 0.0
	_glide(&"under_way", -11.0, going * lerpf(0.55, 1.0, outside), delta, 1.4 if music else 0.25)
	if not music and _music.playing:
		_music.volume_db -= 120.0 * delta
		if _music.volume_db < SILENT_DB:
			_music.stop()
	var share: float = 1.0 - exp(-delta * 4.0) if _ready_to_mix else 1.0
	_glide_filter(_outside_filter, _hz(lerpf(450.0, 900.0, cabin), 20000.0,
			minf(outside, 1.0 - _shut)), share)
	# The quiet before the flame flares takes everything with it, at once: whatever
	# was already sounding too.
	var hushed: float = linear_to_db(maxf(loud, 0.0001))
	var at_once: float = 1.0 if _hush > 0.0 else share
	_set_bus_db(OUTSIDE_BUS, lerpf(lerpf(-8.0, -3.0, cabin), 0.0, outside) + hushed
			- _ducked - 60.0 * _shut, 1.0 if _shut > 0.0 or _ducked > 0.0 else at_once)
	_set_bus_db(INSIDE_BUS, hushed, at_once)
	# Through the door, through the deck, or there in the room with him.
	_glide_filter(_murmur_filter, _hz(lerpf(400.0, 900.0, outside), 20000.0, cabin), share)
	_set_bus_db(MURMUR_BUS, linear_to_db(maxf(loud, 0.001)) + 3.0 * cabin, 1.0)
	_murmur.position = door_at.lerp(captain_at, cabin)
	_burn(delta)
	_ready_to_mix = true


func _burn(delta: float) -> void:
	var goal: float = linear_to_db(maxf(stove * (1.0 - _hush), 0.001)) - 10.0
	_fire.volume_db = move_toward(_fire.volume_db, goal, delta * 40.0) if _ready_to_mix else goal
	if stove > 0.0 and not _fire.playing and _fire.stream != null:
		_fire.play()
	elif stove <= 0.0 and _fire.playing and _fire.volume_db < -50.0:
		_fire.stop()


# The bell, the captain, his door and the timbers, each when it's due.
func _call_out(delta: float) -> void:
	if alone:
		return
	var quiet: bool = _hush > 0.0 or _flame() > 0.0
	_bell_in -= delta
	_murmur_in -= delta
	_creak_in -= delta
	_knock_in -= delta
	if _bell_in <= 0.0:
		_bell_in = _rng.randf_range(bell_gap.x, bell_gap.y)
		if not quiet and not is_lit():
			_ring(0.62, -7.0)
			# He answers it, and never talks across it.
			_murmur_in = 3.0
	if _murmur_in <= 0.0:
		_murmur_in = _rng.randf_range(murmur_gap.x, murmur_gap.y)
		if captain_murmurs and not quiet:
			_murmur.stream = _sound(MURMURS[_rng.randi() % MURMURS.size()])
			_murmur.volume_db = 0.0
			if _murmur.stream != null:
				_murmur.play()
	if _knock_in <= 0.0:
		_knock_in = _rng.randf_range(knock_gap.x, knock_gap.y)
		if door_knocks and not quiet:
			play_at(KNOCKS[_rng.randi() % KNOCKS.size()], door_at, -6.0)
	if _creak_in <= 0.0:
		_creak_in = _rng.randf_range(creak_gap.x, creak_gap.y)
		if _hush <= 0.0 and player != null:
			var side: float = _rng.randf_range(0.0, TAU)
			var off: Vector3 = Vector3(cos(side) * 5.0, 2.0, sin(side) * 5.0)
			# Under way she's easy, and hardly complains.
			play_at(CREAKS[_rng.randi() % CREAKS.size()], player.global_position + off,
					lerpf(lerpf(-13.0, -9.0, outside), -17.0, _clearing()))


func _ring(pitch: float, db: float) -> void:
	_bell.pitch_scale = pitch
	_bell.volume_db = db
	_bell.play()


# Lightning. Thunder answers one flash in three, a good while after.
func _on_struck() -> void:
	_flashes += 1
	if alone or _flashes % 3 != 1 or _clearing() > 0.3:
		return
	await get_tree().create_timer(2.5, false).timeout
	if _flame() <= 0.0:
		var far: AudioStream = _sound(&"thunder_far")
		_play_stream(far, -12.0, OUTSIDE_BUS)


func _flame() -> float:
	return relit.flame if relit != null else 0.0


func _spread() -> float:
	return relit.spread if relit != null else 0.0


func _clearing() -> float:
	return relit.clearing if relit != null else 0.0


# A sound in the open air is muffled below with the rest of it.
func _bus_at(where: Vector3) -> StringName:
	if player == null:
		return OUTSIDE_BUS
	var near: bool = where.distance_to(player.global_position) < 7.0
	return INSIDE_BUS if near and outside < 0.5 else OUTSIDE_BUS


# Between two pitches as the ear has it: by ratio.
func _hz(low: float, high: float, share: float) -> float:
	return low * pow(high / low, clampf(share, 0.0, 1.0))


func _glide(bed: StringName, full_db: float, gain: float, delta: float,
		seconds: float = 0.8) -> void:
	var player_: AudioStreamPlayer = _beds[bed]
	if player_.stream == null:
		return
	var goal: float = db_to_linear(full_db) * clampf(gain, 0.0, 1.0)
	var now: float = db_to_linear(player_.volume_db)
	if _hush > 0.0:
		seconds = minf(seconds, 0.12)  # quiet comes quickly
	var share: float = 1.0 - exp(-delta / (seconds * 0.5)) if _ready_to_mix else 1.0
	player_.volume_db = maxf(linear_to_db(maxf(lerpf(now, goal, share), 0.0001)), -80.0)


func _glide_filter(filter: AudioEffectLowPassFilter, goal: float, share: float) -> void:
	filter.cutoff_hz = filter.cutoff_hz * pow(goal / filter.cutoff_hz, share)


func _set_bus_db(bus: StringName, goal: float, share: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, lerpf(AudioServer.get_bus_volume_db(index), goal, share))


# A bus of our own, with a low-pass on it, that leaves when we do.
func _make_bus(bus: StringName, sends_to: StringName) -> AudioEffectLowPassFilter:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus)
		_made.append(bus)
	AudioServer.set_bus_send(index, sends_to if AudioServer.get_bus_index(sends_to) >= 0
			else &"Master")
	for i: int in range(AudioServer.get_bus_effect_count(index) - 1, -1, -1):
		AudioServer.remove_bus_effect(index, i)
	var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	filter.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(index, filter)
	return filter


func _make_bed(path: String, bus: StringName) -> AudioStreamPlayer:
	var bed: AudioStreamPlayer = AudioStreamPlayer.new()
	bed.bus = bus
	bed.volume_db = -80.0
	add_child(bed)
	if Ambience.has_sound(path):
		bed.stream = BedLoop.looping_copy(path)
		bed.play()
	return bed


func _make_spot(where: Vector3, bus: StringName, near: float, far: float) -> AudioStreamPlayer3D:
	var spot: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	spot.bus = bus
	spot.unit_size = near
	spot.max_distance = far
	spot.area_mask = 0  # no zone moves it to a bus of its own
	add_child(spot)
	spot.global_position = where
	return spot


func _sound(sound: StringName) -> AudioStream:
	var path: String = FOLDER + sound + ".ogg"
	return load(path) as AudioStream if Ambience.has_sound(path) else null


func _looping(sound: String) -> AudioStream:
	var path: String = FOLDER + sound + ".ogg"
	return BedLoop.looping_copy(path) if Ambience.has_sound(path) else null
