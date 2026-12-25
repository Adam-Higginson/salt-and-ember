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
const NightSpray = preload("res://scripts/night/night_spray.gd")
const LandingRocks = preload("res://scripts/terrain/landing_rocks.gd")
const PLUME: PackedScene = preload("res://scenes/prototype/intro/iron_spray.tscn")

# Whole paths: a published build only carries the pack files it finds named.
const CATCH: String = "res://assets/third_party/elevenlabs/sea/beacon_catch.ogg"
const ROLL_OFF: String = "res://assets/third_party/elevenlabs/sea/fog_rolls_off.ogg"
const PARTS: String = "res://assets/third_party/elevenlabs/sea/link_parts.ogg"
const RUNS: String = "res://assets/third_party/elevenlabs/sea/chain_runs.ogg"
## The same thing that turns over under you later, in the Grave.
const STIRS: AudioStream = preload("res://assets/audio/grave/stir.ogg")
## How long we are on the jetty as the fog lets go of it, in seconds.
const FOUND: float = 6.4
## How long the fog takes to let go of the jetty, and to come in over home.
const LETS_GO: float = 1.6
const CLOSES_IN: float = 3.2
## When, through that: Nell sets off, Clem hears her, she holds on, they look up.
const FOUND_BEATS: PackedFloat32Array = [0.3, 0.36, 0.66, 0.72]
## How long home is safe again, seen from the boat, in seconds.
const JOY: float = 6.4
## How much of that he spends going round and round.
const LAP: float = 0.52
## How bright the beacon burns once it has caught.
const BURNS: float = 3.4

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
var _close: bool = false
var _said: int = 0
var _hush_view: Vector3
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


func _enter_tree() -> void:
	# Before any of it is built. Home is only looked at here, so what's slow to make solid
	# needn't be (#982).
	(get_node(^"Island/Terrain") as Terrain3D).collision_mode = Terrain3DCollision.DISABLED
	(get_node(^"Island/BackLanding") as LandingRocks).solid = false
	for piece: Node in get_node(^"Island/Objects").find_children("*", "IslandPiece", true, false):
		(piece as IslandPiece).walk_through = true


func _ready() -> void:
	super()
	ending = null
	# Felt more than heard, and as near from every camera, until it stops.
	var hum: ChainHum = chain_hand.hum()
	hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	hum.loudness *= 0.32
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
	var spray: NightSpray = NightSpray.new()
	add_child(spray)
	spray.darken($SeaSpray as SeaSpray)
	Takes.give_oars(boat)
	chain.cool_for_the_night()
	add_child(_last)
	_last.setup(twin, twin_to, _shot)
	_shot.make_current()
	_frame_flight(0.0)


## Takes the stream, paths and walls that [param home], an island about to go, has already
## built, so this one needn't build them again (#982). Call it before this is in the tree.
## It takes all of them or none: the stream's fords and the gaps in the walls are where the
## paths run, so one line changed here means the rest must be built round it. Returns how
## many it took.
func take_over(home: Node) -> int:
	var same: Dictionary[IslandCurve, IslandCurve] = {}
	var mine: Node = get_node(^"Island")
	for node: Node in mine.find_children("*", "IslandCurve", true, false):
		var line: IslandCurve = node as IslandCurve
		var other: IslandCurve = home.get_node_or_null(mine.get_path_to(line)) as IslandCurve
		if other == null or not line.is_same_line(other):
			return 0
		same[line] = other
	var taken: int = 0
	for line: IslandCurve in same:
		if line.take_over(same[line]):
			taken += 1
	return taken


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
	cue.tween_callback(_last.stand_ready)
	cue.tween_method(_reveal, 0.0, 1.0, 5.6)
	cue.tween_callback(_on_the_jetty)
	cue.tween_method(_fog_lets_go, 0.0, 1.0, FOUND)
	cue.tween_callback(_last.from_the_boat)
	cue.tween_callback(_we_did_it)
	cue.tween_method(_circle, 0.0, 1.0, JOY)
	cue.tween_callback(stop_hum)
	cue.tween_callback(_joy_over)
	cue.tween_method(_something_heard, 0.0, 1.0, 3.2)
	cue.tween_callback(_warning)
	# The boat goes on pitching, so the shot goes on with it.
	cue.tween_method(_frame_rower, 1.0, 1.0, 1.35)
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
	_fire.light_color = Color(1.0, 0.72, 0.4)
	_wave.global_position = _fire.global_position
	_wave.visible = true
	_sound(BELL, 1.6, -8.0)
	_sound(Takes.clip(CATCH, FRACTURE), 1.0, -5.0)
	var swell: Tween = create_tween()
	swell.tween_interval(0.7)
	swell.tween_callback(_sound.bind(Takes.clip(ROLL_OFF, FRACTURE), 1.0, -8.0))
	storm.ease_dial(&"rain", 0.0, 3.5)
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
	_fire.light_energy = maxf(burst * 16.0, BURNS)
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
	_guide.global_position = _friend.face.global_position
	_flight = _guide.global_position
	_friend.follow(_guide)
	_friend.glide_response = 12.0
	_friend.face.streaked = false
	_friend.face.direct("surprised")
	conversation.say_aside(&"lantern", "We did it!")
	_sound(BELL, 1.2, -15.0)


