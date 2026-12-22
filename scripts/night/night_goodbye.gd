extends Node
## The end of the jetty (#802). Clem won't leave without word of Nell, so she
## stays with a lamp lit from the lantern's own flame, and the two promise on
## the tune. The oars are the player's as soon as it's over.

## The promise is made: the player is in the boat and she is on the jetty.
signal parted

const NightNotice = preload("res://scripts/night/night_notice.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const KINDLE: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
## Where the two stand on the deck, he by the boat and she towards home.
const HERO_AT: Vector3 = Vector3(38.15, 1.04, 5.0)
const CLEM_AT: Vector3 = Vector3(37.2, 1.04, 5.05)
## The way she goes, back up the boards to look for Nell.
const HOMEWARD: Vector3 = Vector3(37.4, 1.1, 14.0)

var _world: HomeWaters
var _walk: HomeWalk
var _player: Player3D
var _twin: Crewmate
var _animator: CrewAnimator
var _spirit: LanternSpirit
var _storm: IslandStorm
var _hero: CharacterModel
var _clem: CharacterModel
var _camera: Camera3D
var _notice: NightNotice = NightNotice.new()
var _lamp: Lantern
var _hook: Marker3D
var _hold: Marker3D
var _palm: Node3D
var _grip: Vector3
var _perch: Marker3D
var _key: OmniLight3D
var _sequence: Tween
var _asking: bool = false


func setup(world: HomeWaters, player: Player3D) -> void:
	_world = world
	_player = player
	_walk = world.get_node(^"Walk") as HomeWalk
	_twin = world.get_node(^"Islanders/Twin") as Crewmate
	_animator = _twin.get_node(^"Animator") as CrewAnimator
	_hero = player.get_node(^"Model/Character") as CharacterModel
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	add_child(_notice)


func begin() -> void:
	_clem = _animator.character
	_player.controls_enabled = false
	_player.reset_motion()
	(_player.get_node(^"Duellist") as Duellist).set_process(false)
	(_player.get_node(^"Duellist") as Duellist).knife.hide()
	_walk.hud.hide()
	(_twin.get_node(^"Walker") as GroundWalker).stop()
	_animator.release_pose()
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	_stand(_player, HERO_AT)
	_stand(_twin, CLEM_AT)
	var tower: Vector3 = _world.buoy.global_position + Vector3.UP * 7.0
	_player.face_towards(tower)
	_twin.face_towards(tower)
	_perch = Marker3D.new()
	add_child(_perch)
	_perch.global_position = HERO_AT + Vector3(0.6, 1.3, -0.4)
	_spirit.hold_at(_perch, true)
	_spirit.face_actor(_world.buoy)
	_key = OmniLight3D.new()
	add_child(_key)
	_key.light_color = Color("ffc27a")
	_key.omni_range = 4.5
	_key.light_energy = 0.7
	_storm.ease_dial(&"fog", 0.12, 2.5)
	# Three small figures and a tower with no light in it.
	_sequence = create_tween()
	_sequence.tween_method(_across_the_water, 0.0, 1.0, 5.0)
	_sequence.parallel().tween_callback(_storm.strike).set_delay(1.6)
	_line(&"big")
	_sequence.tween_callback(_the_boat)
	_line(&"ours")
	_sequence.tween_callback(_she_stops)
	_sequence.tween_interval(0.9)
	_line(&"what_about")
	_sequence.tween_callback(_two_of_them)
	_line(&"stay_behind")
	_sequence.tween_callback(_take_the_lamp)
	_sequence.tween_interval(0.5)
	_line(&"in_the_dark")
	_sequence.tween_method(_share_the_flame, 0.0, 1.0, 3.2)
	_line(&"doesnt_hurt")
	_sequence.tween_callback(_lower_the_lamp)
	_line(&"hold_it_up")
	_sequence.tween_callback(_closer)
	_line(&"straight_back")
	_sequence.tween_callback(_hum.bind(1.0))
	_sequence.tween_interval(Hum.melody_seconds())
	_sequence.tween_callback(_ask)


func _process(_delta: float) -> void:
	# Each conversation lets him go as it ends.
	if _perch != null and _spirit.held != _perch and _spirit.visible:
		_spirit.hold_at(_perch)
	# The lamp hangs from her fingers, wherever the arm ends up.
	if _hook != null:
		_hook.global_position = _palm.to_global(_grip)


func _exit_tree() -> void:
	if is_instance_valid(_palm):
		_palm.queue_free()
	if _sequence != null:
		_sequence.kill()


func _unhandled_input(event: InputEvent) -> void:
	if not _asking or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	_asking = false
	_notice.clear()
	_sequence = create_tween()
	_sequence.tween_callback(_answer)
	_sequence.tween_interval(Hum.melody_seconds())
	_line(&"go_on")
	_sequence.tween_callback(_left_behind)
	_sequence.tween_method(_from_the_boat, 0.0, 1.0, 4.4)
	_sequence.tween_callback(_part)


func _stand(who: Node3D, at: Vector3) -> void:
	who.global_position = at
	who.reset_physics_interpolation()


func _across_the_water(t: float) -> void:
	_frame(Vector3(37.4, 2.3, lerpf(10.6, 9.7, smoothstep(0.0, 1.0, t))),
			Vector3(36.6, 2.75, -2.0), 38)


func _the_boat() -> void:
	_player.face_towards(_world.boat.global_position)
	_spirit.face_actor(_world.boat)
	_spirit.face().direct("surprised")
	_frame(Vector3(44.6, 2.6, 0.6), Vector3(39.7, 1.25, 5.8), 40)


# He's already on his way down. She isn't.
func _she_stops() -> void:
	_twin.face_towards(CLEM_AT + Vector3(-0.6, 0.0, 4.0))
	_look(_clem, &"worried", 0.8)
	_frame(CLEM_AT + Vector3(0.05, 1.2, 1.9), CLEM_AT + Vector3(0.1, 0.92, 0.0), 32)


func _two_of_them() -> void:
	_player.face_towards(_twin.global_position)
	_twin.face_towards(_player.global_position)
	_spirit.face_actor(_twin)
	_look(_hero, &"worried", 0.7)
	_look(_clem, &"worried", 0.35)
	_frame(CLEM_AT + Vector3(0.35, 1.15, -2.5), CLEM_AT + Vector3(0.5, 0.82, 0.0), 38)


func _take_the_lamp() -> void:
	_lamp = LAMP.instantiate() as Lantern
	_lamp.casts_shadows = false
	_lamp.light_energy = 1.7
	_lamp.light_range = 6.0
	_lamp.lit = false
	_hook = Marker3D.new()
	add_child(_hook)
	_hook.add_child(_lamp)
	# An attachment, because her reach is only added after the pose is read.
	# The greybox figure has no hand, so there it hangs from the mark.
	var rig: Skeleton3D = _clem.skeleton
	if rig != null and rig.find_bone("LeftMiddleProximal") >= 0:
		var hand: BoneAttachment3D = BoneAttachment3D.new()
		hand.bone_name = "LeftHand"
		rig.add_child(hand)
		_grip = rig.get_bone_rest(rig.find_bone("LeftMiddleProximal")).origin * 0.9
		_palm = hand
	# By its ring, not by the cord it hung on.
	(_lamp.get_node(^"Cord") as Node3D).hide()
	_lamp.position.y = 0.21
	_lamp.scale = Vector3.ONE * 0.6
	_hold = Marker3D.new()
	add_child(_hold)
	_hold.global_position = CLEM_AT + Vector3(0.36, 0.9, -0.16)
	_clem.reach_for = _hold
	if _palm == null:
		_palm = _hold
	_clem.reach = 1.0
	_spirit.face_actor(_hook)
	_spirit.face().direct("worried")
	_perch.global_position = CLEM_AT + Vector3(0.78, 0.62, -0.4)
	_frame(CLEM_AT + Vector3(0.35, 0.98, -1.95), CLEM_AT + Vector3(0.45, 0.7, 0.0), 40)


# He gives her a little of himself, and it takes.
func _share_the_flame(t: float) -> void:
	var lean: float = sin(PI * smoothstep(0.0, 0.72, t))
	_perch.global_position = CLEM_AT + Vector3(0.78 - 0.16 * lean, 0.62, -0.4 + 0.14 * lean)
	_spirit.face().swell = 1.0 + 0.5 * lean
	var before: bool = _lamp.lit
	_lamp.set_glow(smoothstep(0.42, 0.8, t))
	if _lamp.lit and not before:
		_sound(KINDLE, -9.0, 1.3)
		_spirit.give_flame(0.12)
		_spirit.face().direct("calm")
		_look(_clem, &"smile", 0.35)


func _lower_the_lamp() -> void:
	create_tween().tween_property(_clem, "reach", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	_perch.global_position = HERO_AT + Vector3(0.6, 1.2, -0.3)
	_two_of_them()


func _closer() -> void:
	_look(_clem, &"smile", 0.2)
	_frame(CLEM_AT + Vector3(1.35, 1.12, -1.0), CLEM_AT + Vector3(0.0, 0.93, 0.0), 32)


func _ask() -> void:
	_asking = true
	_look(_clem, &"worried", 0.3)
	var pad: bool = not Input.get_connected_joypads().is_empty()
	_notice.show_text("%s    Promise" % ActionPrompt.button_name(&"interact",
			ActionPrompt.Device.PAD if pad else ActionPrompt.Device.KEYBOARD_MOUSE), 3600.0)


func _answer() -> void:
	_hum(0.75)
	Game.dialogue.set_flag(&"home_promise")
	_look(_hero, &"smile", 0.5)
	_look(_clem, &"smile", 0.6)
	_frame(HERO_AT + Vector3(-1.3, 1.1, -1.0), HERO_AT + Vector3(0.0, 0.93, 0.0), 32)


# From the water: her light going up the jetty, away from him.
func _left_behind() -> void:
	parted.emit()
	_player.hide()
	_spirit.hide()
	_key.light_energy = 0.0
	_clem.reach = 0.0
	var walker: GroundWalker = _twin.get_node(^"Walker") as GroundWalker
	# The boards, not the seabed under them.
	walker.follow_ground = false
	walker.speed = 1.5
	walker.walk_to_point(HOMEWARD)
	var halo: MeshInstance3D = MeshInstance3D.new()
	var glow: ShaderMaterial = ShaderMaterial.new()
	glow.shader = preload("res://shaders/beacon_halo.gdshader")
	glow.render_priority = 5
	glow.set_shader_parameter(&"strength", 1.1)
	halo.mesh = QuadMesh.new()
	halo.position.y = -0.15
	halo.scale = Vector3.ONE * 1.4
	halo.material_override = glow
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hook.add_child(halo)
	_storm.ease_dial(&"fog", 1.0, 9.0)
	_sound(BELL, -13.0, 0.62)


func _from_the_boat(t: float) -> void:
	_storm.sanctuary = Vector4(_hook.global_position.x, _hook.global_position.y,
			_hook.global_position.z, 5.0)
	_frame(Vector3(lerpf(39.6, 40.6, t), 1.7, lerpf(1.6, -3.5, smoothstep(0.0, 1.0, t))),
			Vector3(37.6, 2.1, 7.0), 40)


func _part() -> void:
	_camera.make_current()
	_player.show()
	_walk.board_in_the_storm()
	_camera.queue_free()


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_position = eye
	_camera.look_at(target)
	_key.global_position = eye.lerp(target, 0.3) + Vector3.UP * 0.45
	_camera.fov = fov


func _look(actor: CharacterModel, mood: StringName, much: float) -> void:
	var face: FacePerformer = FacePerformer.of(actor)
	if face != null:
		face.set_mood(mood, much, 0.35)


func _line(section: StringName) -> void:
	_sequence.tween_callback(func() -> void:
		var shot: Tween = _sequence
		shot.pause()
		await Voice.talk(_walk.conversation, section)
		if shot.is_valid():
			shot.play())


func _hum(pitch: float) -> void:
	_sound(Hum.recording(), -9.0, pitch)


func _sound(stream: AudioStream, db: float, pitch: float) -> void:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = db
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
