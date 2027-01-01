extends Node
## Continuous stage in the clearing. Coordinates are relative to the stump, and
## turned by [constant TURN]: the twins come in from the far side to the stone.
## The seed carries one loose leaf from the first hop to its escape.

const Step = preload("res://scripts/player/step_sound.gd")
const CREAK: String = "res://assets/third_party/elevenlabs/shrine_wood/soft_creak.mp3"
## How far the whole film is turned about the stump.
const TURN: float = deg_to_rad(75.0)
const WALK: float = 8.35
const LEAF: float = WALK + 1.8
const APPROACH: float = LEAF + 6.1
const CONTACT: float = 7.62
const END: float = 12.55
const CUES: Dictionary[float, StringName] = {
	0.32: &"flutter", 0.98: &"flutter", 2.06: &"roots", 3.15: &"eyes", 4.82: &"roots",
	5.25: &"flutter", CONTACT - 0.17: &"blow", 9.52: &"draw",
}

var stage_turn: float = TURN
var close_reverse := false
var resuming_duel := false
var time: float = -APPROACH
var _talk: Conversation
var _speaking: bool = false
var _woods: AmbienceZone
var _normal: float
var _canopy: ZoneLoop
var _wind_db: float
var _glance: Node3D = Node3D.new()
var _listening: Node3D = Node3D.new()
var _lens: CameraAttributesPractical = CameraAttributesPractical.new()
var _camera: Camera3D = Camera3D.new()
var _seed: Driftseed = Driftseed.new()
var _enemy: Stumpback
var _player: Player3D
var _twin: Crewmate
var _clem: CharacterModel
var _standing_height: float
var _hero: CharacterModel
var _knife: Node3D
var _fighter: Duellist
var _centre: Vector3
var _terrain: Terrain3D
var _key: OmniLight3D = OmniLight3D.new()
var _quiet: Array[Driftseed] = []
var _end_view: Transform3D
var _end_fov: float
var _end_offset: float


func stage(enemy: Stumpback, player: Player3D, twin: Crewmate, clem: CharacterModel,
		wood: Node3D, terrain: Terrain3D, talk: Conversation) -> void:
	_talk = talk
	_woods = wood.get_node(^"Sound/Wood") as AmbienceZone
	_normal = _woods.silence
	_canopy = _woods.get_node(^"WindInLeaves") as ZoneLoop
	_wind_db = _canopy.max_db
	add_child(_glance)
	add_child(_listening)
	_enemy = enemy
	_player = player
	_twin = twin
	_clem = clem
	_standing_height = clem.position.y
	_hero = player.get_node(^"Model/Character") as CharacterModel
	_fighter = player.get_node(^"Duellist") as Duellist
	_knife = _fighter.knife
	_terrain = terrain
	_centre = enemy.global_position
	for node: Node in wood.find_children("*", "Node3D", true, false):
		if node is Driftseed and (node as Driftseed).global_position.distance_to(_centre) < 10:
			var other: Driftseed = node as Driftseed
			_quiet.append(other)
			other.set_process(false)
			other.hide()
	add_child(_camera)
	_camera.attributes = _lens
	_camera.near = 0.025
	_camera.make_current()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_seed.carries_leaf = true
	add_child(_seed)
	_seed.rotation.y = PI + stage_turn
	add_child(_key)
	_key.global_position = _centre + _round(Vector3(1.4, 2.6, -1.8))
	_key.light_color = Color("ffdc9e")
	_key.light_energy = 1.16
	_key.omni_range = 6.0
	_enemy.hide()
	_seed.set_process(false)
	_hero.watch = _glance
	_clem.watch = _listening
	if not resuming_duel:
		_approach(0.0, 0.0)
	_hero.turn_head(0.9, 0.6)
	_clem.turn_head(0.9, 0.6)
	_twin.reset_physics_interpolation()
	_player.reset_physics_interpolation()


func _stand(x: float, z: float) -> void:
	_player.global_position = _floor(x, z)
	_player.face_towards(_centre)
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.camera_rig.look_along(_centre - _player.global_position)
	_player.camera_rig.pitch = deg_to_rad(-16.0)


func _floor(x: float, z: float) -> Vector3:
	var spot: Vector3 = _centre + _round(Vector3(x, 0, z))
	spot.y = GroundSnap.height_or_sea(_terrain, spot.x, spot.z)
	return spot


