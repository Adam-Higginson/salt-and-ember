extends GameTestSuite
## The money hunt on the last evening (#840): every bush and lost coin can be
## walked to, pays once, and nobody can spend their way into a corner.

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


# You choose what to spend on (#908), so an empty purse must never cost you the supper:
# each thing is somewhere for nothing. And nothing can be bought or sold without end.
func test_an_empty_purse_still_gets_everything_and_nothing_pays_for_ever() -> void:
	_send_shopping()
	for free: NodePath in [^"CoveShore/NetRack", ^"CrabBeach", ^"AskTheBees"]:
		assert_object(_world.get_node_or_null(free)).is_not_null()
	for shop: Shop in [Shop.load_shop(&"general_store"), Shop.load_shop(&"fishmonger")]:
		for row: ShopStock in shop.stock:
			assert_int(row.stock_count).override_failure_message(
					"%s never runs out" % row.item).is_greater(0)
			var back: ShopWant = shop.want_for(row.item)
			if back != null:
				assert_int(back.pays).override_failure_message(
						"%s sells for more than it costs" % row.item).is_less_equal(row.price)
		# What grows back or swims back is bought once, or only if it came from here.
		for want: ShopWant in shop.wants:
			if ItemInstance._kind(want.item).food_kinds.has(1):
				assert_bool(want.most > 0 or want.only_its_own).override_failure_message(
						"Tom would buy %s for ever" % want.item).is_true()


func test_nells_six_coins_come_once_and_wont_buy_both() -> void:
	Game.dialogue.set_flag(&"home_journal_shared")
	var talk: Conversation = _world.walk.conversation
	assert_int(Game.pockets.coins).is_equal(0)
	for time: int in 2:
		assert_bool(talk.play(&"nells_journal", _world.walk.player, &"map")).is_true()
		await _hear_out(talk)
	var purse: int = Game.pockets.coins
	var fish: int = Shop.load_shop(&"fishmonger").row_for(&"herring").price
	var spice: int = Shop.load_shop(&"general_store").row_for(&"spice_packet").price
	assert_int(purse).is_greater_equal(maxi(fish, spice))
	assert_int(purse).is_less(fish + spice)


