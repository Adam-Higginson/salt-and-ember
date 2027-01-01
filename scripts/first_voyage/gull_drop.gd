extends Node3D
## The lost herring. The first twelve seconds own the lens only. The last
## eight play around the player, with Rockclaw back in its normal AI.
const Wreck := preload("res://scripts/first_voyage/bay_wreck.gd")
const MOTION: Animation = preload("res://assets/placeholder/anims/first_voyage/gull_drop.tres")
const CALL := preload("res://assets/audio/sea/gull_1.wav")
const PROTEST := preload("res://assets/audio/sea/gull_3.wav")
const HANDOFF := 12.0
const PERCH := Vector3(-3, 8, 1.03)
signal released

var time := 0.0
var filming := true
var _wreck: Wreck
var _bird := Gull.new()
var _fish := Node3D.new()
var _eye := Camera3D.new()
var _focus := CameraAttributesPractical.new()
var _hero: Player3D
var _control: int
var _pulling_back := false
var _return_yaw: float
var _rock: Vector3
var _call := AudioStreamPlayer.new()


func begin(wreck: Wreck, hero: Player3D) -> void:
	_wreck = wreck
	var sand := wreck._strand
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			sand + Vector3.UP * .25, sand - Vector3.UP * .35, 1, [wreck.guard.get_rid()]))
	if not hit.is_empty():
		wreck._strand = hit.position
	_hero = hero
	_control = hero.take_controls()
	hero.camera_rig.set_process_unhandled_input(false)
	hero.face_towards(wreck._strand)
	global_transform = Transform3D(Basis(Vector3.UP, BayFrame.FACING + PI), wreck._strand)
	_rock = to_local(BayFrame.point(PERCH.x, PERCH.y, PERCH.z))
	add_child(_bird)
	add_child(_fish)
	var herring := Smell.show_food(ItemInstance.new(NetFishing.HERRING))
	herring.scale *= .54
	_fish.add_child(herring)
	add_child(_call)
	add_child(_eye)
	_eye.near = .035
	_eye.attributes = _focus
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.make_current()
	_wreck.guard.drop_time = 0.0
	_wreck.guard.drop_point = global_position
	advance(0.0)


func _cry(sound: AudioStream, volume: float) -> void:
	_call.stream = sound
	_call.volume_db = volume
	_call.play()


func _pose(delta: float) -> void:
	var at := MOTION.position_track_interpolate(0, time)
	var approach := 1.0 - smoothstep(0.0, 2.95, time)
	var feet := to_local(_hero.global_position)
	var offset := Vector3(feet.x - 2.4, 0, maxf(feet.z - 10.75, -1.5)) * approach
	at += offset
	var landing := smoothstep(12.0, 14.0, time) * (1.0 - smoothstep(16.7, 18.5, time))
	at += (_rock - Vector3(-1.67, 1, 5.3)) * landing
	var attitude := Basis(MOTION.rotation_track_interpolate(1, time))
	_bird.transform = Transform3D(attitude * Basis(Vector3.UP, PI), at)
	var art := _bird._art
	if art:
		art.position = Vector3.ZERO
		var clip := &"Glide"
		if time < .75 or (time > 6.0 and time < 7.5) or time > 17.45:
			clip = &"Beat"
		elif time >= 16.35:
			clip = &"Launch"
		elif time >= 14.66:
			clip = &"Watch"
		elif time >= 14.0:
			clip = &"Settle"
		elif time >= 13.35:
			clip = &"Flare"
		art._play(clip, delta, smoothstep(13.35, 14.0, time), 0)
	if filming:
		_fish.transform = Transform3D(Basis(MOTION.rotation_track_interpolate(3, time)),
				MOTION.position_track_interpolate(2, time) + offset)
		_fish.position.y -= .047 * smoothstep(5.3, 6.0, time)


