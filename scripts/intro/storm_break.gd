class_name StormBreak
extends TheBreak
## The emergency crossing. The lantern makes the trip to the glass alone.
## Once the iron is under, the original playable sweep takes over.

const MistVoice = preload("res://scripts/weather/mist_voice.gd")
const Takes = preload("res://scripts/night/night_recordings.gd")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
const SURF: AudioStream = preload("res://assets/audio/sea/open_swell.wav")
const FRACTURE: AudioStream = preload("res://assets/audio/briar/split.wav")
const CURTAIN: Shader = preload("res://shaders/iron_curtain.gdshader")
const LastLight = preload("res://scripts/intro/last_light.gd")
const PLUME: PackedScene = preload("res://scenes/prototype/intro/iron_spray.tscn")

## How long home is safe again, in seconds.
const JOY: float = 5.2

## The guide's last position before the cut. Standalone starts use the pole.
var approach_from: Vector3 = Vector3.INF

var _thunder: AudioStreamWAV
var _flashes: FogVisitors
var _flight: Vector3
var _fall: FallingSpan
var _elapsed: float = 0.0
var _last_land: float = -1.0
var _last_sheet: Vector3 = Vector3.INF
var _rumble: float = 0.0
var _last_hit: float = -1.0
var _reach: Vector3
var _mist: ShaderMaterial
var _closing: bool = false
var _twice: bool = false
var _last: LastLight = LastLight.new()

@onready var _island: Node3D = $Island
@onready var _terrain: Terrain3D = $Island/Terrain
@onready var storm: IslandStorm = $IslandStorm
@onready var _friend: BowLantern = $Rowboat/BowPole/BowLantern
@onready var _guide: Node3D = $Guide
@onready var _shot: Camera3D = $RescueView
@onready var _fire: OmniLight3D = $Fire
@onready var _spray: SeaSplashes = $SeaSpray/Splashes
@onready var _wave: LightBurst = $LightWave
@onready var _black: ColorRect = $Screen/Black


func _ready() -> void:
	super()
	ending = null
	MistVoice.limit_peaks(self)
	# This material is local to the storm scene. Prepare the release before the shot.
	var wave: ShaderMaterial = _wave.material_override as ShaderMaterial
	wave.shader = preload("res://shaders/beacon_release.gdshader")
	var cloud: ShaderMaterial = storm.bank.material as ShaderMaterial
	wave.set_shader_parameter(&"mist", cloud.get_shader_parameter(&"billows"))
	_thunder = _rolling_thunder()
	_flashes = FogVisitors.new()
	add_child(_flashes)
	_island.visible = false
	if approach_from.is_finite():
		_guide.global_position = approach_from
		_friend.follow(_guide)
		_friend.jump_to(approach_from)
		_friend.grow_to_walking(0.01)
	add_child(_last)
	_last.setup(twin, twin_to, _shot)
	_shot.make_current()
	_frame_flight(0.0)


func begin() -> bool:
	if beat != Beat.WAITING:
		return false
	beat = Beat.HUMMING
	chain_hand.start_hum()
	_flight = _friend.face.global_position
	_guide.global_position = _flight
	if not _friend.is_following():
		_friend.follow(_guide)
	var cue: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_friend.face.direct("streaked")
	_friend.face.direct("worried")
	cue.tween_method(_frame_flight, 0.0, 1.0, 4.0)
	cue.tween_callback(_brace)
	cue.tween_method(_struggle, 0.0, 1.0, 4.8)
	cue.tween_callback(_ignite)
	cue.tween_method(_reveal, 0.0, 1.0, 5.6)
	cue.tween_callback(_we_did_it)
	cue.tween_method(_circle, 0.0, 1.0, JOY)
	cue.tween_callback(_joy_over)
	cue.tween_callback(stop_hum)
	cue.tween_interval(2.3)
	cue.tween_callback(_warning)
	cue.tween_interval(1.35)
	cue.tween_callback(_break_loose)
	return true


func _frame_flight(t: float) -> void:
	var glass: Vector3 = buoy_lamp.glass.global_position
	var start: Vector3 = _friend.face.global_position if beat == Beat.WAITING else _flight
	var end: Vector3 = glass + Vector3(-2.1, 1.05, 2.4)
	var u: float = smoothstep(0.13, 1.0, t)
	var arc: Vector3 = Vector3(-2.1 + sin(t * 13.0) * 0.5, 2.0, 0.0)
	_guide.global_position = start.lerp(end, u) + arc * sin(u * PI)
	var near: Vector3 = start + Vector3(-3.6, 1.7, 4.5)
	_shot.global_position = near.lerp(glass + Vector3(-5.5, 1.6, 4.6), u)
	_shot.look_at(_guide.global_position.lerp(glass, 0.2))
	_shot.fov = lerpf(58.0, 45.0, u)