func _circle(t: float) -> void:
	var lap: float = clampf(t / LAP, 0.0, 1.0)
	var beside: Vector3 = _beside_the_rower()
	var over: Vector3 = boat.global_position + Vector3.UP * 1.7
	if lap < 0.16:
		# It takes a moment to sink in. A little dip first, like a held breath.
		var dip: float = sin(smoothstep(0.05, 0.16, lap) * PI)
		_guide.global_position = _flight + Vector3.UP * (-0.3 * dip + 0.04 * sin(t * 40.0))
		_friend.face.squash = 1.0 - 0.22 * dip
	elif t < LAP:
		if _said == 0:
			_said = 1
			_friend.face.direct("pleased")
		var loose: float = (lap - 0.16) / 0.84
		var turn: float = TAU * 2.0 * ease(loose, 0.75)
		var up: float = sin(minf(loose * 1.7, 1.0) * PI * 0.5) * 0.9 - loose * 0.4
		var home: Vector3 = _homeward()
		var side: Vector3 = Vector3.UP.cross(home)
		var wide: float = 1.7 * smoothstep(0.0, 0.25, loose)
		var loop: Vector3 = over + Vector3.UP * (up + 0.4 * sin(turn * 1.5)) \
				+ (home * cos(turn) + side * sin(turn)) * wide
		_guide.global_position = _flight.lerp(loop, smoothstep(0.0, 0.2, loose))
		_friend.face.squash = 1.0 + 0.2 * sin(minf(loose * 3.0, 1.0) * PI)
		_friend.face.rotation.z = -0.35 * smoothstep(0.1, 0.3, loose)
	else:
		if not _close:
			_close = true
			_guide.global_position = beside + Vector3(0.0, 1.3, 0.0)
			_friend.jump_to(_guide.global_position)
			_friend.face.rotation.z = 0.0
			_rower_mood(&"smile", 0.35)
			_rower_grin(0.45)
			_rower_clip(&"Row_Relief")
		var stop: float = (t - LAP) / (1.0 - LAP)
		var land: float = smoothstep(0.0, 0.14, stop)
		_guide.global_position = beside + Vector3.UP * (1.3 * (1.0 - land) + 0.03 * sin(t * 45.0))
		_friend.face.squash = 1.0 - 0.25 * sin(clampf((stop - 0.1) * 6.0, 0.0, 1.0) * PI)
		if stop > 0.24 and not _twice:
			_twice = true
			conversation.say_aside(&"lantern", "They can see us!")
	if _close:
		_frame_rower(0.0)
		return
	# Home on one side and the chain on the other, and the boat above the words.
	var village: Vector3 = _homeward().rotated(Vector3.UP, 0.13)
	_shot.fov = 50.0
	_shot.global_position = boat.global_position - village * lerpf(8.2, 7.2, lap) \
			- Vector3.UP.cross(village) * 1.4 + Vector3.UP * 3.1
	_shot.look_at(boat.global_position + village * 3.0 - Vector3.UP * 0.35)


# From the boat to the end of the jetty, along the water.
func _homeward() -> Vector3:
	var home: Vector3 = boat.global_position.direction_to(twin_to.global_position)
	home.y = 0.0
	return home.normalized()


func _rower() -> CharacterModel:
	return boat.get_node(^"Rower/Character") as CharacterModel


# Where he stops, close enough to bump noses.
func _beside_the_rower() -> Vector3:
	return _by_the_head(Vector3(-0.52, 0.12, 0.16))


# The rower's face, with home behind it and the beacon's light on it.
func _frame_rower(t: float) -> void:
	_shot.fov = 34.0
	_shot.global_position = _by_the_head(Vector3(-0.62, 0.2, 2.5).lerp(
			Vector3(-0.45, 0.16, 2.0), t))
	_shot.look_at(_by_the_head(Vector3(-0.24, -0.06, 0.0)))
	# He looks out between the rower and us, or it is all in his back.
	var look: Vector3 = _shot.global_position.lerp(_by_the_head(Vector3.ZERO), 0.4) \
			- _friend.face.global_position
	var heading: float = _friend.face.rotation.y - _friend.extra_turn
	_friend.extra_turn = angle_difference(heading, atan2(-look.x, -look.z))


# A point off the rower's head: across, up, and out in front of the face. The
# boat pitches a good deal, and a close shot can only ride so much of it.
func _by_the_head(off: Vector3) -> Vector3:
	var rower: CharacterModel = _rower()
	var ahead: Vector3 = -rower.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	return FacePerformer.look_point(rower) + Vector3.UP.cross(ahead) * -off.x \
			+ Vector3.UP * off.y + ahead * off.z


func _rower_mood(mood: StringName, seconds: float) -> void:
	var face: FacePerformer = FacePerformer.of(_rower())
	if face != null:
		face.set_mood(mood, 1.0, seconds)


