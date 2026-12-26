extends GameTestSuite
## Tests for what the stairs do to the player's body: that it goes along with
## them when they jump or are put somewhere else, and that they walk off the
## end on the same foot. The body needs the real art, so without it these pass
## by.

const StairFeet = preload("res://scripts/art/stair_feet.gd")
const GroundedFeet = preload("res://scripts/art/grounded_feet.gd")
const PLAYER: PackedScene = preload("res://scenes/prototype/player.tscn")
const STEPS: int = 12
## How high the hips are on the flat, in metres.
const STANDING: float = 0.8
const STEP: Vector2 = Vector2(0.28, 0.18)

var _world: Node3D
var _player: Player3D
var _model: CharacterModel
var _feet: StairFeet
var _runner: GdUnitSceneRunner
# How high the hips were over the player the last time the body was drawn. The
# pose is only the finished one as the skeleton updates.
var _hips_drawn: float = 0.0
var _toes_down: Array[float] = [0.0, 0.0]


func before() -> void:
	CharacterModel.packs_enabled = true


func after_test() -> void:
	_stop()
	_runner.simulate_action_release("jump")
	_clear()


func after() -> void:
	CharacterModel.packs_enabled = false


func test_the_body_goes_along_when_they_jump() -> void:
	for down: bool in [false, true]:
		if not await _on_the_stairs(down):
			return
		var usual: float = _hips()
		_runner.simulate_action_press("jump")
		var last: float = usual
		for tick: int in 24:
			await physics_ticks(_runner, 1)
			var now: float = _hips()
			assert_float(now).override_failure_message("Tick %d of a jump, down %s: the hips are"
					% [tick, down] + " %.2f m over the feet, from %.2f" % [now, usual]) \
					.is_between(usual - 0.2, STANDING + 0.1)
			assert_float(absf(now - last)).is_less(0.15)
			last = now
		_runner.simulate_action_release("jump")
		_stop()


func test_the_body_is_there_at_once_when_they_are_put_somewhere() -> void:
	if not await _on_the_stairs(false):
		return
	var usual: float = _hips()
	_player.global_position = Vector3(8.0, 0.05, 6.0)
	await physics_ticks(_runner, 2)
	assert_float(_hips()).is_equal_approx(usual, 0.25)
	_stop()


func test_they_walk_off_either_end_on_the_same_foot() -> void:
	for down: bool in [false, true]:
		if not await _on_the_stairs(down):
			return
		var animator: AnimationPlayer = _model.find_children("*", "AnimationPlayer", true, false)[0]
		var share: float = 0.0
		var changed: bool = false
		for tick: int in 180:
			var was: String = animator.current_animation
			await physics_ticks(_runner, 1)
			var now: float = animator.current_animation_position / animator.current_animation_length
			if "/Stairs_" in was and not "/Stairs_" in animator.current_animation:
				changed = true
				assert_float(absf(wrapf(now - share, -0.5, 0.5))).is_less(0.2)
				break
			share = now
		assert_bool(changed).is_true()
		_stop()


func test_a_boot_meets_a_tread_and_leaves_it_toe_first() -> void:
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		for down: bool in [false, true]:
			for sprinting: bool in [false, true]:
				Game.set_look(body)
				if not await _on_the_stairs(down):
					Game.set_look(PlayerLook.Body.BOY)
					return
				if sprinting:
					_runner.simulate_action_press("sprint")
				await _check_the_toes(down, sprinting)
				_runner.simulate_action_release("sprint")
				_stop()
	Game.set_look(PlayerLook.Body.BOY)


# The same without a body, so it is checked where there is no art.
func test_letting_go_of_a_flight_forgets_which_way_it_was_going() -> void:
	var feet: StairFeet = StairFeet.new()
	auto_free(feet)
	feet.set("_climb", 1)
	feet.set("_went", 1)
	feet.set("_pivot", StairFeet.PIVOT)
	feet.call("_let_go")
	for left: String in ["_climb", "_went", "_pivot"]:
		var value: float = feet.get(left)
		assert_float(value).override_failure_message("%s was kept" % left).is_equal(0.0)


# Put at the top of the stairs after climbing them, they haven't turned round.
func test_what_one_flight_left_behind_is_forgotten_by_the_next() -> void:
	if not await _on_the_stairs(false):
		return
	_runner.simulate_action_release("move_up")
	_player.global_position = Vector3(8.0, 0.05, 6.0)
	await physics_ticks(_runner, 2)
	var head: float = -STEPS * STEP.x
	_player.global_position = Vector3(0.0, (STEPS + 1) * STEP.y + 0.05, head - 0.2)
	await physics_ticks(_runner, 2)
	_runner.simulate_action_press("move_down")
	for tick: int in 40:
		await physics_ticks(_runner, 1)
		var pivot: float = _feet.get("_pivot")
		assert_float(pivot).is_equal(0.0)
	var climb: int = _feet.get("_climb")
	assert_int(climb).is_equal(-1)
	_stop()


