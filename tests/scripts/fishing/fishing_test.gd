extends GameTestSuite
## Tests fishing on the test beach (#873): noise scatters fish and food draws them, the net
## gets a few, the chain gets the big one, and a fight never keeps hold of you.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"

var _runner: GdUnitSceneRunner = null
var _beach: TestBeach = null
var _player: Player3D = null
var _cove: FishingCove = null
var _shoal: Shoal = null
var _big: BigFish = null
var _hook: Grapple = null


func test_noise_scatters_the_shoal_and_creeping_does_not() -> void:
	await _start()
	var at: Vector3 = _shoal.middle()
	Sneaker.noise(get_tree(), at + Vector3(0, 0, -1.5), Sneaker.CREEP * 0.1)
	assert_int(_shoal.near(at, 3.0)).is_equal(_shoal.count)

	Sneaker.noise(get_tree(), at + Vector3(0, 0, -1.5), Sneaker.RUN)
	await physics_ticks(_runner, 90)
	assert_int(_shoal.near(at, 1.5)).is_equal(0)


func test_food_in_the_water_draws_them_in_and_is_eaten() -> void:
	await _start()
	var at: Vector3 = _cove.surface(_shoal.middle() + Vector3(2.5, 0, -1.0))
	var smell: Smell = Smell.lay(_beach, at, ItemInstance.new(TestBeach.HERRING))
	await _until(func() -> bool: return _shoal.near(at, 1.5) >= 5, 600)
	assert_bool(_shoal.is_feeding()).is_true()
	await _until(func() -> bool: return not is_instance_valid(smell), 1500)


func test_the_net_gets_what_the_ring_showed_and_the_splash_scatters_the_rest() -> void:
	await _start()
	var net: NetFishing = _beach.get_node("NetFishing") as NetFishing
	_choose(NetFishing.TOOL)
	_stand(_shoal.middle() - Vector3(0, 0, NetFishing.AHEAD))
	_player.face_towards(_shoal.middle())
	await physics_ticks(_runner, 3)
	var eye: Vector3 = _player.camera_rig.camera.global_position
	var ring: Vector3 = net.spot() + Vector3.UP * NetFishing.RING_LIFT
	var shown: int = _shoal.seen_in(eye, ring, NetFishing.SWEEP).size()
	assert_int(shown).is_greater(0)
	var had: int = _herring()

	net.scoop()
	await _until(func() -> bool: return net.can_use(), 200)

	var got: int = _herring() - had
	assert_int(got).is_equal(shown)
	assert_int(_shoal.size()).is_equal(_shoal.count - got)
	assert_int(_shoal.near(net.spot(), NetFishing.SWEEP)).is_equal(0)


func test_a_low_camera_doesnt_stretch_the_nets_reach() -> void:
	await _start()
	var fish: Vector3 = _shoal.middle()
	# A ring well short of them, seen from so low that they show against it.
	var ring: Vector3 = Vector3(fish.x, _cove.surface(fish).y + NetFishing.RING_LIFT, fish.z + 5.0)
	var eye: Vector3 = ring + (ring - fish) * 0.5
	eye.y = ring.y + (ring.y - fish.y) * 0.5
	assert_array(_shoal.seen_in(eye, ring, NetFishing.SWEEP)).is_empty()


func test_on_a_pad_the_right_trigger_holds_the_net_out_and_scoops() -> void:
	await _start()
	var net: NetFishing = _beach.get_node("NetFishing") as NetFishing
	_choose(NetFishing.TOOL)
	_stand(_shoal.middle() - Vector3(0, 0, NetFishing.AHEAD))
	_player.face_towards(_shoal.middle())
	await physics_ticks(_runner, 3)

	await _squeeze([0.6, 0.9, 1.0])
	assert_bool(net.is_ready).is_true()
	await _squeeze([0.7, 0.2, 0.0])
	assert_bool(net.is_ready).is_false()
	assert_bool(net.can_use()).override_failure_message("letting go didn't swing it").is_false()


func test_on_a_pad_the_left_trigger_aims_the_launchers_and_the_right_fires() -> void:
	await _start()
	_choose(Grapple.TOOL)
	_stand(_cove.to_global(Vector3(2, 0, 9)))
	await physics_ticks(_runner, 5)

	await _squeeze([0.8, 1.0], JOY_AXIS_TRIGGER_LEFT)
	assert_bool(_hook.is_aiming()).is_true()
	assert_object(_player.lock_target).is_null()
	_hook.aim = null
	_big.global_position = _cove.surface(_player.global_position + Vector3(0, 0, 8))
	_player.camera_rig.yaw = PI
	await physics_ticks(_runner, 20)
	await _squeeze([0.9, 1.0])
	assert_int(_hook.state).is_not_equal(Grapple.State.READY)
	await _squeeze([0.0], JOY_AXIS_TRIGGER_LEFT)
	await _squeeze([0.0])
	assert_bool(_hook.is_aiming()).is_false()


