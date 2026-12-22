extends GameTestSuite
## The money hunt on the last evening (#840): every bush and lost coin can be
## walked to, pays once, and nobody can spend or lose their way into a corner.

const CottageCleaning = preload("res://scripts/intro/cottage_cleaning.gd")
const Shopping = preload("res://scripts/intro/shopping.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner
var _world: HomeWaters


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	_world = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(_world)
	OpeningFlow.default_beats()[0].prepare.call(_world)
	_world.walk.view_talk = HomeWalk.VIEW_TALK
	_world.walk.hand_over_seconds = 0.1
	_world.walk.hold_seconds = 0.0
	_world.title.settle_seconds = 0.05
	_world.title.pullback_seconds = 0.1
	_world.title.lettering_fade = 0.05
	_runner = scene_runner(_world)
	hold_islanders_still(_world)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 45)
	_world.walk.conversation.stop()
	await physics_ticks(_runner, 45)


func after_test() -> void:
	# Models swapped out of the hand are freed at the end of the frame.
	await get_tree().process_frame
	Game.pockets.reset()
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_every_bush_and_coin_can_be_walked_to_and_taken() -> void:
	_send_shopping()
	var player: Player3D = _world.walk.player
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	for thing: Node3D in _bushes() + _coins():
		var start: Vector3 = _nearest_path(thing.global_position)
		place_player_3d(_runner, start + Vector3.UP * 1.2)
		await physics_ticks(_runner, 35)
		var reached: bool = await walk_to_3d(_runner, player, thing.global_position, 360, 1.15)
		assert_bool(reached).override_failure_message("%s: stopped at %s, it is at %s, from %s" % [
				thing.name, player.global_position, thing.global_position, start]).is_true()
		player.face_towards(thing.global_position)
		await physics_ticks(_runner, 6)
		var before: int = Game.pockets.coins
		assert_str(detector.interact_prompt()).override_failure_message(
				"%s says '%s'" % [thing.name, detector.interact_prompt()]).starts_with("Pick")
		assert_bool(detector.try_interact()).is_true()
		if thing is LooseCoins:
			assert_int(Game.pockets.coins).is_equal(before + (thing as LooseCoins).coins)
	assert_int(_carried()).is_equal(_bushes().size())


func test_coins_pay_once_however_often_the_voyage_is_loaded() -> void:
	var find: LooseCoins = _coins()[0] as LooseCoins
	assert_bool(find.pick_up(_world.walk.player)).is_true()
	assert_bool(find.pick_up(_world.walk.player)).is_false()
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(find.visible).is_false()
	assert_bool(find.pick_up(_world.walk.player)).is_false()
	assert_int(Game.pockets.coins).is_equal(find.coins)


# What you carry isn't saved. Sold berries stay sold; lost ones grow back.
func test_sold_bushes_stay_bare_and_unsold_ones_grow_back_on_loading() -> void:
	var player: Player3D = _world.walk.player
	for thing: Node3D in _bushes():
		assert_bool((thing as Gatherable3D).pick(player)).is_true()
	var store: ShopSession = ShopSession.new(Shop.load_shop(&"general_store"))
	store.player = player
	assert_int(store.sell(&"blackberries")).is_equal(ShopSession.Result.SOLD)
	store.close()
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.restore(saved)
	assert_int(_bare()).is_equal(_bushes().size())
	while _carried() > 0:
		for index: int in Toolbar.SLOT_COUNT:
			var held: ItemInstance = player.toolbar.get_item(index)
			if held != null and held.item.id == &"blackberries":
				player.toolbar.take_item(index)
	Game.dialogue.restore(saved)
	assert_int(_bare()).is_equal(1)


# Buying everything on every shelf first must still leave the shopping within reach.
func test_the_island_holds_more_money_than_the_shops_can_take() -> void:
	var income: int = 0
	for thing: Node3D in _coins():
		income += (thing as LooseCoins).coins
	var store: Shop = Shop.load_shop(&"general_store")
	income += _bushes().size() * store.want_for(&"blackberries").pays
	for node: Node in get_tree().get_nodes_in_group(SideJob.GROUP):
		income += (node as SideJob).pays
	for node: Node in _world.find_children("*", "Node3D", true, false):
		var chest: TreasureChest = node as TreasureChest
		if chest != null:
			income += chest.coins
	var spending: int = 0
	for shop: Shop in [store, Shop.load_shop(&"fishmonger")]:
		for row: ShopStock in shop.stock:
			assert_int(row.stock_count).override_failure_message(
					"%s never runs out, so it could take every coin" % row.item).is_greater(0)
			spending += row.price * row.stock_count
	assert_int(income).is_greater_equal(spending)


