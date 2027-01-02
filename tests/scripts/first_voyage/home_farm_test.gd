extends GameTestSuite
## The goats, the hens and the inn's fire (#1239): one of each a day however often you load, nothing
## spent without something to show for it, and a recipe that is new until it has been read.

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")
const Cooking = preload("res://scripts/first_voyage/days/hearth_cooking.gd")
const HomeGoats = preload("res://scripts/first_voyage/days/home_goats.gd")
const FiresideBook = preload("res://scripts/first_voyage/fireside_book.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const MorningFind = preload("res://scripts/first_voyage/days/morning_find.gd")

var _prefix: String = "user://first_voyage_farm_%d" % OS.get_process_id()


func after() -> void:
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [_prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
	Game.dialogue.restore({})
	Game.pockets.reset()


func test_recipes_go_at_the_back_and_are_new_until_read() -> void:
	var pages: DayPages = DayPages.new()
	assert_bool(pages.write(DayPages.INN_MILK)).is_true()
	pages.write(DayPages.FISH)
	assert_array(pages.to_read()).is_equal([DayPages.FISH, DayPages.INN_MILK])
	for page: StringName in DayPages.RECIPES:
		var recipe: Recipe = DayPages.RECIPES[page]
		assert_str(recipe.id).is_equal(page)
		assert_bool(ResourceLoader.exists(pages.spread(page))).is_true()
		Game.dialogue.set_flag(recipe.unread_flag)
		assert_bool(DayPages.has_new_recipe()).is_true()
		Game.dialogue.set_flag(recipe.unread_flag, 0)
	assert_bool(DayPages.has_new_recipe()).is_false()


func test_the_book_at_the_bay_fire_opens_with_an_inn_recipe_in_it() -> void:
	var pages: DayPages = DayPages.new()
	pages.write(DayPages.LUNCH)
	for page: StringName in DayPages.RECIPES:
		pages.write(page)
		Game.dialogue.set_flag((DayPages.RECIPES[page] as Recipe).learned_by)
	var book: FiresideBook = FiresideBook.new()
	auto_free(book)
	add_child(book)
	var stand: Node3D = Node3D.new()
	auto_free(stand)
	add_child(stand)
	book.mount(stand)
	book.open(Broth.new(), [], pages)
	assert_object(book.reading).is_not_null()
	Game.dialogue.restore({})


func test_a_day_with_the_goats_and_an_evening_at_the_fire() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = _prefix
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	var goats: HomeGoats = run.days.life.goats
	var me: Player3D = run.player

	# Kale is one bunch a morning, and loading doesn't grow another.
	run.days.go_to(9 * 60)
	_pick(run, goats.patch)
	assert_int(Belongings.carried(me, &"sea_kale")).is_equal(1)
	run._load_checkpoint()
	assert_int(Belongings.carried(me, &"sea_kale")).is_equal(1)
	assert_bool(_is_there(run, goats.patch)).is_false()

	# Lying in the way, she isn't a wall to be climbed by walking into her.
	assert_bool(goats.nanny.is_lying()).is_true()
	var beside: Vector3 = goats.nanny.global_position + goats.nanny.global_basis.x * 0.72
	me.global_position = beside + Vector3.UP * 0.05
	await physics_ticks(runner, 20)
	assert_vector(me.shore.mantle_offset(goats.nanny.global_position - me.global_position)) \
			.is_equal(Vector3.ZERO)

	# Fed today, she waits to be milked, and still does after loading.
	assert_bool(goats.nanny.mood == Goat.Mood.WAITING).is_false()
	# Quitting between putting it down and her eating it doesn't cost you the bunch.
	assert_str(goats.milking.prompt()).is_equal("Put down the kale")
	goats.milking.use()
	assert_int(Belongings.carried(me, &"sea_kale")).is_zero()
	assert_bool(goats.is_fed()).is_false()
	# It is hers now: nobody keeps the kale and has the milk too.
	var laid: Array[Node] = goats.milking.get_parent().get_children().filter(
			func(child: Node) -> bool: return child is Pickup3D)
	assert_int(laid.size()).is_equal(1)
	assert_bool((laid[0].get_node(^"Interactable") as Interactable3D).enabled).is_false()
	run._save()
	run._load_checkpoint()
	goats.place()
	for lying: Dictionary in HomeKeeper.loose_in(run.world):
		assert_str(str(HomeKeeper.part_of(lying, "item"))).not_contains("sea_kale")
	assert_int(goats.nanny.mood).is_equal(Goat.Mood.WAITING)
	me.global_position = goats.milking._seat.global_position
	assert_str(goats.milking.prompt()).is_equal("Milk the goat")
	# No saving with both hands on her.
	goats.milking.use()
	assert_bool(goats.milking.is_busy).is_true()
	assert_str(run.why_not()).is_not_empty()
	goats.milking._fill_the_bottle()
	await physics_ticks(runner, 90)
	assert_bool(goats.milking.is_busy).is_false()
	assert_bool(me.controls_enabled).is_true()
	assert_int(Belongings.carried(me, &"milk")).is_equal(1)
	run._load_checkpoint()
	goats.place()
	assert_int(Belongings.carried(me, &"milk")).is_equal(1)
	assert_bool(goats.is_milked()).is_true()
	assert_int(goats.nanny.mood).is_not_equal(Goat.Mood.WAITING)

	# An egg, and no other until the second morning.
	_pick(run, run.hearth.egg)
	assert_int(Belongings.carried(me, &"ember_egg")).is_equal(1)
	_sleep(run, 1)
	assert_bool(_is_there(run, run.hearth.egg)).is_false()
	_sleep(run, 1)
	assert_bool(_is_there(run, run.hearth.egg)).is_true()

	# Milk alone is no use. With honey as well the fire offers the dish.
	var fire: Cooking = run.hearth.cooking
	me.global_position = fire._stand.global_position
	assert_str(fire.prompt()).is_equal("Make ember eggs")
	Belongings.give(me, &"meadow_honey")
	assert_str(fire.prompt()).is_equal("Make honeyed milk")
	# The chair is within reach of the fire as well. Whichever is nearer has the button.
	await physics_ticks(runner, 4)
	assert_str(run._seat_action()).is_empty()
	me.global_position = run.hearth.seat._seat.global_position + run.hearth.global_basis.x * 0.6 \
			+ Vector3.UP * 0.05
	await physics_ticks(runner, 12)
	assert_str(run._seat_action()).is_equal(run.hearth.seat.prompt_text)
	me.global_position = fire._stand.global_position
	# Nothing in the pan yet, so you can think better of it and lose nothing.
	fire.use()
	await _until(runner, func() -> bool: return fire._is_ready_for_more)
	assert_str(run.why_not()).is_not_empty()
	fire._finish()
	assert_bool(me.controls_enabled).is_true()
	assert_int(Belongings.carried(me, &"milk")).is_equal(1)

	# Taken off on gold it is a better dish than one left to go past it.
	var caught: int = await _cook(runner, fire, true)
	assert_int(Belongings.carried(me, &"milk")).is_zero()
	assert_int(Belongings.carried(me, &"meadow_honey")).is_zero()
	assert_int(Belongings.carried(me, &"honeyed_milk")).is_equal(1)
	assert_bool(run.days.pages.written.has(DayPages.INN_MILK)).is_true()
	assert_bool(DayPages.has_new_recipe()).is_true()
	run._load_checkpoint()
	assert_int(Belongings.carried(me, &"honeyed_milk")).is_equal(1)
	assert_bool(run.days.pages.written.has(DayPages.INN_MILK)).is_true()
	assert_bool(DayPages.has_new_recipe()).is_true()
	run.notes.read_pages(run.days.pages, "")
	assert_bool(DayPages.has_new_recipe()).is_false()
	run.notes.page.hide()

	me.global_position = fire._stand.global_position
	Belongings.take(me, &"honeyed_milk")
	Belongings.give(me, &"milk")
	Belongings.give(me, &"meadow_honey")
	assert_int(await _cook(runner, fire, false)).is_less(caught)
	assert_int(caught).is_equal(ItemInstance.MAX_QUALITY)
	# Everybody who might be given one has something to say for it.
	run.days.go_to(19 * 60)
	await physics_ticks(runner, 4)
	assert_array(run._who_might_eat()).is_not_empty()
	Belongings.take(me, &"honeyed_milk")
	for who: StringName in Cooking.THANKS:
		if run.days.village.is_about(who):
			for dish: StringName in DayPages.RECIPES:
				await _give_and_hear(runner, run, who, dish)
	# Made before: nothing new to read.
	assert_bool(DayPages.has_new_recipe()).is_false()


func _give_and_hear(runner: GdUnitSceneRunner, run: IslandRun, who: StringName, item: StringName) -> void:
	var fire: Cooking = run.hearth.cooking
	var body: Crewmate = run.days.village.residents[who].body
	Belongings.give(run.player, item)
	run.player.global_position = body.global_position + Vector3(0.9, 0, 0)
	await physics_ticks(runner, 3)
	run.player.face_towards(body.global_position)
	assert_str(run._action()).is_equal(fire.prompt())
	assert_str(fire.prompt()).contains("Give " + body.person.display_name)
	# A press straight after cooking is taken for one too many, and keeps the dish.
	if fire._has_just_finished:
		fire.use()
		assert_int(Belongings.carried(run.player, item)).is_equal(1)
		await _until(runner, func() -> bool: return not fire._has_just_finished)
	run._use()
	assert_int(Belongings.carried(run.player, item)).is_zero()
	assert_bool(body.head.is_busy()).is_true()


func _cook(runner: GdUnitSceneRunner, fire: Cooking, on_gold: bool) -> int:
	fire.use()
	await _until(runner, func() -> bool: return fire._is_ready_for_more)
	while fire._next_in() != null:
		fire._add(fire._next_in())
		await _until(runner, func() -> bool: return fire._is_ready_for_more)
	# The pan's own clock, without the wait.
	while not fire.session.ready() or (fire.session.golden() and not on_gold):
		fire.session.pan.tick(0.25)
	fire._lift_off()
	await _until(runner, func() -> bool: return not fire.is_busy)
	return fire.session.stars


func _until(runner: GdUnitSceneRunner, done: Callable) -> void:
	for i: int in 400:
		if done.call():
			return
		await physics_ticks(runner, 3)
	assert_bool(false).override_failure_message("It never came to an end.").is_true()


func _pick(run: IslandRun, what: MorningFind) -> void:
	run.player.global_position = run.home.finds.source(what.id).at
	assert_str(run.home.prompt()).is_equal(what.action)
	run.home.finds.use()
	run._save()


func _is_there(run: IslandRun, what: MorningFind) -> bool:
	return run.home.finds.is_there(run.home.finds.source(what.id))


func _sleep(run: IslandRun, mornings: int) -> void:
	var goal: int = run.home.days.morning_day() + mornings
	while run.home.days.morning_day() < goal:
		run.home.days.rest()
