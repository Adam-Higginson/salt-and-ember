extends GameTestSuite

const Wreck = preload("res://scripts/first_voyage/bay_wreck.gd")


func _guard() -> Wreck.Guard:
	var base := Wreck.CRAB.instantiate() as Node3D
	base.set_script(Wreck.Guard)
	base.get_node(^"Sounds").set_script(Wreck.Guard.RockclawSounds)
	return base as Wreck.Guard


func test_a_meal_buys_time_but_losing_the_distraction_releases_both_hands() -> void:
	var hero := new_player_3d_on_floor()
	var world := hero.get_parent() as Node3D
	var crab := _guard()
	crab.position = Vector3(4, 0, 0)
	world.add_child(crab)
	var beam := Wreck.Salvage.new()
	world.add_child(beam)
	var runner: GdUnitSceneRunner = scene_runner(world)
	crab.guard_timber()
	beam.build(hero)
	await physics_ticks(runner, 4)
	# Neither circling around it nor its demonstration is a distraction.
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
	crab._eat(crab._meal_seconds * .5)
	assert_bool(crab.is_eating()).is_false()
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


func test_only_landed_blows_return_the_runner_and_defeat_takes_priority() -> void:
	var hero := new_player_3d_on_floor()
	var world := hero.get_parent() as Node3D
	var crab := _guard()
	crab.position = Vector3(0, 0, 1.3)
	world.add_child(crab)
	crab.guard_timber()
	crab.retry_sand = Vector3(12, 0, 0)
	var runner: GdUnitSceneRunner = scene_runner(world)
	crab.set_physics_process(false)
	var foe := duellist_of(hero)
	foe.has_an_ending = true
	await physics_ticks(runner, 4)
	var full := foe.hearts.halves
	assert_bool(crab._can_hit()).is_true()
	hero.dodged.emit(DodgeMove.new())
	crab._on_attacked()
	await physics_ticks(runner, 30)
	assert_int(foe.hearts.halves).is_equal(full)
	assert_float(hero.global_position.distance_to(crab.retry_sand)).is_greater(2.0)
	crab._on_attacked()
	crab._on_attacked()
	assert_int(foe.hearts.halves).is_equal(full - 1)
	await physics_ticks(runner, 70)
	assert_float(hero.global_position.distance_to(crab.retry_sand)).is_less(.25)
	assert_bool(hero.controls_enabled).is_true()
	place_player_3d(runner, crab.global_position - crab.global_basis.z * 1.5)
	assert_bool(foe.is_invulnerable()).is_false()
	assert_bool(crab._can_hit()).is_true()
	foe.hearts.hurt(foe.hearts.halves - 1)
	crab._on_attacked()
	await physics_ticks(runner, 30)
	assert_int(foe.hearts.halves).is_zero()
	assert_bool(foe.is_down).is_true()
	assert_float(hero.global_position.distance_to(crab.retry_sand)).is_greater(2.0)


func test_even_a_clear_sprint_cannot_reach_the_plank_during_the_sample() -> void:
	var hero := new_player_3d_on_floor()
	var world := hero.get_parent() as Node3D
	var crab := _guard()
	crab.position = Vector3(0, 0, 4)
	world.add_child(crab)
	crab.guard_timber()
	var runner: GdUnitSceneRunner = scene_runner(world)
	crab.set_physics_process(false)
	await physics_ticks(runner, 4)
	# Give the runner a head start, already at top speed, with no rocks in the way.
	place_player_3d(runner, Vector3(0, 0, 11))
	crab.washed = Smell.lay(world, crab.global_position, ItemInstance.new(NetFishing.HERRING))
	assert_bool(crab._go_to_food(hero)).is_true()
	assert_bool(crab.eating_sample()).is_true()
	var step := 1.0 / Engine.physics_ticks_per_second
	while hero.position.z > 3.0 and crab.eating_sample():
		hero.position.z -= hero.speed * hero.sprint_factor * step
		crab._fight(step)
		assert_bool(crab.can_salvage()).is_false()
	assert_bool(crab.eating_sample()).is_false()
	assert_bool(crab.washed.is_in_group(Smell.GROUP)).is_false()
