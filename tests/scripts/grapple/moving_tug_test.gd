extends GrappleSuite
## Drive the real launcher. A TUG can move and even vanish before the hook arrives.


func _launch_at_moth(pack: FoePack) -> HookCatch:
	_beach.add_child(pack)
	var moth: Wickwing = Wickwing.new()
	pack.place(moth, _player, FAR_OUT + Vector3.FORWARD * 7.0)
	await _until(func() -> bool: return moth.hook.is_loose())
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.TUG
	caught.loose = moth.hook
	caught.point = moth.hook.global_position
	assert_bool(_hook.fire_at(caught)).is_true()
	return caught


func test_removing_pack_in_flight_reels_back_without_a_bite() -> void:
	await _start(FAR_OUT)
	var pack: FoePack = FoePack.new()
	var bites: Array[HookCatch] = []
	_hook.bit.connect(func(what: HookCatch) -> void: bites.append(what))
	await _launch_at_moth(pack)
	await physics_ticks(_runner, 1)
	assert_int(_hook.state).is_equal(Grapple.State.OUT)
	pack.queue_free()
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(bites.is_empty()).is_true()
	_is_free()


func test_hook_follows_moth_until_it_bites() -> void:
	await _start(FAR_OUT)
	var pack: FoePack = FoePack.new()
	var caught: HookCatch = await _launch_at_moth(pack)
	var first: Vector3 = caught.point
	var bites: Array[Vector3] = []
	_hook.bit.connect(func(what: HookCatch) -> void:
		bites.append(what.point)
		assert_vector(what.point).is_equal(what.loose.global_position))
	await _until(func() -> bool: return not bites.is_empty())
	assert_bool(first.is_equal_approx(caught.point)).is_false()
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	_is_free()


func test_removal_by_a_bite_listener_never_claims_controls() -> void:
	await _start(FAR_OUT)
	var pack: FoePack = FoePack.new()
	await _launch_at_moth(pack)
	_hook.bit.connect(func(_what: HookCatch) -> void: pack.free(), CONNECT_ONE_SHOT)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(is_instance_valid(pack)).is_false()
	_is_free()
