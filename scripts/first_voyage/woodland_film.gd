extends "res://scripts/intro/briar_film.gd"
## A different way into the original leaf, Driftseed and rising Stumpback.
## Blender paths in stump space, grounded against the live woodland terrain.
const MOTION: Animation = preload("res://assets/placeholder/anims/first_voyage/woodland.tres")
const Faces := preload("res://scripts/first_voyage/balcony_faces.gd")
const WAKE: Animation = preload("res://assets/placeholder/anims/first_voyage/awakening.tres")
const Litter = preload("res://scripts/first_voyage/stump_litter.gd")
# The shared strike starts at 7.29 on the original scene clock.
const STRIKE := 7.29
const WAKE_CUES: Dictionary[float, StringName] = {4.15: &"flutter", 6.05: &"flutter", 7.38: &"roots",
			11.33: &"eyes", 13.26: &"roots", 13.48: &"flutter"}
const GRIPS: PackedScene = preload("res://assets/placeholder/anims/first_voyage/leaf_grip.glb")
var _grips: Node3D
var _litter: Litter
var _elapsed := 0.0
var _net: Vector3
var _at_edge := false
var _hero_face := Faces.Twin.new()
var _twin_face := Faces.Twin.new()
var _clock := 0.0


func begin(enemy: Stumpback, player: Player3D, twin: Crewmate, world: Node3D,
		talk: Conversation, net: Vector3, litter: Litter) -> void:
	_litter = litter
	enemy.rig.eye_inset = .035
	stage_turn = deg_to_rad(54.0)
	close_reverse = true
	_net = net
	enemy.rotation.y = PI + stage_turn
	twin.head.hush()
	twin.head.bubble.shown = 0.0
	stage(enemy, player, twin, twin.get_node(^"Model/Character") as CharacterModel,
			world.get_node(^"ShrineWood") as Node3D, world.get_node(^"Island/Terrain") as Terrain3D, talk)
	_grips = GRIPS.instantiate() as Node3D
	_seed._leaf.add_child(_grips)
	_grips.hide()
	_hero_face.bind(_hero)
	_twin_face.bind(_clem)
	enemy.impact.connect(impact)


# Use the same sightline during the pullback and on a skipped reveal.
func _stand(x: float, z: float) -> void:
	super(x, z)
	_player.camera_rig.pitch = deg_to_rad(-9.0)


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
	_enemy.show()
	_seed.hide()
	_enemy.rig.pose(0, 0, 0, 0, 0, 1, 0)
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
	var eye := MOTION.position_track_interpolate(2, t)
	var aim := MOTION.position_track_interpolate(3, t)
	_shot(eye, aim, lerpf(45, 38, smoothstep(.3, 4, t)))
	_focus(eye.distance_to(aim), 2.6, .034)


# Driftseed wants a quiet place to land. Both toes settle on the crown
# before the roots stir. Hold the leaf over its eyes until takeoff.
func _wake(t: float, delta: float) -> void:
	var rig := _enemy.rig
	var move := WAKE.position_track_interpolate(0, t)
	rig.position.y = move.y
	rig.rotation.z = move.x
	rig.pose(maxf(0, t - 7), smoothstep(16.1, 18, t), 0, 0, 0, move.z, smoothstep(11.3, 11.98, t))
	_litter.awaken(t)
	if t < 4:
		_approach(t, delta)
		return
	if t - delta < 4:
		_release_cast()
		_player.hide()
		_twin.hide()
		_twin.global_position = _floor(.16, -1.02)
		_twin.face_towards(_centre)
		_twin.snap_turn()
		_twin.reset_physics_interpolation()
		_stand(1.03, -2.24)
		_woods.silence = 1
		_canopy.max_db = _wind_db - 6
	var bark := rig.to_global(rig.crown)
	var crown := _unround(bark - _centre)
	var flight := 1.0 - smoothstep(4, 5.18, t)
	var escape := smoothstep(13.32, 14.68, t)
	_seed.global_position = bark + _round(Vector3(.46 * flight - 2.4 * escape,
			.38 * flight + .86 * sin(escape * PI * .76), .08 * flight - .28 * escape))
	_seed.rotation.y = PI + stage_turn + escape * 1.4
	_seed.shelter_behind_leaf(t - 5.1, smoothstep(9.42, 10.2, t),
			flight + smoothstep(13.03, 13.48, t), bark, stage_turn)
	# The fingers close over the rim as the leaf reaches the face.
	var close := smoothstep(9.86, 10.06, t)
	var rim := Vector3(0, .024, -.101)
	_grips.rotation.x = -1.38 * (1.0 - close)
	_grips.position = rim - _grips.basis * rim + Vector3(0, -.046, -.034) * (1.0 - close)
	_grips.visible = close > 0
	_seed.visible = t < 14.68
	for cue: float in WAKE_CUES:
		if t - delta < cue and t >= cue:
			rig.sound(WAKE_CUES[cue])
	if t < 7:
		var settle := smoothstep(4, 6.45, t)
		var aim := crown + Vector3(.12 * flight, .18 + .22 * flight, 0)
		var eye := crown + Vector3(.42, .39, -1.45 + .39 * settle)
		_shot(eye, aim, 35)
		_focus(eye.distance_to(aim), .29, .105)
	elif t < 9:
		var root := _unround(_litter.sprout - _centre)
		var aim := root + Vector3.UP * .1
		var eye := root + Vector3(.34, .18, -.61 + .09 * smoothstep(7, 9, t))
		_shot(eye, aim, 34)
		_focus(eye.distance_to(aim), .14, .12)
	elif t < 13:
		var reveal := smoothstep(9.94, 11.47, t)
		var aim := crown + Vector3(.09, .16 - .34 * reveal, -.09)
		var eye := crown + Vector3(.27, .31 - .51 * reveal, -1.36 - .67 * reveal)
		_shot(eye, aim, lerpf(35, 43, reveal))
		_focus(eye.distance_to(aim), .53, .095)
	elif t < 16:
		var rise := 1.0 - move.z
		_shot(Vector3(1.13, .31, -2.27 - .53 * rise), Vector3(0, .54 + .34 * rise, 0), 44)
		_focus(2.64, 1.0, .045)
	else:
		_twin.show()
		_player.show()
		_lens.dof_blur_amount = 0
		_strike_frame()
		if t >= 17.1:
			_clem.shown_clip = &"React_Flinch"
			_clem.shown_at = (t - 17.1) * .58
		if t - delta < 16.55 and t >= 16.55:
			_say(&"startled")