func test_every_job_can_be_had_and_paid_before_supper() -> void:
	_send_shopping()
	var talk: Conversation = _world.walk.conversation
	var player: Player3D = _world.walk.player
	var givers: Dictionary[StringName, NodePath] = {
		&"crabs": ^"Islanders/Fisherman", &"veg": ^"Islanders/Gardener",
	}
	for id: StringName in givers:
		var who: Crewmate = _world.get_node(givers[id]) as Crewmate
		var job: SideJob = SideJob.find(get_tree(), id)
		assert_bool(who.is_present()).is_true()
		await _ask_for_work(talk, who, player)
		assert_int(job.state()).override_failure_message("%s wasn't offered" % id).is_equal(
				SideJob.State.TAKEN)
		job.finish()
		await _ask_for_work(talk, who, player)
		assert_int(job.state()).override_failure_message("%s wasn't paid" % id).is_equal(
				SideJob.State.PAID)
	var boat: SideJob = SideJob.find(get_tree(), &"boat")
	assert_bool(talk.play(&"out_of_nells", player)).is_true()
	await _hear_out(talk)
	assert_bool(Game.dialogue.is_set(&"home_string_told")).is_true()
	assert_int(boat.state()).is_equal(SideJob.State.TAKEN)
	boat.finish()
	assert_bool(talk.begin(&"clem_kitchen", player)).is_true()
	await _hear_out(talk)
	assert_int(boat.state()).is_equal(SideJob.State.PAID)


# The lamp is asked for after the telescope (#849). With every other shelf bought
# out, what can still be had by then has to cover it.
func test_the_lamp_can_always_be_afforded_after_the_telescope() -> void:
	_send_shopping()
	Game.quests.start(&"home_sail")
	for flag: StringName in [&"home_string_told", Shopping.HERRING, Shopping.SPICE,
			&"home_supper_cut", &"home_supper_served", &"find_hideout_spyglass",
			&"home_lamp_errand", &"home_wood_trip"]:
		Game.dialogue.set_flag(flag)
	for id: StringName in CottageCleaning.WINDOWS.keys() + CottageCleaning.FLOORS.keys():
		Game.dialogue.set_flag(id)
	# The chest looks at the cleaning when you come in, or when a voyage is loaded.
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(_runner, 10)
	var player: Player3D = _world.walk.player
	var talk: Conversation = _world.walk.conversation
	var givers: Dictionary[StringName, NodePath] = {
		&"crabs": ^"Islanders/Fisherman", &"veg": ^"Islanders/Gardener",
		&"boat": ^"Islanders/Twin",
	}
	for id: StringName in givers:
		var who: Crewmate = _world.get_node(givers[id]) as Crewmate
		assert_bool(who.is_present()).is_true()
		await _ask_for_work(talk, who, player)
		var job: SideJob = SideJob.find(get_tree(), id)
		job.finish()
		await _ask_for_work(talk, who, player)
		assert_int(job.state()).override_failure_message("%s wasn't paid" % id).is_equal(
				SideJob.State.PAID)
	for coins: Node3D in _coins():
		assert_bool((coins as LooseCoins).pick_up(player)).is_true()
	var store: ShopSession = ShopSession.new(Shop.load_shop(&"general_store"))
	store.player = player
	for bush: Node3D in _bushes():
		assert_bool((bush as Gatherable3D).pick(player)).is_true()
		assert_int(store.sell(&"blackberries")).is_equal(ShopSession.Result.SOLD)
	var chest: TreasureChest = _world.find_child("SeaChest", true, false) as TreasureChest
	assert_bool(chest.locked).is_false()
	Game.pockets.earn(chest.coins)
	for shop: Shop in [store.shop, Shop.load_shop(&"fishmonger")]:
		for row: ShopStock in shop.stock:
			if row.item != &"lamp":
				assert_bool(Game.pockets.spend(row.price * row.stock_count)).is_true()
	assert_int(store.buy(&"lamp")).is_equal(ShopSession.Result.BOUGHT)
	store.close()


func test_clem_owns_up_about_the_string_once() -> void:
	_send_shopping()
	var talk: Conversation = _world.walk.conversation
	for time: int in 2:
		assert_bool(talk.play(&"out_of_nells", _world.walk.player)).is_true()
		var asked: bool = await _hear_out(talk)
		assert_bool(asked).is_equal(time == 0)
		assert_bool(_world.walk.player.controls_enabled).is_true()


