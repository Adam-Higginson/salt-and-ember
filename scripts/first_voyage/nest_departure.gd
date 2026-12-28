extends "res://scripts/first_voyage/summit_departure.gd"
## Keep the two children together at the rail until Nell interrupts.

var _nest: Node3D


func stage(run: VoyageRun, shot: Camera3D, words: DialogueBox) -> void:
	_run = run
	_camera = shot
	talk.box = words
	add_child(talk)
	dialogue = &"supper_watch"
	_nest = run.world.get_node(^"TwinsDen/CrowsNest") as Node3D
	run.clem.set_present(true)
	run.clem.global_position = _nest.to_global(Vector3(1.04, 0.02, -0.21))
	run.clem.face_towards(run.world.buoy.global_position)
	run.clem.snap_turn()
	run.clem.reset_physics_interpolation()
	run._place(_nest.to_global(Vector3(0.48, 0.04, 0.67)))
	run.player.face_towards(run.hut.lookout_eye())
	run.player.camera_rig.set_process_unhandled_input(false)


func _pull_back(t: float) -> void:
	var eye := Vector3(-1.42, 1.52, -0.38).lerp(Vector3(-1.78, 1.54, -1.4), t)
	var gaze := Vector3(0.7, 1.06, 0.21).lerp(Vector3(0.74, 0.93, 0.22), t)
	_camera.global_position = _nest.to_global(eye)
	_camera.look_at(_nest.to_global(gaze))
	_camera.fov = lerpf(49.0, 52.0, t)


func _hand_back() -> void:
	await get_tree().create_timer(0.65).timeout
	# The stairs are on the reverse angle. A straight blend crosses both faces.
	var rig: CameraRig = _run.player.camera_rig
	rig.look_along(_nest.global_basis * Vector3(-1, 0, -1.05))
	rig.pitch = deg_to_rad(-29.0)
	rig.reframe()
	rig.camera.make_current()
	rig.set_process_unhandled_input(true)
	_run.begin_walk()
