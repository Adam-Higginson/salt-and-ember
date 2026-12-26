extends Node
## A second visit to the woodland stone. The storm and save flags belong to
## the night director. One cancellable timeline owns the actors until rescue.
## The song works, then something answers it: the fog takes hold of Clem, the
## player hangs on, and with the fog closing over them hums the tune again. That
## is what wakes the lantern, and the fog runs from him.

signal hummed
signal rescued

## AGAIN is the second hum, on their knees in the fog.
enum ShrineBeat { OFF, INTRO, HUM, SONG, PULL, AGAIN, RESCUE }

const NightNotice = preload("res://scripts/night/night_notice.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const Pull = preload("res://scripts/night/shrine_pull.gd")
const Boulder = preload("res://scripts/night/shrine_boulder.gd")
const Memory = preload("res://scripts/intro/old_shrine.gd")
const BODY: PackedScene = preload("res://scenes/prototype/lantern_body.tscn")
const CLINK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const WIND: AudioStream = preload("res://assets/audio/combat/swing.tres")
const MIST: AudioStream = preload("res://assets/audio/briar/mist.wav")
const Takes = preload("res://scripts/night/night_recordings.gd")
const Shadow = preload("res://scripts/weather/mist_shadow.gd")
const Fog = preload("res://scripts/night/shrine_fog.gd")
const Front = preload("res://scripts/night/fog_front.gd")
const BLOW: AudioStream = preload("res://assets/audio/briar/blow.wav")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
# Face of the inscription and the axis across it, in world space.
const FRONT: Vector3 = Vector3(-0.938, 0, -0.347)
const ACROSS: Vector3 = Vector3(-0.347, 0, 0.938)
## How long it waits to be hummed to before the twins do it by themselves.
const PATIENCE: float = 6.0
## The most of the night's haze there can be with faces still clear in it.
const CLEAR: float = 0.5
## How long it takes from the last heave until they have hold of each other, and
## how the light's push is spread over their ducking and looking up.
const FREE: float = 2.0
const DUCKS: float = 2.3
const RUNS: float = 0.85
const BREATHES: float = 2.8
const LETS_GO: float = 0.4
## How far his light throws the fog, and where it creeps back to, in metres.
const THROWN: float = 7.4
const HELD: float = 4.0
## How far the low front rolls in over the grass before it has them.
const ROLLS: float = 6.4
## How far above the ground the sleeping lantern's origin goes, so it stands on it.
const RESTS: float = 0.149

var stage: ShrineBeat = ShrineBeat.OFF

var _player: Player3D
var _twin: Crewmate
var _hero: CharacterModel
var _clem: CharacterModel
var _walk: HomeWalk
var _duellist: Duellist
var _air: Ambience
var _storm: IslandStorm
var _stone: Node3D
var _ground: Terrain3D
var _spirit: LanternSpirit
var _sleeping: LanternFace
var _camera: Camera3D
var _notice: NightNotice = NightNotice.new()
var _voice: Voice
var _pull: Pull
var _boulder: Boulder
var _marks: ShaderMaterial
var _key: OmniLight3D
var _contact: Marker3D
var _fog: Fog
var _front: Front
var _fingers: Array[Shadow] = []
var _sequence: Tween
var _centre: Vector3
var _previous: Camera3D
var _before: Transform3D
var _directed: bool
var _saved_fog: float
var _saved_dial: float = 0.0
# How far the fog has closed over them, 0 to 1.
var _closed: float = 0.0
# The ring that has gone out into the wood with them.
var _kept: Fog
# His glass, drawn in front of the ring, and where it was drawn before.
var _lifted: Dictionary[Material, int] = {}


func setup(world: Node3D, player: Player3D) -> void:
	add_child(_notice)
	_player = player
	_walk = world.get_node(^"Walk") as HomeWalk
	_twin = world.get_node(^"Islanders/Twin") as Crewmate
	_hero = player.get_node(^"Model/Character") as CharacterModel
	_duellist = player.get_node(^"Duellist") as Duellist
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	_air = _storm.weather.get_node(^"Ambience") as Ambience
	_stone = world.get_node(^"ShrineWood/ShrineStone") as Node3D
	_ground = GroundSnap.terrain_in(get_tree())
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_sleeping = BODY.instantiate() as LanternFace
	_sleeping.strength = 0.0
	_sleeping.swell = 0.0
	_sleeping.expression = LanternFace.Look.ASLEEP
	add_child(_sleeping)
	_sleeping.remove_from_group(LanternFace.GROUP)
	_sleeping.set_process(false)
	# By day there's only Gran's story: nobody to be seen.
	_sleeping.hide()
	_place_lantern.call_deferred()


## Stands the great stone in the wood, once the night has begun.
func raise_stone() -> void:
	if _boulder != null:
		return
	_sleeping.show()
	_boulder = Memory.stand_boulder(_stone)
	if _boulder == null:
		return
	# He sleeps in the grass between where they stand, clear of the big stone.
	_rest_lantern(_site(2.35, 0.0) + Vector3.UP * RESTS)


func sync_sleeping(awake: bool) -> void:
	_sleeping.visible = not awake


func begin() -> void:
	if stage != ShrineBeat.OFF:
		return
	stage = ShrineBeat.INTRO
	_previous = get_viewport().get_camera_3d()
	_before = _twin.global_transform
	_directed = _twin.directed
	_twin.directed = true
	_twin.set_present(true)
	(_twin.get_node(^"Walker") as GroundWalker).stop()
	_clem = (_twin.get_node(^"Animator") as CrewAnimator).character
	_saved_fog = _storm.closed_depth_fog
	_saved_dial = _storm.fog
	_player.controls_enabled = false
	# The knife would come out again every frame, in the hand that holds hers.
	_duellist.set_process(false)
	_duellist.knife.hide()
	_player.add_collision_exception_with(_twin)
	_player.reset_motion()
	_walk.hud.hide()
	_centre = _site(2.65, 0.0)
	_player.global_position = _site(2.65, -0.69)
	_twin.global_position = _site(2.65, 0.69)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_player.face_towards(_stone.global_position)
	_twin.face_towards(_stone.global_position)
	_contact = Marker3D.new()
	add_child(_contact)
	_contact.global_position = _centre + Vector3.UP * 0.94
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.near = 0.02
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.make_current()
	_key = OmniLight3D.new()
	add_child(_key)
	_key.global_position = _site(1.7, 0.0) + Vector3.UP * 1.45
	_key.omni_range = 5.0
	_key.light_color = Color("b3d8ff")
	_key.light_energy = 0.7
	_key.light_volumetric_fog_energy = 0.12
	_voice = Voice.new()
	add_child(_voice)
	_fog = Fog.new()
	add_child(_fog)
	_fog.gather(_site(2.9, 0.0), _ground)
	_front = Front.new()
	add_child(_front)
	_front.lay(_site(2.2, 6.0), -ACROSS, 6.5, 9.0, _ground, 6.0, 0.5, 260)
	_glass_in_front()
	_pull = Pull.new()
	add_child(_pull)
	_pull.held_on.connect(_held)
	_pull.asked.connect(_notice.ask.bind("Hold on"))
	var boy: bool = Game.look == PlayerLook.Body.BOY
	_pull.gasp = Takes.clip(Takes.GASP_GIRL if boy else Takes.GASP_BOY)
	for child: Node in _stone.get_children(true):
		if child is MeshInstance3D:
			_marks = (child as MeshInstance3D).material_overlay as ShaderMaterial
			if _marks != null:
				break
	_frame(_centre + FRONT * 2.6 + Vector3.UP * 1.1,
			_stone.global_position + Vector3.UP * 1.1, 46)
	_sequence = create_tween()
	_line(&"start_hum")
	_sequence.tween_callback(_prompt)


func reset() -> void:
	if is_instance_valid(_kept):
		_kept.queue_free()
	if stage == ShrineBeat.OFF:
		return
	_release()
	_twin.global_transform = _before
	_twin.reset_physics_interpolation()
	_twin.set_present(true)
	_sleeping.show()
	_spirit.hide()


func _site(forward: float, side: float) -> Vector3:
	var spot: Vector3 = _stone.global_position + FRONT * forward + ACROSS * side
	spot.y = GroundSnap.height_or_sea(_ground, spot.x, spot.z)
	return spot


func _place_lantern() -> void:
	if not is_inside_tree():
		return
	_rest_lantern(_site(1.68, -0.64) + Vector3.UP * 0.24)


func _rest_lantern(at: Vector3) -> void:
	_sleeping.global_position = at
	_sleeping.look_at(_sleeping.global_position + FRONT)
	_sleeping.reset_physics_interpolation()


func _prompt() -> void:
	stage = ShrineBeat.HUM
	_notice.ask("Hum Nell’s song")


func _input(event: InputEvent) -> void:
	if stage not in [ShrineBeat.HUM, ShrineBeat.AGAIN] or _walk.conversation.is_active() \
			or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	if stage == ShrineBeat.AGAIN:
		_hum_again()
		return
	_sequence.kill()
	_notice.clear()
	stage = ShrineBeat.SONG
	_sequence = create_tween()
	_sound(Hum.recording(), -10.0)
	_key.light_color = Color("ffbf66")
	_frame(_site(3.85, 0) + Vector3.UP * 1.66,
			_stone.global_position + Vector3.UP, 29)
	for i: int in Hum.LENGTHS.size():
		if i == 1:
			_sequence.tween_callback(_sound.bind(Hum.recording(), -13.0, 0.995, 0.55))
		_sequence.tween_method(_glow, float(i), float(i + 1), Hum.LENGTHS[i])
	_sequence.tween_callback(func() -> void: hummed.emit())
	_sequence.tween_interval(0.45)
	_sequence.tween_callback(_delight)
	_sequence.tween_interval(0.7)
	_line(&"worked")
	_sequence.tween_interval(0.35)
	_sequence.tween_callback(_answer)
	_sequence.tween_method(_glow, 3.0, 0.0, 1.3)
	_sequence.tween_interval(0.5)
	_sequence.tween_callback(_fog_comes)
	_sequence.tween_method(_creep, 0.0, 1.0, 2.3)
	_sequence.tween_callback(_seize)


# Clem is free, and the fog comes down on them both. The one thing that ever
# answered was the song.
func _held() -> void:
	_notice.clear()
	stage = ShrineBeat.RESCUE
	_sequence = create_tween()
	# One last heave together, and it breaks.
	_sequence.tween_callback(_break_free)
	_sequence.tween_method(_pull.wind, 0.0, FREE, FREE)
	_sequence.tween_callback(_together)
	_sequence.tween_method(_close_in, 0.0, 0.14, 0.9)
	_sequence.tween_callback(_ask_again)
	_sequence.tween_method(_close_in, 0.14, 0.55, PATIENCE)
	_sequence.tween_callback(_hum_again)


func _break_free() -> void:
	_pull.rest_on(&"free")
	HookLauncher.rumble(0.1, 0.4, 0.4)
	_feel(_hero, &"worried", 1.0, 0.1)
	var after: Tween = _sequence_child()
	after.tween_interval(0.43)
	after.tween_callback(func() -> void:
		HookLauncher.rumble(0.5, 0.7, 0.18)
		_storm.closed_depth_fog = _saved_fog)
	after.tween_interval(0.6)
	after.tween_callback(func() -> void: _feel(_clem, &"worried", 0.9, 0.35))


func _ask_again() -> void:
	stage = ShrineBeat.AGAIN
	_notice.ask("Hum Nell’s song")


# The carving answers each note as it did before, and goes out after the last.
# Then nothing: one spark, which dies. And then he wakes.
func _hum_again() -> void:
	_sequence.kill()
	_notice.clear()
	stage = ShrineBeat.RESCUE
	_sound(Hum.recording(), -8.0)
	_sound(Hum.recording(), -11.0, 0.995)
	_key.light_color = Color("ffbf66")
	var from: float = _closed
	_sequence = create_tween()
	for i: int in Hum.LENGTHS.size():
		_sequence.tween_method(_note.bind(from), float(i), float(i + 1), Hum.LENGTHS[i])
	_sequence.tween_method(_die_away, 1.0, 0.0, 1.0)
	_sequence.tween_interval(0.35)
	_sequence.tween_callback(_ember)
	_sequence.tween_method(_spark, 0.0, 1.0, 2.5)
	_sequence.tween_callback(_catch)
	_sequence.tween_method(_wake, 0.0, 1.0, 1.9)
	# He rises into the dark, and the fog leans in on him.
	_sequence.tween_callback(_rise)
	_sequence.tween_method(_climb, 0.0, 1.0, 3.0)
	_sequence.tween_callback(_faces)
	_sequence.tween_method(_warm, 0.0, 1.0, 2.3)
	# It pushes back once. Then the light has its way, and the fog runs from him.
	_sequence.tween_callback(_stand_fast)
	_sequence.tween_method(_lean_in, 0.0, 1.0, DUCKS)
	_sequence.tween_callback(_ring_out)
	_sequence.tween_method(_sweep, 0.0, 1.0, RUNS)
	_sequence.tween_method(_ebb, 0.0, 1.0, BREATHES)
	var out: float = DUCKS + RUNS + BREATHES
	_sequence.tween_method(_pull.settle, out, out + LETS_GO, LETS_GO)
	_sequence.tween_callback(_close)
	# Long enough to see that they're smiling.
	_sequence.tween_interval(1.3)
	_line(&"alright")
	_sequence.tween_callback(_stay)
	_sequence.tween_interval(0.5)
	_sequence.tween_callback(_notice_beacon)
	_sequence.tween_interval(1.2)
	_line(&"better")
	_sequence.tween_callback(_finish)


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.fov = fov


func _line(section: StringName) -> void:
	_sequence.tween_callback(_read.bind(section))


func _read(section: StringName) -> void:
	var shot: Tween = _sequence
	shot.pause()
	await Voice.talk(_walk.conversation, section)
	if shot.is_valid():
		shot.play()


# Silent for a take that isn't on this machine.
func _sound(stream: AudioStream, db: float, pitch: float = 1.0, offset: float = 0.0) -> void:
	if stream == null:
		return
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = db
	sound.pitch_scale = pitch
	_camera.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play(offset)


func _glow(level: float) -> void:
	_key.light_energy = 0.48 + level * 0.68
	if _boulder != null:
		_boulder.sing(level / Hum.LENGTHS.size())
	elif _marks != null:
		_marks.set_shader_parameter(&"song", level)


# It worked. They grin at each other.
func _delight() -> void:
	_player.global_position = _site(2.65, -0.5)
	_twin.global_position = _site(2.65, 0.5)
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_player.face_towards(_twin.global_position + FRONT * 0.5)
	_twin.face_towards(_player.global_position + FRONT * 0.5)
	_frame(_centre + FRONT * 2.5 + Vector3.UP * 1.25, _centre + Vector3.UP * 0.98, 38)
	_grin(_hero, 0.4)
	_grin(_clem, 0.5)


# The carving dies away note by note. Clem's smile goes before her head turns.
func _answer() -> void:
	_sound(Hum.recording(), -7.0, 0.42)
	_key.light_color = Color("cee5ff")
	_feel(_clem, &"worried", 1.0, 0.5)
	var face: Vector3 = _twin.global_position + Vector3.UP * 1.12
	_frame(face + FRONT * 1.05 - ACROSS * 0.62 + Vector3.UP * 0.06, face - ACROSS * 0.06, 34)
	var turn: Tween = _sequence_child()
	turn.tween_interval(0.85)
	turn.tween_callback(_look_right)


func _look_right() -> void:
	_twin.face_towards(_twin.global_position + ACROSS + FRONT * 0.75)
	_feel(_clem, &"surprised", 0.8, 0.2)


# A side movement that dies with the timeline it belongs to.
func _sequence_child() -> Tween:
	return _camera.create_tween()


# Low in the grass, from Clem's side: only fog, but it knows where it's going.
func _fog_comes() -> void:
	_sound(MIST, -6.0, 0.8)
	_sound(WIND, -8.0, 0.42)
	_feel(_hero, &"worried", 1.0)
	_stand_in_its_way()
	_reach_out(_site(1.7, 2.7), -ACROSS * 0.7, 0.24, 2.8)
	# Cold, from where it's coming, along the edge of them.
	_key.light_color = Color("9fd0ff")
	_key.light_energy = 1.5
	_key.global_position = _site(1.5, 2.1) + Vector3.UP * 0.9
	_fog.stand(_site(2.65, 0.0) - ACROSS * 3.4)
	_fog.watch(_key.global_position)
	_frame(_site(5.1, -0.1) + Vector3.UP * 0.42, _site(2.65, 0.5) + Vector3.UP * 0.74, 50)


# Clem gives ground, and the player sees it too late.
func _stand_in_its_way() -> void:
	_lower_arms()
	_player.face_towards(_player.global_position + ACROSS + FRONT * 0.35)
	_twin.face_towards(_twin.global_position + ACROSS + FRONT * 0.6)
	# Turn at once: this is a cut.
	for child: Node3D in [_player, _twin]:
		child.reset_physics_interpolation()
	_pull.ready_up(_hero, _clem, _home())
	_pull.stand(&"startle")
	var after: Tween = _sequence_child()
	after.tween_interval(0.35)
	after.tween_callback(func() -> void: _feel(_clem, &"surprised", 1.0, 0.12))
	after.tween_interval(0.7)
	after.tween_callback(func() -> void: _feel(_hero, &"surprised", 0.7, 0.15))


# The foot of the stone, as the recordings have it.
func _home() -> Transform3D:
	return Transform3D(
			Basis(ACROSS.normalized(), Vector3.UP, ACROSS.normalized().cross(Vector3.UP)),
			_stone.global_position)


# A dark arm of it, seen through the pale.
func _reach_out(at: Vector3, travel: Vector3, size: float, seconds: float) -> void:
	var arm: Shadow = Shadow.new()
	add_child(arm)
	arm.rotation.y = -1.92
	arm.scale = Vector3.ONE * size
	arm.appear(Shadow.Shape.CURL, at - Vector3.UP * 0.3, travel, seconds)
	_fingers.append(arm)


func _creep(amount: float) -> void:
	_pull.settle(amount * 2.4)
	_storm.closed_depth_fog = lerpf(_saved_fog, _saved_fog + 0.02, amount)
	_front.thick = smoothstep(0.0, 0.2, amount)
	_front.come = lerpf(0.0, ROLLS, 1.0 - pow(1.0 - amount, 1.6))
	_fog.thick = 0.45 * smoothstep(0.2, 0.9, amount)
	_fog.radius = lerpf(8.6, 4.9, smoothstep(0.0, 1.0, amount))


func _seize() -> void:
	stage = ShrineBeat.PULL
	# Behind where they will hold each other, for when they look up.
	_rest_lantern(_site(2.35, -0.42) + Vector3.UP * RESTS)
	_key.light_energy = 0.0
	_fog.thick = 0.0
	_storm.closed_depth_fog = _saved_fog
	# The night's own haze would grey out faces this close.
	_storm.ease_dial(&"fog", minf(_saved_dial, CLEAR), 0.8)
	# It goes on about their feet, and behind their hands.
	_front.thick = 0.5
	_front.come = ROLLS + 1.2
	_pull.begin(_camera)


# On their knees, hand in hand, with the fog coming down over them.
func _together() -> void:
	_air.submerged = true
	_sound(Takes.clip(Takes.INHALE, WIND), -13.0, 0.85)
	_pull.kneel(&"together")
	# He was behind them as they held each other, and is between them now:
	# in the grass in front, clear under their hands, so he's seen to lie there.
	_rest_lantern(_site(3.18, 0.0) + Vector3.UP * RESTS)
	_pull.loose_camera()
	_fog.stand(_site(3.05, 0.0))
	_key.light_color = Color("b3d8ff")
	_key.global_position = _site(4.4, 0.3) + Vector3.UP * 1.7
	_fog.watch(_key.global_position)
	_feel(_hero, &"worried", 0.6, 0.3)
	_feel(_clem, &"worried", 0.8, 0.3)
	_sound(MIST, -10.0, 0.55)
	_reach_out(_site(1.5, 1.7), -ACROSS * 0.5, 0.25, 3.5)
	_reach_out(_site(1.6, -2.3), ACROSS * 0.5, 0.22, 3.4)


func _close_in(amount: float) -> void:
	_closed = amount
	_pull.settle(amount * 3.9)
	# The mist about their knees goes on across the cut, and is taken up into it.
	_front.thick = lerpf(0.5, 0.0, smoothstep(0.1, 0.7, amount))
	_fog.thick = lerpf(0.3, 1.0, smoothstep(0.0, 0.3, amount))
	_fog.radius = lerpf(4.2, 1.75, smoothstep(0.0, 1.0, amount))
	_key.light_energy = lerpf(1.1, 0.2, smoothstep(0.35, 1.0, amount))
	_frame(_site(lerpf(5.0, 4.8, amount), 0.0) + Vector3.UP * 0.95,
			_site(3.05, 0.0) + Vector3.UP * lerpf(0.75, 0.66, amount), 46)


# One note after another, 0 to 3, with the fog coming on whatever they sing.
func _note(level: float, from: float) -> void:
	_close_in(lerpf(from, 0.86, level / Hum.LENGTHS.size()))
	_glow(level)


func _die_away(left: float) -> void:
	_close_in(lerpf(1.0, 0.86, left))
	_glow(left * Hum.LENGTHS.size())
	_key.light_energy = lerpf(0.04, _key.light_energy, left)


func _feel(actor: CharacterModel, mood: StringName, much: float, seconds: float = 0.2) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face != null:
		face.set_mood(mood, much, seconds)


func _feel_both(mood: StringName, much: float, seconds: float) -> void:
	_feel(_hero, mood, much, seconds)
	_feel(_clem, mood, much, seconds)


# A smile you can see by firelight: the closed one hardly shows from here.
func _grin(actor: CharacterModel, much: float) -> void:
	var face: ShapeFace = FacePerformer.of(actor) as ShapeFace
	if face != null:
		face.express(&"joy", much)
	else:
		_feel(actor, &"smile", 1.0)


func _lower_arms() -> void:
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.reach = 0.0
			actor.reach_for = null


func _ember() -> void:
	_air.submerged = false
	_air.hushed = true
	_storm.closed_depth_fog = _saved_fog
	_fog.thick = 0.0
	var spot: Vector3 = _sleeping.global_position
	_frame(spot + FRONT * 0.8 + Vector3.UP * 0.5, spot + Vector3.UP * 0.05, 36)
	_key.global_position = spot + FRONT * 0.52 + Vector3.UP * 0.34
	_key.light_color = Color("ffb553")
	_key.light_energy = 0.05
	_sleeping.set_process(true)


# It catches for a moment and dies. Then a long breath of nothing.
func _spark(amount: float) -> void:
	var flame: float = 0.34 * sin(PI * clampf((amount - 0.22) / 0.24, 0.0, 1.0))
	if flame > 0.0 and _sleeping.strength <= 0.0:
		_sound(CLINK, -9.0, 1.5)
	_burn(flame)


func _catch() -> void:
	_sound(CLINK, -5.0, 1.2)
	_sound(Takes.clip(Takes.FLAME_CATCH), -8.0)


func _wake(amount: float) -> void:
	_burn(smoothstep(0.0, 0.55, amount))
	if amount > 0.8:
		_sleeping.expression = LanternFace.Look.SURPRISED
	elif amount > 0.35:
		_sleeping.expression = LanternFace.Look.TIRED


func _burn(flame: float) -> void:
	_repel(_sleeping.global_position, flame * 1.4)
	_sleeping.swell = flame
	_sleeping.strength = flame
	_key.light_energy = 0.05 + flame * 0.95


# Small and high up: two children, one light, and fog on every side.
func _rise() -> void:
	_pull.kneel(&"huddle")
	_fog.stand(_site(3.05, 0.0))
	_fog.thick = 1.0
	_feel(_hero, &"worried", 0.9)
	_feel(_clem, &"worried", 1.0)
	_contact.global_position = _sleeping.global_position
	_sleeping.hide()
	_spirit.hold_at(_contact, true)
	_spirit.show()
	_spirit.face_actor(_camera)
	_spirit.face().direct("determined")
	_key.omni_range = 6.0
	_sound(MIST, -5.0, 0.6)
	_sound(Hum.recording(), -14.0, 0.5)
	_reach_out(_site(1.7, 1.8), -ACROSS * 0.7, 0.3, 3.2)
	_reach_out(_site(1.6, -1.9), ACROSS * 0.7, 0.28, 3.0)


func _climb(amount: float) -> void:
	_pull.settle(amount * 1.4)
	var up: float = smoothstep(0.1, 1.0, amount)
	_lamp(_sleeping.global_position.lerp(_perch(), up), 0.45 + 0.35 * up, 1.0)
	# It gives a little, then comes in harder than before.
	_fog.radius = 1.75 + 0.35 * sin(PI * smoothstep(0.0, 0.6, amount)) \
			- 0.35 * smoothstep(0.6, 1.0, amount)
	_frame(_site(4.95, -0.9) + Vector3.UP * lerpf(1.6, 1.8, amount),
			_site(2.95, 0.2) + Vector3.UP * 0.62, 56)


# Where he hangs over them: ahead of the two, on the side it came from.
func _perch() -> Vector3:
	return _site(3.2, 0.72) + Vector3.UP * 1.32


func _lamp(at: Vector3, power: float, swell: float) -> void:
	_contact.global_position = at
	# A little to our side of him, so it falls on their faces.
	_key.global_position = at + FRONT * 0.7 - ACROSS * 0.25
	_key.light_energy = power * 1.7
	_spirit.face().swell = swell
	_fog.watch(at)
	_fog.glow = power
	_repel(at, 1.2 + power)


# The light finds their faces before it finds the fog.
func _faces() -> void:
	_frame(_site(4.55, 0.42) + Vector3.UP * 0.74, _site(3.05, 0.0) + Vector3.UP * 0.7, 30)
	_sound(Hum.recording(), -12.0, 0.75)


func _warm(amount: float) -> void:
	_pull.settle(lerpf(1.5, 4.2, amount))
	_lamp(_perch(), lerpf(0.5, 1.7, smoothstep(0.25, 1.0, amount)), 1.0 + 0.4 * amount)
	_fog.radius = 1.6
	if amount > 0.45:
		_feel(_hero, &"surprised", 0.55, 0.5)
		_feel(_clem, &"surprised", 0.55, 0.5)


func _stand_fast() -> void:
	_pull.kneel(&"push")
	_feel(_hero, &"worried", 1.0, 0.4)
	_feel(_clem, &"worried", 1.0, 0.3)
	_sound(BLOW, -9.0, 0.5)
	_sound(Hum.recording(), -13.0, 0.5)
	_sound(Hum.recording(), -13.0, 0.75)


# It comes in on them harder than ever, and his flame goes down.
func _lean_in(amount: float) -> void:
	_pull.settle(amount * DUCKS)
	var first: float = smoothstep(0.0, 0.35, amount)
	var fight: float = smoothstep(0.35, 0.9, amount)
	_fog.radius = 1.6 + 0.8 * first - 1.0 * fight
	_lamp(_perch(), 1.7 + 0.5 * first - 1.6 * fight, 1.4 - 0.75 * fight)
	_frame(_site(4.95, -0.9) + Vector3.UP * 1.8,
			_site(2.95, 0.25) + Vector3.UP * 0.62, lerpf(54.0, 50.0, fight))


func _ring_out() -> void:
	HookLauncher.rumble(0.35, 0.5, 0.5)
	for actor: CharacterModel in [_hero, _clem]:
		var face: FacePerformer = FacePerformer.of(actor)
		if face != null:
			face.blink()
	var after: Tween = _sequence_child()
	after.tween_interval(0.5)
	# Up, to see it go. Then it's out of them.
	after.tween_callback(_feel_both.bind(&"surprised", 0.6, 0.25))
	after.tween_interval(1.9)
	after.tween_callback(_feel_both.bind(&"smile", 0.35, 0.8))
	_air.hushed = false
	_sound(Takes.clip(Takes.RUSH, WIND), -13.0, 0.68)
	_sound(BELL, -11.0, 0.5)
	_sound(Takes.clip(Takes.FOG_BURN), -15.0)
	_sound(Hum.recording(), -10.0)
	_sound(Hum.recording(), -13.0, 1.5)
	_sound(BLOW, -9.0, 0.7)


# It runs from him: out over the grass, burning at its edge, past the lens and
# away into the trees.
func _sweep(amount: float) -> void:
	_pull.settle(DUCKS + amount * RUNS)
	var out: float = 1.0 - pow(1.0 - amount, 2.4)
	var flash: float = sin(PI * pow(amount, 0.6))
	_fog.radius = lerpf(1.4, THROWN, out)
	_fog.lip = smoothstep(0.0, 0.12, amount)
	_fog.wall = lerpf(1.0, 0.3, out)
	_fog.depth = lerpf(9.0, 4.5, out)
	_lamp(_perch(), lerpf(0.6, 2.2, out) + 2.6 * flash, 0.65 + 0.75 * out + 0.7 * flash)
	_repel(_perch(), _fog.radius + 1.0)
	_wide(out)


# It creeps back as far as it dares. It hasn't gone: it's kept off.
func _ebb(amount: float) -> void:
	_pull.settle(DUCKS + RUNS + amount * BREATHES)
	_fog.radius = lerpf(THROWN, HELD, smoothstep(0.3, 1.0, amount))
	_fog.lip = lerpf(1.0, 0.12, smoothstep(0.0, 0.7, amount))
	_lamp(_perch(), lerpf(2.2, 1.7, amount), lerpf(1.4, 1.1, amount))
	_repel(_perch(), _fog.radius + 1.0)
	_wide(1.0)


func _wide(back: float) -> void:
	_frame(_site(lerpf(4.95, 5.5, back), lerpf(-0.9, -1.5, back)) + Vector3.UP * lerpf(1.8, 2.5, back),
			_site(2.95, 0.25).lerp(_site(2.4, 1.0), back) + Vector3.UP * lerpf(0.62, 0.5, back),
			lerpf(50.0, 64.0, back))


func _repel(origin: Vector3, radius: float) -> void:
	_storm.sanctuary = Vector4(origin.x, origin.y, origin.z, radius)


# It hasn't gone. It waits at the edge of his light while they meet.
func _close() -> void:
	# They go on breathing for as long as they talk.
	_pull.kneel(&"rest")
	var breaths: Tween = _sequence_child().set_loops()
	breaths.tween_method(_pull.settle, 0.0, 4.0, 4.0)
	_lamp(_site(3.0, 0.78) + Vector3.UP * 0.92, 1.15, 1.0)
	_repel(_contact.global_position, HELD + 1.0)
	_grin(_hero, 0.5)
	_grin(_clem, 0.45)
	_spirit.face_actor(_camera)
	_spirit.face().direct("tired")
	_frame(_site(5.0, 0.25) + Vector3.UP * 0.86, _site(3.0, 0.22) + Vector3.UP * 0.66, 38)


# The end of a conversation lets everyone in it go, him too.
func _stay() -> void:
	_spirit.hold_at(_contact, true)
	_spirit.face_actor(_camera)


# He is the first to see that the big light has gone.
func _notice_beacon() -> void:
	_stay()
	_spirit.face().direct("worried")
	_feel(_hero, &"worried", 0.6, 0.4)
	_feel(_clem, &"worried", 0.6, 0.4)


func _finish() -> void:
	# The clear air goes with them. The wood must not close as they stand up.
	_kept = _fog
	_fog = null
	_kept.go_with(_spirit, _player)
	_release()
	# A pace ahead, where the edge of the lens doesn't stretch them.
	_twin.global_position = _site(3.6, 0.6)
	_twin.reset_physics_interpolation()
	# The night's own haze would fill the ring. It waits outside with the rest.
	_storm.ease_dial(&"fog", CLEAR, 0.4)
	_spirit.snap_to_player()
	_player.camera_rig.look_along(FRONT)
	rescued.emit()


func _release() -> void:
	_air.submerged = false
	_air.hushed = false
	for arm: Shadow in _fingers:
		if is_instance_valid(arm):
			arm.queue_free()
	_fingers.clear()
	_storm.draw_point = Vector4.ZERO
	_storm.sanctuary = Vector4.ZERO
	_notice.clear()
	stage = ShrineBeat.OFF
	_sequence.kill()
	_glow(0.0)
	_lower_arms()
	_pull.stop()
	for actor: CharacterModel in [_hero, _clem]:
		if actor != null:
			actor.watch = null
			var face: FacePerformer = FacePerformer.of(actor)
			if face != null:
				face.release()
	_storm.closed_depth_fog = _saved_fog
	_storm.ease_dial(&"fog", _saved_dial, 1.5)
	for ink: Material in _lifted:
		ink.render_priority = _lifted[ink]
	_lifted.clear()
	_twin.directed = _directed
	_previous.make_current()
	_player.show()
	_player.controls_enabled = true
	_duellist.set_process(true)
	_player.remove_collision_exception_with(_twin)
	_walk.hud.show()
	_spirit.let_go()
	_spirit.face_actor(null)
	_spirit.face().release()
	_spirit.face().swell = 1.0
	_sleeping.set_process(false)
	_sleeping.expression = LanternFace.Look.ASLEEP
	_sleeping.swell = 0
	_sleeping.strength = 0
	_sleeping.snap()
	# Variant: a typed list of freed nodes kills a release build (#1063).
	for thing: Variant in [_camera, _key, _contact, _voice, _fog, _front, _pull]:
		if is_instance_valid(thing):
			var node: Node = thing
			node.queue_free()


# The ring is drawn after everything beyond it, so he has to be drawn after that.
func _glass_in_front() -> void:
	for lantern: Node in [_sleeping, _spirit]:
		for node: Node in lantern.find_children("*", "GeometryInstance3D", true, false):
			var part: GeometryInstance3D = node as GeometryInstance3D
			_lift(part.material_override)
			_lift(part.material_overlay)
			var shape: MeshInstance3D = part as MeshInstance3D
			if shape != null and shape.mesh != null:
				for i: int in shape.mesh.get_surface_count():
					_lift(shape.get_active_material(i))


func _lift(ink: Material) -> void:
	if ink != null and not _lifted.has(ink):
		_lifted[ink] = ink.render_priority
		ink.render_priority = mini(ink.render_priority + Fog.INSIDE, Material.RENDER_PRIORITY_MAX)
