extends GameTestSuite
## The Hollow's fight in stages: each one ends where it should, losing begins
## the same one again for nothing, and a win gives the player back their duels.

const ARENA: PackedScene = preload("res://hollow/drowned_arena.tscn")
const Hollow = preload("res://hollow/hollow.gd")
const NightFlask = preload("res://scripts/night/night_flask.gd")


func test_it_goes_through_its_stages_and_losing_keeps_your_place() -> void:
	Game.new_game()
	var arena: Node3D = ARENA.instantiate() as Node3D
	auto_free(arena)
	var runner: GdUnitSceneRunner = scene_runner(arena)
	await physics_ticks(runner, 3)
	var player: Player3D = arena.get_node("Player") as Player3D
	var hollow: Hollow = arena.get_node("Hollow") as Hollow
	var fight: Reckoning = arena.get_node("Reckoning") as Reckoning
	var fighter: Duellist = duellist_of(player)
	assert_int(fight.stage).is_equal(Reckoning.Act.DUEL)

	# A flask carried into the next stage is full again when that stage is.
	player.toolbar.add(NightFlask.full())
	var slot: int = player.toolbar.selected_index
	fighter.hearts.hurt(1)
	_cut_down(hollow)
	await physics_ticks(runner, 2)
	assert_int(fight.stage).is_equal(Reckoning.Act.DOORS)
	assert_int(fighter.hearts.halves).is_equal(fighter.hearts.max_halves)
	assert_int(hollow.cycle.damage_taken).is_equal(fight.ends[0])
	# Out in the fog there is nothing to lock on to.
	assert_bool(hollow.is_in_group(LockOn.GROUP)).is_false()

	hollow.come_from(Vector3(0, 0, -3))
	assert_bool(hollow.is_in_group(LockOn.GROUP)).is_true()
	(player.get_node(^"LockOn") as LockOn).focus(hollow)
	await physics_ticks(runner, 2)
	var carried: int = player.toolbar.size()
	var flask: VesselContents = player.toolbar.get_item(slot).contents
	flask.remove_item(flask.get_contents()[0])
	hollow.cycle.hold_at = 0
	_open(hollow)
	hollow.cycle.take_strike(10)
	# One that only found room in the bag during this stage is waiting for it again.
	Game.dialogue.set_flag(NightFlask.POURED, NightFlask.IN_BAG)
	fighter.receive_hit(fighter.hearts.max_halves, hollow.global_position)
	await try_again(runner)
	assert_int(fight.stage).is_equal(Reckoning.Act.DOORS)
	assert_int(Game.dialogue.value(NightFlask.POURED)).is_equal(0)
	assert_int(hollow.cycle.damage_taken).is_equal(fight.ends[0])
	assert_int(fighter.hearts.halves).is_equal(fighter.hearts.max_halves)
	assert_int(player.toolbar.size()).is_equal(carried)
	assert_bool(fighter.is_knife_out()).is_true()
	assert_array(player.toolbar.get_item(slot).contents.get_contents()).has_size(1)
	# Locked on when you went down: locked on again as soon as it shows itself.
	for i: int in 600:
		if hollow.present:
			break
		await physics_ticks(runner, 1)
	assert_bool(hollow.present).is_true()
	assert_object(player.lock_target).is_same(hollow)

	_cut_down(hollow)
	await physics_ticks(runner, 2)
	assert_int(fight.stage).is_equal(Reckoning.Act.LAST)
	assert_int(hollow.cycle.blows).is_equal(2)

	var won: Array[bool] = [false]
	fight.won.connect(func() -> void: won[0] = true)
	_cut_down(hollow)
	assert_bool(won[0]).is_true()


func test_it_comes_from_the_door_that_knocked() -> void:
	var arena: Node3D = ARENA.instantiate() as Node3D
	auto_free(arena)
	arena.set("start_at", Reckoning.Act.DOORS)
	var runner: GdUnitSceneRunner = scene_runner(arena)
	await physics_ticks(runner, 5)
	var hollow: Hollow = arena.get_node("Hollow") as Hollow
	var place: DrownedPlace = arena.get_node("Drowned") as DrownedPlace
	var fight: Reckoning = arena.get_node("Reckoning") as Reckoning
	assert_bool(hollow.present).is_false()
	for i: int in 600:
		if hollow.present:
			break
		await physics_ticks(runner, 1)
	assert_bool(hollow.present).is_true()
	assert_float(LockOn.flat_distance(hollow.global_position, place.doorstep(fight.door))) \
			.is_less(1.0)


func _open(hollow: Hollow) -> void:
	hollow.cycle.disengage()
	hollow.cycle.engage()
	hollow.cycle.tick(hollow.cycle.windup_seconds)
	hollow.cycle.parry(true)


# Opens it and strikes, again and again, until this stage will take no more.
func _cut_down(hollow: Hollow) -> void:
	for i: int in 20:
		var before: int = hollow.cycle.damage_taken
		_open(hollow)
		hollow.cycle.take_strike(1000)
		if hollow.is_dead() or hollow.cycle.damage_taken == before:
			return