func test_clem_says_nothing_about_the_string_on_the_storm_night() -> void:
	_send_shopping()
	Game.dialogue.set_flag(&"home_bedtime")
	var talk: Conversation = _world.walk.conversation
	assert_bool(talk.play(&"out_of_nells", _world.walk.player)).is_true()
	assert_bool(await _hear_out(talk)).is_false()
	assert_bool(Game.dialogue.is_set(&"home_string_told")).is_false()


func test_the_note_asks_for_coins_only_while_you_are_short() -> void:
	_send_shopping()
	var state: DialogueState = Game.dialogue
	assert_str(Shopping.objective(state, 0)).starts_with("Buy")
	state.set_flag(&"home_string_told")
	var cost: int = Shopping.cost(state)
	assert_int(cost).is_greater(0)
	assert_str(Shopping.objective(state, cost - 1)).starts_with("Find some coins")
	assert_str(Shopping.objective(state, cost)).starts_with("Buy")
	state.set_flag(Shopping.HERRING)
	assert_bool(Shopping.is_done(state)).is_false()
	assert_str(Shopping.objective(state, 99)).contains("Jo")
	state.set_flag(Shopping.SPICE)
	assert_bool(Shopping.is_done(state)).is_true()
	assert_str(Shopping.objective(state, 99)).is_empty()


func test_supper_waits_for_both_things_but_not_in_a_voyage_already_cooking() -> void:
	_send_shopping()
	var state: DialogueState = Game.dialogue
	state.set_flag(&"home_supper_thyme")
	state.set_flag(Shopping.HERRING)
	assert_str(String(Game.quests.current_stage(&"home_family").id)).is_equal("gather")
	state.set_flag(Shopping.SPICE)
	assert_str(String(Game.quests.current_stage(&"home_family").id)).is_equal("fillet")
	state.clear(Shopping.SPICE)
	assert_bool(Shopping.is_done(state)).is_false()
	state.set_flag(&"home_supper_cut")
	assert_bool(Shopping.is_done(state)).is_true()


func _send_shopping() -> void:
	for flag: StringName in [&"home_journal", &"home_journal_asked", &"home_journal_shared",
			&"has_cleaning_bag", &"home_clean_kitchen", &"home_clean_door", &"home_island_map",
			&"home_at_nells", &"home_cottage_visit", &"home_bees_told", &"has_chefs_knife",
			&"home_family_supper"]:
		Game.dialogue.set_flag(flag)


func _ask_for_work(talk: Conversation, who: Crewmate, player: Player3D) -> void:
	assert_bool(talk.begin(who.talk, player, who)).is_true()
	var asked: bool = false
	for i: int in 200:
		if not talk.is_active():
			return
		if talk.choices_waiting() > 0:
			var texts: PackedStringArray = talk.choice_texts()
			var pick: int = texts.size() - 1
			for t: int in texts.size():
				if not asked and texts[t].contains("needs a hand"):
					pick = t
			asked = true
			talk.move_choice(pick - talk.selected_choice())
		talk.press()
		await physics_ticks(_runner, 2)
	assert_bool(talk.is_active()).is_false()


# Reads to the end. Returns whether anybody said anything.
func _hear_out(talk: Conversation) -> bool:
	var spoke: bool = false
	for i: int in 600:
		if not talk.is_active():
			break
		if talk.is_waiting_for_player():
			spoke = true
			talk.press()
		await physics_ticks(_runner, 2)
	assert_bool(talk.is_active()).is_false()
	return spoke


func _bushes() -> Array[Node3D]:
	return _things(^"HomeForage/Bushes")


func _coins() -> Array[Node3D]:
	return _things(^"HomeForage/Coins")


func _things(path: NodePath) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in _world.get_node(path).get_children():
		found.append(node as Node3D)
	return found


func _bare() -> int:
	var count: int = 0
	for thing: Node3D in _bushes():
		if (thing as Gatherable3D).is_bare:
			count += 1
	return count


func _carried() -> int:
	var count: int = 0
	for held: ItemInstance in _world.walk.player.toolbar.get_items():
		if held != null and held.item.id == &"blackberries":
			count += 1
	return count


func _nearest_path(to: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for node: Node in _world.get_node(^"Island/Lines/Paths").get_children():
		var path: Path3D = node as Path3D
		if path == null:
			continue
		var near: Vector3 = path.to_global(path.curve.get_closest_point(path.to_local(to)))
		if near.distance_to(to) < best.distance_to(to):
			best = near
	return best
