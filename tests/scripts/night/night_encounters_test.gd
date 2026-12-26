extends GameTestSuite
## Story fights must leave inventory alone even though the Hollow uses the
## shore combat rules. Only a victory should pay and release the checkpoint.

const Encounters = preload("res://scripts/night/night_encounters.gd")
const TOMATO: Item = preload("res://data/items/tomato.tres")


func after_test() -> void:
	Game.crafts.reset()
	Game.dialogue.reset()


func test_every_way_home_out_of_the_clearing_wakes_the_briarthorn() -> void:
	var home: Vector3 = Duellist.flat_direction(Encounters.CLEARING, Encounters.BRIAR)
	for turn: int in range(-80, 81, 10):
		var way: Vector3 = home.rotated(Vector3.UP, deg_to_rad(turn))
		assert_bool(Encounters.wakes_the_briar(Encounters.CLEARING + way * Encounters.BRIAR_RING)) \
				.override_failure_message("A way past it at %d degrees" % turn).is_true()
	# But not where the night leaves you, by the stone.
	assert_bool(Encounters.wakes_the_briar(Vector3(-16.8, 24.0, 94.6))).is_false()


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
	assert_int(fighter.hearts.halves).is_equal(fighter.hearts.max_halves)
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(before)
	assert_object(fighter.woodland_opponent).is_same(night.briar)
	night.reset()
	await physics_ticks(runner, 2)
	assert_object(lock.target).is_null()
	assert_object(fighter.woodland_opponent).is_null()
	assert_bool(fighter.hearts.is_empty()).is_false()
	assert_bool(hero.controls_enabled).is_true()
	assert_bool((hero.get_node(^"InteractionDetector") as InteractionDetector3D).duelling).is_false()


func test_the_stare_takes_you_away_and_a_win_brings_you_back() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var stage: Node3D = hero.get_parent() as Node3D
	stage.position = Encounters.DOOR
	hero.position = Vector3(3, 0, -4)
	var night: Encounters = Encounters.new()
	stage.add_child(night)
	# The island left behind: one part of it in sight, one already put away.
	var scenery: Node3D = Node3D.new()
	var unseen: Node3D = Node3D.new()
	unseen.visible = false
	stage.add_child(scenery)
	stage.add_child(unseen)
	var runner: GdUnitSceneRunner = scene_runner(stage)
	await physics_ticks(runner, 4)
	night.setup(stage, hero)
	var fighter: Duellist = duellist_of(hero)
	var before: int = Game.crafts.xp(Crafts.COMBAT)
	var ends: Array[StringName] = []
	night.landed.connect(func() -> void: ends.append(&"landed"))
	night.cleared.connect(func() -> void: ends.append(&"cleared"))
	# What has been paid by the time the win is told, which is when it is saved.
	var paid_as_told: Array[int] = []
	night.beaten.connect(func() -> void: paid_as_told.append(Game.crafts.xp(Crafts.COMBAT)))
	hero.toolbar.add(ItemInstance.new(TOMATO))
	hero.toolbar.add(ItemInstance.new(TOMATO))
	var carried: int = hero.toolbar.size()
	night.start_hollow()
	await physics_ticks(runner, 6)
	assert_int(night.phase).is_equal(Encounters.Phase.TURN)
	# You can move all the while it looks at you, and until it has you.
	assert_bool(hero.controls_enabled).is_true()
	await _until(runner, func() -> bool: return not hero.controls_enabled)
	assert_int(night.stalk.beat).is_equal(NightStalk.Beat.LEAP)
	await _until(runner, func() -> bool: return hero.controls_enabled)
	assert_int(night.phase).is_equal(Encounters.Phase.AWAY)
	assert_float(hero.global_position.y).is_greater(Encounters.DOOR.y + 100.0)
	# It stops being drawn and run; you don't.
	assert_bool(scenery.visible).is_false()
	assert_int(scenery.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(hero.can_process()).is_true()
	assert_bool(hero.is_visible_in_tree()).is_true()

	# Losing there costs nothing and leaves you there.
	fighter.receive_hit(100, night.crossing.foe.global_position)
	await physics_ticks(runner, 3)
	assert_int(hero.toolbar.size()).is_equal(carried)
	assert_float(hero.global_position.y).is_greater(Encounters.DOOR.y + 100.0)
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(before)

	var foe: Encounters.Hollow = night.crossing.foe
	foe.cycle.hold_at = 0
	foe.cycle.opening_limit = 0
	foe.cycle.engage()
	foe.cycle.tick(foe.cycle.windup_seconds)
	foe.cycle.parry()
	foe.take_strike(Vector3.ZERO, foe.cycle.health)
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_greater(before)
	var paid: int = Game.crafts.xp(Crafts.COMBAT)
	assert_array(paid_as_told).contains_exactly([paid])
	await _until(runner, func() -> bool: return ends.has(&"cleared"))
	assert_array(ends).contains_exactly([&"landed", &"cleared"])
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(paid)
	assert_int(night.phase).is_equal(Encounters.Phase.OFF)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(scenery.visible).is_true()
	assert_bool(unseen.visible).is_false()
	assert_int(scenery.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_object(hero.camera_rig.camera.environment).is_null()
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index(Ambience.BUS))).is_false()
	assert_bool((hero.get_node(^"InteractionDetector") as InteractionDetector3D).duelling).is_false()