# The film already owns the actors and camera. Passing no player keeps
# Conversation from giving movement back between exchanges.
func _say(section: StringName) -> void:
	_speaking = _talk.begin(&"twin", null, null, section)


func _reading() -> bool:
	_speaking = _speaking and _talk.is_active()
	return _speaking


func _release_cast() -> void:
	if _reading():
		_talk.drop()
	_speaking = false
	for model: CharacterModel in [_hero, _clem]:
		model.watch = null
		model.turn_head(0.0)
		model.shown_clip = &""


func _sound(stream: AudioStream, volume: float) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = stream
	voice.volume_db = volume
	voice.finished.connect(voice.queue_free)
	voice.play()


func _approach(t: float, delta: float) -> void:
	var pace: float = 7.6 * minf(t / WALK, 1.0)
	var left: float = 7.6 - pace
	var x: float = left * 0.52
	var z: float = -left * 0.78 - 1.75 * smoothstep(0.0, 7.6, pace)
	_twin.global_position = _floor(0.16 + x, -1.02 + z)
	_player.global_position = _floor(1.03 + x, -2.24 + z)
	_twin.face_towards(_twin.global_position + _round(Vector3(-0.52, 0, 0.78)))
	_player.face_towards(_player.global_position + _round(Vector3(-0.52, 0, 0.78)))
	_glance.global_position = _player.global_position + _round(Vector3(3.5 * cos(t), 2.1, 3.5))
	_listening.global_position = _twin.global_position \
			+ _round(Vector3(-3.0, 2.3, 3.0 * sin(t * 0.7)))
	_woods.silence = lerpf(_normal, 1.0, smoothstep(2.4, 7.2, t))
	if t < WALK:
		for model: CharacterModel in [_hero, _clem]:
			model.shown_clip = &"Walk"
			var cycle: float = maxf(0.1, model.clip_length(&"Walk"))
			var clock: float = pace * 0.82 + (0.26 if model == _hero else 0.0)
			model.shown_at = fmod(clock, cycle)
			# Each walk loop has two foot plants. Keep each twin on their own phase.
			var stride: float = cycle * 0.5
			var foot: int = floori(clock / stride)
			var prior: float = clock - delta * 7.6 / WALK * 0.82
			if prior >= 0.0 and floori(prior / stride) < foot:
				var hero: bool = model == _hero
				var surface: StringName = &"earth" if hero else &"grass"
				_sound(Step.clip(surface, foot % Step.TAKES), -26.0 if hero else -29.0)
		# Match the opening's shared_look lens track, including the first held beat.
		var push: float = ease(clampf((t - 1.45) / (WALK - 1.45), 0.0, 1.0), -1.6)
		var track: float = smoothstep(0.0, 5.0, t)
		var eye: Vector3 = Vector3(x - 5.68, 1.29, z + 2.65 - 2.68 * track)
		var aim: Vector3 = Vector3(x + 0.6, 0.94, z - 1.6)
		_shot(eye, aim, lerpf(33.0, 25.5, push))
		_focus(eye.distance_to(aim), 1.15, lerpf(0.018, 0.1, push))
	elif t < LEAF:
		if t - delta < WALK:
			_hero.shown_clip = &""
			_clem.shown_clip = &""
			_hero.watch = _twin
			_hero.turn_head(1.0, 0.65)
			_clem.watch = _player
			_clem.turn_head(1.0, 0.85)
		if close_reverse:
			# The net insert covers Clem stepping round. Eyes lead the last quarter-step.
			var glance := smoothstep(WALK + .18, WALK + .76, t)
			_twin.face_towards(_twin.global_position + _round(
					Vector3.BACK.rotated(Vector3.UP, lerpf(1.51, 1.96, glance))))
			_shot(Vector3(-3.25, 1.45, -4.65), Vector3(.55, .99, -3.35), 24)
		else:
			var turn: float = smoothstep(WALK, WALK + 0.62, t)
			_twin.face_towards(_twin.global_position + _round(Vector3(-0.52, 0, 0.78)).rotated(
					Vector3.UP, PI * turn))
			_shot(Vector3(-3.25, 1.45, -4.65), Vector3(0.55, 0.88, -3.35), 33)
		_focus(4.0, 0.75, 0.1)
		if t >= WALK + 0.65 and t - delta < WALK + 0.65:
			_say(&"listening")
	else:
		_follow_leaf(t - LEAF, delta)


