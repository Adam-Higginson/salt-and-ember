extends "res://scripts/first_voyage/summit_departure.gd"
## Keep the two children together at the rail until Nell interrupts.

const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const OTTER: CharacterParts = preload("res://data/characters/cast/nell_otter.tres")

var _nest: Node3D
var _nell: CharacterModel
var _calling: bool = false


func stage(run: VoyageRun, shot: Camera3D, words: DialogueBox) -> void:
	_run = run
	_camera = shot
	talk.box = words
	add_child(talk)
	dialogue = &"supper_watch"
	_nest = run.world.get_node(^"TwinsDen/CrowsNest") as Node3D
	_stage_nell()
	run.clem.set_present(true)
	run.clem.global_position = _nest.to_global(Vector3(1.04, 0.02, -0.21))
	run.clem.face_towards(run.world.buoy.global_position)
	run.clem.snap_turn()
	run.clem.reset_physics_interpolation()
	run._place(_nest.to_global(Vector3(0.48, 0.04, 0.67)))
	run.player.face_towards(run.hut.lookout_eye())
	run.player.camera_rig.set_process_unhandled_input(false)


# Nell plants her feet on the landing and lifts a hand to catch the twins’ attention.
func _stage_nell() -> void:
	talk.line_said.connect(_speaker_changed)
	talk.set_aside.connect(_back_to_twins.unbind(1))
	if not ResourceLoader.exists(OTTER.whole):
		return
	_nell = CharacterModel.new()
	_nell.name = "NellAtTheOak"
	# Keep the scarf tied for the deep lean. Its loose tails otherwise flip
	# when the shoulders rise against the upward gaze.
	var costume: CharacterParts = OTTER.duplicate() as CharacterParts
	costume.hair_chains = []
	_nell.parts_override = costume
	_nest.add_child(_nell)
	_nell.position = Nest.START - Nest.DECK
	_nell.look_at(_nest.to_global(Vector3.UP * _nell.position.y))
	# A plain parent resolves to its first face, which here would be Nell herself.
	var rail := Marker3D.new()
	_nest.add_child(rail)
	rail.position = Vector3(0.75, 1.2, 0.23)
	_nell.watch = rail
	talk.box.letter_typed.connect(_call_letter)
	_nell.turn_head(1.0)
	_nell.reset_physics_interpolation()


func _call_letter(letter: String) -> void:
	if not _calling:
		return
	var face: ShapeFace = _nell.get_node_or_null(^"Face") as ShapeFace
	if face != null:
		face.speak_letter(letter)


func _speaker_changed(speaker: Person) -> void:
	if speaker == null or speaker.id != &"nell":
		_back_to_twins()
		return
	Audio.play_sound(&"nell_hey")
	if _nell == null or not _nell.direct(&"Call_Out", &"hold", 0.0, 0.45):
		return
	_calling = true
	var eye := Vector3(-1.08, 1.08, 6.14)
	_camera.global_position = _nest.to_global(eye - Nest.DECK)
	_camera.look_at(_nell.global_position + Vector3.UP * 1.19)
	_camera.fov = 28.0
	# Let her finish even when the player advances the banner immediately.
	await get_tree().create_timer(_nell.clip_length(&"Call_Out")).timeout
	if is_instance_valid(_nell):
		_nell.direct(&"Idle", &"loop", 0.0, 0.6)


func _back_to_twins() -> void:
	if _calling:
		_calling = false
		_pull_back(1.0)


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