func _brace() -> void:
	_reach = _guide.global_position
	_friend.stop_following(_guide)
	_friend.face.direct("determined")
	_friend.face.streaked = true
	_friend.face.blink()
	_friend.glide_response = 14.0


func _struggle(t: float) -> void:
	var glass: Vector3 = buoy_lamp.glass.global_position + Vector3.UP * 1.05
	var forward: Vector3 = _reach.direction_to(glass)
	var side: Vector3 = Vector3.UP.cross(forward)
	var gust: float = smoothstep(0.18, 0.31, t) * (1.0 - smoothstep(0.43, 0.82, t))
	var effort: float = smoothstep(0.0, 0.28, t) * 0.52 - gust * 0.88
	effort += smoothstep(0.55, 1.0, t) * 0.62
	var tremor: float = sin(t * 65.0) * 0.025 + sin(t * 22.0) * 0.05
	_guide.global_position = _reach + forward * effort + Vector3.UP * (tremor - gust * 0.42)
	var face: LanternFace = _friend.face
	face.rotation.y = atan2(-forward.x, -forward.z) + 0.32
	face.rotation.z = 0.13 * sin(t * 20.0) + gust * 0.38
	face.rotation.x = -0.08 - gust * 0.21 + smoothstep(0.65, 0.95, t) * 0.28
	face.swell = 1.0 - gust * 0.55 + smoothstep(0.76, 1.0, t) * 0.55
	if t < 0.36:
		face.direct("determined")
	elif t < 0.58:
		face.direct("tired")
	else:
		face.direct("determined")
	var centre: Vector3 = _reach + forward * effort * 0.67 - Vector3.UP * gust * 0.28
	_shot.global_position = centre + forward * 1.05 + side * (1.18 - t * 0.35)
	_shot.look_at(centre + forward * 0.12)
	_shot.fov = 31.0
	# Let his last effort kindle the bowl before the cut to the wide view.
	_fire.global_position = glass
	_fire.omni_range = 5.5
	_fire.light_energy = smoothstep(0.87, 1.0, t) * 5.0


func _ignite() -> void:
	storm.beacon_lit()
	buoy_lamp.light_up()
	Game.dialogue.set_flag(&"home_beacon_lit")
	Game.dialogue.set_flag(&"home_buoy_tended")
	_friend.face.rotation.x = 0.0
	_friend.face.swell = 1.0
	_friend.face.direct("tired")
	_friend.glide_response = 3.5
	_friend.give_flame(0.35)
	_fire.global_position = buoy_lamp.glass.global_position + Vector3.UP
	_wave.global_position = _fire.global_position
	_wave.visible = true
	_sound(BELL, 1.6, -8.0)
	_sound(Takes.clip(Takes.RUSH, FRACTURE), .62, -12.)
	var swell: Tween = create_tween()
	swell.tween_interval(1.31)
	swell.tween_callback(_sound.bind(Takes.clip(Takes.SURGE, FRACTURE), .81, -13.))
	storm.ease_dial(&"rain", 0.18, 2.5)
	_mist = storm.bank.material.duplicate() as ShaderMaterial
	storm.bank.material = _mist
	_friend.face.blink()


