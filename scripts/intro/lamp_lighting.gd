extends Node3D
## Clem lighting the lamp on your belt at the woodland gate (#995). It never leaves your
## belt: you turn that side to them and they reach to its wick, seen close. Both of you
## move only as clips already made for you do. Free it to give Clem back their own.

## Clem's reach, and how far into it their hand is out furthest.
const REACH: StringName = &"Dip_Pot"
const HAND_OUT_SECONDS: float = 1.2
## Where the hand is then, from Clem's feet, in their model's own space (forward is -Z).
const HAND: Vector3 = Vector3(0.07, 0.81, -0.41)
## How far short of the middle of the lamp the hand stops: at its glass, not in it.
const SHORT: float = 0.08
## Which way you stand to Clem, from straight ahead round to your lamp side, so your own
## arm is out of the way of theirs.
const TURNED: float = 50.0

var _keeper: Crewmate
var _camera: Camera3D
var _rig: CameraRig


func begin(player: Player3D, keeper: Crewmate) -> void:
	_keeper = keeper
	var belt: BeltLamp = player.get_tree().get_first_node_in_group(BeltLamp.GROUP) as BeltLamp
	if belt == null:
		return
	# Clem stays where they wait, on the path; you step up to them.
	var turn_to_clem: float = deg_to_rad(TURNED)
	var model: Node3D = player.get_node(^"Model") as Node3D
	var at_hip: Vector3 = model.global_basis.inverse() \
			* (belt.global_position - player.global_position)
	var wanted: Vector3 = (player.global_position - keeper.global_position).slide(Vector3.UP) \
			.normalized()
	# The bank slopes, and the hand and the lamp only meet on level ground: of the ways
	# round Clem, the most level, and then the nearest to where you came from.
	var along: Vector3 = wanted
	var turn: float = 0.0
	var stand: Vector3 = player.global_position
	var lamp: Vector3 = Vector3.ZERO
	var best: float = INF
	for i: int in 24:
		var way: Vector3 = wanted.rotated(Vector3.UP, TAU * i / 24.0)
		var reach_to: Vector3 = keeper.global_position \
				+ Basis.looking_at(way) * Vector3(HAND.x, HAND.y, HAND.z - SHORT)
		var yaw: float = Vector3.FORWARD.rotated(Vector3.UP, turn_to_clem) \
				.signed_angle_to(-way, Vector3.UP)
		var offset: Vector3 = Basis(Vector3.UP, yaw) * Vector3(at_hip.x, 0.0, at_hip.z)
		var spot: Vector3 = Vector3(reach_to.x - offset.x, keeper.global_position.y,
				reach_to.z - offset.z)
		var floor_at: float = _ground(player, spot)
		var score: float = absf(floor_at - keeper.global_position.y) * 20.0 \
				+ absf(wanted.angle_to(way))
		if score < best:
			best = score
			along = way
			turn = yaw
			stand = Vector3(spot.x, floor_at + 0.02, spot.z)
			lamp = reach_to
	player.global_position = stand
	player.reset_motion()
	player.reset_physics_interpolation()
	player.face_towards(stand + Basis(Vector3.UP, turn) * Vector3.FORWARD)
	keeper.face_towards(keeper.global_position + along)
	keeper.snap_turn()
	_reach()
	_look(player, lamp, Basis(Vector3.UP, turn) * Vector3.FORWARD)


func _exit_tree() -> void:
	if is_instance_valid(_keeper):
		(_keeper.get_node(^"Animator") as CrewAnimator).release_pose()
	if is_instance_valid(_rig) and is_instance_valid(_camera):
		_rig.release_shot(true)


# The height of the ground under a spot, or far below if there is none.
func _ground(player: Player3D, at: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, player.collision_mask,
			[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return at.y - 100.0
	var ground: Vector3 = hit["position"]
	return ground.y


# The reach, stopped with the hand at the lamp until the talk is over.
func _reach() -> void:
	var character: CharacterModel = _keeper.get_node(^"Model/Character") as CharacterModel
	# Through their animator, or the talk starting would take the clip off them.
	if not (_keeper.get_node(^"Animator") as CrewAnimator).direct(REACH, &"hold"):
		return
	var players: Array[Node] = character.find_children("*", "AnimationPlayer", true, false)
	get_tree().create_timer(HAND_OUT_SECONDS, false, true).timeout.connect(func() -> void:
		if is_inside_tree():
			for found: Node in players:
				(found as AnimationPlayer).pause())


# Close on the lamp and the hand, from in front of you: from your side their back or your
# own arm is in the way. Aimed a little low, so the lamp sits clear above the dialogue.
func _look(player: Player3D, lamp: Vector3, facing: Vector3) -> void:
	_rig = player.camera_rig
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	# A touch off your lamp side, which is Clem's.
	var from: Vector3 = (facing + facing.cross(Vector3.UP) * 0.15).normalized()
	var eye: Vector3 = lamp + from * 1.35 + Vector3.UP * 0.7
	_camera.look_at_from_position(eye, lamp + Vector3.DOWN * 0.14, Vector3.UP)
	_rig.hold_shot(_camera, true)