# Stay on the same side of the twins as the conversation. The camera catches
# up with the leaf only after it has crossed the space between them and the stump.
func _follow_leaf(t: float, delta: float) -> void:
	var gust: float = smoothstep(0.0, 1.4, t) - smoothstep(1.4, 5.4, t)
	_canopy.max_db = _wind_db + 5.0 * gust
	if t < delta:
		_enemy.show()
		_clem.watch = _listening
		_hero.watch = _listening
		_clem.turn_head(1.0, 0.55)
		_hero.turn_head(1.0, 0.95)
		if Ambience.has_sound(CREAK):
			_sound(load(CREAK) as AudioStream, -9.0)
	if close_reverse:
		var glance := smoothstep(2.15, 3.25, t)
		var settle := smoothstep(3.7, 5.35, t)
		_twin.face_towards(_twin.global_position + _round(Vector3.BACK.rotated(
				Vector3.UP, lerpf(1.96, 1.44, glance) * (1.0 - settle))))
	else:
		var turn: float = smoothstep(0.25, 1.55, t)
		_twin.face_towards(_twin.global_position + _round(Vector3(0.52, 0, -0.78)).rotated(
				Vector3.UP, -2.62 * turn))
	_enemy.rig.pose(time, 0, 0, 0, 0, 1.0, 0.0)
	var fall: float = smoothstep(0.15, 5.48, t)
	var sway: float = sin(fall * PI)
	var bark: Vector3 = _enemy.rig.to_global(_enemy.rig.crown)
	var leaf: Vector3 = Driftseed.leaf_perch(bark, stage_turn).origin + _round(Vector3(
			1.7 * (1.0 - fall) + 0.66 * sway * sin(t * 2.1),
			1.34 * (1.0 - fall) + 0.14 * sway * cos(t * 3.3), -3.1 * (1.0 - fall)))
	_listening.global_position = leaf
	_seed.drift_to(leaf, fall, sway, stage_turn)
	var dolly: float = smoothstep(1.25, 6.1, t)
	var eye: Vector3 = Vector3(-4.6, 1.96, -6.65).lerp(Vector3(0.44, 1.32, -1.32), dolly)
	var aim: Vector3 = Vector3(0.4, 1.22, -1.82).lerp(_unround(leaf - _centre),
			smoothstep(0.7, 3.6, t))
	aim = aim.lerp(Vector3(0.15, 1.21, -0.1), smoothstep(4.1, 6.1, t))
	_shot(eye, aim, lerpf(29.0 if close_reverse else 48.0, 40.0, dolly))
	var pull: float = smoothstep(0.9, 3.25, t)
	var depth: float = _camera.global_position.distance_to(leaf)
	_focus(lerpf(6.0, depth, pull), lerpf(2.2, 0.3, pull), lerpf(0.018, 0.14, pull))