func _reveal(t: float) -> void:
	# Keep a small pulse at the glass before the front rolls across the water.
	var push: float = smoothstep(0.13, 1.0, t)
	var radius: float = lerpf(0.25, 2.8, smoothstep(0.0, 0.14, t))
	radius += 297.2 * pow(push, 1.65)
	radius += 0.12 * sin(65.0 * t) * (1.0 - smoothstep(0.12, 0.22, t))
	var burst: float = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.16, 0.7, t))
	_fire.light_energy = burst * 16.0 + 5.0 * (1.0 - smoothstep(0.0, 0.1, t))
	_fire.omni_range = 8.0 + 35.0 * smoothstep(2.0, 60.0, radius)
	if t >= 0.055:
		_island.visible = true
		var rise: float = smoothstep(0.055, 0.68, t)
		_shot.fov = 62.0
		var offset: Vector3 = Vector3(9, 4, -18).lerp(Vector3(46, 42, -98), rise)
		_shot.global_position = buoy_lamp.global_position + offset
		_shot.look_at(boat.global_position.lerp(chain.to_global(chain.top), 0.05 + rise * 0.37))
	if _friend.is_away and t > 0.36:
		_friend.send_home()
	# Fade the near shell before the lens enters it. Its moving footprint
	# on the sea stays visible from inside, all the way to the far shore.
	var centre: Vector3 = _wave.global_position
	var eye: float = _shot.global_position.distance_to(centre)
	_wave.brightness = 2.1 * smoothstep(0.0, 0.08, t) * smoothstep(0.0, eye * 0.3, eye - radius)
	_wave.spread = 1.0 - pow(1.0 - clampf(2.0 * radius / _wave.reach, 0.0, 1.0), 0.4)
	var front: Vector4 = Vector4(centre.x, centre.y, centre.z, radius)
	sea.set_instance_shader_parameter(&"beacon_front", front if t < 1.0 else Vector4.ZERO)
	_mist.set_shader_parameter(&"beacon_front", front if t < 1.0 else Vector4.ZERO)
	# Keep lamps on the far shore veiled after the air around the boat clears.
	storm.fog = 1.0 - .64 * smoothstep(2., 58., radius) - .36 * smoothstep(58., 235., radius)


# For a few seconds everything is all right. He can't keep still.
func _we_did_it() -> void:
	_friend.follow(_guide)
	_friend.glide_response = 9.0
	_friend.face.streaked = false
	_friend.face.direct("smile")
	conversation.say_aside(&"lantern", "We did it!")
	_sound(BELL, 1.2, -15.0)


func _circle(t: float) -> void:
	var home: Vector3 = boat.global_position.direction_to(chain.to_global(chain.top))
	home.y = 0.0
	home = home.normalized()
	var side: Vector3 = Vector3.UP.cross(home)
	var turn: float = -TAU * 2.0 * smoothstep(0.0, 0.92, t)
	_guide.global_position = boat.global_position + Vector3.UP * (2.1 + 0.35 * sin(turn * 1.5)) \
			+ (home * cos(turn) + side * sin(turn)) * 1.5
	_shot.fov = 50.0
	_shot.global_position = boat.global_position - home * lerpf(8.6, 7.6, t) \
			+ side * 2.6 + Vector3.UP * 3.5
	_shot.look_at(boat.global_position + home * 9.0 + Vector3.UP * 0.7)
	if t > 0.5 and not _twice:
		_twice = true
		conversation.say_aside(&"lantern", "We actually did it!")


func _joy_over() -> void:
	conversation.end_aside()
	_friend.stop_following(_guide)
	_friend.glide_response = 3.5
	_friend.send_home()
	_friend.face.direct("calm")


func _warning() -> void:
	_sound(BELL, 0.39, -3.0)
	storm.strike()


func _break_loose() -> void:
	_wave.visible = false
	_sound(FRACTURE, 0.45, -1.0)
	_sound(BELL, 0.23, -5.0)
	_fall = FallingSpan.new(chain, _terrain)
	_fall.ground_broken.connect(_rockfall)
	_rockfall(chain.to_global(chain.top))
	_sound(FRACTURE, 0.26, -2.5)
	_sound(_thunder, 0.85, -6.0)
	_fall.struck_water.connect(_impact)
	storm.ease_dial(&"rain", 0.78, 5.0)


func _physics_process(delta: float) -> void:
	if _fall == null:
		return
	_elapsed += delta
	_fall.advance(delta)
	if beat == Beat.SILENT and _elapsed >= 1.8:
		ring_alarm()
	_rumble *= exp(-delta * 1.6)
	boat.capsize_roll = _rumble * sin(_elapsed * 6.5) * 0.08
	# Look along the cliff first, then back across the impact towards home.
	var dive: float = smoothstep(2.2, 6.0, _elapsed)
	var eye: Vector3 = boat.global_position + Vector3(32, 10, -26).lerp(Vector3(9, 3, -13), dive)
	var focus: Vector3 = chain.to_global(chain.top).lerp(boat.global_position, 0.4 + 0.53 * dive)
	focus.x -= 9.0 * dive
	focus.y += 3.0 * dive
	if _elapsed < 2.2:
		eye = chain.to_global(chain.top) + Vector3(40, -8, -48)
		focus = chain.to_global(chain.point_at(0.08 * _elapsed)) - Vector3.UP * _elapsed * 5.0
	var aim: Transform3D = Transform3D(Basis.IDENTITY, eye).looking_at(focus)
	var settle: float = smoothstep(7.1, 8.6, _elapsed)
	_shot.global_transform = aim.interpolate_with(camera.global_transform, settle)
	_shot.fov = lerpf(67.0, camera.fov, settle)
	_shot.v_offset = _rumble * sin(_elapsed * 29.0) * 0.13
	if _elapsed >= 8.6:
		_fall = null
		chain.visible = false
		boat.capsize_roll = 0.0
		camera.make_current()
		chain_fell.emit()
		if not conversation.play(LINES, null, &"storm_home"):
			finish()