func test_running_from_the_knocker_or_turning_it_away_only_puts_it_off() -> void:
	var hero: Player3D = new_player_3d_on_floor()
	var stage: Node3D = hero.get_parent() as Node3D
	stage.position = Encounters.DOOR
	hero.position = Vector3(3, 0, -4)
	var night: Encounters = Encounters.new()
	stage.add_child(night)
	var runner: GdUnitSceneRunner = scene_runner(stage)
	await physics_ticks(runner, 4)
	night.setup(stage, hero)
	var fighter: Duellist = duellist_of(hero)
	var whole: int = fighter.hearts.halves
	night.start_hollow()
	# It charges, whether you are looking or not.
	await _until(runner, func() -> bool: return night.stalk.beat >= NightStalk.Beat.CHASE)

	# Given up part way: everything it took is given back.
	night.reset()
	assert_int(night.stalk.beat).is_equal(NightStalk.Beat.OFF)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index(Ambience.BUS))).is_false()

	night.start_hollow()
	# It charges, whether you are looking or not.
	await _until(runner, func() -> bool: return night.stalk.beat >= NightStalk.Beat.CHASE)
	# As far as you like, as fast as you like.
	hero.position += Vector3(4, 0, -5)
	hero.reset_physics_interpolation()
	var loose: Array[int] = [0]
	var strides: Array[float] = [0.0]
	var was: Array[Vector3] = [night.hollow.global_position]
	await _until(runner, func() -> bool:
		loose[0] += 1
		if night.stalk.beat == NightStalk.Beat.CHASE:
			strides[0] = maxf(strides[0], was[0].distance_to(night.hollow.global_position))
		if is_instance_valid(night.hollow):
			was[0] = night.hollow.global_position
		return night.phase == Encounters.Phase.AWAY)
	assert_int(night.phase).is_equal(Encounters.Phase.AWAY)
	# It ran you down. It was never just somewhere else.
	assert_float(strides[0]).is_between(0.01, 0.6)
	assert_int(loose[0]).is_less(roundi((NightStalk.CAUGHT_BY + 2.0) * 60.0))
	assert_int(fighter.hearts.halves).is_equal(whole)
	assert_bool(fighter.hearts.is_empty()).is_false()


func _until(runner: GdUnitSceneRunner, done: Callable) -> void:
	for tick: int in 1200:
		if done.call():
			return
		await physics_ticks(runner, 1)


func test_the_knocker_turns_on_whoever_comes_up_the_lane() -> void:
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
