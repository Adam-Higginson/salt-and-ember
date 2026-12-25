extends Node3D
## Clem lighting the lamp you already carry, at the woodland gate (#995): you hold it
## out, they reach in to the wick, and it is seen from the side. Not the pose for being
## given something: you have had this since Jo's. Free it to put the lamp back on the belt.

const HAND_LAMP: PackedScene = preload("res://scenes/prototype/props/held_lamp.tscn")
## Where your hand holds the ring, in your model's own space (forward is -Z).
const HELD_AT: Vector3 = Vector3(0.06, 1.08, -0.44)
## The lamp's size in the hand (as on your belt), how far to raise it so its own handle is in your
## fingers, and how far below them its glass is.
const SIZE: float = 0.4
const RAISED: float = 0.25
const GLASS_DROP: float = 0.36
const REACH_SECONDS: float = 0.6

var _arms: Array[CarryArm] = []
var _camera: Camera3D
var _rig: CameraRig


func begin(player: Player3D, keeper: Crewmate) -> void:
	player.face_towards(keeper.global_position)
	keeper.face_towards(player.global_position)
	keeper.snap_turn()
	var mine: CharacterModel = player.get_node(^"Model/Character") as CharacterModel
	var theirs: CharacterModel = keeper.get_node(^"Model/Character") as CharacterModel
	var held: CarryArm = CarryArm.carry(mine, false, HELD_AT, Vector3(-0.3, 0.1, -1.0),
			Vector3(-1.0, -0.2, 0.0), Vector3(0.5, -1.0, 0.2))
	_arms.append(held)
	var closed: HandHold = held.hold()
	if closed != null:
		closed.palm_along = 0.08
		closed.palm_out = 0.03
		closed.curl = Vector3(58, 82, 52)
		closed.thumb = Vector3(22, 26, 30)
	var lamp: Node3D = HAND_LAMP.instantiate() as Node3D
	held.grip.add_child(lamp)
	lamp.scale = Vector3.ONE * SIZE
	lamp.position.y = RAISED
	var facing: Vector3 = (keeper.global_position - player.global_position).slide(Vector3.UP) \
			.normalized()
	var ring: Vector3 = (mine.get_parent() as Node3D).to_global(HELD_AT)
	var glass: Vector3 = ring + Vector3.DOWN * GLASS_DROP
	_reach(theirs, glass + facing * 0.19)
	_look(player, (player.global_position + keeper.global_position) * 0.5, facing, glass)


func _exit_tree() -> void:
	for arm: CarryArm in _arms:
		if is_instance_valid(arm):
			arm.queue_free()
	if is_instance_valid(_rig) and is_instance_valid(_camera):
		_rig.release_shot(true)


# Clem's hand comes up from their side to the glass, a finger to the wick.
func _reach(model: CharacterModel, to: Vector3) -> void:
	var body: Node3D = model.get_parent() as Node3D
	var at: Vector3 = body.to_local(to)
	var arm: CarryArm = CarryArm.carry(model, false, Vector3(0.3, 0.8, -0.1),
			Vector3(-0.2, 0.15, -1.0), Vector3(-0.7, -0.7, 0.0), Vector3(0.6, -1.0, 0.2))
	arm.bob = 0.003
	_arms.append(arm)
	var fingers: HandHold = arm.hold()
	if fingers != null:
		fingers.curl = Vector3(30, 45, 30)
		fingers.thumb = Vector3(10, 20, 15)
	arm.create_tween().tween_property(arm, "rest", at, REACH_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# Both of you and the lamp between, from whichever side has the room.
func _look(player: Player3D, between: Vector3, along: Vector3, glass: Vector3) -> void:
	_rig = player.camera_rig
	_camera = Camera3D.new()
	_camera.fov = 45.0
	add_child(_camera)
	var side: Vector3 = along.cross(Vector3.UP)
	var head: Vector3 = between + Vector3.UP * 1.1
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var eye: Vector3 = head + side * 2.3 + Vector3.UP * 0.55
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, eye)
	query.exclude = [player.get_rid()]
	query.collision_mask &= ~TreePlanter.LENS_LAYER
	if not space.intersect_ray(query).is_empty():
		eye = head - side * 2.3 + Vector3.UP * 0.55
	_camera.look_at_from_position(eye, glass + Vector3.DOWN * 0.05, Vector3.UP)
	_rig.hold_shot(_camera, true)