func _impact(point: Vector3, speed: float) -> void:
	var spray: CPUParticles3D = PLUME.instantiate() as CPUParticles3D
	add_child(spray)
	spray.global_position = point
	spray.finished.connect(spray.queue_free)
	spray.emitting = true
	var distance: float = point.distance_to(boat.global_position)
	var force: float = clampf(speed / 16.0, 0.45, 1.0)
	var section: int = 0 if distance > 70.0 else (1 if distance > 21.0 else 2)
	sea.strike_water(Vector2(point.x, point.z), section, 3.6 + force * 2.0)
	if point.distance_to(_last_sheet) > 10.0:
		_last_sheet = point
		_curtain(point)
	_spray.splash(point, SeaSplashes.Shape.CROWN, Vector2.RIGHT, force, 11.0)
	_spray.splash(point, SeaSplashes.Shape.SHEET, Vector2.DOWN, force, 16.0)
	if distance < 42.0:
		_rumble = maxf(_rumble, 1.0 - distance / 55.0)
	if _elapsed - _last_hit > 0.32:
		if _last_hit < 0.0:
			_sound(_thunder, 0.72, -4.0)
		_last_hit = _elapsed
		var crash: AudioStreamPlayer = _sound(SURF, 1.3 - force * 0.6, -5.0)
		var decay: Tween = crash.create_tween()
		decay.tween_property(crash, "volume_db", -45.0, 3.0)
		decay.tween_callback(crash.queue_free)
		_sound(FRACTURE, 0.55 + force * 0.4, -9.0)


func _curtain(point: Vector3) -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var grid: PlaneMesh = PlaneMesh.new()
	grid.subdivide_width = 143
	grid.subdivide_depth = 15
	var water: ShaderMaterial = ShaderMaterial.new()
	water.shader = CURTAIN
	grid.material = water
	sheet.mesh = grid
	sheet.custom_aabb = AABB(Vector3(-32, -4, -32), Vector3(64, 32, 64))
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	sheet.global_position = point
	sheet.set_instance_shader_parameter(&"seed_angle", point.z)
	var life: Tween = sheet.create_tween()
	life.tween_method(func(t: float) -> void:
		sheet.set_instance_shader_parameter(&"age", t), 0.0, 1.9, 1.9)
	life.tween_callback(sheet.queue_free)


func _rockfall(point: Vector3) -> void:
	if _elapsed - _last_land < 0.13:
		return
	_last_land = _elapsed
	_rumble = 0.6
	_sound(FRACTURE, 0.52 + 0.1 * sin(point.z), -7.0)
	for dust: bool in [false, true]:
		var spray: CPUParticles3D = PLUME.instantiate() as CPUParticles3D
		spray.direction = Vector3(0.0, 0.48, -1.0)
		spray.explosiveness = 0.83
		spray.spread = 50.0
		spray.amount = 90 if dust else 35
		if dust:
			var cloud: QuadMesh = spray.mesh.duplicate() as QuadMesh
			var mist: ShaderMaterial = cloud.material.duplicate() as ShaderMaterial
			mist.set_shader_parameter(&"base", Color(0.39, 0.31, 0.28))
			mist.set_shader_parameter(&"tip", Color(0.75, 0.64, 0.55))
			cloud.material = mist
			cloud.size = Vector2(8.0, 8.0)
			spray.mesh = cloud
			spray.gravity = Vector3(1.0, -3.0, -2.0)
			spray.initial_velocity_max = 10.0
		else:
			var rock: SphereMesh = SphereMesh.new()
			rock.radial_segments = 5
			rock.rings = 2
			var stone: StandardMaterial3D = StandardMaterial3D.new()
			stone.albedo_color = Color(0.22, 0.14, 0.12)
			rock.material = stone
			rock.radius = 0.67
			rock.height = 0.84
			spray.mesh = rock
			spray.angular_velocity_max = 320.0
			spray.angular_velocity_min = -280.0
		add_child(spray)
		spray.global_position = point
		spray.finished.connect(spray.queue_free)
		spray.emitting = true


