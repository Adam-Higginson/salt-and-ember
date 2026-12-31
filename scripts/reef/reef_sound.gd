class_name ReefSound
extends Node
## The sound of the reef (#1143): the swimmer's splashes, strokes and bubbles, and layers that
## cross-fade by how deep the camera is: the island's own ambience, then the hush and crackle
## of the reef, then the groan of the deep off the lip.
##
## Going under muffles the [constant Ambience.BUS] bus, where the island's sounds play (through
## [member Ambience.submerged] where there is an [Ambience]). These sounds play past it, on
## Master. The muffle is always taken off again ashore and on leaving the tree.

const OWN: String = "res://assets/audio/reef/"
const GRAVE: String = "res://assets/audio/grave/"
## The twins' own recorded gasps: third-party art, so not there on a fresh clone or in CI.
const GASP_GIRL: String = "res://assets/third_party/elevenlabs/rescue/gasp_girl.ogg"
const GASP_BOY: String = "res://assets/third_party/elevenlabs/rescue/gasp_boy.ogg"
## The camera is under once this far below the surface, and out once this far above, in metres:
## a bob at the surface doesn't flicker.
const UNDER_AT: float = 0.06
const OUT_AT: float = -0.05
## How long the layers take to change over, in seconds.
const EASE: float = 0.25
## The deep comes in between these depths of the camera, in metres.
const DEEP_FROM: float = 16.0
const DEEP_FULL: float = 26.0
## The island heard through water: what gets through, and how much quieter.
const MUFFLED_HZ: float = 320.0
const OPEN_HZ: float = 20000.0
const MUFFLED_DB: float = -8.0
const SILENT: float = -60.0
const VOICES: int = 10
## The great chain, taking the strain: a ship's timbers, slowed to half.
const GROAN: String = "res://assets/audio/ship/bow_groan.ogg"
## Faster than this going in is a plunge, in metres a second.
const PLUNGE_SPEED: float = 4.5
## A person on the jetty takes a step this far apart, and is heard this near, in metres.
const STRIDE: float = 0.65
const HEARD: float = 14.0
## Where the falls come down into the sea, and how far their rumble carries under it, in metres:
## something to follow to the cave behind them.
const FALLS: Vector3 = Vector3(4.6, -2.6, -2.0)
const FALLS_CARRY: float = 30.0

@export var swimmer: ReefSwimmer
@export var optics: ReefOptics
## For the shimmer when a shoal takes you in.
@export var life: ReefLife
## For its lanterns waking and its breathing hole.
@export var garden: ReefGarden
## Out by the end of the sea the island goes quiet, and the great chain groans.
@export var edge: ReefEdge
## The reef falls quiet going into it.
@export var cut: ReefCut

## How far under the water the ears are, 0 in the air to 1.
var wet: float = 0.0
## Shelter from the open reef, set by the bay passage at the listener.
var cavern: float = 0.0
## Whether the ears count as under.
var is_under: bool = false

var _hum: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _abyss: AudioStreamPlayer
var _thin: AudioStreamPlayer
var _lapping: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _falls: AudioStreamPlayer3D
var _hush: float = 1.0
var _groaned: bool = false
var _voices: Array[AudioStreamPlayer] = []
var _turns: Dictionary[StringName, int] = {}
var _streams: Dictionary[String, AudioStream] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _ambience: Ambience
var _muffling: bool = false
var _beat_in: float = 0.0
var _bubble_in: float = 3.0
var _next_voice: int = 0
# Where each person near the water last stepped.
var _stepped: Dictionary[int, Vector3] = {}
var _look_in: float = 0.0


