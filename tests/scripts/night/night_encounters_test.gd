extends GameTestSuite
## Story fights must leave inventory alone even though the Hollow uses the
## shore combat rules. Only a victory should pay and release the checkpoint.

const Encounters = preload("res://scripts/night/night_encounters.gd")
const TOMATO: Item = preload("res://data/items/tomato.tres")


func after_test() -> void:
	Game.crafts.reset()
	Game.dialogue.reset()


func test_retrying_the_ambush_does_not_pay_for_a_loss_or_leave_a_dangling_target() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var stage: Node3D = hero.get_parent() as Node3D
	stage.position = Encounters.BRIAR * Vector3(1, 0, 1)
	hero.position = Vector3(2, 0, 0)
	var night: Encounters = Encounters.new()
	stage.add_child(night)
	var runner: GdUnitSceneRunner = scene_runner(stage)
	await physics_ticks(runner, 4)
	night.setup(stage, hero)
	var fighter: Duellist = duellist_of(hero)
	var before: int = Game.crafts.xp(Crafts.COMBAT)
	night.start_briar()
	var lock: LockOn = hero.get_node(^"LockOn") as LockOn
	lock.press()
	assert_object(lock.target).is_same(night.briar)
	fighter.receive_hit(100, night.briar.global_position)
	assert_bool(fighter.hearts.is_empty()).is_false()
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(before)
	assert_object(fighter.woodland_opponent).is_same(night.briar)
	night.reset()
	await physics_ticks(runner, 2)
	assert_object(lock.target).is_null()
	assert_object(fighter.woodland_opponent).is_null()
	assert_bool((hero.get_node(^"InteractionDetector") as InteractionDetector3D).duelling).is_false()


func test_quay_defeat_retries_without_loss_then_victory_releases_the_player() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var stage: Node3D = hero.get_parent() as Node3D
	stage.position = Encounters.QUAY
	hero.position = Vector3(0, 0, 3)
	var night: Encounters = Encounters.new()
	stage.add_child(night)
	var runner: GdUnitSceneRunner = scene_runner(stage)
	await physics_ticks(runner, 4)
	night.setup(stage, hero)
	var fighter: Duellist = duellist_of(hero)
	var before: int = Game.crafts.xp(Crafts.COMBAT)
	var wins: Array[int] = []
	night.cleared.connect(func() -> void: wins.append(1))
	hero.toolbar.add(ItemInstance.new(TOMATO))
	hero.toolbar.add(ItemInstance.new(TOMATO))
	night.start_quay()
	await physics_ticks(runner, 4)
	assert_int(night.phase).is_equal(Encounters.Phase.DUEL)
	var full: int = night.hollow.health_left()
	var inventory: int = hero.toolbar.size()
	for tick: int in 650:
		if night.hollow.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(night.hollow.take_strike()).is_true()
	await physics_ticks(runner, 80)
	fighter.receive_hit(100, night.hollow.global_position)
	await physics_ticks(runner, 3)
	assert_int(hero.toolbar.size()).is_equal(inventory)
	assert_int(night.hollow.health_left()).is_equal(full)
	assert_array(wins).is_empty()
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(before)
	for tick: int in 650:
		if night.hollow.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(night.hollow.take_strike(Vector3.ZERO, full)).is_true()
	await physics_ticks(runner, 240)
	assert_array(wins).contains_exactly([1])
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_greater(before)
	assert_int(night.phase).is_equal(Encounters.Phase.OFF)
	assert_bool((hero.get_node(^"InteractionDetector") as InteractionDetector3D).duelling).is_false()


func test_knocker_can_reach_the_lane_and_the_last_fight_waits_for_the_player() -> void:
	Game.dialogue.reset()
	Game.dialogue.set_flag(StoryEntityId.once_flag(&"nells_step"))
	var scene: PackedScene = load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene
	var world: HomeWaters = scene.instantiate() as HomeWaters
	world.title.enabled = true
	world.title.settle_seconds = 0.1
	world.title.pullback_seconds = 0.4
	world.title.lettering_fade = 0.05
	var shore: HomeWalk = world.get_node(^"Walk") as HomeWalk
	shore.view_talk = &""
	shore.wake_seconds = 0.2
	shore.hold_seconds = 0.5
	shore.hand_over_seconds = 0.3
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	(world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(shore.came_ashore, 8.0)
	await physics_ticks(runner, 4)
	var lane: Path3D = world.get_node(^"NellsWay") as Path3D
	var near_door: Vector3 = lane.curve.get_point_position(lane.curve.point_count - 3)
	var hero: Player3D = place_player_3d(runner, lane.to_global(near_door) + Vector3.UP)
	hero.controls_enabled = true
	var night: Encounters = Encounters.new()
	world.add_child(night)
	night.setup(world, hero)
	night.start_hollow()
	await physics_ticks(runner, 45)
	assert_int(night.phase).override_failure_message("No reveal for %s, feet on floor %s, active %s" %
			[hero.global_position, hero.is_on_floor(), hero.controls_enabled]).is_equal(Encounters.Phase.TURN)
	for tick: int in 720:
		if night.hollow.cycle.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(night.hollow.take_strike(Vector3.ZERO, night.hollow.health_left())).override_failure_message(
			"Hollow at %s could not close on %s" % [night.hollow.global_position, hero.global_position]).is_true()
	await physics_ticks(runner, 220)
	assert_int(night.phase).is_equal(Encounters.Phase.LISTEN)
	assert_object(duellist_of(hero).woodland_opponent).is_null()
	assert_bool(night.hollow.is_physics_processing()).is_false()