func opening(delta: float) -> bool:
	if _reading():
		return false
	if time >= 0.0 and time < 4.9:
		delta *= 0.62
	time += delta
	if time < 0.0:
		_approach(time + APPROACH, delta)
		return false
	if time - delta < 0.0:
		_release_cast()
		_enemy.show()
		_twin.global_position = _floor(0.16, -1.02)
		_twin.reset_physics_interpolation()
		_twin.face_towards(_centre)
		_stand(1.03, -2.24)
	var t: float = time
	for cue: float in CUES:
		if t >= cue and t - delta < cue:
			if CUES[cue] != &"draw" or not _fighter.stick_selected():
				_enemy.rig.sound(CUES[cue])
	_twin.visible = t >= 6.28
	_player.visible = t >= 8.86
	var rise: float = smoothstep(4.92, 5.75, t)
	var wind: float = smoothstep(6.5, 7.38, t)
	var hit: float = smoothstep(7.4, 7.78, t)
	var settle: float = smoothstep(7.9, 9.1, t)
	# Local +Z is the direction Stumpback faces. Carry its weight into the swing.
	_enemy.rig.position.z = 0.23 * sin(smoothstep(7.4, 7.87, t) * PI)
	_enemy.rig.pose(t, wind * (1.0 - hit), hit * (1.0 - settle), 0, 0,
			1.0 - rise, smoothstep(3.16, 3.43, t))
	_carrier(t)
	_lens.dof_blur_amount = 0.0
	var contact := CONTACT - .1 if close_reverse else CONTACT
	if t < 2.38:
		_shot(Vector3(0.44 - t * 0.12, 1.32, -1.32),
				Vector3(0.15, 1.21, -0.1), 40 - t)
		_focus(lerpf(1.29, 1.19, smoothstep(0.0, 0.65, t)), 0.27, 0.14)
	elif t < 4.9:
		_shot(Vector3(-0.14 + (t - 2.38) * 0.06, 0.74, -1.95),
				Vector3(0, 0.84, -0.2), 43 - (t - 2.38) * 1.5)
		_focus(1.74, 0.5, 0.12)
	elif t < 6.28:
		_shot(Vector3(1.48, 0.43, -2.68), Vector3(0, 0.8 + rise * 0.19, 0), 46)
	elif t < 7.29:
		_shot(Vector3(0.72, 1.19, -0.26), Vector3(0.16, 1.03, -1.18), 36)
		_focus(1.0, 0.35, 0.14)
		if t - delta < 6.28:
			_say(&"startled")
	elif t < 8.86:
		var follow: float = smoothstep(contact, 8.42, t)
		_shot(Vector3(2.47, 1.54, -0.88 - follow), Vector3(0, 0.88 - follow * 0.4,
				-0.56 - follow * 1.06), 46)
		if t >= contact and t - delta < contact:
			impact()
	elif t < 9.68:
		_shot(Vector3(2.06, 1.48, -0.9), Vector3(0, 0.78, -1.88), 46)
	elif t < 10.48 and close_reverse:
		# Catch the decision to stand between Clem and the raised fist.
		var push := smoothstep(9.68, 10.48, t)
		_shot(Vector3(-.53, .73, -1.07 - .08 * push), Vector3(0, .93, -2.06), 36)
		_focus(1.08, .28, .1)
	elif t < 10.48:
		var blade: Vector3 = _unround(_knife.to_global(Vector3(0, 0, -0.55)) - _centre)
		_shot(blade + Vector3(-0.86, 0.32, 0.18), blade, 39)
		_focus(0.95, 0.25, 0.1)
		if t - delta < 9.68 and not _fighter.stick_selected():
			_blade_light()
	else:
		# Keep the twins in frame as the shot becomes the live camera.
		var blend: float = smoothstep(10.48, END, t)
		var play: Camera3D = _player.camera_rig.camera
		var end_eye: Vector3 = _unround(play.global_position - _centre)
		var end_aim: Vector3 = end_eye - _unround(play.global_basis.z) * 4.0
		_shot(Vector3(2.6, 1.72, -2.4).lerp(end_eye, blend),
				Vector3(0, 0.72, -1.46).lerp(end_aim, blend), lerpf(48.0, play.fov, blend))
	if t >= contact:
		_fall(t - contact)
	if t >= 8.86 and t < 9.58:
		var step: float = smoothstep(8.86, 9.58, t)
		_player.global_position = _floor(1.03 * (1.0 - step), -2.24 + 0.18 * step)
		_player.face_towards(_centre)
		_hero.shown_clip = &"Jog_Fwd"
		_hero.shown_at = fmod(t - 8.86, 0.6)
	elif t >= 9.58:
		_hero.shown_clip = &"Sword_Idle"
		_hero.shown_at = fmod(t - 9.58, 1.0)
		if not _fighter.stick_selected():
			_fighter.show_knife(0.3)
		_player.camera_rig.look_along(_centre - _player.global_position)
	return t >= END


# A short travelling reflection along the blade, only in the insert.
func _blade_light() -> void:
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = Color("ffeabe")
	gleam.omni_range = 0.38
	gleam.light_energy = 0.0
	add_child(gleam)
	var from: Vector3 = _knife.to_global(Vector3(0, 0, -0.36)) + _round(Vector3(-0.13, 0.08, 0))
	var tip: Vector3 = _knife.to_global(Vector3(0, 0, -1.15)) + _round(Vector3(-0.13, 0.08, 0))
	gleam.global_position = from
	var tween: Tween = gleam.create_tween()
	tween.tween_property(gleam, "global_position", tip, 0.54)
	tween.parallel().tween_property(gleam, "light_energy", 0.16, 0.17)
	tween.parallel().tween_property(gleam, "light_energy", 0.0, 0.37).set_delay(0.17) \
			.from(0.16)
	tween.tween_callback(gleam.queue_free)


func _fall(seconds: float) -> void:
	var out: float = 1.0 - pow(1.0 - clampf(seconds / 0.77, 0, 1), 2)
	_twin.global_position = _floor(0.16 - 1.23 * out, -1.02 - 1.73 * out)
	# The downhill shoulder needs a little clearance on this bank.
	_clem.position.y = _standing_height + 0.085 * smoothstep(0.42, 0.64, seconds)
	_clem.shown_clip = &"LayToIdle"
	_clem.shown_at = 1.5 * (1.0 - smoothstep(0.0, 0.64, seconds)) \
			+ 0.44 * smoothstep(0.86, 1.65, seconds)


