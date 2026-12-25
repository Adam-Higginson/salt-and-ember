extends GameTestSuite
## The Hollow's attacks: each has its clip, says truly when it can be cut and whether a pan is
## any use, and hurts the face below as much as the mask.

const FOE: PackedScene = preload("res://hollow/foe.tscn")
const PLACE: PackedScene = preload("res://hollow/drowned.tscn")
const Hollow = preload("res://hollow/hollow.gd")


func test_every_attack_has_its_clip_and_its_frames_are_in_it() -> void:
	var clips: Node = Hollow.MOVES.instantiate()
	auto_free(clips)
	var player: AnimationPlayer = clips.find_children("*", "AnimationPlayer", true, false)[0]
	for run: Array in _every_run():
		for move: HollowMove in run:
			assert_bool(player.has_animation(move.clip)).is_true()
			assert_int(move.strike_frame).is_less(move.open_frame)
			assert_int(move.open_frame).is_less(move.end_frame)
			assert_float(player.get_animation(move.clip).length * 30.0) \
					.is_greater_equal(move.end_frame - 0.1)


func test_the_body_can_find_every_bone() -> void:
	var foe: Hollow = await _foe(new_player_3d_on_floor())
	assert_int(foe._bone_ids.size()).is_equal(Hollow.TRUNK.size() + 2 * Hollow.PER_SIDE)
	assert_bool(foe._bone_ids.has(-1)).is_false()


func test_a_pan_stops_only_what_the_arrow_says_it_can() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var fighter: Duellist = player.get_node("Duellist") as Duellist
	player.toolbar.add(_pan())
	for run: Array in _every_run():
		for move: HollowMove in run:
			foe._use(move)
			foe.cycle.reset()
			foe.cycle.engage()
			var dodge: bool = foe.lock_sign() in [LockOn.Sign.DODGE, LockOn.Sign.CLEAR]
			# Stepping aside is no answer to what lands all round.
			assert_bool(foe.lock_sign() == LockOn.Sign.CLEAR).is_equal(
					move.catches_a_sidestep() and not move.can_parry)
			assert_bool(dodge).is_equal(not move.can_parry)
			fighter._invulnerable_left = 0.0
			fighter.hearts.refill()
			fighter.parry.tick(10.0)
			assert_bool(fighter.raise_pan()).is_true()
			var landed: bool = fighter.receive_hit(1, foe.global_position, not move.can_parry) \
					== Duellist.Hit.LANDED
			assert_bool(landed).is_equal(dodge)


func test_with_no_pan_the_arrow_never_asks_for_one_and_its_answer_works() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	assert_bool(duellist_of(player).has_pan()).is_false()
	for run: Array in _every_run():
		for move: HollowMove in run:
			foe._use(move)
			foe.cycle.reset()
			foe.cycle.engage()
			assert_int(foe.lock_sign()).is_not_equal(LockOn.Sign.WATCH)
			# A step to the side, or a jump back, from as near as it strikes from.
			var away: Vector3 = Vector3(2.2, 0, 0) if foe.lock_sign() == LockOn.Sign.DODGE \
					else foe.global_basis.z * -2.2
			var stood: Vector3 = foe.global_position - foe.global_basis.z * minf(move.from_distance, 1.6)
			assert_bool(foe.lunge_reaches(stood)).is_true()
			assert_bool(foe.lunge_reaches(stood + away)).override_failure_message(
					"%s lands on who did as the arrow said" % move.clip).is_false()


func test_it_says_strike_only_while_a_cut_would_count() -> void:
	var foe: Hollow = await _foe(new_player_3d_on_floor())
	foe.cycle.engage()
	for i: int in 400:
		foe.cycle.tick(0.02)
		if foe.lock_sign() == LockOn.Sign.STRIKE:
			assert_bool(foe.cycle.is_open()).is_true()
			# And there is still time to act on it.
			assert_float(foe.exposed()).is_greater(0.0)


func test_it_makes_room_for_a_leap_and_never_corners_you_with_a_slam() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var leap: Array[Array] = [[Reckoning.POUNCE], [Reckoning.REACH]]
	foe.take_up(leap)
	foe.unfolding = Hollow.REVEAL
	foe._fight(0.02)
	assert_object(foe.move).is_same(Reckoning.POUNCE)
	assert_float(foe.velocity.dot(foe.global_position - player.global_position)).is_greater(0.0)
	# Kept from it, it does something else.
	for i: int in 80:
		foe._fight(0.02)
	assert_object(foe.move).is_same(Reckoning.REACH)

	var slam: Array[Array] = [[Reckoning.SLAM], [Reckoning.REACH]]
	foe.take_up(slam)
	assert_object(foe.move).is_same(Reckoning.SLAM)
	foe.ground = player.global_position + Vector3(10, 0, 0)
	foe.ground_radius = 11.0
	foe.take_up(slam)
	assert_object(foe.move).is_same(Reckoning.REACH)