func _shot() -> void:
	var bird := _bird.position + Vector3.UP * .25
	var fish := _fish.position if filming else Vector3.ZERO
	var crab := to_local(_wreck.guard.global_position) + Vector3.UP * .64
	var feet := to_local(_hero.global_position)
	var aim: Vector3
	var eye: Vector3
	var focus: Vector3
	if time < 3.0:
		var pan := smoothstep(.0, 2.6, time)
		eye = feet + Vector3(-1.25, 2.0 + .05 * pan, 1.6 + 1.7 * pan)
		eye.z = maxf(eye.z, bird.z + 2.7)
		eye.x = lerpf(bird.x - 1.6, eye.x, pan)
		aim = bird - Vector3.UP * (1.0 - pan) * 1.08
		focus = bird
		_eye.fov = 55.0 - 26.0 * pan
	elif time < 6.0:
		var follow := smoothstep(5.22, 6.0, time)
		eye = bird + Vector3(1.57, .32, -.98)
		aim = bird.lerp(fish, .21 + follow * .79)
		eye.y -= follow * 1.42
		focus = aim
		_eye.fov = 31.0 + 6.0 * follow
	else:
		var pull := smoothstep(8.65, 9.9, time)
		var sight := to_local(_wreck.guard._post).slide(Vector3.UP).normalized()
		var side := sight.cross(Vector3.UP)
		eye = -sight * (1.36 + .55 * pull) + side * (.44 + .08 * pull) + Vector3.UP * .29
		aim = Vector3(.05, .19, -.08).lerp(crab - Vector3.UP * .08, pull * .86)
		focus = fish.lerp(crab, pull)
		_eye.fov = 30.0 + pull * 6.0
		var rise := smoothstep(10.7, 12.7, time)
		eye = eye.lerp(Vector3(-1.24, 1.92, 2.25), rise)
		aim = aim.lerp(crab, rise)
	_eye.position = eye
	_eye.look_at(to_global(aim))
	var depth := maxf(.3, (focus - eye).dot((aim - eye).normalized()))
	_focus.dof_blur_far_enabled = true
	_focus.dof_blur_near_enabled = true
	_focus.dof_blur_amount = .075 if time < 3. else .23
	_focus.dof_blur_far_distance = depth + .36
	_focus.dof_blur_far_transition = 2.2
	_focus.dof_blur_near_distance = maxf(.1, depth - .33)
	_focus.dof_blur_near_transition = 1.1


func advance(delta: float) -> void:
	var before := time
	time = minf(time + delta, MOTION.length)
	_pose(delta)
	if before < .55 and time >= .55:
		_cry(CALL, -10)
	if before < 14.8 and time >= 14.8:
		_cry(PROTEST, -8)
	if filming:
		_wreck.guard.drop_time = time
		if before < 6.0 and time >= 6.0:
			_wreck._splash(global_position, 0)
		if before < 7.29 and time >= 7.29:
			_wreck._splash(global_position, 1)
		if time >= HANDOFF:
			release()
		else:
			_shot()
	if _pulling_back:
		var rig := _hero.camera_rig
		var u := smoothstep(12.75, 14.6, time)
		if not _eye.current:
			_pulling_back = false
		elif not _hero.controls_enabled:
			rig.camera.make_current()
			_pulling_back = false
		elif u >= 1.0 or _hero.get_real_velocity().slide(Vector3.UP).length() > .1 \
				or absf(rig.pitch - deg_to_rad(-16)) > .01 or absf(rig.rotation.y - _return_yaw) > .01:
			rig.camera.make_current()
			_pulling_back = false
		else:
			_shot()
			_eye.global_transform = _eye.global_transform.interpolate_with(rig.camera.global_transform, u)
			_eye.global_position.y += 1.35 * sin(u * PI)
			_eye.fov = lerpf(_eye.fov, rig.camera.fov, u)
			_focus.dof_blur_amount *= 1.0 - u
	if time >= MOTION.length:
		queue_free()


func release() -> void:
	if not filming:
		return
	_pulling_back = time >= HANDOFF
	time = HANDOFF
	_pose(0.0)
	filming = false
	_wreck.guard.drop_time = -1.0
	_fish.reparent(_wreck)
	_wreck.offer_sample(_fish)
	var rig := _hero.camera_rig
	rig.look_along((global_position - _hero.global_position).slide(Vector3.UP).rotated(Vector3.UP, -.18))
	rig.pitch = deg_to_rad(-16)
	rig.reframe()
	_return_yaw = rig.rotation.y
	if not _pulling_back:
		rig.camera.make_current()
	rig.set_process_unhandled_input(true)
	_hero.give_back_controls(_control)
	released.emit()
