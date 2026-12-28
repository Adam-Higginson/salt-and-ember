extends "res://scripts/first_voyage/summit_departure.gd"
## Keep the two children together at the rail until Nell interrupts.

const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const NELL: CharacterParts = preload("res://data/characters/cast/nell.tres")

const CALL := "res://assets/third_party/characters/nell/clips/candidates/009/clip.glb"
const EYE := Vector3(0.5, 1.22, -2.04)

var _near: float
var _at_rail: bool = false
var _performing: bool = false
var _walkers: Dictionary[Node3D, CharacterModel] = {}
var _moves: Array[Tween] = []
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


func _stage_nell() -> void:
	talk.line_said.connect(_speaker_changed)
	talk.cue.connect(_on_cue)
	talk.set_aside.connect(_finish.unbind(1))
	if not ResourceLoader.exists(NELL.whole):
		return
	_nell = CharacterModel.new()
	_nell.name = "NellAtTheOak"
	_nell.parts_override = NELL
	_nest.add_child(_nell)
	_nell.position = Nest.START - Nest.DECK
	var rail := Marker3D.new()
	_nest.add_child(rail)
	rail.position = EYE
	_nell.look_at(Vector3(rail.global_position.x, _nell.global_position.y, rail.global_position.z))
	_nell.watch = rail
	if ResourceLoader.exists(CALL):
		_nell.learn(&"Oak_Call", CALL)
	talk.box.letter_typed.connect(_call_letter)
	_nell.reset_physics_interpolation()


func _call_letter(letter: String) -> void:
	if _calling:
		var face: ShapeFace = _nell.get_node_or_null(^"Face") as ShapeFace
		if face != null:
			face.speak_letter(letter)


func _speaker_changed(speaker: Person) -> void:
	if speaker != null and speaker.id == &"nell" and not _at_rail:
		Audio.play_sound(&"nell_hey")


func _on_cue(cue: StringName, _args: PackedStringArray) -> void:
	if cue != &"wait":
		return
	var ticket: int = talk.hold(self)
	if ticket < 0:
		return
	if _at_rail:
		await _leave(ticket)
	else:
		await _join(ticket)
	talk.release(ticket)


func _walk(actor: Node3D, end: Vector3, duration: float) -> void:
	for child: Node in actor.find_children("*", "Node3D", true, false):
		if child is CharacterModel:
			var body: CharacterModel = child as CharacterModel
			body.turn_head(0.0, 0.25)
			body.direct(&"Walk", &"loop", 0.0, 0.18)
			_walkers[actor] = body
			break
	var move: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	move.tween_property(actor, "global_position", end, duration)
	_moves.append(move)


func _stop_walk() -> void:
	for move: Tween in _moves:
		if move.is_valid():
			move.kill()
	_moves.clear()
	for actor: Node3D in _walkers:
		_walkers[actor].release_pose(0.28)
	_walkers.clear()


func _join(ticket: int) -> void:
	_at_rail = true
	var clem: Crewmate = _run.clem
	var player: Player3D = _run.player
	var first: Vector3 = _nest.to_global(Vector3(0.98, 0.02, -1.47))
	var second: Vector3 = _nest.to_global(Vector3(0.03, 0.04, -1.47))
	_camera.global_position = _nest.to_global(Vector3(-1.86, 1.54, 0.55))
	_camera.look_at(_nest.to_global(Vector3(0.53, 0.9, -0.64)))
	_camera.fov = 56.0
	clem.face_towards(first)
	await get_tree().create_timer(0.34).timeout
	if not talk.is_holding(ticket):
		return
	_walk(clem, first, 1.02)
	player.turn_towards(second, 0.36)
	await get_tree().create_timer(0.26).timeout
	if not talk.is_holding(ticket):
		return
	_walk(player, second, 1.42)
	await get_tree().create_timer(0.76).timeout
	if not talk.is_holding(ticket):
		return
	if _walkers.has(clem):
		_walkers[clem].release_pose(0.25)
		_walkers.erase(clem)
	var landing: Vector3 = _nest.to_global(Nest.START - Nest.DECK)
	clem.face_towards(landing)
	await get_tree().create_timer(0.66).timeout
	if not talk.is_holding(ticket):
		return
	_stop_walk()
	player.turn_towards(landing, 0.31)
	if _nell == null:
		return
	_calling = true
	_near = _camera.near
	# Look through the overhanging fork for this reverse only.
	_camera.global_position = _nest.to_global(EYE)
	_camera.look_at(_nell.global_position + Vector3.UP * 0.98)
	_camera.near = 8.3
	_camera.fov = 11.0
	if _nell.direct(&"Oak_Call", &"hold", 0.0, 0.16):
		_perform()
		await get_tree().create_timer(0.91).timeout
	else:
		_nell.turn_head(1.0, 0.32)


func _perform() -> void:
	_performing = true
	await get_tree().create_timer(_nell.clip_length(&"Oak_Call") - 0.78).timeout
	if _calling:
		_nell.turn_head(1.0, 0.74)
	await get_tree().create_timer(0.78).timeout
	if _calling:
		_nell.direct(&"Idle", &"loop", 0.0, 0.3)
	_performing = false


func _leave(ticket: int) -> void:
	while _performing and talk.is_holding(ticket):
		await get_tree().process_frame
	if not talk.is_holding(ticket):
		return
	if _calling:
		# Her eyes lead the turn home. Cut to the children before she steps off.
		var path := Marker3D.new()
		_nest.add_child(path)
		path.position = _nell.position + Vector3(3.0, 0.8, -1.4)
		_nell.watch = path
		_nell.turn_head(1.0, 0.56)
		await get_tree().create_timer(0.65).timeout
		if not talk.is_holding(ticket):
			return
		_finish()
	_camera.global_position = _nest.to_global(Vector3(-0.08, 1.36, 0.7))
	_camera.look_at(_nest.to_global(Vector3(0.53, 0.92, -1.48)))
	_camera.fov = 44.0
	_run.clem.face_towards(_run.player.global_position)
	_run.player.turn_towards(_run.clem.global_position, 0.54)
	await get_tree().create_timer(0.57).timeout


func _finish() -> void:
	_stop_walk()
	if _calling:
		_camera.near = _near
		_calling = false
	if _nell != null:
		_nell.hide()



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