func test_every_blow_comes_down_once_though_it_hits_nobody() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var down: Array[HollowMove] = []
	foe.came_down.connect(func(blow: HollowMove, _at: Vector3) -> void: down.append(blow))
	for blow: HollowMove in _every_blow():
		down.clear()
		_wind_up(foe, player, blow)
		player.global_position += Vector3(3.5, 0, 0)
		_strike_out(foe)
		assert_array(down).contains_exactly([blow])
		assert_bool(duellist_of(player).hearts.is_full()).is_true()


func test_a_blow_the_pan_turned_aside_never_comes_down() -> void:
	var player: Player3D = new_player_3d_on_floor()
	player.toolbar.add(_pan())
	var foe: Hollow = await _foe(player)
	var down: Array[HollowMove] = []
	foe.came_down.connect(func(blow: HollowMove, _at: Vector3) -> void: down.append(blow))
	_wind_up(foe, player, Reckoning.REACH)
	while foe.cycle.state == CrabCycle.State.WINDUP and foe.cycle.progress < 0.97:
		foe._fight(0.02)
	assert_bool(duellist_of(player).raise_pan()).is_true()
	_strike_out(foe)
	assert_array(down).is_empty()


func test_a_blow_that_lands_comes_down_too_even_your_last() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var fighter: Duellist = duellist_of(player)
	var down: Array[HollowMove] = []
	foe.came_down.connect(func(blow: HollowMove, _at: Vector3) -> void: down.append(blow))
	for blow: HollowMove in _every_blow():
		down.clear()
		fighter.hearts.refill()
		fighter._invulnerable_left = 0.0
		_wind_up(foe, player, blow)
		_strike_out(foe)
		assert_bool(foe.drew_blood).is_true()
		assert_array(down).contains_exactly([blow])
	# Beaten, with an ending to show, the fight stops there and then.
	fighter.has_an_ending = true
	for blow: HollowMove in _every_blow():
		down.clear()
		fighter.stand_up()
		fighter.hearts.restore(1)
		fighter._invulnerable_left = 0.0
		_wind_up(foe, player, blow)
		for i: int in 200:
			if fighter.is_down:
				break
			_step(foe)
		assert_bool(fighter.is_down).is_true()
		await await_idle_frame()
		assert_array(down).contains_exactly([blow])


func test_a_first_blow_turned_aside_leaves_the_second_to_come_down() -> void:
	var player: Player3D = new_player_3d_on_floor()
	player.toolbar.add(_pan())
	var foe: Hollow = await _foe(player)
	var down: Array[HollowMove] = []
	foe.came_down.connect(func(blow: HollowMove, _at: Vector3) -> void: down.append(blow))
	_wind_up(foe, player, Reckoning.REACH)
	var both: Array[Array] = [[Reckoning.REACH, Reckoning.SWEEP]]
	foe.take_up(both)
	while foe.cycle.progress < 0.9:
		foe._fight(0.02)
	var fighter: Duellist = duellist_of(player)
	assert_bool(fighter.raise_pan()).is_true()
	# Not a perfect parry, which would stop the run.
	fighter.parry.tick(0.15)
	_strike_out(foe)
	assert_array(down).contains_exactly([Reckoning.SWEEP])


func test_only_a_dodge_just_in_time_is_a_near_thing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var fighter: Duellist = duellist_of(player)
	var near: Array[bool] = []
	fighter.slipped.connect(func() -> void: near.append(true))
	for blow: HollowMove in _every_blow():
		# Just clear of it: back, or for a leap aside of it from near and far, or back from it.
		var spots: Array[Vector3] = [Vector3(0, 0, -blow.reach - 0.4)]
		if blow.leap > 0.0:
			spots = [Vector3(1.6, 0, -3.5), Vector3(1.6, 0, -blow.from_distance),
					Vector3(0, 0, -blow.leap - blow.reach - 0.4)]
		for at: int in spots.size() * 2:
			var late: bool = at % 2 == 0
			near.clear()
			_wind_up(foe, player, blow)
			while not foe.cycle.is_committed():
				foe._fight(0.02)
			player.global_position = foe.to_global(spots[at / 2])
			fighter._since_dodge = 0.1 if late else 5.0
			_strike_out(foe)
			assert_int(near.size()).override_failure_message("%s, late %s: %d" % [blow.clip, late,
					near.size()]).is_equal(1 if late else 0)