func _ready() -> void:
	process_priority = 50
	_hum = _loop(GRAVE + "deep_water.ogg")
	_crackle = _loop(OWN + "reef_crackle.ogg")
	_abyss = _loop(OWN + "abyss.ogg")
	_thin = _loop(OWN + "thin.ogg")
	_lapping = _loop(OWN + "lapping.ogg")
	_rush = _loop(OWN + "current.ogg")
	_falls = AudioStreamPlayer3D.new()
	_falls.stream = _looped(OWN + "falls_below.ogg")
	_falls.unit_size = 6.0
	_falls.max_distance = FALLS_CARRY
	_falls.max_db = -6.0
	_falls.attenuation_filter_cutoff_hz = 20500.0
	_falls.position = FALLS
	add_child(_falls)
	for i: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	var found: Array[Node] = get_tree().root.find_children("*", "Node", true, false)
	for node: Node in found:
		if node is Ambience:
			_ambience = node as Ambience
	if swimmer != null:
		swimmer.entered.connect(_went_in)
		swimmer.dived.connect(_dived)
		swimmer.surfaced.connect(_surfaced)
		swimmer.stroked.connect(_stroked)
		swimmer.pushed_off.connect(_pushed_off)
		swimmer.leapt.connect(_leapt)
		swimmer.came_ashore.connect(_came_ashore)
		swimmer.breath_spent.connect(func() -> void: play(GRAVE + "breath_out.ogg", -12.0))
	if life != null:
		life.joined.connect(func(_at: Vector3) -> void:
			play(OWN + "shimmer.wav", -18.0, 1.0, 0.0))
		life.beckoned.connect(func(_at: Vector3) -> void:
			play(OWN + "shimmer.wav", -14.0, 1.0, 0.0))
	if garden != null:
		garden.lantern_woke.connect(func(_at: Vector3) -> void:
			play(OWN + "lantern_wake.wav", -11.0, 1.0, 0.0))
		garden.vent_gathered.connect(func() -> void: play(GRAVE + "stir.ogg", -8.0, 0.8))
		garden.vent_threw.connect(func() -> void: play(OWN + "plunge_body.wav", -6.0, 1.15))


func _exit_tree() -> void:
	# The bus outlives this scene: never leave it muffled.
	if _muffling:
		_muffle(0.0)
		_muffling = false


func _process(delta: float) -> void:
	var depth: float = -10.0
	if optics != null:
		depth = optics.camera_depth
	var swims: bool = swimmer == null or swimmer.is_swimming()
	update(delta, depth, swims, swimmer.need() if swimmer != null else 0.0)
	if wet > 0.5:
		_hear_the_jetty(delta)
	_falls.volume_db = maxf(-7.0 + linear_to_db(maxf(wet * _hush, 0.0001)), SILENT)
	if _falls.playing != (wet > 0.01):
		_falls.playing = wet > 0.01


## Moves the layers on: the camera [param depth] under (above zero is under water), whether
## the swimmer is in the water, and how short of breath they are.
func update(delta: float, depth: float, swims: bool, need: float) -> void:
	if not swims:
		is_under = false
	elif is_under:
		is_under = depth > OUT_AT
	else:
		is_under = depth > UNDER_AT
	wet = move_toward(wet, 1.0 if is_under else 0.0, delta / EASE)
	if is_instance_valid(_ambience):
		_ambience.submerged = is_under
	elif wet > 0.0 or _muffling:
		_muffle(wet)
		_muffling = wet > 0.0
	var deep: float = smoothstep(DEEP_FROM, DEEP_FULL, depth)
	var short: float = clampf(need, 0.0, 1.0) if is_under else 0.0
	var alone: bool = swimmer != null
	# A held breath as they fall, so that the water is the biggest thing in it.
	_hush = move_toward(_hush, 0.3 if alone and swimmer.is_diving_in() else 1.0, delta * 3.0)
	var out: float = edge.close if edge != null else 0.0
	var left: float = _hush * (1.0 - 0.7 * out)
	if is_instance_valid(_ambience) and left < 1.0 and not is_under:
		# The ambience sets its bus afresh every frame, before this.
		var bus: int = AudioServer.get_bus_index(Ambience.BUS)
		AudioServer.set_bus_volume_db(bus, AudioServer.get_bus_volume_db(bus) + linear_to_db(left))
	_set_layer(_lapping, (1.0 - wet) if swims else 0.0, -13.0)
	var going: float = swimmer.current.length() if alone and swims else 0.0
	_set_layer(_rush, wet * smoothstep(0.5, 3.4, going), -11.0)
	# The deep empties out: its groan is all that's left in it.
	var shut: float = cut.hush if cut != null else 0.0
	deep = maxf(deep, maxf(out, shut))
	_groan(out)
	_set_layer(_hum, wet * (1.0 - 0.5 * short) * (1.0 - 0.8 * deep), -20.0 - 6.0 * cavern)
	_set_layer(_crackle, wet * (1.0 - deep) * (1.0 - 0.7 * short), -6.0 - 15.0 * cavern)
	# In the cut even that holds its breath, for what is breathing in there.
	_set_layer(_abyss, wet * maxf(deep, cavern * 0.56) * (1.0 - 0.7 * shut), -13.0)
	_set_layer(_thin, short * short, -36.0)
	_heart(delta, short)
	_breathe(delta)