# A trigger moved through [param pulls], as a pad reports it.
func _squeeze(pulls: Array[float], axis: JoyAxis = JOY_AXIS_TRIGGER_RIGHT) -> void:
	for pull: float in pulls:
		var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = pull
		# A real pad is heard between frames, never during a physics tick.
		await get_tree().process_frame
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await physics_ticks(_runner, 2)


func test_leaning_and_yanking_lands_the_big_fish() -> void:
	await _start()
	var tug: FishTug = await _hook_it()
	var ticks: int = 0
	while tug.is_on() and ticks < 1500:
		var side: float = tug.fight.side
		_hold("move_right", side < 0.0)
		_hold("move_left", side > 0.0)
		if tug.is_ready():
			tug.yank()
		ticks += 1
		await physics_ticks(_runner, 1)
	_hold("move_right", false)
	_hold("move_left", false)
	await physics_ticks(_runner, 5)

	assert_bool(_player.toolbar.has_item(&"mackerel")).is_true()
	_is_free()


func test_a_slip_a_jump_and_a_blow_all_let_the_fish_go_and_you_free() -> void:
	await _start()
	for way: String in ["slip", "jump", "blow"]:
		_big.state = BigFish.State.SWIMMING
		var tug: FishTug = await _hook_it()
		await physics_ticks(_runner, 40)
		match way:
			"slip":
				tug.yank()
			"jump":
				await press(_runner, "jump")
			"blow":
				_hook.release(0.0)
		await _until(func() -> bool: return _hook.state == Grapple.State.READY, 200)
		assert_bool(tug.is_on()).is_false()
		assert_bool(_player.toolbar.has_item(&"mackerel")).is_false()
		assert_int(_big.state).is_not_equal(BigFish.State.HOOKED)
		_is_free()


func test_a_tired_fish_that_gets_away_turns_and_sinks_rather_than_snapping() -> void:
	await _start()
	var tug: FishTug = await _hook_it()
	await _until(func() -> bool: return tug.is_ready(), 600)
	await physics_ticks(_runner, 20)
	var was: Transform3D = _big._body.global_transform
	_hook.release(0.0)
	for tick: int in 60:
		await physics_ticks(_runner, 1)
		var now: Transform3D = _big._body.global_transform
		assert_float(rad_to_deg(was.basis.z.angle_to(now.basis.z))).is_less(20.0)
		assert_float(absf(now.origin.y - was.origin.y)).is_less(0.2)
		was = now


func test_you_can_wade_only_so_deep() -> void:
	await _start()
	_stand(_cove.to_global(Vector3(0, 0, _cove.wading_limit() - 1.0)))
	_player.camera_rig.yaw = PI
	_hold("move_up", true)
	await physics_ticks(_runner, 150)
	_hold("move_up", false)
	assert_float(_cove.depth(_player.global_position)).is_between(
			FishingCove.DEEPEST * 0.8, FishingCove.DEEPEST + 0.1)


func _start() -> void:
	_runner = scene_runner(BEACH)
	_beach = _runner.scene() as TestBeach
	_player = _beach.player
	_cove = _beach.get_node("FishingCove") as FishingCove
	_shoal = _beach.get_node("Shoal") as Shoal
	_big = _beach.get_node("BigFish") as BigFish
	_hook = _beach.get_node("Grapple") as Grapple
	_beach.crab.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_ticks(_runner, 10)


func _hook_it() -> FishTug:
	_choose(Grapple.TOOL)
	_stand(_cove.to_global(Vector3(2, 0, 9)))
	await physics_ticks(_runner, 5)
	_big.global_position = _cove.surface(_player.global_position + Vector3(1, 0, 8))
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.FISH
	caught.fish = _big
	assert_bool(_hook.fire_at(caught)).is_true()
	await _until(func() -> bool: return _hook.state == Grapple.State.FISHING, 60)
	return _hook._tug


func _choose(tool: HandTool) -> void:
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == tool:
			_player.toolbar.select(i)


func _herring() -> int:
	return _player.toolbar.get_items().filter(func(item: ItemInstance) -> bool:
		return item.item.id == &"herring").size()


