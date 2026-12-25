extends Node3D
## Clem lighting the lamp on your belt at the woodland gate (#995). It never leaves your
## belt: you hold your arm back from it, they kneel and reach to its wick, and the flame
## takes. The moves are made by hand (tools/anim/story_clips.py). Call [method finish]
## when the talk is over, and it frees itself once the lit lamp has been seen and they
## have stood up.

## Where Clem's clip puts its glass, from their feet, in their model's space.
const LAMP: Vector3 = Vector3(0.06, 0.0, -0.31)
## When their fingers have the wick, and when the flame takes.
const CUT_IN_AT: float = 0.75
const FLAME_AT: float = 1.35
const CUT_OUT_AT: float = 2.7
## How far apart you have to be before you and they can bump into each other again.
const CLEAR: float = 0.85
## The middle of the gate, in the space of the gate this is a child of.
const GATE_AT: Vector3 = Vector3(1.25, 0.6, 0.0)
## The least of it that is shown however fast the talk goes, and how long the lit lamp is
## looked at afterwards.
const LEAST_SECONDS: float = 3.0
const LINGER_SECONDS: float = 0.4
const HAIR_STILL: float = 0.25
## When Clem looks up from the lamp to your face, as they say it's lit.
const LOOK_UP_AT: float = 1.6
const WIDE_EYE: Vector3 = Vector3(-0.3, 1.2, -2.3)
const WIDE_AT: Vector3 = Vector3(-0.27, 0.74, 0.0)
const CLOSE_EYE: Vector3 = Vector3(-0.4, 1.1, -0.52)
const CLOSE_AT: Vector3 = Vector3(-0.2, 0.62, -0.02)

var _keeper: Crewmate
var _player: Player3D
var _belt: BeltLamp
var _camera: Camera3D
var _rig: CameraRig
var _you: Transform3D
## The way they are turned to reach your lamp.
var _turned: float = 0.0
## Stands where their eyes are wanted: your lamp.
var _gaze: Marker3D
## Stands on their head, for your eyes. The talk lets go of anybody watching a person as it
## ends, and your head would snap back to the camera.
var _eyes: Marker3D
var _elapsed: float = 0.0
var _given_back: bool = false
var _hud: Hud3D = null
var _rising: bool = false


func begin(player: Player3D, keeper: Crewmate) -> void:
	_keeper = keeper
	_player = player
	_belt = player.get_tree().get_first_node_in_group(BeltLamp.GROUP) as BeltLamp
	if _belt == null:
		set_physics_process(false)
		return
	# Closer than your two bodies would let you stand.
	player.add_collision_exception_with(keeper)
	_stand()
	_belt.show_wick(false)
	_body(player.get_node(^"Model/Character")).direct(&"story/Lamp_Show", &"hold")
	(keeper.get_node(^"Animator") as CrewAnimator).direct(&"story/Lamp_Light", &"hold")
	# The talk that is starting would turn their head to whoever speaks, unless they
	# are already looking at something: the lamp, with the clip moving the head.
	_gaze = Marker3D.new()
	add_child(_gaze)
	_gaze.global_position = _belt.glass_at()
	var theirs: CharacterModel = _body(keeper.get_node(^"Model/Character"))
	theirs.watch = _gaze
	theirs.turn_head(0.0, 0.3)
	_eyes = Marker3D.new()
	add_child(_eyes)
	_eyes.global_position = FacePerformer.look_point(theirs)
	var mine: CharacterModel = _body(player.get_node(^"Model/Character"))
	mine.watch = _eyes
	mine.turn_head(0.9, 0.5)
	_rig = player.camera_rig
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	_look(WIDE_EYE, WIDE_AT)
	_rig.hold_shot(_camera, true)
	# On this very frame, or you are seen to jump to their side before the cut.
	_rig.reframe()