## Plays the sound at [param path] once, at [param volume] decibels.
func play(path: String, volume: float, pitch: float = 1.0, stray: float = 0.06) -> void:
	var voice: AudioStreamPlayer = _voices[_next_voice]
	for other: AudioStreamPlayer in _voices:
		if not other.playing:
			voice = other
			break
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _stream(path)
	voice.volume_db = volume
	voice.pitch_scale = pitch * _random.randf_range(1.0 - stray, 1.0 + stray)
	voice.play()


# Any of a few, never the same twice running.
func _one_of(named: StringName, paths: Array[String], volume: float, pitch: float = 1.0) -> void:
	var last: int = _turns.get(named, -1)
	var turn: int = (last + _random.randi_range(1, paths.size() - 1)) % paths.size() if last >= 0 \
			else _random.randi() % paths.size()
	_turns[named] = turn
	play(paths[turn], volume, pitch)


func _splash(volume: float, pitch: float = 1.0) -> void:
	_one_of(&"splash", [OWN + "splash_1.wav", OWN + "splash_2.wav", OWN + "splash_3.wav"],
			volume, pitch)


func _bubbles(volume: float) -> void:
	_one_of(&"bubbles", [OWN + "bubbles_1.wav", OWN + "bubbles_2.wav", OWN + "bubbles_3.wav",
			OWN + "bubbles_4.wav"], volume)


func _went_in(_at: Vector3, speed: Vector3, headfirst: bool) -> void:
	var fast: float = speed.length()
	# Only falling in is a plunge: running in, or a hop, is a splash.
	if not headfirst and (-speed.y < 3.2 or (swimmer != null and not swimmer.is_under())):
		_splash(lerpf(-19.0, -10.0, clampf(fast / PLUNGE_SPEED, 0.0, 1.0)))
		return
	var hard: float = clampf((fast - PLUNGE_SPEED) / 7.0, 0.0, 1.0)
	# A flat landing slaps as well.
	play(OWN + "plunge_body.wav", lerpf(-7.0, -3.0, hard))
	play(GRAVE + "plunge.ogg", lerpf(-16.0, -11.0, hard), 1.1)
	if not headfirst:
		_splash(-11.0, 0.8)


func _dived(_at: Vector3) -> void:
	_splash(-17.0, 0.85)
	_bubbles(-18.0)


func _surfaced(_at: Vector3, speed: float) -> void:
	_burst(lerpf(-19.0, -9.0, clampf(speed / 3.5, 0.0, 1.0)))
	if swimmer != null and swimmer.breath < 0.55:
		_gasp(lerpf(-9.0, -15.0, swimmer.breath / 0.55))


# The playing twin's own gasp where the recordings are, and our made ones where they aren't.
func _gasp(volume: float) -> void:
	var own: String = GASP_GIRL if Game.look == PlayerLook.Body.GIRL else GASP_BOY
	if ResourceLoader.exists(own):
		play(own, volume, 1.0, 0.02)
		return
	_one_of(&"gasp", [OWN + "gasp.wav", OWN + "gasp_2.wav", OWN + "gasp_3.wav"], volume)