func test_only_wading_stops_at_the_deep_water() -> void:
	await _start()
	var out: float = _cove.wading_limit() + 4.0
	var jetty: StaticBody3D = static_box(Vector3(4, 0.4, 4), _cove.to_global(Vector3(0, 0.8, out)))
	_beach.add_child(jetty)
	auto_free(jetty)
	place_player_3d(_runner, _cove.to_global(Vector3(0, 1.05, out)))
	await physics_ticks(_runner, 20)
	assert_float(_cove.to_local(_player.global_position).z).is_equal_approx(out, 0.2)

	place_player_3d(_runner, _cove.to_global(Vector3(8, _cove.level - 0.5, out)))
	await physics_ticks(_runner, 5)
	assert_float(_cove.to_local(_player.global_position).z).is_less_equal(_cove.wading_limit() + 0.1)


func test_letting_go_of_the_net_while_paused_puts_it_down() -> void:
	await _start()
	var net: NetFishing = _beach.get_node("NetFishing") as NetFishing
	_choose(NetFishing.TOOL)
	await physics_ticks(_runner, 3)
	_hold("use_tool", true)
	net.is_ready = true
	await physics_ticks(_runner, 3)
	assert_bool(net.is_ready).is_true()

	# The release never reaches the net itself.
	_hold("use_tool", false)
	await physics_ticks(_runner, 3)
	assert_bool(net.is_ready).is_false()


# The bodies need the real art, so without it there's nobody to hold it and these pass.
func test_both_hands_are_round_the_net_all_through_a_scoop() -> void:
	var look: PlayerLook.Body = Game.look
	CharacterModel.packs_enabled = true
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		Game.set_look(body)
		await _start()
		var net: NetFishing = _beach.get_node("NetFishing") as NetFishing
		_choose(NetFishing.TOOL)
		_stand(_shoal.middle() - Vector3(0, 0, NetFishing.AHEAD))
		await physics_ticks(_runner, 30)
		if net._character.finger_bones().is_empty():
			break
		assert_object(net._pose).is_not_null()
		await _check_hold(net, [0])

		_hold("use_tool", true)
		net.is_ready = true
		await physics_ticks(_runner, 30)
		await _check_hold(net, [0, 1])
		_hold("use_tool", false)
		net.scoop()
		for i: int in 5:
			await physics_ticks(_runner, 9)
			await _check_hold(net, [0, 1])
			# Any later and the left hand would rightly be letting go.
			assert_float(net._swing).is_greater(0.0)

		# New clothes make a new skeleton, with nobody holding anything yet.
		net._character.dress()
		await physics_ticks(_runner, 90)
		assert_float(net._pose.carry).is_equal(1.0)
		await _check_hold(net, [0])
	CharacterModel.packs_enabled = false
	Game.set_look(look)


# A finger missing from a grip would only be left open.
func test_the_net_grips_have_every_finger_of_either_twin() -> void:
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		var source: Node = (load(NetPose.GRIPS[body]) as PackedScene).instantiate()
		var grip: Animation = CharacterModel.whole_clip(source, &"", "")
		source.free()
		var moved: Array[String] = []
		for track: int in grip.get_track_count():
			moved.append(String(grip.track_get_path(track).get_concatenated_subnames()))
		for bone: String in CharacterModel.PROFILE_FINGERS.values():
			assert_array(moved).contains([bone])


# The bones are only where the net's hold has put them while the skeleton says so.
func _check_hold(net: NetFishing, sides: Array[int]) -> void:
	var pose: NetPose = net._pose
	var rig: Skeleton3D = pose.get_skeleton()
	var off: PackedFloat32Array = [INF, INF]
	var open: PackedFloat32Array = [INF, INF]
	var skew: PackedFloat32Array = [INF, INF]
	var look: Callable = func() -> void:
		# The net as it's drawn, which is placed as the skeleton says it's posed.
		var pole: Transform3D = rig.global_transform.affine_inverse() * net._net.global_transform
		for side: int in 2:
			off[side] = (pose.grip_of(side) - pole.origin).slide(pole.basis.z).length()
			skew[side] = pose.skew_of(side)
			open[side] = 0.0
			for bone: int in pose._fingers[side]:
				var track: int = pose._fingers[side][bone]
				open[side] = maxf(open[side], rig.get_bone_pose_rotation(bone).angle_to(
						pose._grip.rotation_track_interpolate(track, NetPose.FIRM * pose.amount)))
	rig.skeleton_updated.connect(look)
	await physics_ticks(_runner, 2)
	rig.skeleton_updated.disconnect(look)
	for side: int in sides:
		assert_float(off[side]).is_less(0.01)
		assert_float(skew[side]).is_less(0.2)
		assert_float(open[side]).is_less(0.05)


func _stand(at: Vector3) -> void:
	var out: float = _cove.to_local(at).z
	place_player_3d(_runner, Vector3(at.x, FishingCove.bed(out) + 0.05, at.z))


func _hold(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _is_free() -> void:
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(_player.is_physics_processing()).is_true()


func _until(done: Callable, most: int) -> void:
	for i: int in most:
		if done.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened")
