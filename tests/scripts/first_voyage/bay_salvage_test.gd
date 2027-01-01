extends GameTestSuite

const Wreck = preload("res://scripts/first_voyage/bay_wreck.gd")


func test_a_meal_buys_time_but_losing_the_distraction_releases_both_hands() -> void:
	var hero := new_player_3d_on_floor()
	var world := hero.get_parent() as Node3D
	var base := Wreck.CRAB.instantiate() as Node3D
	base.set_script(Wreck.Guard)
	base.get_node(^"Sounds").set_script(Wreck.Guard.RockclawSounds)
	var crab := base as Wreck.Guard
	crab.position = Vector3(4, 0, 0)
	world.add_child(crab)
	var beam := Wreck.Salvage.new()
	world.add_child(beam)
	var runner: GdUnitSceneRunner = scene_runner(world)
	crab.guard_timber()
	beam.build(hero)
	await physics_ticks(runner, 4)
	# Neither circling around it nor its one-bite demonstration is a meal.
	assert_bool(crab.can_salvage()).is_false()
	var meals: Array[bool] = []
	crab.fish_taken.connect(func() -> void: meals.append(true))
	var wreck := Wreck.new()
	world.add_child(wreck)
	wreck.add_child(wreck.bow)
	wreck.set_process(false)
	wreck.guard = crab
	wreck._strand = crab.global_position
	var drop := preload("res://scripts/first_voyage/gull_drop.gd").new()
	world.add_child(drop)
	drop.begin(wreck, hero)
	assert_bool(hero.controls_enabled).is_false()
	assert_bool(is_instance_valid(crab.washed)).is_false()
	drop.release()
	var sample := crab.washed
	drop.release()
	assert_bool(crab.washed == sample).is_true()
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(hero.camera_rig.camera.current).is_true()
	assert_bool(crab.drop_time < 0.0).is_true()
	assert_bool(crab._go_to_food(hero)).is_true()
	assert_bool(crab.is_eating()).is_true()
	assert_bool(crab.can_salvage()).is_false()
	# Even while the sample moves off the sand it remains claimed. Only
	# the player's bait can open a salvage window.
	crab._eat(crab._meal_seconds * .5)
	assert_bool(sample.claimed).is_true()
	assert_bool(crab.can_salvage()).is_false()
	assert_bool((sample.get_parent() as Node3D).global_transform.is_finite()).is_true()
	crab._eat(2.0)
	assert_int(meals.size()).is_zero()
	await physics_ticks(runner, 40)
	var bait := Smell.lay(world, crab.global_position, ItemInstance.new(NetFishing.HERRING))
	assert_bool(crab._go_to_food(hero)).is_true()
	assert_bool(bait.claimed).is_true()
	assert_int(meals.size()).is_equal(1)
	assert_bool(crab.can_salvage()).is_true()
	beam.start(crab)
	await physics_ticks(runner, 10)
	assert_bool(hero.controls_enabled).is_false()
	bait.take()
	await physics_ticks(runner, 4)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(beam.visible).is_true()
	# A fresh throw lets us finish. Finishing cannot leave a pose or input lock.
	Smell.lay(world, crab.global_position, ItemInstance.new(NetFishing.HERRING))
	assert_bool(crab._go_to_food(hero)).is_true()
	beam.start(crab)
	await physics_ticks(runner, 120)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(beam.visible).is_false()
	assert_bool(beam.active).is_false()
	assert_bool(crab.is_eating()).is_true()
