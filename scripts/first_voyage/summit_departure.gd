extends Node
## Keep the player at the eyepiece until the sibling conversation is over.

const VoyageRun = preload("res://scripts/first_voyage/island.gd")

var dialogue: StringName = &"summit_boat"
var talk: Conversation = Conversation.new()
var _run: VoyageRun
var _camera: Camera3D
var _origin: Vector3


func stage(run: VoyageRun, shot: Camera3D, words: DialogueBox) -> void:
	_run = run
	_camera = shot
	talk.box = words
	add_child(talk)
	var lookout: Node3D = run.world.get_node(^"SummitLookout") as Node3D
	_origin = lookout.global_position
	run.clem.set_present(true)
	run.clem.global_position = _origin + Vector3(-1.24, 0.08, 0.18)
	run.clem.face_towards(run.world.buoy.global_position)
	run.clem.snap_turn()
	run.clem.reset_physics_interpolation()
	run.player.global_position = _origin + Vector3(0.36, 0.18, 1.18)
	run.player.face_towards(_origin)
	run.player.reset_motion()
	run.player.reset_physics_interpolation()
	run.player.camera_rig.set_process_unhandled_input(false)
	run.player.camera_rig.look_along(Vector3(-1, 0, -0.05))


func reveal(found: bool) -> void:
	var player: Player3D = _run.player
	var clem: Crewmate = _run.clem
	_pull_back(0.0)
	var move: Tween = create_tween()
	move.tween_method(_pull_back, 0.0, 1.0, 2.35).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(1.35).timeout
	clem.face_towards(player.global_position)
	player.turn_towards(clem.global_position, 0.65)
	await move.finished
	var section: StringName = &"start" if found else &"horizon"
	if talk.preview(DialogueLibrary.find(dialogue), player, clem, section,
			DialogueState.new()):
		await talk.set_aside
	player.controls_enabled = false
	clem.rest()
	await _hand_back()


func _hand_back() -> void:
	var player: Player3D = _run.player
	var clem: Crewmate = _run.clem
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	var bend: Vector3 = _origin + Vector3(-6.2, 0, -0.5)
	walker.walk_to_point(bend)
	player.turn_towards(bend, 0.7)
	# Let the player see the crossing and the garden together before
	# handing the camera back at the top of the switchback.
	var eye: Vector3 = _origin + Vector3(-4.2, 4.8, -1.3)
	var over: Transform3D = Transform3D(Basis.IDENTITY, eye).looking_at(
			Vector3(-18.0, 26.5, 51.8))
	var settle: Tween = create_tween()
	settle.tween_property(_camera, "global_transform", over, 1.48).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	settle.parallel().tween_property(_camera, "fov", 55.0, 1.42)
	await settle.finished
	await get_tree().create_timer(1.02).timeout
	var rig: CameraRig = player.camera_rig
	# Leave the two silhouettes separate on the falling path.
	rig.look_along(Vector3(-1.0, 0.0, -0.06))
	rig.pitch = deg_to_rad(-29.0)
	rig.hold_shot(_camera, true)
	rig.reframe()
	rig.camera.make_current()
	var blend: float = rig.blend_seconds
	rig.blend_seconds = 1.21
	rig.release_shot()
	await get_tree().create_timer(1.28).timeout
	rig.blend_seconds = blend
	rig.set_process_unhandled_input(true)
	_run.begin_walk()


func _pull_back(t: float) -> void:
	var eye: Vector3 = Vector3(0.36, 1.38, 1.01)
	var over: Vector3 = Vector3(-0.85, 1.62, 2.1)
	var wide: Vector3 = Vector3(-2.15, 1.51, 3.04)
	var at: Vector3 = eye.lerp(over, t).lerp(over.lerp(wide, t), t)
	var gaze: Vector3 = Vector3(0, 1.36, 0).lerp(Vector3(-0.46, 1.02, 0.65), t)
	_camera.global_position = _origin + at
	_camera.look_at(_origin + gaze)
	_camera.fov = lerpf(43.0, 40.0, t)
