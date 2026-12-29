extends GameTestSuite
## The rules of The Shelf (#1154): nothing can be had twice by loading or sleeping, the things
## that matter can't be sold, and none of it is needed to finish.

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const Days = preload("res://scripts/first_voyage/home_shelf/voyage_days.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const SHOP: Shop = preload("res://data/shops/voyage_store.tres")

var _prefix: String = "user://first_voyage_shelf_%d" % OS.get_process_id()


func after() -> void:
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [_prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
	Game.dialogue.restore({})
	Game.pockets.reset()


func test_an_old_voyage_opens_and_an_unknown_section_is_carried_through() -> void:
	var book: Logbook = Logbook.new()
	book.prefix = _prefix
	book.sections["clock"] = {"minutes": 540}
	assert_bool(book.keep({}, {}, Vector3.ZERO)).is_true()
	var again: Logbook = Logbook.new()
	again.prefix = _prefix
	again.resume()
	assert_bool(again.section("never_heard_of_it").is_empty()).is_true()
	again.sections["pockets"] = {"coins": 3}
	again.keep({}, {}, Vector3.ZERO)
	var third: Logbook = Logbook.new()
	third.prefix = _prefix
	third.resume()
	assert_int(int(str(third.section("clock")["minutes"]).to_float())).is_equal(540)
	# A voyage from before there were sections.
	var old: Dictionary = SaveGame.read("%s_%d.save" % [_prefix, VoyageSlots.current])
	old.erase("sections")
	SaveGame.put(old, "%s_%d.save" % [_prefix, VoyageSlots.current])
	assert_bool(third.resume().is_empty()).is_false()
	assert_bool(third.sections.is_empty()).is_true()


func test_what_is_gathered_after_the_repair_is_not_offered_to_the_boat() -> void:
	var book: Logbook = Logbook.new()
	for material: String in Logbook.MATERIALS:
		book.boat_leaks = func() -> bool: return true
		book.leak_seen = func() -> bool: return false
		assert_str(book.kept_words(material)).not_contains("boat")
		book.leak_seen = func() -> bool: return true
		assert_str(book.kept_words(material)).contains("boat")
		book.boat_leaks = func() -> bool: return false
		assert_str(book.kept_words(material)).not_contains("boat")


func test_jo_never_pays_more_than_she_asks_and_trades_no_keepsake() -> void:
	assert_array(SHOP.problems(StoryRegistry.load_default())).is_empty()
	for piece: HutPiece in HutPiece.load_all():
		if piece.keepsake != &"":
			assert_object(SHOP.want_for(piece.keepsake)).is_null()
			assert_str(piece.item).is_empty()
			assert_str(piece.take_prompt).is_empty()
		for place: StringName in piece.places:
			assert_bool(place in HutPoints.NAMES or place in HutPoints.RESERVED).is_true()


func test_finds_the_hut_and_the_purse_stay_in_step() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = _prefix
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	var home: IslandRun.HomeShelf = run.home
	var bag: Toolbar = run.player.toolbar
	assert_array(home.shelf.points.missing()).is_empty()
	assert_bool(bag.has_tool(Grapple.TOOL.id)).is_false()

	# Every find can be reached without the boat taking the button, and the boat never loses it.
	for glass: String in ["sea_glass_0", "sea_glass_1", "sea_glass_2"]:
		run.player.global_position = home.finds.source(glass).at
		assert_str(run._action()).is_equal(home.finds.source(glass).prompt)
	var hook: Marker3D = home.shelf.points.point(&"Mooring")
	# Use the actual planks, not the water outside the edge of the pier.
	run.player.global_position = hook.global_position + Vector3(0.36, 0, 0.42)
	Belongings.give(run.player, &"glass_float")
	assert_str(run._action()).is_equal(home.shelf.piece(&"glass_float").put_prompt)
	Belongings.take(run.player, &"glass_float")
	home.finds.source("sea_glass_0").at = DayRowing.WEST_PIER
	run.player.global_position = home.finds.source("sea_glass_0").at
	assert_bool(run.rowing.can_board()).is_true()
	assert_str(run._action()).is_equal(run._boat_action())

	# Loading before a find was picked up puts it back there and nowhere else.
	run._save()
	run.player.global_position = home.finds.source("amber").at
	assert_str(home.prompt()).is_equal(home.finds.source("amber").prompt)
	home.finds.use()
	assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(1)
	assert_bool(home.finds.is_there(home.finds.source("amber"))).is_false()
	run._load_checkpoint()
	assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(1)

	# Selling, then loading a voyage from before the sale, keeps one or the other.
	var before: Dictionary = SaveGame.read("%s_%d.save" % [_prefix, VoyageSlots.current])
	var sale: ShopSession = ShopSession.new(SHOP)
	sale.player = run.player
	assert_int(sale.sell(&"amber_bee")).is_equal(ShopSession.Result.SOLD)
	assert_int(Game.pockets.coins).is_equal(8)
	SaveGame.put(before, "%s_%d.save" % [_prefix, VoyageSlots.current])
	run._load_checkpoint()
	assert_int(Game.pockets.coins).is_equal(0)
	assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(1)

	# Round and round with Jo makes nothing.
	for lap: int in 3:
		assert_int(sale.sell(&"amber_bee")).is_equal(ShopSession.Result.SOLD)
		assert_int(sale.buy(&"amber_bee")).is_equal(ShopSession.Result.BOUGHT)
		await physics_ticks(runner, 2)
		assert_int(sale.buy(&"amber_bee")).is_equal(ShopSession.Result.NOT_FOR_SALE)
		assert_int(Game.pockets.coins).is_equal(0)
		assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(1)
	sale.close()

	# In the window it's out of your hands, and still there after loading.
	var cup: Node3D = home.shelf._mug
	var usual: Vector3 = cup.global_position
	var amber: HutPiece = home.shelf.piece(&"amber_bee")
	assert_bool(home.shelf.put(amber, &"Window")).is_true()
	assert_bool(home.shelf.put(amber, &"Window")).is_false()
	assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(0)
	assert_str(home.journal()).is_not_empty()
	run._load_checkpoint()
	assert_object(home.shelf.at(&"Window")).is_same(amber)
	assert_int(Belongings.carried(run.player, &"amber_bee")).is_equal(0)

	# The button goes to its twin and never leaves.
	Game.pockets.keep(&"crab_button")
	assert_bool(home.shelf.put(home.shelf.piece(&"crab_button"), &"Tin")).is_true()
	assert_bool(home.shelf.take_down(&"Tin")).is_false()
	run._load_checkpoint()
	assert_bool(Game.pockets.has(&"crab_button")).is_true()
	assert_object(home.shelf.at(&"Tin")).is_not_null()

	# Berries come back on the second morning, one lot, however long you sleep.
	var bush: String = "home_berries_1"
	run.player.global_position = home.finds.source(bush).at
	home.finds.use()
	assert_int(Belongings.carried(run.player, &"blackberries")).is_equal(1)
	_sleep(home.days, 1)
	assert_bool(cup.global_position.is_equal_approx(usual)).is_false()
	assert_bool(home.finds.is_there(home.finds.source(bush))).is_false()
	run._save()
	run._load_checkpoint()
	assert_bool(home.finds.is_there(home.finds.source(bush))).is_false()
	_sleep(home.days, 7)
	assert_bool(home.finds.is_there(home.finds.source(bush))).is_true()
	run.player.global_position = home.finds.source(bush).at
	home.finds.use()
	assert_bool(home.finds.is_there(home.finds.source(bush))).is_false()
	assert_int(Belongings.carried(run.player, &"blackberries")).is_equal(2)
	assert_bool(home.finds.is_there(home.finds.source("amber"))).is_false()

	# Taking the shortcut is optional. The box and fruit can both be claimed in
	# one descent. Only fruit grows back, even when loading during the lid lift.
	var box: IslandRun.HomeShelf.Finds.Source = home.finds.source("ledge_chest")
	var bramble: IslandRun.HomeShelf.Finds.Source = home.finds.source("bean_row_bramble")
	run.player.global_position = box.at
	assert_str(run._action()).is_equal(box.prompt)
	home.finds.use()
	run._load_checkpoint()
	assert_int(Belongings.carried(run.player, box.item)).is_equal(1)
	assert_bool(home.finds.is_there(box)).is_false()
	run.player.global_position = bramble.at
	assert_str(run._action()).is_equal(bramble.prompt)
	var picked: int = Belongings.carried(run.player, bramble.item)
	home.finds.use()
	run._load_checkpoint()
	assert_int(Belongings.carried(run.player, bramble.item)).is_equal(picked + 1)
	assert_bool(bramble.shown.visible).is_false()
	_sleep(home.days, 2)
	assert_bool(bramble.shown.visible).is_true()
	assert_bool(home.finds.is_there(box)).is_false()

	# A sealant is the boat's until she's mended, then it stops the leak once.
	run.book.stores.assign(["wax"])
	assert_bool(home.shelf.seal_roof("wax")).is_false()
	run.hull.discover()
	run.hull.apply_patch("resin")
	assert_bool(run.hull.is_repaired()).is_true()
	assert_bool(home.shelf.seal_roof("wax")).is_true()
	assert_bool(run.book.stores.is_empty()).is_true()
	run._load_checkpoint()
	assert_bool(home.shelf.roof_is_sound()).is_true()
	assert_bool(bag.has_tool(Grapple.TOOL.id)).is_true()

	# The same pail becomes a seat after a night. Refreshing twice or loading
	# the voyage must never flip it back over or shift it a second time.
	var pail: Node3D = home.shelf._leak._bucket
	var upright: Vector3 = pail.global_basis.y.normalized()
	_sleep(home.days, 1)
	assert_float(pail.global_basis.y.normalized().dot(upright)).is_less(-0.99)
	var seat: Transform3D = pail.global_transform
	run._save()
	run._load_checkpoint()
	assert_bool(pail.global_transform.is_equal_approx(seat)).is_true()

	# None of it asked for a coin.
	assert_int(Game.pockets.coins).is_equal(0)


func _sleep(days: Days, mornings: int) -> void:
	var goal: int = days.morning_day() + mornings
	while days.morning_day() < goal:
		days.rest()
