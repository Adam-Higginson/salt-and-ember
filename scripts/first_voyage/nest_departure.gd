extends "res://scripts/first_voyage/summit_departure.gd"
## Leave the twins alone at the rail to plan tomorrow’s voyage.

const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const NELL: CharacterParts = preload("res://data/characters/cast/nell.tres")

const CALL := "res://assets/third_party/characters/nell/clips/candidates/011/clip.glb"
const EYE := Vector3(0.5, 1.22, -2.04)

var _at_rail: bool = false
var _walkers: Dictionary[Node3D, CharacterModel] = {}
var _moves: Array[Tween] = []
var _nest: Node3D


func stage(run: VoyageRun, shot: Camera3D, words: DialogueBox) -> void:
	_run = run
	_camera = shot
	talk.box = words
	add_child(talk)
	dialogue = &"supper_watch"
	_nest = run.world.get_node(^"TwinsDen/CrowsNest") as Node3D
	talk.cue.connect(_on_cue)
	talk.set_aside.connect(_stop_walk.unbind(1))
	run.clem.set_present(true)
	run.clem.global_position = _nest.to_global(Vector3(1.04, 0.02, -0.21))
	run.clem.face_towards(run.world.buoy.global_position)
	run.clem.snap_turn()
	run.clem.reset_physics_interpolation()
	run._place(_nest.to_global(Vector3(0.48, 0.04, 0.67)))
	run.player.face_towards(run.hut.lookout_eye())
	run.player.camera_rig.set_process_unhandled_input(false)


## The call happens later, once supper is actually close. Feet are local to parent.
static func make_caller(parent: Node3D, feet: Vector3, target: Node3D) -> CharacterModel:
	if not ResourceLoader.exists(NELL.whole):
		return null
	var nell := CharacterModel.new()
	nell.name = "NellAtTheOak"
	nell.parts_override = NELL
	parent.add_child(nell)
	nell.position = feet
	var eye: Vector3 = target.global_position
	eye.y = nell.global_position.y
	if not eye.is_equal_approx(nell.global_position):
		nell.look_at(eye)
	nell.watch = target
	if ResourceLoader.exists(CALL):
		nell.learn(&"Oak_Call", CALL)
	nell.reset_physics_interpolation()
	return nell


func _on_cue(cue: StringName, _args: PackedStringArray) -> void:
	if dialogue == &"balcony" or cue != &"wait":
		return
	var ticket: int = talk.hold(self)
	if ticket < 0:
		return
	if _at_rail:
		await _turn_back()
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


func _turn_back() -> void:
	_camera.global_position = _nest.to_global(Vector3(-0.08, 1.36, 0.7))
	_camera.look_at(_nest.to_global(Vector3(0.53, 0.92, -1.48)))
	_camera.fov = 44.0
	_run.clem.face_towards(_run.player.global_position)
	_run.player.turn_towards(_run.clem.global_position, 0.54)
	await get_tree().create_timer(0.57).timeout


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


func reveal(found: bool) -> void:
	if dialogue != &"balcony":
		await super(found)
		return
	var balcony := preload("res://scripts/first_voyage/balcony.gd").new()
	_nest.add_child(balcony)
	var player: Player3D = _run.player
	var clem: Crewmate = _run.clem
	# Keep the camera target visible so its interpolated transform stays current.
	var model := player.get_node(^"Model") as Node3D
	model.hide()
	var twin_model := clem.get_node(^"Model") as Node3D
	twin_model.hide()
	# Stage the playable twins under their film doubles so the spring arm
	# has already cleared the mast before the cut back to control.
	_run._place(_nest.to_global(balcony.PLAYER_EXIT + Vector3.UP * 0.04))
	clem.global_position = _nest.to_global(balcony.CLEM_EXIT + Vector3.UP * 0.02)
	player.face_towards(clem.global_position)
	clem.rest()
	clem.face_towards(player.global_position)
	clem.snap_turn()
	clem.reset_physics_interpolation()
	var rig: CameraRig = player.camera_rig
	rig.look_along(_nest.global_basis * Vector3(-1, 0, -0.42))
	rig.pitch = deg_to_rad(-23.0)
	balcony.stage(_camera, talk, Game.look == PlayerLook.Body.GIRL)
	if talk.play(&"stranded_lantern", player, &"balcony"):
		await talk.ended
	player.controls_enabled = false
	balcony.set_process(false)
	# Even an immediate skip needs the rig to see the new position.
	for tick: int in 3:
		await get_tree().process_frame
	balcony.finish()
	model.show()
	twin_model.show()
	clem.reset_physics_interpolation()
	rig.reframe()
	rig.camera.make_current()
	rig.set_process_unhandled_input(true)
	_run.begin_walk()