## Waits until the lamp has been seen lit, then gives everything back, and stays on
## until you have stepped apart.
func finish() -> void:
	if _belt != null:
		# The conversation has just turned them back the way they stood.
		_keeper.facing = _turned
		_player.controls_enabled = false
		# No prompts or toolbar while you can't act on them.
		_hud = get_tree().get_first_node_in_group(Hud3D.GROUP) as Hud3D
		if _hud != null and _hud.visible:
			_hud.hide()
		else:
			_hud = null
		# The conversation lets the camera go as it ends: take it back.
		await get_tree().process_frame
		if _given_back:
			return
		_rig.hold_shot(_camera, true)
		var left: float = maxf(LEAST_SECONDS - _elapsed, 0.0) + LINGER_SECONDS
		await get_tree().create_timer(left, false, true).timeout
		if _given_back:
			return
		# They stand before anything is handed back.
		_rising = true
		_look(WIDE_EYE, WIDE_AT)
		(_keeper.get_node(^"Animator") as CrewAnimator).direct(&"story/Lamp_Rise", &"hold")
		var rise: float = _body(_keeper.get_node(^"Model/Character")) \
				.clip_length(&"story/Lamp_Rise")
		await get_tree().create_timer(rise, false, true).timeout
		if _given_back:
			return
		# So that you see the gate they are about to unlock.
		var gate: Node3D = get_parent() as Node3D
		_rig.look_along(gate.to_global(GATE_AT) - _player.global_position)
		_give_back()
	_step_apart()


## Gives everything back at once and goes: a voyage being loaded waits for nothing.
func drop() -> void:
	if _belt != null:
		_give_back()
		# Now, not as this leaves the tree: a second try may have begun by then, and
		# needs the exception it makes.
		if is_instance_valid(_player) and is_instance_valid(_keeper):
			_player.remove_collision_exception_with(_keeper)
		_belt = null
	queue_free()


# Frees itself once you can bump into each other again without being shoved. Nothing
# waits for this: the gate opens first.
func _step_apart() -> void:
	while _belt != null and is_instance_valid(_keeper) and _keeper.visible \
			and is_instance_valid(_player) \
			and _player.global_position.distance_to(_keeper.global_position) < CLEAR:
		await get_tree().physics_frame
	queue_free()


func _physics_process(delta: float) -> void:
	var before: float = _elapsed
	_elapsed += delta
	# Both have just been put somewhere and posed: hold their hair till the bodies are there.
	if _elapsed < HAIR_STILL:
		_body(_player.get_node(^"Model/Character")).settle_hair()
		_body(_keeper.get_node(^"Model/Character")).settle_hair()
	if _passed(before, CUT_IN_AT):
		_look(CLOSE_EYE, CLOSE_AT)
	if _passed(before, FLAME_AT):
		_belt.show_wick(true)
	if _passed(before, LOOK_UP_AT) and not _rising:
		var theirs: CharacterModel = _body(_keeper.get_node(^"Model/Character"))
		_gaze.global_position = FacePerformer.look_point(
				_body(_player.get_node(^"Model/Character")))
		theirs.turn_head(0.7, 0.5)
	if _passed(before, CUT_OUT_AT):
		_look(WIDE_EYE, WIDE_AT)
	_eyes.global_position = FacePerformer.look_point(
			_body(_keeper.get_node(^"Model/Character")))
	# The talk turns your eyes to whoever speaks, and lets your head go as it ends.
	var you: CharacterModel = _body(_player.get_node(^"Model/Character"))
	if not _given_back and (you.watch != _eyes or _elapsed > 0.6 and you.head_turn < 0.85):
		you.watch = _eyes
		you.turn_head(0.9, 0.5 if _elapsed < 0.6 else 0.0)
	var animator: CrewAnimator = _keeper.get_node(^"Animator") as CrewAnimator
	if not _rising and _passed(before,
			_body(_keeper.get_node(^"Model/Character")).clip_length(&"story/Lamp_Light")):
		animator.direct(&"story/Lamp_Rest", &"loop")
	var mine: CharacterModel = _body(_player.get_node(^"Model/Character"))
	if _passed(before, mine.clip_length(&"story/Lamp_Show")):
		mine.direct(&"story/Lamp_Wait", &"loop")


func _exit_tree() -> void:
	if _belt == null:
		return
	_give_back()
	if is_instance_valid(_player) and is_instance_valid(_keeper):
		_player.remove_collision_exception_with(_keeper)


func _give_back() -> void:
	set_physics_process(false)
	if _given_back:
		return
	_given_back = true
	if is_instance_valid(_belt):
		_belt.follow_story()
	if is_instance_valid(_keeper):
		_look_away(_body(_keeper.get_node(^"Model/Character")))
		(_keeper.get_node(^"Animator") as CrewAnimator).release_pose()
	if is_instance_valid(_player):
		_look_away(_body(_player.get_node(^"Model/Character")))
		_body(_player.get_node(^"Model/Character")).release_pose()
		_player.controls_enabled = true
	if is_instance_valid(_rig) and is_instance_valid(_camera):
		_rig.release_shot(true)
	if is_instance_valid(_hud):
		_hud.show()