## Clem runs out along the jetty, and we are there for the moment the lamp
## goes up. The oars stay live through it.
func twin_runs(seconds: float) -> void:
	super(seconds)
	_last.ready_clem()
	var cut: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	cut.tween_interval(seconds + 0.6)
	cut.tween_callback(_last.raise_lamp)
	cut.tween_method(_last.watch, 0.0, 1.0, 3.6)
	cut.tween_callback(func() -> void:
		_last.from_the_boat()
		camera.make_current())


# The bells, the surf and the rain all stop with the light.
func _fall_silent() -> void:
	storm.ease_dial(&"rain", 0.0, 0.5)
	# The sea, wind and rain set their own volumes every frame, so their whole
	# bus is hushed. Anything else still ringing is faded where it plays.
	_hush(true)
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for source: Node in find_children("*", kind, true, false):
			if source.get(&"bus") != Ambience.BUS:
				source.create_tween().tween_property(source, "volume_db", -60.0, 0.35)


func _hush(hushed: bool) -> void:
	(storm.weather.get_node(^"Ambience") as Ambience).hushed = hushed


## The fog takes the village, then the lamp. Then nothing, for a moment, before
## the storm shows what is in it.
func close_fog(seconds: float) -> void:
	beat = Beat.FOG
	_last.take(LastLight.HOLDS)
	storm.ease_dial(&"fog", 1.0, seconds * 0.4)
	var flashes: Tween = create_tween()
	flashes.tween_interval(LastLight.HOLDS)
	flashes.tween_callback(_fall_silent)
	flashes.tween_interval(LastLight.SILENCE)
	flashes.tween_callback(_swell.bind(seconds * 0.86))
	flashes.tween_method(_raise_view, 0.0, 1.0, 4.0)
	flashes.tween_callback(_flash.bind(0))
	flashes.tween_interval(2.65)
	flashes.tween_callback(_flash.bind(1))
	flashes.tween_interval(2.65)
	flashes.tween_callback(_flash.bind(2))


func _swell(seconds: float) -> void:
	_hush(false)
	storm.ease_dial(&"rain", 1.0, 3.0)
	var swell: AudioStreamPlayer = _sound(SURF, 0.65, -22.0)
	var build: Tween = create_tween().set_parallel()
	build.tween_property(swell, "volume_db", 0.0, seconds)
	build.tween_property(swell, "pitch_scale", 1.4, seconds)


func _raise_view(t: float) -> void:
	# The distant foliage uses its own shader and can show through closed fog.
	if storm.fog > 0.9:
		_island.visible = false
	var rise: float = smoothstep(0.0, 1.0, t)
	camera.look_height = 0.6 + rise * 2.0
	camera.look(0.0, 17.0 * rise - rad_to_deg(camera.look_pitch))


func _flash(kind: int) -> void:
	storm.strike()
	_flashes.show_at(camera, kind, storm.closed_fog_light)
	_sound(FRACTURE, 0.22 + kind * 0.045, -5.0)
	var echo: Tween = create_tween()
	echo.tween_interval(0.52 - 0.16 * kind)
	echo.tween_callback(_sound.bind(_thunder, 0.96 - kind * 0.08, -8.0 + kind * 2.0))


func finish() -> void:
	if _closing:
		return
	_closing = true
	var fade: Tween = create_tween()
	for child: Node in find_children("*", "AudioStreamPlayer", true, false):
		var source: AudioStreamPlayer = child as AudioStreamPlayer
		if source.playing:
			source.stop()
	fade.tween_property(_black, "color:a", 1.0, 1.3)
	fade.tween_callback(_end_in_black)


func _end_in_black() -> void:
	super.finish()


func _sound(stream: AudioStream, pitch: float, level: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = level
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


# A descending low note under several overlapping rolls of filtered noise.
func _rolling_thunder() -> AudioStreamWAV:
	var rate: int = 16000
	var data: PackedByteArray = PackedByteArray()
	data.resize(rate * 6)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 774
	var low: float = 0.0
	var phase: float = 0.0
	for i: int in rate * 3:
		var t: float = float(i) / rate
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.055)
		phase += TAU * (39.0 + 28.0 * exp(-3.0 * t)) / rate
		var roll: float = 0.65 + 0.21 * cos(13.0 * t) + 0.14 * cos(22.0 * t)
		var level: float = (low * 3.0 + sin(phase) * 0.46) * roll * exp(-t * 1.2)
		level *= smoothstep(0.0, 0.02, t) * (1.0 - smoothstep(2.3, 3.0, t))
		data.encode_s16(i * 2, roundi(32767.0 * tanh(level)))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.mix_rate = rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	return stream