func test_every_job_can_be_had_and_paid_before_supper() -> void:
	_send_shopping()
	# Tom hands Nell's herring over before he talks about anything else.
	Game.dialogue.set_flag(Shopping.HERRING)
	var talk: Conversation = _world.walk.conversation
	var player: Player3D = _world.walk.player
	var givers: Dictionary[StringName, NodePath] = {
		&"crabs": ^"Islanders/Fisherman",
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
	# Clem's boat is found first and asked about after: nobody sends you for it.
	var boat: SideJob = SideJob.find(get_tree(), &"boat")
	boat.finish()
	assert_bool(talk.begin(&"clem_kitchen", player)).is_true()
	await _hear_out(talk)
	assert_int(boat.state()).is_equal(SideJob.State.PAID)


# The household's later lines are reached by talking to them again, with no job first.
func test_a_second_talk_brings_the_later_lines() -> void:
	_send_shopping()
	var talk: Conversation = _world.walk.conversation
	var player: Player3D = _world.walk.player
	var later: Dictionary[StringName, String] = {
		&"may": "later", &"len": "later", &"fern": "later", &"gardener": "parcel",
	}
	for who: StringName in later:
		var heard: StringName = StringName("talked.%s.%s" % [who, later[who]])
		for time: int in 2:
			assert_bool(Game.dialogue.is_set(heard)).is_false()
			assert_bool(talk.begin(who, player)).is_true()
			await _ask_about(talk, "seeds")
		assert_bool(Game.dialogue.is_set(heard)).override_failure_message(
				"%s never got to %s" % [who, later[who]]).is_true()


# Reads to the end, asking about [param what] once if it's offered and otherwise
# taking the last choice.
func _ask_about(talk: Conversation, what: String) -> void:
	var asked: bool = false
	for i: int in 200:
		if not talk.is_active():
			break
		if talk.choices_waiting() > 0:
			var texts: PackedStringArray = talk.choice_texts()
			var pick: int = texts.size() - 1
			for t: int in texts.size():
				if not asked and texts[t].contains(what):
					pick = t
					asked = true
			talk.move_choice(pick - talk.selected_choice())
		talk.press()
		await physics_ticks(_runner, 2)
	assert_bool(talk.is_active()).is_false()


# They say what it costs and where to get it for nothing, once, and then the counter opens
# (#908). Bought, it's put by for Nell, however full your hands are.
func test_tom_and_jo_say_the_price_once_and_put_by_what_you_buy() -> void:
	_send_shopping()
	var player: Player3D = _world.walk.player
	var talk: Conversation = _world.walk.conversation
	var onion: Item = Catalog.load_default().find_item(&"onion")
	while not player.toolbar.is_full():
		player.toolbar.add(ItemInstance.new(onion))
	assert_int(Game.pockets.coins).is_equal(0)
	var state: DialogueState = Game.dialogue
	var counters: Dictionary[StringName, NodePath] = {
		Shopping.SPICE: ^"GeneralStore/Counter3D", Shopping.HERRING: ^"Promenade/Fishmonger/Browse",
	}
	for sale: StringName in counters:
		var counter: ShopCounter = _world.get_node(counters[sale]) as ShopCounter
		assert_bool(counter.visit(player)).is_true()
		assert_bool(counter.is_open()).is_false()
		await _hear_out(talk)
		await physics_ticks(_runner, 4)
		assert_bool(state.is_set(sale)).is_false()
		assert_bool(counter.is_open()).is_true()
		assert_bool(counter.shop.has_errand(state)).is_false()
		var item: StringName = &"spice_packet" if sale == Shopping.SPICE else &"herring"
		var buying: ShopSession = ShopSession.new(counter.shop)
		buying.player = player
		assert_int(buying.buy(item)).is_equal(ShopSession.Result.TOO_POOR)
		Game.pockets.earn(counter.shop.row_for(item).price)
		assert_int(buying.buy(item)).is_equal(ShopSession.Result.BOUGHT)
		assert_str(buying.describe(ShopSession.Result.BOUGHT, item)).contains("Nell")
		# Nell has it: one you caught isn't the one he sold, so he won't buy that back.
		player.toolbar.take_item(0)
		player.toolbar.add(ItemInstance.new(load("res://data/items/%s.tres" % item) as Item))
		assert_int(buying.sell(item)).is_not_equal(ShopSession.Result.SOLD)
		player.toolbar.take_item(0)
		player.toolbar.add(ItemInstance.new(onion))
		buying.close()
		assert_bool(state.is_set(sale)).is_true()
		counter.display.close()
		await physics_ticks(_runner, 4)
		assert_bool(player.controls_enabled).is_true()
	assert_bool(state.is_set(&"home_lamp")).is_true()
	assert_bool(Shopping.is_done(state)).is_true()
	assert_int(Game.pockets.coins).is_equal(0)


func test_clem_shows_you_the_way_once() -> void:
	_send_shopping()
	var talk: Conversation = _world.walk.conversation
	for time: int in 2:
		assert_bool(talk.play(&"out_of_nells", _world.walk.player)).is_true()
		var shown: bool = await _hear_out(talk)
		assert_bool(shown).is_equal(time == 0)
		assert_bool(_world.walk.player.controls_enabled).is_true()
		assert_object(_world.walk.player.camera_rig.held_shot()).is_null()


func test_clem_shows_nobody_the_way_on_the_storm_night_or_while_cooking() -> void:
	_send_shopping()
	var talk: Conversation = _world.walk.conversation
	for flag: StringName in [&"home_bedtime", &"home_supper_cut"]:
		Game.dialogue.set_flag(flag)
		assert_bool(talk.play(&"out_of_nells", _world.walk.player)).is_true()
		assert_bool(await _hear_out(talk)).is_false()
		assert_bool(Game.dialogue.is_set(&"home_shown_way")).is_false()
		Game.dialogue.clear(flag)


func test_the_list_ticks_each_thing_as_you_get_it_in_any_order() -> void:
	var things: Array[StringName] = [Shopping.HERRING, Shopping.SPICE, Shopping.THYME]
	for first: int in things.size():
		var state: DialogueState = DialogueState.new()
		state.set_flag(things[first])
		var steps: Array[QuestNote.Step] = Shopping.steps(state)
		assert_int(steps.size()).is_equal(things.size())
		for i: int in steps.size():
			assert_bool(steps[i].done).is_equal(i == first)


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