func _carrier(t: float) -> void:
	var flutter: float = smoothstep(4.9, 5.3, t)
	var hop: float = sin(smoothstep(0.0, 0.83, t) * PI)
	var start: float = smoothstep(0.0, 0.68, t)
	var fly: float = smoothstep(5.15, 6.4, t)
	var shield: float = smoothstep(3.68, 4.36, t)
	var bark: Vector3 = _enemy.rig.to_global(_enemy.rig.crown)
	_seed.global_position = bark + _round(Vector3(0.075 * (1.0 - start) - fly * 2.3,
			0.1 * hop + 0.51 * sin(fly * PI) - fly - 0.59 * (1.0 - smoothstep(0, 0.41, t)),
			0.53 * (1.0 - start) - fly * 0.5))
	_seed.rotation.y = PI + stage_turn + 0.55 * (1.0 - start) + fly * 1.5
	_seed.shelter_behind_leaf(t, shield, flutter + hop, bark, stage_turn)
	_seed.visible = t < 6.35


func impact() -> void:
	for i: int in 12:
		var chip: MeshInstance3D = MeshInstance3D.new()
		chip.mesh = Driftseed.LEAF
		add_child(chip)
		chip.global_position = _enemy.global_position + _enemy.global_basis.z * 0.71
		if _enemy.phase == Stumpback.Phase.SLEEP:
			chip.global_position = _twin.global_position + Vector3.UP * 0.78
		var angle: float = 2.4 * i
		var drift: Vector3 = Vector3(sin(angle), 0, cos(angle)) * (0.5 + i * 0.074)
		chip.scale = Vector3.ONE * 0.24
		var tween: Tween = chip.create_tween()
		tween.tween_property(chip, "position", chip.position + drift * 0.4
				+ Vector3.UP * (0.31 + i * 0.059), 0.24).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(chip, "rotation", Vector3(angle, 3, angle), 0.78)
		tween.parallel().tween_property(chip, "scale", Vector3.ZERO, 0.47).set_delay(0.31)
		tween.parallel().tween_property(chip, "global_position",
				chip.global_position + drift, 0.54).set_delay(0.24).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
		tween.tween_callback(chip.queue_free)


## Gives the clearing to the fight. [param thrown] is whether Clem has just been knocked down:
## not on a retry, when they are out of the way already.
func hand_over(thrown: bool = true) -> void:
	_lens.dof_blur_amount = 0.0
	_woods.silence = 1.0
	_canopy.max_db = _wind_db
	_release_cast()
	_enemy.show()
	_twin.show()
	_player.show()
	_key.create_tween().tween_property(_key, "light_energy", 0.0, 1.2)
	_seed.hide()
	_hero.shown_clip = &""
	_enemy.rig.position = Vector3.ZERO
	if thrown:
		_fall(2.0)
	else:
		_clem.position.y = _standing_height
		_clem.shown_clip = &""
	if not resuming_duel:
		_stand(0, -2.06)


func begin_afterwards() -> void:
	time = 0.0
	_end_view = _player.camera_rig.camera.global_transform
	_end_fov = _player.camera_rig.camera.fov
	# Placed at once: the last blow draws its mark facing whatever camera is current.
	_camera.global_transform = _end_view
	_camera.fov = _end_fov
	_end_offset = _player.camera_rig.camera.h_offset
	_camera.h_offset = _end_offset
	_camera.make_current()
	_enemy.rig.sound(&"mist")
	for i: int in 9:
		var wisp: MeshInstance3D = MeshInstance3D.new()
		var cloud: QuadMesh = QuadMesh.new()
		cloud.size = Vector2.ONE * (1.3 + 0.24 * (i % 4))
		wisp.mesh = cloud
		var veil: ShaderMaterial = ShaderMaterial.new()
		veil.shader = preload("res://scripts/intro/briar_mist.gdshader")
		wisp.material_override = veil
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wisp)
		wisp.global_position = _enemy.global_position + Vector3.UP * 0.45
		var drift: Vector3 = Vector3(sin(2.4 * i), 0.48 + 0.17 * i, cos(2.4 * i))
		var tween: Tween = wisp.create_tween()
		tween.tween_interval(0.042 * i)
		tween.tween_property(wisp, "position", wisp.position + drift, 1.9)
		tween.parallel().tween_method(func(age: float) -> void:
			veil.set_shader_parameter(&"age", age), 0.0, 1.0, 1.9)
		tween.tween_callback(wisp.queue_free)
	impact()