func _stroked(_at: Vector3, strength: float) -> void:
	var push: float = clampf(strength, 0.0, 1.0)
	if swimmer != null and swimmer.is_under():
		_one_of(&"stroke", [OWN + "swim_1.wav", OWN + "swim_2.wav", GRAVE + "stroke.ogg"],
				lerpf(-19.0, -11.0, push), lerpf(0.92, 1.12, push))
		if _random.randf() < 0.25:
			_bubbles(-24.0)
	else:
		_one_of(&"lap", [OWN + "lap_1.wav", OWN + "lap_2.wav", OWN + "lap_3.wav",
				OWN + "lap_4.wav"], lerpf(-19.0, -9.0, push), lerpf(0.95, 1.12, push))


func _pushed_off(_at: Vector3) -> void:
	play(OWN + "sand_puff.wav", -13.0)
	_bubbles(-18.0)


func _burst(volume: float) -> void:
	_one_of(&"burst", [OWN + "surface_burst.wav", OWN + "surface_burst_2.wav",
			OWN + "surface_burst_3.wav"], volume)


func _leapt(_at: Vector3, speed: float) -> void:
	_burst(lerpf(-16.0, -8.0, clampf(speed / 6.0, 0.0, 1.0)))


func _came_ashore(_at: Vector3) -> void:
	_splash(-22.0, 1.3)


# Once each time they go out there, heard only from under the water.
func _groan(out: float) -> void:
	if out < 0.15:
		_groaned = false
	elif out > 0.55 and wet > 0.5 and not _groaned:
		_groaned = true
		play(GROAN, -9.0, 0.55, 0.02)


func _heart(delta: float, short: float) -> void:
	_beat_in -= delta
	if short <= 0.05 or _beat_in > 0.0:
		return
	_beat_in = lerpf(1.2, 0.65, short)
	play(GRAVE + "heart.ogg", lerpf(-24.0, -13.0, short))


func _breathe(delta: float) -> void:
	if swimmer == null or not swimmer.is_under() or not is_under:
		return
	_bubble_in -= delta
	if _bubble_in <= 0.0:
		_bubble_in = _random.randf_range(3.5, 7.0)
		_bubbles(-25.0)


# Somebody walking on the boards above, heard through the water.
func _hear_the_jetty(delta: float) -> void:
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = 0.1
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for node: Node in get_tree().get_nodes_in_group(Onlooker.GROUP):
		var person: Node3D = node.get_parent() as Node3D
		if person == null:
			continue
		var spot: Vector3 = person.global_position
		var far: float = spot.distance_to(camera.global_position)
		if far > HEARD or spot.y < 0.4 or ReefBed.at(Vector2(spot.x, spot.z)).x > -0.5:
			continue
		var id: int = person.get_instance_id()
		var last: Vector3 = _stepped.get(id, spot)
		var moved: float = spot.distance_to(last)
		if not _stepped.has(id) or moved > 3.0:
			_stepped[id] = spot
		elif moved > STRIDE:
			_stepped[id] = spot
			_one_of(&"step", [OWN + "wood_step_1.wav", OWN + "wood_step_2.wav",
					OWN + "wood_step_3.wav"], lerpf(-14.0, -26.0, far / HEARD))


func _muffle(how: float) -> void:
	var bus: int = AudioServer.get_bus_index(Ambience.BUS)
	if bus < 0:
		return
	AudioServer.set_bus_volume_db(bus, MUFFLED_DB * how)
	if AudioServer.get_bus_effect_count(bus) == 0:
		return
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0) \
			as AudioEffectLowPassFilter
	if filter != null:
		filter.cutoff_hz = exp(lerpf(log(OPEN_HZ), log(MUFFLED_HZ), how))


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream
	return _streams[path]


func _loop(path: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = _looped(path)
	player.volume_db = SILENT
	add_child(player)
	return player


func _looped(path: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = (load(path) as AudioStreamOggVorbis).duplicate() \
			as AudioStreamOggVorbis
	stream.loop = true
	return stream


# Loops only run while they can be heard.
func _set_layer(player: AudioStreamPlayer, share: float, full: float) -> void:
	if share <= 0.001:
		if player.playing:
			player.stop()
		return
	player.volume_db = maxf(full + linear_to_db(share), SILENT)
	if not player.playing and player.is_inside_tree():
		player.play(_random.randf() * player.stream.get_length())
