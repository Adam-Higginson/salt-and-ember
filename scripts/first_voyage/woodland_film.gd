extends "res://scripts/intro/briar_film.gd"
## A different way into the original leaf, Driftseed and rising Stumpback.
## Blender paths in stump space, grounded against the live woodland terrain.
const MOTION: Animation = preload("res://assets/placeholder/anims/first_voyage/woodland.tres")
const Faces := preload("res://scripts/first_voyage/balcony_faces.gd")
const INSERT := 5.84
var _net: Vector3
var _get_up := 0.0
var _hero_face := Faces.Twin.new()
var _twin_face := Faces.Twin.new()
var _clock := 0.0


func begin(enemy: Stumpback, player: Player3D, twin: Crewmate, world: Node3D,
		talk: Conversation, net: Vector3) -> void:
	stage_turn = deg_to_rad(54.0)
	close_reverse = true
	_net = net
	enemy.rotation.y = PI + stage_turn
	twin.head.hush()
	twin.head.bubble.shown = 0.0
	stage(enemy, player, twin, twin.get_node(^"Model/Character") as CharacterModel,
			world.get_node(^"ShrineWood") as Node3D, world.get_node(^"Island/Terrain") as Terrain3D, talk)
	_hero_face.bind(_hero)
	_twin_face.bind(_clem)
	enemy.impact.connect(impact)


func _walk(body: CharacterModel, track: int, t: float, delta: float) -> Vector3:
	var point := MOTION.position_track_interpolate(track, t)
	var cycle := maxf(.1, body.clip_length(&"Walk"))
	var shift := .26 if track == 1 else .0
	var clock := point.y * .82 + shift
	var prior := MOTION.position_track_interpolate(track, maxf(t - delta, 0.0)).y * .82 + shift
	var foot := floori(clock * 2.0 / cycle)
	if foot > floori(prior * 2.0 / cycle):
		_sound(Step.clip(&"earth" if track == 1 else &"grass", foot % Step.TAKES), -26)
	if clock > prior or t == 0.0:
		body.shown_clip = &"Walk"
		body.shown_at = fmod(clock, cycle)
	else:
		body.shown_clip = &""
	return _floor(point.x, point.z)


func _approach(t: float, delta: float) -> void:
	# The approach sees right across the clearing before the leaf arrives.
	if t < LEAF:
		_enemy.show()
		_enemy.rig.pose(time, 0, 0, 0, 0, 1.0, 0.0)
	if t >= WALK:
		super(t, delta)
		return
	_twin.global_position = _walk(_clem, 0, t, delta)
	_player.global_position = _walk(_hero, 1, t, delta)
	_twin.face_towards(_twin.global_position + _round(Vector3(.36, 0, 1.0)).lerp(
			(_net - _twin.global_position).normalized(), smoothstep(2.94, 3.87, t)))
	if t == 0.0:
		_twin.snap_turn()
	# Follow the bend with the last two strides, then turn toward Clem.
	var step := Vector3(.27, 0, 1.0).lerp(Vector3(.62, 0, 1.0), smoothstep(2.7, 3.65, t))
	_player.face_towards(_player.global_position + _round(
			step.lerp(Vector3(-.52, 0, .78), smoothstep(3.94, 4.64, t))))
	_glance.global_position = _net + Vector3.UP * .83
	_listening.global_position = _glance.global_position
	_woods.silence = lerpf(_normal, 1.0, smoothstep(2.4, 7.2, t))
	if t < INSERT:
		var eye := MOTION.position_track_interpolate(2, t)
		var aim := MOTION.position_track_interpolate(3, t)
		_shot(eye, aim, lerpf(45, 38, smoothstep(.3, INSERT, t)))
		_focus(eye.distance_to(aim), 2.6, .034)
	else:
		_twin.face_towards(_twin.global_position + _round(Vector3.BACK.rotated(
				Vector3.UP, 1.51 * smoothstep(INSERT, INSERT + .62, t))))
		var target := _unround(_net - _centre)
		var eye := target + MOTION.position_track_interpolate(4, t - INSERT)
		var aim := target + Vector3(0, 1.31, 0)
		_shot(eye, aim, 43.0)
		_focus(eye.distance_to(aim), .51, .107)
		if t >= INSERT + .65 and t - delta < INSERT + .65:
			_speaking = _talk.begin(&"stranded_lantern", null, null, &"found_net")


func opening(delta: float) -> bool:
	var done := super(delta)
	_clock += delta
	var warm := Faces._beat(time, -14.5, -12.3, -10.2, -8.6)
	var alarm := Faces._beat(time, 5.8, 6.25, 7.45, 7.7)
	var flinch := Faces._beat(time, 7.43, 7.63, 8.48, 9.7)
	var guard := smoothstep(8.65, 9.7, time)
	var blink := Faces._blink(fmod(_clock, 4.21), [2.02])
	_twin_face.eyes(maxf(blink, flinch), 0, alarm, .43 * warm)
	_twin_face.brows(.52 * warm + .81 * alarm, 0, .3 * flinch)
	_twin_face.mouth(_clock, _talk.is_typing(), warm, .26 * flinch, 0)
	_hero_face.eyes(Faces._blink(fmod(_clock, 3.87), [1.4]), guard * .57, .65 * alarm, .24 * warm)
	_hero_face.brows(.25 * warm + .45 * alarm, .58 * guard, 0)
	_hero_face.mouth(_clock, false, .43 * warm, .38 * guard, 0)
	return done


func _fall(seconds: float) -> void:
	var point := MOTION.position_track_interpolate(5, seconds)
	_twin.global_position = _floor(point.x, point.z)
	_clem.position.y = _standing_height + point.y
	_clem.shown_clip = &"LayToIdle"
	_clem.shown_at = 1.5 * (1.0 - smoothstep(0.0, .64, seconds)) + .44 * smoothstep(.86, 1.65, seconds)


func hand_over(thrown: bool = true) -> void:
	super(thrown)
	_hero_face.release()
	_twin_face.release()
	if not thrown:
		_get_up = 2.0
		if not resuming_duel:
			_twin.global_position = _floor(-1.45, -4.47)
			_twin.face_towards(_centre)
			_twin.reset_physics_interpolation()
	if not resuming_duel:
		_player.camera_rig.reframe()
	_player.camera_rig.camera.make_current()


func rise(delta: float) -> bool:
	if _get_up >= 2.0:
		return true
	_get_up += delta
	_clem.position.y = _standing_height
	_clem.shown_at = minf(_clem.clip_length(&"LayToIdle"), .44 + _get_up)
	if _get_up < minf(1.99, _clem.clip_length(&"LayToIdle") - .44):
		return false
	_clem.position.y = _standing_height
	_clem.shown_clip = &""
	_get_up = 2.0
	return true


func clear() -> void:
	_hero_face.release()
	_twin_face.release()
	super()
	_enemy.rig.position = Vector3.ZERO
	if _camera.current:
		_player.camera_rig.reframe()
		_player.camera_rig.camera.make_current()