# A heel kicked up behind, then put on a tread below: the knee comes round to
# the front with the leg, and never stops out at the side on the way.
func test_a_knee_turns_with_its_leg_on_a_gentle_flight() -> void:
	var feet: StairFeet = _bare_feet()
	var rig: Skeleton3D = feet.get_parent() as Skeleton3D
	var last: Vector3 = Vector3.ZERO
	for tenth: int in 11:
		# The shin swings up behind until the ankle is higher than the hip.
		var behind: float = lerpf(0.1, 1.75, tenth / 10.0)
		var ankle: Vector3 = Vector3(0.0, -cos(behind), sin(behind)) * 0.3
		# The knee is a little out to the side, as a girl's or a boy's is.
		var front: Vector3 = Vector3(0.0, -sin(behind), -cos(behind))
		var knee: Vector3 = ankle * 0.5 + front * 0.2 + Vector3.RIGHT * 0.04
		var way: Vector3 = feet.call("_knee_way", rig, knee, ankle, Vector3.DOWN)
		way = way.normalized()
		assert_float(way.dot(Vector3.FORWARD)).override_failure_message(
				"The heel %.0f degrees up behind: the knee points %s" % [rad_to_deg(behind), way]) \
				.is_greater(0.9)
		if tenth > 0:
			assert_float(rad_to_deg(way.angle_to(last))).is_less(10.0)
		last = way


# The last hair of a leg's length swings the knee a long way, and snaps it.
func test_a_swinging_leg_creeps_towards_straight_on_a_gentle_flight() -> void:
	var feet: StairFeet = _bare_feet()
	var rig: Skeleton3D = feet.get_parent() as Skeleton3D
	var leg: float = 0.6
	var was: float = 0.0
	for hundredth: int in range(60, 130):
		var asked: Vector3 = Vector3.DOWN * leg * hundredth / 100.0
		var got: Vector3 = feet.call("_within_easy_reach", rig, 0, asked)
		assert_float(got.length()).is_less(leg * StairFeet.EASY_MOST + 0.0001)
		assert_float(got.length()).is_greater_equal(was)
		if hundredth / 100.0 <= StairFeet.EASY:
			assert_vector(got).is_equal_approx(asked, Vector3.ONE * 0.0001)
		was = got.length()


# Nell's stairs are as approved: what the gentle flights needed leaves them alone.
func test_a_cottage_flight_keeps_the_plain_knee_and_the_whole_reach() -> void:
	var feet: StairFeet = _bare_feet(Vector2(0.26, 0.1815))
	var rig: Skeleton3D = feet.get_parent() as Skeleton3D
	var plain: GroundedFeet = GroundedFeet.new()
	auto_free(plain)
	plain.body = feet.body
	for tenth: int in 11:
		var behind: float = lerpf(0.1, 1.75, tenth / 10.0)
		var ankle: Vector3 = Vector3(0.0, -cos(behind), sin(behind)) * 0.3
		var knee: Vector3 = ankle * 0.5 + Vector3(0.04, -sin(behind) * 0.2, -cos(behind) * 0.2)
		var way: Vector3 = feet.call("_knee_way", rig, knee, ankle, Vector3.DOWN)
		var usual: Vector3 = plain.call("_knee_way", rig, knee, ankle, Vector3.DOWN)
		assert_vector(way).is_equal_approx(usual, Vector3.ONE * 0.0001)
	var stretched: Vector3 = Vector3.DOWN * 0.6
	var got: Vector3 = feet.call("_within_easy_reach", rig, 0, stretched)
	assert_vector(got).is_equal_approx(stretched, Vector3.ONE * 0.0001)
	var gentle: StairFeet = _bare_feet()
	var drop: float = feet.call("_shortfall", rig, 0, stretched, Vector3.UP)
	var lower: float = gentle.call("_shortfall", gentle.get_parent(), 0, stretched, Vector3.UP)
	assert_float(drop).is_less(lower)


# The stairs' hold on two plain legs, over garden steps unless told: no art, so
# it's checked everywhere. [param size] is how deep and how high a step is.
func _bare_feet(size: Vector2 = Vector2(0.46, 0.17)) -> StairFeet:
	var rig: Skeleton3D = Skeleton3D.new()
	add_child(rig)
	auto_free(rig)
	var feet: StairFeet = StairFeet.new()
	for side: String in ["Left", "Right"]:
		var above: int = -1
		for part: String in ["UpperLeg", "LowerLeg", "Foot"]:
			var bone: int = rig.add_bone(side + part)
			rig.set_bone_parent(bone, above)
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY,
					Vector3.ZERO if above < 0 else Vector3.DOWN * 0.3))
			feet.legs.append(bone)
			above = bone
	rig.reset_bone_poses()
	var body: Node3D = Node3D.new()
	add_child(body)
	auto_free(body)
	feet.body = body
	var flight: StairFlight = StairFlight.new()
	auto_free(flight)
	flight.step_height = size.y
	flight.step_depth = size.x
	feet.gait.flight = flight
	rig.add_child(feet)
	return feet