func afterwards(delta: float) -> bool:
	if _reading():
		return false
	time += delta
	var t: float = time
	var fade: float = smoothstep(1.35, 2.35, t)
	# It goes on from where the last blow threw it, so the freeze holds that.
	_enemy.rig.act(&"fall", t, delta, 0.0, 1.0 - smoothstep(0.3, 1.1, t))
	if t >= 1.12 and t - delta < 1.12:
		_enemy.rig.dust.thump(_enemy.global_position - _enemy.global_basis.z * 0.5, 1.0)
		_enemy.rig.sound(&"land", -3.0)
		_player.camera_rig.shake(0.09)
	_enemy.rig.position.y = -fade * 1.3
	_enemy.visible = fade < 1.0
	if t < 2.0:
		_camera.global_transform = _end_view
		_camera.fov = _end_fov - t * 5
		_camera.h_offset = _end_offset + 0.05 * sin(t * 70.0) * (1.0 - smoothstep(1.12, 1.5, t)) \
				* (1.0 if t >= 1.12 else 0.0)
	else:
		_camera.h_offset = 0.0
		if t - delta < 2.0:
			_come_back()
		_player.face_towards(_twin.global_position)
		_twin.face_towards(_player.global_position)
		var mid: Vector3 = (_twin.global_position + _player.global_position) * 0.5 - _centre
		var line: Vector3 = _player.global_position - _twin.global_position
		var right: Vector3 = line.cross(Vector3.UP).normalized()
		var side: Vector3 = right if _unround(right).z >= 0.0 else -right
		_shot(_unround(mid + side * maxf(3.1, line.length()) + Vector3.UP * 1.52),
				_unround(mid + Vector3.UP * 0.88), 42)
		_focus(maxf(3.1, line.length()), 0.83, 0.1)
		if t >= 3.7 and t - delta < 3.7:
			_say(&"standing_up")
	return t >= 4.4


# Clem saw it out from the edge of the clearing. While the picture is on the briarthorn, back
# to within reach, on their feet as they were.
func _come_back() -> void:
	var toward: Vector3 = Duellist.flat_direction(_player.global_position, _twin.global_position)
	if toward.is_zero_approx():
		toward = _round(Vector3(0.52, 0, -0.78)).normalized()
	for turn: float in [0.0, 0.9, -0.9, 1.8, -1.8]:
		var spot: Vector3 = _player.global_position + toward.rotated(Vector3.UP, turn) * 1.9
		if LockOn.flat_distance(spot, _enemy.global_position) > 1.6:
			spot.y = GroundSnap.height_or_sea(_terrain, spot.x, spot.z)
			_twin.global_position = spot
			break
	_twin.reset_physics_interpolation()
	_clem.shown_clip = &""
	_clem.position.y = _standing_height
	_clem.direct(&"Idle", &"loop")


func clear() -> void:
	_release_cast()
	_woods.silence = _normal
	_canopy.max_db = _wind_db
	_twin.show()
	_player.show()
	_hero.shown_clip = &""
	_clem.shown_clip = &""
	_clem.position.y = _standing_height
	_clem.release_pose()
	for other: Driftseed in _quiet:
		other.set_process(true)


# Keep the subjects within a band of sharp focus, with a softer foreground
# for passing branches. Only the film's own camera ever uses this resource.
func _focus(distance: float, margin: float, strength: float) -> void:
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = distance + margin
	_lens.dof_blur_far_transition = clampf(distance * 0.72, 1.8, 6.0)
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_near_distance = maxf(0.1, distance - margin)
	_lens.dof_blur_near_transition = maxf(0.6, distance * 0.46)
	_lens.dof_blur_amount = strength


func _shot(eye: Vector3, target: Vector3, lens: float) -> void:
	_camera.global_position = _centre + _round(eye)
	_camera.look_at(_centre + _round(target))
	_camera.fov = lens


func _round(from_the_stump: Vector3) -> Vector3:
	return from_the_stump.rotated(Vector3.UP, stage_turn)


func _unround(in_the_world: Vector3) -> Vector3:
	return in_the_world.rotated(Vector3.UP, -stage_turn)