func _look_away(who: CharacterModel) -> void:
	who.watch = null
	who.turn_head(0.0, 0.3)


func _passed(before: float, moment: float) -> bool:
	return before < moment and _elapsed >= moment


func _body(node: Node) -> CharacterModel:
	return node as CharacterModel


func _look(eye: Vector3, at: Vector3) -> void:
	_camera.look_at_from_position(_you * eye, _you * at, Vector3.UP)


# Clem stays where they wait, on the path; you step round to stand with your lamp by
# them. Of the ways round, one your body fits in without passing through anything, then
# one the camera can see from, then the most level, and then the nearest to where you
# came from.
func _stand() -> void:
	var model: Node3D = _player.get_node(^"Model") as Node3D
	var glass: Vector3 = model.global_basis.inverse() * (_belt.glass_at() - model.global_position)
	var clem: Vector3 = Vector3(glass.x, 0.0, glass.z) - Vector3(-LAMP.z, 0.0, LAMP.x)
	var here: Vector3 = _keeper.global_position
	var wanted: Vector3 = (_player.global_position - here).slide(Vector3.UP).normalized()
	var best: float = INF
	var theirs: Vector3 = wanted
	for i: int in 24:
		var way: Vector3 = wanted.rotated(Vector3.UP, TAU * i / 24.0)
		var basis: Basis = Basis(way, Vector3.UP, way.cross(Vector3.UP))
		var spot: Vector3 = here - basis * clem
		var floor_at: float = _ground(spot)
		var stood: Transform3D = Transform3D(basis, Vector3(spot.x, floor_at, spot.z))
		var score: float = absf(floor_at - here.y) * 20.0 + absf(wanted.angle_to(way))
		if not _fits(stood.origin):
			score += 2000.0
		# A fence between the camera and the lamp hides the whole moment.
		if not _sees(stood * WIDE_AT, stood * WIDE_EYE) \
				or not _sees(stood * CLOSE_AT, stood * CLOSE_EYE):
			score += 1000.0
		if score < best:
			best = score
			theirs = way
			_you = stood
	_player.global_position = _you.origin + Vector3.UP * 0.02
	_player.reset_motion()
	_player.face_towards(_you.origin - _you.basis.z)
	model.global_basis = _you.basis
	# Turned as well as moved in one go: nothing to glide through, and no hair to fling.
	_player.reset_physics_interpolation()
	_keeper.face_towards(here + theirs)
	_keeper.snap_turn()
	_keeper.reset_physics_interpolation()
	_body(model.get_node(^"Character")).settle_hair()
	_body(_keeper.get_node(^"Model/Character")).settle_hair()
	_turned = _keeper.facing


# Whether you can stand there: nothing in the way of your body, and no fence or wall
# between there and them.
func _fits(at: Vector3) -> bool:
	var body: CollisionShape3D = _player.get_node(^"Shape") as CollisionShape3D
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	shape.shape = body.shape
	# Held a little off the ground, which would otherwise count as in the way.
	shape.transform = Transform3D(Basis.IDENTITY, at + body.position + Vector3.UP * 0.15)
	shape.collision_mask = _player.collision_mask
	shape.exclude = [_player.get_rid(), _keeper.get_rid()]
	if not space.intersect_shape(shape, 1).is_empty():
		return false
	var across: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			_keeper.global_position + Vector3.UP * 0.9, at + Vector3.UP * 0.9,
			_player.collision_mask, shape.exclude)
	return space.intersect_ray(across).is_empty()


func _sees(at: Vector3, eye: Vector3) -> bool:
	# The wall round the wood can't be seen, so it hides nothing.
	var unseen: CollisionObject3D = get_parent().get_node(^"Boundary") as CollisionObject3D
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, eye,
			_player.collision_mask,
			[_player.get_rid(), _keeper.get_rid(), unseen.get_rid()])
	return _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# The height of the ground under a spot, or far below if there is none.
func _ground(at: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, _player.collision_mask,
			[_player.get_rid(), _keeper.get_rid()])
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return at.y - 100.0
	var ground: Vector3 = hit["position"]
	return ground.y