# Include the second twin beyond Clem until the reaction close-up.
func _strike_frame() -> void:
	_shot(Vector3(3.62, 1.29, -1.89), Vector3(.2, .8, -1.12), 42)


func opening(delta: float) -> bool:
	var done := false
	if _elapsed < WAKE.length:
		if not _reading():
			_elapsed = minf(WAKE.length, _elapsed + delta)
			time = STRIKE - (WAKE.length - _elapsed)
			_wake(_elapsed, delta)
	else:
		done = super(delta)
		if time < CONTACT - .1:
			_clem.shown_at = .522 + (time - STRIKE) * .18
			# Cut closer on impact so the player cannot mask Clem’s landing.
			_player.show()
			_strike_frame()
	_clock += delta
	var warm := Faces._beat(time, -10.7, -9.9, -8.2, -7.0)
	var alarm := Faces._beat(time, 5.25, 5.8, 7.45, 7.7)
	var flinch := Faces._beat(time, 7.31, 7.49, 8.48, 9.7)
	var guard := smoothstep(5.6, 7.9, time)
	var blink := Faces._blink(fmod(_clock, 4.21), [2.02])
	_twin_face.eyes(maxf(blink, flinch), 0, alarm, .43 * warm)
	_twin_face.brows(.52 * warm + .81 * alarm, 0, .3 * flinch)
	_twin_face.mouth(_clock, _talk.is_typing(), warm, .26 * flinch, 0)
	_hero_face.eyes(Faces._blink(fmod(_clock, 3.87), [1.4]), guard * .57, .65 * alarm, .24 * warm)
	_hero_face.brows(.25 * warm + .45 * alarm, .58 * guard, 0)
	_hero_face.mouth(_clock, false, .43 * warm, .38 * guard, 0)
	return done


func _fall(seconds: float) -> void:
	# Cut to the player's reaction before moving Clem clear of the duel.
	if time >= 9.68:
		_watch_from_edge()
		return
	var point := MOTION.position_track_interpolate(5, seconds)
	_twin.global_position = _floor(point.x, point.z)
	_clem.position.y = _standing_height + point.y
	_clem.shown_clip = &"LayToIdle"
	_clem.shown_at = 1.5 * (1.0 - smoothstep(0.0, .64, seconds)) + .44 * smoothstep(.86, 1.65, seconds)


func hand_over(thrown: bool = true) -> void:
	_enemy.rig.eye_inset = 0
	_enemy.rig.rotation.z = 0
	_enemy.rig.position = Vector3.ZERO
	super(thrown)
	_hero_face.release()
	_twin_face.release()
	_watch_from_edge()
	if not resuming_duel:
		_player.camera_rig.reframe()
	_player.camera_rig.camera.make_current()


func _watch_from_edge() -> void:
	# Re-entering a live duel has no cut to cover a change of position.
	if resuming_duel or _at_edge:
		return
	_at_edge = true
	var mark := Vector3(-29.4, _centre.y, 89.95)
	mark.y = GroundSnap.height_or_sea(_terrain, mark.x, mark.z)
	_twin.global_position = mark
	_twin.face_towards(_centre)
	_twin.snap_turn()
	_clem.position.y = _standing_height
	_clem.shown_clip = &""
	_twin.reset_physics_interpolation()


# Share the original impact and dissolve, then cut to the woodland doubles.
func afterwards(delta: float) -> bool:
	super(minf(delta, 1.995 - time))
	return time >= 1.99


func clear() -> void:
	_hero_face.release()
	_twin_face.release()
	super()
	_enemy.rig.position = Vector3.ZERO
	if _camera.current:
		_player.camera_rig.reframe()
		_player.camera_rig.camera.make_current()