# The closed smile hardly shows from here.
func _rower_grin(much: float) -> void:
	var face: ShapeFace = FacePerformer.of(_rower()) as ShapeFace
	if face != null:
		face.express(&"joy", much)


# The clips are private art: without them the rower keeps the oars.
func _rower_clip(clip: StringName) -> void:
	(boat.get_node(^"Rower") as RowerFigure).act(clip, true)


# The hum has stopped, and he stops with it, where he is.
func _joy_over() -> void:
	conversation.end_aside()
	_hush_view = _guide.global_position
	_friend.face.squash = 1.0
	_friend.face.direct("surprised")
	_rower_grin(0.0)
	_rower_mood(&"surprised", 0.2)


# Something under the boat has seen the light too.
func _something_heard(t: float) -> void:
	_frame_rower(smoothstep(0.0, 1.0, t))
	var sink: float = smoothstep(0.22, 0.6, t)
	_guide.global_position = _hush_view - Vector3.UP * 0.16 * sink
	_friend.face.swell = lerpf(1.0, 0.6, sink)
	boat.capsize_roll = 0.075 * sin(t * TAU * 1.5) * smoothstep(0.3, 0.45, t) \
			* (1.0 - smoothstep(0.75, 1.0, t))
	if t > 0.24 and _said < 2:
		_said = 2
		_friend.face.direct("worried")
		_rower_mood(&"worried", 0.5)
		_rower_clip(&"Row_Dread")
		_sound(STIRS, 0.6, -8.0)


func _on_the_jetty() -> void:
	_last.ready_clem()
	_last.ready_nell()
	_last.raise_lamp(&"smile", &"Lamp_Cheer")
	_said = 0
	storm.closing_seconds = 0.0
	storm.fog = 1.0
	_fog_lets_go(0.0)
	storm.closing_seconds = LETS_GO


# The same light, arriving: Clem alone in the fog, and then not alone.
func _fog_lets_go(t: float) -> void:
	var centre: Vector3 = _fire.global_position
	var there: float = centre.distance_to(twin_to.global_position)
	var radius: float = there + lerpf(-9.0, 60.0, smoothstep(0.1, 0.62, t))
	var front: Vector4 = Vector4(centre.x, centre.y, centre.z, radius)
	_mist.set_shader_parameter(&"beacon_front", front)
	sea.set_instance_shader_parameter(&"beacon_front", front)
	storm.fog = 1.0 - smoothstep(0.35, 0.7, t)
	_last.watch_both(t, smoothstep(0.16, 0.34, t))
	var beats: Array[Callable] = [_last.nell_comes, _last.clem_hears_her,
			_last.hold_on, _last.both_glad]
	while _said < beats.size() and t >= FOUND_BEATS[_said]:
		beats[_said].call()
		_said += 1
	if t >= 1.0:
		_said = 0
		storm.closing_seconds = 0.0
		_mist.set_shader_parameter(&"beacon_front", Vector4.ZERO)
		sea.set_instance_shader_parameter(&"beacon_front", Vector4.ZERO)


func _warning() -> void:
	_sound(BELL, 0.39, -3.0)
	if ResourceLoader.exists(PARTS):
		_sound(Takes.clip(PARTS), 1.0, -2.0).seek(1.1)
	storm.strike()


func _break_loose() -> void:
	_wave.visible = false
	boat.capsize_roll = 0.0
	_friend.extra_turn = 0.0
	_friend.stop_following(_guide)
	_friend.glide_response = 3.5
	_friend.face.swell = 1.0
	(boat.get_node(^"Rower") as RowerFigure).back_to_the_oars()
	_friend.send_home()
	if ResourceLoader.exists(PARTS):
		# The strain comes first, under the last of the quiet: see _warning().
		get_tree().create_timer(4.2, false).timeout.connect(_sound.bind(Takes.clip(RUNS), 1.0, -4.0))
	else:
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
	# They never left the jetty: only the last few steps, to the very edge.
	twin_from.global_position = twin_from.global_position.lerp(twin_to.global_position, 0.72)
	super(seconds)
	_last.ready_clem()
	_last.nell_stands_by()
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
	_fog_comes_back(seconds * 0.52)
	create_tween().tween_property(_fire, "light_energy", 0.0, seconds * 0.45)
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


# The way it went, backwards: the summit, the village, the quay, and then you.
func _fog_comes_back(seconds: float) -> void:
	var centre: Vector3 = boat.global_position
	storm.closing_seconds = CLOSES_IN
	storm.clearing_burns = false
	var close: Callable = func(t: float) -> void:
		var radius: float = lerpf(260.0, 0.5, ease(t, 0.55))
		_mist.set_shader_parameter(&"beacon_front",
				Vector4(centre.x, centre.y, centre.z, radius) if t < 1.0 else Vector4.ZERO)
		storm.fog = smoothstep(0.0, 0.55, t)
	var closing: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	closing.tween_method(close, 0.0, 1.0, seconds)
	closing.tween_interval(CLOSES_IN)
	closing.tween_callback(func() -> void: storm.closing_seconds = 0.0)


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