# Coming down, the toe is under the heel as a boot lands; going up, as it leaves.
func _check_the_toes(down: bool, sprinting: bool) -> void:
	var was: Array[bool] = [_feet.gait.feet[0].down, _feet.gait.feet[1].down]
	var seen: int = 0
	for tick: int in 90:
		await physics_ticks(_runner, 1)
		if _feet.share < 1.0 or _feet.gait.flight == null:
			break
		for side: int in 2:
			var is_down: bool = _feet.gait.feet[side].down
			# The first ticks are still settling into the pace.
			if tick > 12 and is_down != was[side] and is_down == down:
				seen += 1
				assert_float(_toes_down[side]).override_failure_message(
						"Tick %d, down %s, sprinting %s, side %d: sole %.0f degrees toe down"
						% [tick, down, sprinting, side, _toes_down[side]]).is_greater(5.0)
			was[side] = is_down
	assert_int(seen).override_failure_message("No boot landed or left.").is_greater(0)


# How far below the heel each toe is drawn, in degrees. The skin was made
# standing, so a line level in it is the sole.
func _see_soles(rig: Skeleton3D) -> void:
	for side: int in 2:
		var named: String = ["Left", "Right"][side]
		var skin: Skin = null
		for node: Node in rig.get_children():
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh != null and mesh.skin != null:
				skin = mesh.skin
				break
		var binds: Dictionary[StringName, Transform3D] = {}
		for i: int in skin.get_bind_count():
			binds[skin.get_bind_name(i)] = skin.get_bind_pose(i)
		var foot: StringName = StringName(named + "Foot")
		var level: Vector3 = binds[StringName(named + "Toes")].affine_inverse().origin \
				- binds[foot].affine_inverse().origin
		level.y = 0.0
		var drawn: Vector3 = rig.global_basis * (rig.get_bone_global_pose(rig.find_bone(foot)).basis
				* binds[foot].basis * level)
		_toes_down[side] = rad_to_deg(atan2(-drawn.y, Vector2(drawn.x, drawn.z).length()))


# Runs the player onto the middle of a flight. False without the real art.
func _on_the_stairs(down: bool) -> bool:
	_clear()
	var world: Node3D = Node3D.new()
	_world = world
	var run: float = STEPS * STEP.x
	var rise: float = (STEPS + 1) * STEP.y
	_solid(world, [Vector3(0, 0, 20), Vector3(0, 0, 0), Vector3(0, -1, 0), Vector3(0, -1, 20)], 20.0)
	# The slope goes through the middle of each tread, as the game's do.
	var head: float = -run - STEP.x * 0.5
	_solid(world, [Vector3(0, 0, STEP.x * 0.5), Vector3(0, rise, head), Vector3(0, -1, head)], 4.0)
	_solid(world, [Vector3(0, rise, head), Vector3(0, rise, head - 20), Vector3(0, -1, head - 20),
			Vector3(0, -1, head)], 20.0)
	var flight: StairFlight = StairFlight.new()
	flight.steps = STEPS
	flight.step_height = STEP.y
	flight.step_depth = STEP.x
	flight.first_height = STEP.y
	flight.landing_height = rise
	flight.width = 4.0
	world.add_child(flight)
	_player = PLAYER.instantiate() as Player3D
	_player.position = Vector3(0, rise + 0.05, -run - 1.0) if down else Vector3(0, 0.05, 1.0)
	world.add_child(_player)
	_runner = scene_runner(world)
	await physics_ticks(_runner, 10)
	_model = _player.get_node(^"Model/Character") as CharacterModel
	_feet = null
	if _model.skeleton != null:
		for node: Node in _model.skeleton.get_children():
			if node is StairFeet:
				_feet = node as StairFeet
	if _feet == null:
		return false
	_model.skeleton.skeleton_updated.connect(_see_hips)
	_runner.simulate_action_press("move_down" if down else "move_up")
	for tick: int in 120:
		await physics_ticks(_runner, 1)
		if _feet.share >= 1.0 and absf(flight.to_local(_player.global_position).z + run * 0.5) < 0.5:
			return true
	fail("They never got onto the stairs")
	return false


# At once, so no player is left to hear what the next test does.
func _clear() -> void:
	if is_instance_valid(_world):
		if _world.get_parent() != null:
			_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _stop() -> void:
	_runner.simulate_action_release("move_down")
	_runner.simulate_action_release("move_up")


func _hips() -> float:
	return _hips_drawn


func _see_hips() -> void:
	_hips_drawn = (_model.skeleton.global_transform
			* _model.skeleton.get_bone_global_pose(_feet.hips)).origin.y - _player.global_position.y
	_see_soles(_model.skeleton)


func _solid(world: Node3D, side: Array[Vector3], wide: float) -> void:
	var points: PackedVector3Array = []
	for at: Vector3 in side:
		points.append(at + Vector3.RIGHT * wide * 0.5)
		points.append(at + Vector3.LEFT * wide * 0.5)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	var piece: CollisionShape3D = CollisionShape3D.new()
	piece.shape = shape
	var ground: StaticBody3D = StaticBody3D.new()
	ground.add_child(piece)
	world.add_child(ground)