func test_a_leap_that_still_gets_you_was_never_a_near_thing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var fighter: Duellist = duellist_of(player)
	var near: Array[bool] = []
	fighter.slipped.connect(func() -> void: near.append(true))
	_wind_up(foe, player, Reckoning.POUNCE)
	while not foe.cycle.is_committed():
		foe._fight(0.02)
	# Off its line, but not by enough.
	player.global_position = foe.to_global(Vector3(0.95, 0, -4.0))
	fighter._since_dodge = 0.3
	_strike_out(foe)
	assert_bool(foe.drew_blood).is_true()
	assert_array(near).is_empty()


func test_the_water_answers_a_blow_until_you_leave_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var place: DrownedPlace = PLACE.instantiate() as DrownedPlace
	player.get_parent().add_child(place)
	place.enter(player, foe)
	assert_bool(place._splashes.any(func(splash: Node3D) -> bool: return splash.call(&"is_up"))) \
			.is_false()
	foe.came_down.emit(Reckoning.SLAM, foe.global_position)
	assert_bool(place._splashes.any(func(splash: Node3D) -> bool: return splash.call(&"is_up"))) \
			.is_true()
	place.leave()
	assert_int(foe.came_down.get_connections().size()).is_equal(0)


func test_the_face_below_is_hurt_as_much_and_goes_with_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = await _foe(player)
	var place: DrownedPlace = PLACE.instantiate() as DrownedPlace
	player.get_parent().add_child(place)
	place.enter(player, foe)
	foe.cycle.reset(foe.cycle.health / 2)
	await await_idle_frame()
	await await_idle_frame()
	assert_float(_below(place, &"crack")).is_equal_approx(0.5, 0.01)
	assert_float(_below(place, &"crack")).is_equal_approx(_mask(foe, &"crack"), 0.01)
	place.shatter()
	place._rising.custom_step(20.0)
	assert_float(_below(place, &"crack")).is_equal_approx(1.0, 0.01)
	assert_bool(place._face.visible).is_false()


func test_the_mirror_sees_things_where_the_water_would_show_them() -> void:
	var eye: Transform3D = Transform3D(Basis.from_euler(Vector3(-0.4, 0.9, 0.0)), Vector3(2, 3, 4))
	var under: Transform3D = DrownedPlace.mirrored(eye, 0.5)
	assert_float(under.basis.determinant()).is_equal_approx(1.0, 0.001)
	var thing: Vector3 = Vector3(-3, 2.2, -5)
	var image: Vector3 = Vector3(thing.x, 1.0 - thing.y, thing.z)
	var from_eye: Vector3 = eye.affine_inverse() * image
	var from_under: Vector3 = under.affine_inverse() * thing
	assert_vector(from_under).is_equal_approx(from_eye * Vector3(1, -1, 1), Vector3.ONE * 0.001)


func _every_run() -> Array[Array]:
	var all: Array[Array] = []
	for stage: Array in Reckoning.RUNS:
		for run: Array in stage:
			all.append(run)
	return all


func _every_blow() -> Array[HollowMove]:
	var all: Array[HollowMove] = []
	for run: Array in _every_run():
		for blow: HollowMove in run:
			if not all.has(blow):
				all.append(blow)
	return all


# Has it gather [param blow] with the player where it would begin one.
func _wind_up(foe: Hollow, player: Player3D, blow: HollowMove) -> void:
	foe.unfolding = Hollow.REVEAL
	foe.global_position = player.global_position + Vector3(0, 0, 0.1 - blow.from_distance)
	foe.cycle.disengage()
	var only: Array[Array] = [[blow]]
	foe.take_up(only)
	for i: int in 5:
		foe._fight(0.02)
	assert_int(foe.cycle.state).is_equal(CrabCycle.State.WINDUP)


func _strike_out(foe: Hollow) -> void:
	for i: int in 200:
		if foe.cycle.is_open():
			return
		_step(foe)
	assert_bool(foe.cycle.is_open()).is_true()


# A moment of the fight, going where it means to.
func _step(foe: Hollow) -> void:
	foe._fight(0.02)
	if foe.cycle.state == CrabCycle.State.ATTACK:
		foe.global_position += foe.velocity * 0.02


func _foe(player: Player3D) -> Hollow:
	var foe: Hollow = FOE.instantiate() as Hollow
	foe.position = player.position + Vector3(0, 0, -1.5)
	player.get_parent().add_child(foe)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	foe.set_physics_process(false)
	return foe


func _pan() -> ItemInstance:
	return ItemInstance.new(load("res://data/items/frying_pan.tres") as Item, 1)


func _below(place: DrownedPlace, what: StringName) -> float:
	var value: float = place._bone.get_shader_parameter(what)
	return value


func _mask(foe: Hollow, what: StringName) -> float:
	var skin: ShaderMaterial = foe._mist._materials[1]
	var value: float = skin.get_shader_parameter(what)
	return value
